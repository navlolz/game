extends Node3D
## Builds the store world and runs the moment-to-moment simulation.

const PlayerScript := preload("res://scripts/player.gd")
const TankScript := preload("res://scripts/world/tank.gd")
const ShelfScript := preload("res://scripts/world/shelf.gd")
const BoxScript := preload("res://scripts/world/box.gd")
const CustomerScript := preload("res://scripts/world/customer.gd")
const EmployeeScript := preload("res://scripts/world/employee.gd")
const RegisterScript := preload("res://scripts/world/register.gd")
const SocialScript := preload("res://scripts/world/social.gd")
const TruckScript := preload("res://scripts/world/truck.gd")
const InteractScript := preload("res://scripts/world/interactable.gd")
const HudScript := preload("res://scripts/ui/hud.gd")
const FLOOR_SHADER := preload("res://shaders/floor.gdshader")

const TRUCK_Z := -14.5
const DOCK_X := 4.5

var hud
var player
var env: Environment
var sky_mat: ProceduralSkyMaterial
var sun: DirectionalLight3D
var nav_region: NavigationRegion3D
var nav_template: NavigationMesh
var nav_map: RID
var shell: Node3D
var fixture_root: Node3D
var box_root: Node3D
var people_root: Node3D
var marker_root: Node3D
var register
var social
var interior_lights := []
var tanks := []
var shelves := []
var customers := []
var staff_nodes := []
var stock_claims := {}
var truck = null
var spawn_t := 3.0
var lights_on := true
var report_shown := false
var exit_point := Vector3(-14, 0, 10)
var storage_point := Vector3(-3.5, 0, -9.6)
var storage_rack_pos := Vector3(-3.5, 0, -10.5)
var storage_vis: Node3D
var sign_label: Label3D
var store_sign: Label3D
var door_panels := []
var last_feed_check := -1
var world_ready := false
var _bake_pending := false

func _ready() -> void:
	hud = CanvasLayer.new()
	hud.set_script(HudScript)
	add_child(hud)
	hud.setup(self)
	var dev := CanvasLayer.new()
	dev.set_script(preload("res://scripts/ui/dev_console.gd"))
	add_child(dev)
	dev.setup(self)
	_build_environment()
	hud.show_main_menu()

# ================================================================= world setup
func start_game(load_save: bool) -> void:
	if load_save:
		if not Game.load_game():
			Game.new_game()
	else:
		Game.new_game()
	_build_world()
	hud.show_game_ui()
	Game.emit_signal("notify", "Welcome to %s! Press H for help." % Game.store_name, Color(0.6, 0.9, 1))

func _build_environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.92, 0.9, 0.86)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.4
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.shadow_bias = 0.08
	sun.shadow_normal_bias = 2.5
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	_update_daylight()
	Sfx.graphics_changed.connect(_apply_graphics)
	_apply_graphics()

## Graphics settings that live in the store: shadows, glow, the extra ceiling lights, tank effects.
func _apply_graphics() -> void:
	if env:
		env.glow_enabled = bool(Sfx.gfx.glow)
	if sun:
		sun.shadow_enabled = bool(Sfx.gfx.shadows)
	if sky_mat:
		_update_daylight()
	for t in tanks:
		if is_instance_valid(t):
			t.refresh_equipment()

func _build_world() -> void:
	nav_map = get_world_3d().navigation_map
	# Default cell size (0.25) on purpose: custom map cell sizes break navigation on newer Godot versions.
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.25
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.25
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	nm.geometry_source_group_name = "navsrc"
	nav_template = nm
	_build_outdoors()
	shell = Node3D.new()
	add_child(shell)
	fixture_root = Node3D.new()
	add_child(fixture_root)
	box_root = Node3D.new()
	add_child(box_root)
	people_root = Node3D.new()
	add_child(people_root)
	marker_root = Node3D.new()
	add_child(marker_root)
	_build_shell()
	_build_backroom()
	social = Node.new()
	social.set_script(SocialScript)
	add_child(social)
	social.setup(self)
	register = Node3D.new()
	register.set_script(RegisterScript)
	register.position = Vector3(-6.0, 0, 3.0)
	add_child(register)
	register.setup(self)
	for f in Game.fixtures:
		_spawn_fixture(f)
	for b in Game.boxes:
		spawn_box(b, Vector3(b.pos[0], b.pos[1], b.pos[2]))
	player = CharacterBody3D.new()
	player.set_script(PlayerScript)
	add_child(player)
	player.setup(self)
	player.position = Vector3(0, 0.1, 2.5)
	player.rotation.y = 0
	refresh_staff()
	_rebuild_markers()
	rebake_nav()
	Game.store_open_changed.connect(_on_open_changed)
	Game.state_changed.connect(_on_state_changed)
	Game.decor_changed.connect(func():
		_build_shell()
		rebake_nav())
	Game.new_day.connect(_on_new_day)
	_on_open_changed(false)
	_last_exp = Game.expansion
	world_ready = true

func _build_outdoors() -> void:
	var g := Node3D.new()
	add_child(g)
	Mk.box(g, Vector3(200, 0.2, 200), Color(0.35, 0.5, 0.28), Vector3(0, -0.11, 0))
	var ground := Mk.collider(g, Vector3(200, 0.2, 200), Vector3(0, -0.1, 0))
	ground.name = "Ground"
	Mk.box(g, Vector3(200, 0.02, 4), Color(0.7, 0.7, 0.68), Vector3(0, 0.0, 9.0))       # sidewalk
	Mk.box(g, Vector3(200, 0.02, 9), Color(0.18, 0.18, 0.2), Vector3(0, -0.005, 15.5))  # front road
	for i in range(-20, 21):
		Mk.box(g, Vector3(2.0, 0.025, 0.15), Color(0.95, 0.85, 0.2), Vector3(i * 5.0, 0.0, 15.5))
	Mk.box(g, Vector3(200, 0.02, 6), Color(0.22, 0.22, 0.24), Vector3(0, -0.005, TRUCK_Z))  # back alley
	# trees & lamps
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in range(18):
		var x := rng.randf_range(-60, 70)
		var z := rng.randf_range(22, 45) * (1 if rng.randf() < 0.6 else -1)
		if z < 0:
			z -= 5
		Mk.cyl(g, 0.15, 0.2, 2.0, Color(0.35, 0.25, 0.15), Vector3(x, 1.0, z), 8)
		Mk.sphere(g, 1.3, Color(0.2, 0.45, 0.2).lightened(rng.randf() * 0.15), Vector3(x, 2.8, z), Vector3(1, 1.2, 1), 10)
	for i in range(-4, 8):
		var lx := i * 8.0 + 4.0
		Mk.cyl(g, 0.06, 0.08, 4.0, Color(0.2, 0.2, 0.22), Vector3(lx, 2.0, 11.2), 8)
		Mk.sphere(g, 0.18, Color(1, 0.95, 0.8), Vector3(lx, 4.05, 11.2), Vector3.ONE, 8).material_override = \
			Mk.mat(Color(1, 0.95, 0.8), 0.5, 0.0, 2.0)

func right_x() -> float:
	return 8.0 + 8.0 * Game.expansion

func _wall(parent: Node, size: Vector3, pos: Vector3, col: Color, nav := true) -> void:
	Mk.box(parent, size, col, pos)
	Mk.collider(parent, size, pos, nav)

func _build_shell() -> void:
	for c in shell.get_children():
		c.queue_free()
	interior_lights.clear()
	door_panels.clear()
	var rx := right_x()
	var lx := -8.0
	var width := rx - lx
	var cx := (rx + lx) * 0.5
	var wall_col: Color = Data.WALL_PAINTS.get(Game.decor.wall, Data.WALL_PAINTS.white).color
	var accent: Color = Data.TRIMS.get(Game.decor.trim, Data.TRIMS.marine).color
	var h := 3.4
	# floor
	var fm := ShaderMaterial.new()
	fm.shader = FLOOR_SHADER
	var fl: Dictionary = Data.FLOORS.get(Game.decor.floor, Data.FLOORS.gray)
	fm.set_shader_parameter("a", fl.a)
	fm.set_shader_parameter("b", fl.b)
	fm.set_shader_parameter("tile", fl.tile)
	fm.set_shader_parameter("mode", fl.mode)
	Mk.box(shell, Vector3(width, 0.04, 12), fm, Vector3(cx, 0.0, 0))
	Mk.box(shell, Vector3(16, 0.04, 5), Color(0.55, 0.55, 0.56), Vector3(0, 0.0, -8.5))
	# ceiling + roof
	Mk.box(shell, Vector3(width, 0.1, 12.2), Color(0.8, 0.82, 0.84), Vector3(cx, h, 0))
	Mk.box(shell, Vector3(width + 0.6, 0.3, 12.8), Color(0.3, 0.3, 0.33), Vector3(cx, h + 0.25, 0))
	Mk.box(shell, Vector3(16.4, 0.3, 5.6), Color(0.3, 0.3, 0.33), Vector3(0, h + 0.25, -8.5))
	Mk.box(shell, Vector3(16, 0.1, 5), Color(0.8, 0.8, 0.8), Vector3(0, h, -8.5))
	# left wall
	_wall(shell, Vector3(0.2, h, 12), Vector3(lx - 0.1, h * 0.5, 0), wall_col)
	Mk.box(shell, Vector3(0.05, 0.3, 12), accent, Vector3(lx + 0.03, 0.15, 0))
	# right wall
	_wall(shell, Vector3(0.2, h, 12), Vector3(rx + 0.1, h * 0.5, 0), wall_col)
	Mk.box(shell, Vector3(0.05, 0.3, 12), accent, Vector3(rx - 0.03, 0.15, 0))
	# back wall with doorway to backroom at x in [-1, 1]
	_wall(shell, Vector3(7.0, h, 0.2), Vector3(-4.5, h * 0.5, -6.1), wall_col)
	_wall(shell, Vector3(rx - 1.0, h, 0.2), Vector3((rx + 1.0) * 0.5, h * 0.5, -6.1), wall_col)
	Mk.box(shell, Vector3(2.0, h - 2.4, 0.2), wall_col, Vector3(0, 2.4 + (h - 2.4) * 0.5, -6.1))
	# floor trim on both sides of the doorway (not across it)
	Mk.box(shell, Vector3(-1.0 - lx, 0.3, 0.05), accent, Vector3((lx - 1.0) * 0.5, 0.15, -5.98))
	Mk.box(shell, Vector3(rx - 1.0, 0.3, 0.05), accent, Vector3((rx + 1.0) * 0.5, 0.15, -5.98))
	var stripe := Mk.box(shell, Vector3(width, 0.5, 0.03), accent, Vector3(cx, 3.0, -5.99))
	stripe.name = "Stripe"
	Mk.label(shell, "STAFF ONLY", 40, Vector3(0, 2.6, -5.98), Color(1, 1, 1))
	# front wall: windows + door at x in [-1.2, 1.2]
	for seg in [[lx, -1.2], [1.2, rx]]:
		var a: float = seg[0]
		var b: float = seg[1]
		var w := b - a
		var mx := (a + b) * 0.5
		Mk.box(shell, Vector3(w, 0.9, 0.2), wall_col, Vector3(mx, 0.45, 6.1))
		Mk.box(shell, Vector3(w, h - 2.6, 0.2), accent, Vector3(mx, 2.6 + (h - 2.6) * 0.5, 6.1))
		Mk.box(shell, Vector3(w, 1.7, 0.04), Mk.clear_mat(Color(0.7, 0.85, 0.95, 0.18)), Vector3(mx, 1.75, 6.1))
		Mk.collider(shell, Vector3(w, h, 0.2), Vector3(mx, h * 0.5, 6.1))
		var mullions := int(w / 2.0)
		for m in range(1, mullions + 1):
			Mk.box(shell, Vector3(0.06, 1.7, 0.08), Color(0.25, 0.25, 0.28), Vector3(a + m * w / (mullions + 1), 1.75, 6.1))
	Mk.box(shell, Vector3(2.4, h - 2.6, 0.2), accent, Vector3(0, 2.6 + (h - 2.6) * 0.5, 6.1))
	for s in [-1, 1]:
		var p := Mk.box(shell, Vector3(1.2, 2.55, 0.04), Mk.clear_mat(Color(0.75, 0.9, 1.0, 0.25)), Vector3(s * 0.6, 1.3, 6.1))
		door_panels.append(p)
	# storefront sign
	Mk.box(shell, Vector3(7.0, 1.0, 0.15), Color(0.05, 0.2, 0.35), Vector3(0, h + 0.7, 6.25))
	store_sign = Mk.label(shell, Game.store_name, 160, Vector3(0, h + 0.7, 6.34), Color(0.5, 0.95, 1.0))
	store_sign.outline_size = 12
	# open/closed sign by the door
	var sign := Node3D.new()
	sign.set_script(InteractScript)
	sign.position = Vector3(1.75, 1.45, 5.92)
	shell.add_child(sign)
	Mk.box(sign, Vector3(0.6, 0.3, 0.03), Color(0.1, 0.1, 0.1))
	sign_label = Mk.label(sign, "CLOSED", 60, Vector3(0, 0, -0.02), Color(1, 0.3, 0.3))
	sign_label.rotation.y = PI
	var sign2 := Mk.label(sign, "CLOSED", 60, Vector3(0, 0, 0.02), Color(1, 0.3, 0.3))
	sign2.name = "Outside"
	var sb := Mk.collider(sign, Vector3(0.6, 0.3, 0.1), Vector3.ZERO, false)
	sb.set_meta("interact", sign)
	sign.prompt_fn = func(_p, _h):
		if Game.closing:
			return "Closed for the night"
		if Game.store_open:
			return "[E] Close for the night" if Game.minutes >= Game.NIGHT_MIN else "[E] Turn sign to CLOSED"
		if Game.minutes >= Game.NIGHT_MIN:
			return "[E] Turn sign to OPEN   [F] Close up for the night"
		return "[E] Turn sign to OPEN"
	sign.interact_fn = func(_p, action, _h):
		if action == "interact":
			Game.set_open(not Game.store_open)
		elif action == "secondary" and not Game.store_open and Game.minutes >= Game.NIGHT_MIN:
			Game.close_for_night()
	# ceiling lights
	var nx := int(width / 4.0)
	for i in range(nx):
		for z in [-3.0, 2.5]:
			var lp := Vector3(lx + (i + 0.5) * width / nx, h - 0.08, z)
			Mk.box(shell, Vector3(1.2, 0.04, 0.3), Mk.mat(Color(1, 1, 0.97), 0.5, 0.0, 2.5), lp)
			if i % 2 == 0 or nx <= 4:
				var ol := OmniLight3D.new()
				ol.position = lp - Vector3(0, 0.3, 0)
				ol.omni_range = 7.0
				ol.light_energy = 0.75
				ol.light_color = Color(1, 0.97, 0.92)
				shell.add_child(ol)
				interior_lights.append(ol)
	# expansion: decorative arch where old walls were
	for e in range(Game.expansion):
		var ex := 8.0 + 8.0 * e
		Mk.box(shell, Vector3(0.3, 0.4, 12), accent, Vector3(ex, h - 0.2, 0))
	if Game.upgrade_level("comfy_queue") > 0 and register:
		register.add_lounge()
	_build_posters()

## Wall spots for posters: [position, facing yaw]. Back wall either side of the staff door,
## and along both side walls (the right wall moves out with expansions).
func poster_slots() -> Array:
	var rx := right_x()
	var out := []
	for x in [-6.6, -3.4, 3.2, 6.2]:
		out.append([Vector3(x, 2.2, -5.98), 0.0])
	for z in [-3.6, 0.0, 3.6]:
		out.append([Vector3(-7.98, 2.2, z), PI * 0.5])
	for z in [-3.6, 0.0, 3.6]:
		out.append([Vector3(rx - 0.02, 2.2, z), -PI * 0.5])
	return out

const POSTER_SLOT_NAMES := ["Back wall, far left", "Back wall, left", "Back wall, right", "Back wall, far right",
	"Left wall, back", "Left wall, middle", "Left wall, front", "Right wall, back", "Right wall, middle", "Right wall, front"]

func _build_posters() -> void:
	var slots := poster_slots()
	for k in Game.decor.posters:
		var i := int(k)
		if i < 0 or i >= slots.size() or not Data.POSTERS.has(Game.decor.posters[k]):
			continue
		var pd: Dictionary = Data.POSTERS[Game.decor.posters[k]]
		var n := Node3D.new()
		n.position = slots[i][0]
		n.rotation.y = slots[i][1]
		shell.add_child(n)
		Mk.box(n, Vector3(0.86, 1.18, 0.02), Color(0.12, 0.1, 0.08), Vector3(0, 0, 0.005))      # frame
		var art := Mk.quad(n, Vector2(0.78, 1.07), Color.WHITE, Vector3(0, 0, 0.017))
		var m := StandardMaterial3D.new()
		m.albedo_texture = PosterArt.texture(Game.decor.posters[k])
		m.roughness = 0.6
		art.material_override = m
		# title on one line, sized to fit the poster's width
		var t := Mk.label(n, pd.title, mini(56, int(460.0 / maxf(1.0, pd.title.length()))), Vector3(0, -0.35, 0.02),
			Color(1, 1, 1))
		t.outline_size = 6
		var sub := Mk.label(n, pd.sub, 24, Vector3(0, -0.45, 0.02), Color(0.9, 0.9, 0.85))
		sub.outline_size = 4

func _build_backroom() -> void:
	var br := Node3D.new()
	add_child(br)
	var wall_col := Color(0.75, 0.75, 0.72)
	var h := 3.4
	_wall(br, Vector3(0.2, h, 5), Vector3(-8.1, h * 0.5, -8.5), wall_col)
	_wall(br, Vector3(0.2, h, 5), Vector3(8.1, h * 0.5, -8.5), wall_col)
	# back wall with loading door x in [3, 6]
	_wall(br, Vector3(11.0, h, 0.2), Vector3(-2.5, h * 0.5, -11.1), wall_col)
	_wall(br, Vector3(2.0, h, 0.2), Vector3(7.0, h * 0.5, -11.1), wall_col)
	Mk.box(br, Vector3(3.0, h - 2.8, 0.2), wall_col, Vector3(4.5, 2.8 + (h - 2.8) * 0.5, -11.1))
	Mk.box(br, Vector3(3.0, 0.4, 0.3), Color(0.6, 0.45, 0.1), Vector3(4.5, 2.95, -11.1))
	Mk.collider(br, Vector3(3.0, h, 0.2), Vector3(4.5, h * 0.5, -11.1), false)   # player can't walk out
	Mk.label(br, "DELIVERIES", 50, Vector3(4.5, 3.15, -10.98), Color(1, 0.85, 0.3))
	for i in range(6):
		Mk.box(br, Vector3(0.3, 0.01, 2.0), Color(0.95, 0.8, 0.1), Vector3(2.8 + i * 0.7, 0.025, -9.6)).rotation.y = 0.6
	var bl := OmniLight3D.new()
	bl.position = Vector3(0, 3.0, -8.5)
	bl.omni_range = 10.0
	bl.light_energy = 1.0
	br.add_child(bl)
	interior_lights.append(bl)
	# computer desk
	var comp := Node3D.new()
	comp.set_script(InteractScript)
	comp.position = Vector3(-6.5, 0, -10.3)
	br.add_child(comp)
	Mk.box(comp, Vector3(1.6, 0.06, 0.8), Color(0.45, 0.32, 0.2), Vector3(0, 0.78, 0))
	for sx in [-1, 1]:
		Mk.box(comp, Vector3(0.05, 0.75, 0.75), Color(0.3, 0.3, 0.3), Vector3(sx * 0.75, 0.375, 0))
	Mk.box(comp, Vector3(0.7, 0.45, 0.04), Color(0.08, 0.08, 0.1), Vector3(0, 1.1, -0.2))
	Mk.box(comp, Vector3(0.64, 0.38, 0.01), Mk.mat(Color(0.2, 0.55, 0.9), 0.5, 0.0, 1.2), Vector3(0, 1.1, -0.175))
	Mk.box(comp, Vector3(0.45, 0.02, 0.15), Color(0.15, 0.15, 0.15), Vector3(0, 0.82, 0.12))
	Mk.box(comp, Vector3(0.45, 0.45, 0.45), Color(0.2, 0.2, 0.35), Vector3(-0.2, 0.25, 0.8))
	Mk.label(comp, "ORDER COMPUTER", 30, Vector3(0, 1.45, -0.2), Color(0.7, 0.9, 1))
	var cb := Mk.collider(comp, Vector3(1.6, 1.4, 0.8), Vector3(0, 0.7, 0))
	cb.set_meta("interact", comp)
	comp.prompt_fn = func(p, _h): return "[E] Use computer" if p.held == null else "Computer (drop the box first)"
	comp.interact_fn = func(p, action, _h):
		if action == "interact" and p.held == null:
			hud.open_computer()
	# storage rack
	var rack := Node3D.new()
	rack.set_script(InteractScript)
	rack.position = storage_rack_pos
	br.add_child(rack)
	for l in range(4):
		Mk.box(rack, Vector3(3.0, 0.04, 0.6), Color(0.3, 0.35, 0.45), Vector3(0, 0.1 + l * 0.6, 0))
	for sx in [-1.5, 0, 1.5]:
		Mk.box(rack, Vector3(0.06, 2.0, 0.6), Color(0.85, 0.4, 0.1), Vector3(sx, 1.0, 0))
	storage_vis = Node3D.new()
	rack.add_child(storage_vis)
	Mk.label(rack, "STORAGE", 40, Vector3(0, 2.2, 0.31), Color(1, 0.8, 0.4))
	var rb := Mk.collider(rack, Vector3(3.0, 2.1, 0.6), Vector3(0, 1.05, 0))
	rb.set_meta("interact", rack)
	rack.prompt_fn = func(p, _h):
		if p.held == null:
			return "[E] Open storage (%d items stored)" % _backstock_total()
		if p.held.content.type == "product":
			return "[E] Put %s into storage" % p.held.title()
		return "Only products can go in storage"
	rack.interact_fn = func(p, action, _h):
		if action != "interact":
			return
		if p.held == null:
			hud.open_storage()
		elif p.held.content.type == "product":
			var c: Dictionary = p.held.content
			Game.backstock[c.id] = Game.backstock.get(c.id, 0) + c.count
			Game.emit_signal("notify", "Stored %s" % p.held.title(), Color(0.7, 0.9, 1))
			p.release_held()
			refresh_storage_vis()
	refresh_storage_vis()

func _backstock_total() -> int:
	var n := 0
	for k in Game.backstock:
		n += int(Game.backstock[k])
	return n

func refresh_storage_vis() -> void:
	if storage_vis == null:
		return
	for c in storage_vis.get_children():
		c.queue_free()
	var n := 0
	for k in Game.backstock:
		if Game.backstock[k] <= 0 or not Data.PRODUCTS.has(k):
			continue
		var boxes := clampi(int(ceil(float(Game.backstock[k]) / Data.PRODUCTS[k].box)), 1, 3)
		for b in range(boxes):
			if n >= 28:
				return
			@warning_ignore("integer_division")
			var lvl := n / 7
			var x := -1.25 + (n % 7) * 0.42
			Mk.box(storage_vis, Vector3(0.36, 0.3, 0.4), Color(0.72, 0.55, 0.35), Vector3(x, 0.27 + lvl * 0.6, 0))
			Mk.box(storage_vis, Vector3(0.365, 0.07, 0.405), Data.PRODUCTS[k].color, Vector3(x, 0.3 + lvl * 0.6, 0))
			n += 1

# ================================================================= fixtures
func _spawn_fixture(f: Dictionary) -> Node3D:
	var slot := Data.slot_by_id(Game.expansion, f.slot)
	if slot.is_empty():
		return null
	var n := Node3D.new()
	n.position = slot.pos
	n.rotation.y = slot.rot
	# attach the script before entering the tree, or Godot never turns on its _process
	n.set_script(TankScript if f.has("tank") else ShelfScript)
	fixture_root.add_child(n)
	if f.has("tank"):
		n.setup(self, f)
		tanks.append(n)
		Game.track_max("tanks_owned", tanks.size())
	else:
		n.setup(self, f)
		shelves.append(n)
	n.set_meta("slot", f.slot)
	return n

func slot_taken(id: String) -> bool:
	for f in Game.fixtures:
		if f.slot == id:
			return true
	return false

func _rebuild_markers() -> void:
	for c in marker_root.get_children():
		c.queue_free()
	var show: bool = player != null and player.held != null and is_instance_valid(player.held) and \
		player.held.content.type == "fixture"
	if not show:
		return
	for s in Data.get_slots(Game.expansion):
		if slot_taken(s.id):
			continue
		var m := Node3D.new()
		m.set_script(InteractScript)
		m.position = s.pos
		m.rotation.y = s.rot
		marker_root.add_child(m)
		var mm := Mk.box(m, Vector3(1.6, 0.04, 0.55), Mk.mat(Color(0.3, 1.0, 0.5, 0.45), 0.5, 0.0, 0.8), Vector3(0, 0.03, 0))
		mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Mk.box(m, Vector3(0.1, 0.05, 0.3), Mk.mat(Color(0.3, 1.0, 0.5, 0.6), 0.5, 0.0, 1.0), Vector3(0, 0.05, 0.4))
		var area := Area3D.new()
		area.collision_layer = 2
		area.collision_mask = 0
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(1.6, 1.2, 0.6)
		cs.shape = sh
		cs.position.y = 0.6
		area.add_child(cs)
		m.add_child(area)
		area.set_meta("interact", m)
		var sid: String = s.id
		m.prompt_fn = func(p, _h): return "[E] Build %s here" % p.held.title()
		m.interact_fn = func(p, action, _h):
			if action == "interact":
				place_fixture(sid, p.held)

func place_fixture(slot_id: String, box) -> void:
	if slot_taken(slot_id) or box == null:
		return
	var type: String = box.content.id
	var f := {"uid": Game.next_uid(), "type": type, "slot": slot_id}
	if Data.FIXTURES[type].kind == "tank":
		f.tank = Game.new_tank_data(type)
	else:
		f.shelf = Game.new_shelf_data(type)
	Game.fixtures.append(f)
	_spawn_fixture(f)
	player.release_held()
	Game.emit_signal("notify", "Built %s!" % Data.FIXTURES[type].name, Color(0.6, 1, 0.7))
	rebake_nav()

func pack_fixture(node) -> void:
	var f: Dictionary = node.fdata
	if f.has("tank"):
		if node.td.fish.size() > 0:
			Game.emit_signal("notify", "Move or sell all fish before packing up this tank.", Color(1, 0.7, 0.4))
			return
		while node.remove_last_item() != "":
			pass
		tanks.erase(node)
	else:
		_box_up_shelf(node)
		shelves.erase(node)
	Game.fixtures.erase(f)
	var pos: Vector3 = node.global_position + Vector3(0, 0.6, 0)
	node.queue_free()
	spawn_box({"type": "fixture", "id": f.type, "count": 1}, pos)
	Game.emit_signal("notify", "Packed up %s." % Data.FIXTURES[f.type].name, Color(0.7, 0.9, 1))
	rebake_nav()

## Put everything stocked on a shelf back into product boxes, dropped in front of it.
func _box_up_shelf(node) -> void:
	var totals := {}
	for sl in node.sd.slots:
		if sl.pid != "" and int(sl.count) > 0:
			totals[sl.pid] = int(totals.get(sl.pid, 0)) + int(sl.count)
		sl.count = 0
	var front: Vector3 = node.approach_point()
	var k := 0
	for pid in totals:
		var left: int = totals[pid]
		var per := maxi(1, int(Data.PRODUCTS[pid].box))
		while left > 0:
			var n := mini(left, per)
			left -= n
			var off := Vector3((k % 4) * 0.5 - 0.75, 0.4 + (k / 4) * 0.5, 0)
			spawn_box({"type": "product", "id": pid, "count": n}, front + node.global_transform.basis * off)
			k += 1
	if k > 0:
		Game.emit_signal("notify", "Boxed up the shelf's stock into %d box%s." % [k, "" if k == 1 else "es"], Color(0.7, 0.9, 1))

func rebake_nav() -> void:
	if _bake_pending:
		return
	_bake_pending = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	_bake_pending = false
	if nav_template == null:
		return
	var rx := right_x()
	var nm: NavigationMesh = nav_template.duplicate()
	nm.filter_baking_aabb = AABB(Vector3(-16, -1, -12), Vector3(rx + 32, 5, 25))
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, self)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	# Swap in a brand-new region each time: updating an existing region's mesh
	# never reaches the navigation server on newer Godot versions (4.5+).
	var old := nav_region
	nav_region = NavigationRegion3D.new()
	nav_region.navigation_mesh = nm
	add_child(nav_region)
	if old != null:
		old.queue_free()

func on_held_changed() -> void:
	_rebuild_markers()

# ================================================================= boxes & deliveries
func spawn_box(c: Dictionary, pos: Vector3):
	var b := RigidBody3D.new()
	b.set_script(BoxScript)
	box_root.add_child(b)
	b.setup(self, c)
	b.global_position = pos
	b.rotation.y = randf_range(-0.2, 0.2)
	return b

func _check_deliveries() -> void:
	if truck != null and is_instance_valid(truck):
		return
	for o in Game.pending_orders:
		if Game.day > int(o.arrive_day) or (Game.day == int(o.arrive_day) and Game.minutes >= float(o.arrive_min)):
			Game.pending_orders.erase(o)
			_send_truck(o)
			return

func _send_truck(order: Dictionary) -> void:
	truck = Node3D.new()
	truck.set_script(TruckScript)
	add_child(truck)
	truck.setup(TRUCK_Z, DOCK_X)
	truck.unloaded.connect(func(): _unload(order))
	Game.emit_signal("notify", "A delivery truck is arriving at the back door!", Color(0.6, 0.85, 1))
	Sfx.play_3d("horn", Vector3(4.5, 1.5, -13.0), -4.0)

func _unload(order: Dictionary) -> void:
	var i := 0
	for it in order.items:
		for k in range(int(it.count)):
			var x := 2.7 + (i % 6) * 0.65
			var z := -10.4 + float(int(i / 6) % 4) * 0.6
			var y := 0.4 + float(int(i / 24)) * 0.5
			var cnt := 1
			if it.type == "product":
				cnt = Data.PRODUCTS[it.id].box
			elif it.type == "fish":
				cnt = Data.FISH[it.id].batch
			spawn_box({"type": it.type, "id": it.id, "count": cnt, "delivery": true}, Vector3(x, y, z))
			i += 1
	Game.emit_signal("notify", "Delivery unloaded in the back room (%d boxes)." % i, Color(0.6, 1, 0.7))

# ================================================================= staff
func refresh_staff() -> void:
	for s in staff_nodes:
		if is_instance_valid(s):
			s.queue_free()
	staff_nodes.clear()
	if register:
		register.cashier = null
	stock_claims.clear()
	for t in tanks:
		if t.has_meta("claimed"):
			t.remove_meta("claimed")
	var i := 0
	for e in Game.employees:
		var n := Node3D.new()
		n.set_script(EmployeeScript)
		people_root.add_child(n)
		n.setup(self, e)
		n.global_position = Vector3(-2.0 + i * 0.8, 0, -7.5)
		staff_nodes.append(n)
		i += 1

## True when another (still working) staff member has dibs on this node.
func claimed_by_other(n, emp) -> bool:
	if not n.has_meta("claimed"):
		return false
	var who = n.get_meta("claimed")
	if typeof(who) == TYPE_OBJECT and not is_instance_valid(who):
		n.remove_meta("claimed")   # that employee is gone (fired, or the day restarted)
		return false
	return who != emp

func find_tank_task(emp) -> Dictionary:
	var best := {}
	var best_p := 0
	for t in tanks:
		if claimed_by_other(t, emp):
			continue
		var p := 0
		var kind := ""
		var label := ""
		if t.dead_count() > 0:
			p = 6; kind = "dead"; label = "Removing dead fish"
		elif t.sick_count() > 0 and t.td.medicated <= 0.0 and Game.backstock.get("medicine", 0) > 0:
			p = 5; kind = "medicine"; label = "Treating sick fish"
		elif t.avg_hunger() > 40.0:
			p = 4; kind = "feed"; label = "Feeding fish"
		elif t.quality() < 75.0 and not Game.water_off:
			p = 3; kind = "water"; label = "Changing water"
		elif t.td.algae > 20.0:
			p = 2; kind = "scrub"; label = "Scrubbing algae"
		if p > best_p:
			best_p = p
			best = {"tank": t, "kind": kind, "label": label}
	if not best.is_empty():
		best.tank.set_meta("claimed", emp)
	return best

## Where the aquarist waits when no tank needs work: the back room, next to the storage rack.
func aquarist_rest_point() -> Vector3:
	return storage_point + Vector3(1.3, 0, 0.3)

## Best tank for a new fish of species `sp`: same species first, then the most free room.
func tank_for_fish(sp: String, emp):
	var best = null
	var best_s := -INF
	var size := float(Data.FISH[sp].size)
	for t in tanks:
		if claimed_by_other(t, emp):
			continue
		if t.can_add_fish(sp) != "" or t.bioload() + size > t.spec.cap:
			continue
		var s: float = t.spec.cap - t.bioload()
		if t.species_counts().has(sp):
			s += 1000.0
		if s > best_s:
			best_s = s
			best = t
	return best

## A fish box lying in the store that fits in some tank.
func find_fish_box_task(emp) -> Dictionary:
	for b in box_root.get_children():
		if b.is_queued_for_deletion() or b.content.type != "fish" or b == player.held or claimed_by_other(b, emp):
			continue
		if b.has_meta("no_room_until") and Time.get_ticks_msec() < int(b.get_meta("no_room_until")):
			continue
		var t = tank_for_fish(b.content.id, emp)
		if t == null:
			continue
		b.set_meta("claimed", emp)
		t.set_meta("claimed", emp)
		return {"kind": "fishbox", "box": b, "tank": t, "label": "Restocking"}
	return {}

const SiphonGame := preload("res://scripts/world/siphon_game.gd")
var siphon_game = null

## Hands-on gravel vacuum mini-game on tank `t`.
func start_siphon(t) -> void:
	if Game.water_off:
		Game.emit_signal("notify", "Water is shut off! Pay the water bill.", Color(1, 0.4, 0.4))
		return
	hud.close_panel()
	siphon_game = Node3D.new()
	siphon_game.set_script(SiphonGame)
	t.water_root.add_child(siphon_game)
	siphon_game.setup(t, self)

const FeedGame := preload("res://scripts/world/feed_game.gd")
var feed_game = null

## Hands-on feeding mini-game on tank `t`.
func start_feeding(t) -> void:
	hud.close_panel()
	feed_game = Node3D.new()
	feed_game.set_script(FeedGame)
	t.water_root.add_child(feed_game)
	feed_game.setup(t, self)

func do_tank_task(task: Dictionary) -> void:
	var t = task.tank
	match task.kind:
		"dead":
			t.remove_dead()
		"medicine":
			if Game.backstock.get("medicine", 0) > 0:
				Game.backstock["medicine"] = int(Game.backstock["medicine"]) - 1
				if Game.backstock["medicine"] <= 0:
					Game.backstock.erase("medicine")
				t.treat()
				refresh_storage_vis()
		"feed":
			t.feed()
		"water":
			t.water_change()
		"scrub":
			t.scrub()

func find_stock_task(_emp) -> Dictionary:
	# 1) top up labelled slots that are running low from the storage rack
	for s in shelves:
		for i in range(s.sd.slots.size()):
			var sl: Dictionary = s.sd.slots[i]
			if sl.pid == "":
				continue
			var key := "%d_%d" % [s.fdata.uid, i]
			if stock_claims.has(key):
				continue
			var cap := Data.slot_capacity(sl.pid)
			if int(sl.count) < cap * 0.5 and Game.backstock.get(sl.pid, 0) > 0:
				stock_claims[key] = true
				return {"kind": "stock", "shelf": s, "slot": i, "pid": sl.pid, "qty": cap - int(sl.count), "key": key}
	# 2) delivery boxes left lying around: carry them to the storage rack
	for b in box_root.get_children():
		if b.is_queued_for_deletion() or b.has_meta("claimed") or b.content.type != "product" \
				or not b.content.get("delivery", false):
			continue
		if not Data.PRODUCTS.has(b.content.id):
			continue
		b.set_meta("claimed", true)
		return {"kind": "haul", "box": b}
	# 3) products in storage that aren't on any shelf yet: put them in an empty slot
	var on_shelf := {}
	for s in shelves:
		for sl in s.sd.slots:
			if sl.pid != "":
				on_shelf[sl.pid] = true
	for pid in Game.backstock:
		if on_shelf.has(pid) or int(Game.backstock[pid]) <= 0 or not Data.PRODUCTS.has(pid):
			continue
		for s in shelves:
			for i in range(s.sd.slots.size()):
				var key := "%d_%d" % [s.fdata.uid, i]
				if s.sd.slots[i].pid == "" and not stock_claims.has(key):
					stock_claims[key] = true
					return {"kind": "stock", "shelf": s, "slot": i, "pid": pid, "qty": Data.slot_capacity(pid), "key": key}
	return {}

# ================================================================= customers
func find_shelf_with(pid: String) -> Array:
	var opts := []
	for s in shelves:
		var i: int = s.slot_with(pid)
		if i >= 0:
			opts.append([s, i])
	if opts.is_empty():
		return []
	return opts.pick_random()

func find_tank_with(sp: String):
	var opts := []
	for t in tanks:
		if t.species_counts(true).get(sp, 0) > 0:
			opts.append(t)
	if opts.is_empty():
		return null
	return opts.pick_random()

func available_items() -> Array:
	var out := []
	var seen := {}
	for s in shelves:
		for sl in s.sd.slots:
			if sl.pid != "" and int(sl.count) > 0 and not seen.has(sl.pid):
				seen[sl.pid] = true
				out.append({"kind": "product", "id": sl.pid})
	for t in tanks:
		for sp in t.species_counts(true):
			if not seen.has(sp):
				seen[sp] = true
				out.append({"kind": "fish", "id": sp})
	return out

func _random_demand() -> Dictionary:
	if randf() < 0.5:
		var fl := []
		for k in Data.FISH:
			if Game.is_unlocked(Data.FISH[k].lic) and not Data.FISH[k].get("shark", false):
				fl.append(k)
		return {"kind": "fish", "id": fl.pick_random()}
	var pl := []
	for k in Data.PRODUCTS:
		if Game.is_unlocked(Data.PRODUCTS[k].lic):
			pl.append(k)
	return {"kind": "product", "id": pl.pick_random()}

func _make_wants() -> Array:
	var avail := available_items()
	var n := 1
	var r := randf()
	if r > 0.55:
		n = 2
	if r > 0.85:
		n = 3
	var wants := []
	for i in range(n):
		var w: Dictionary
		if not avail.is_empty() and randf() < 0.85:
			w = avail.pick_random().duplicate()
		else:
			w = _random_demand()
		var dup := false
		for o in wants:
			if o.id == w.id:
				dup = true
		if dup:
			continue
		if w.kind == "fish":
			var f: Dictionary = Data.FISH[w.id]
			w.qty = randi_range(2, 6) if f.school else randi_range(1, 2)
			if f.get("shark", false) or float(f.size) >= 4.0:
				w.qty = 1
		else:
			w.qty = 2 if randf() < 0.2 else 1
		wants.append(w)
	return wants

func _spawn_customer() -> void:
	var c := Node3D.new()
	c.set_script(CustomerScript)
	people_root.add_child(c)
	var side := -1.0 if randf() < 0.5 else 1.0
	c.global_position = Vector3(side * randf_range(8, 14) + (right_x() - 8.0) * (0.5 if side > 0 else 0.0), 0, randf_range(8.5, 10.0))
	c.setup(self, _make_wants())
	customers.append(c)

func customer_left(c) -> void:
	customers.erase(c)

func customer_rate() -> float:
	var kinds := available_items().size()
	var r := 2.0 + Game.reputation / 25.0 + 1.6 * Game.upgrade_level("advertising") + 1.2 * Game.expansion
	r += minf(Game.followers / 250.0, 2.5)   # FinFeed followers come to visit
	r *= clampf(0.4 + kinds * 0.12, 0.4, 1.4)
	var m := Game.minutes
	if (m > 11.5 * 60 and m < 13.5 * 60) or (m > 16.5 * 60 and m < 18.5 * 60):
		r *= 1.4   # rush hours
	return r

# ================================================================= main loop
## Safety net for the "everything turns brown" view (only the sky is drawn): make sure the player's
## camera is the one in use, and put the player back in the store if they ever end up outside the world.
func _view_watchdog() -> void:
	if player == null or player.cam == null:
		return
	var p: Vector3 = player.global_position
	if not (is_finite(p.x) and is_finite(p.y) and is_finite(p.z)) or p.y < -2.0 or p.y > 8.0:
		player.velocity = Vector3.ZERO
		player.global_position = Vector3(0, 0.1, 2.5)
	if not is_finite(player.pitch):
		player.pitch = 0.0
		player.cam.rotation = Vector3.ZERO
	if get_viewport().get_camera_3d() == null:
		player.cam.make_current()   # no camera in use at all: fall back to the player's

func _process(delta: float) -> void:
	if not world_ready:
		return
	_view_watchdog()
	var before := Game.minutes
	if not hud.report_open:
		Game.advance(delta)
	var hours := (Game.minutes - before) / 60.0
	if hours > 0.0:
		for t in tanks:
			t.sim(hours)
	# auto feeders
	var mi := int(Game.minutes)
	if Game.upgrade_level("auto_feeders") > 0 and mi != last_feed_check:
		if mi == 9 * 60 or mi == 17 * 60:
			for t in tanks:
				t.feed()
		last_feed_check = mi
	_check_deliveries()
	# customers
	if Game.store_open and not Game.locked_out:
		spawn_t -= delta
		if spawn_t <= 0.0:
			var rate := customer_rate()
			spawn_t = 60.0 * Game.sec_per_game_min / rate * randf_range(0.6, 1.4)
			if customers.size() < 5 + 3 * Game.expansion:
				_spawn_customer()
	# closing
	if Game.closing and customers.is_empty() and not report_shown:
		report_shown = true
		lights_on = false
		hud.open_report()
	_animate_doors(delta)
	_update_daylight()

var _door_open := false
func _animate_doors(delta: float) -> void:
	var near := false
	for c in customers:
		if is_instance_valid(c) and c.global_position.distance_to(Vector3(0, 0, 6.1)) < 2.5:
			near = true
	if player and player.global_position.distance_to(Vector3(0, 0, 6.1)) < 2.5:
		near = true
	if near and not _door_open:
		Sfx.play_3d("chime", Vector3(0, 2.4, 6.1), -6.0)
	_door_open = near
	for i in range(door_panels.size()):
		var p: Node3D = door_panels[i]
		var s := -1.0 if i == 0 else 1.0
		var tx := s * (1.7 if near else 0.6)
		p.position.x = move_toward(p.position.x, tx, delta * 3.0)

func _update_daylight() -> void:
	var m := Game.minutes
	var night: bool = hud != null and hud.report_open
	var day_t := clampf((m - 6.0 * 60) / (14.5 * 60), 0.0, 1.0)  # 0 at 6am, 1 at 8:30pm
	var elev := sin(day_t * PI)
	if night:
		elev = -0.3
	sun.rotation = Vector3(-maxf(elev, 0.05) * 1.2, -0.6 + day_t * 1.6, 0)
	sun.light_energy = clampf(elev * 1.4, 0.0, 1.2)
	var dusk := clampf(1.0 - elev * 2.5, 0.0, 1.0)
	sun.light_color = Color(1, 0.95, 0.88).lerp(Color(1.0, 0.55, 0.3), dusk)
	if elev <= 0.0:
		sky_mat.sky_top_color = Color(0.02, 0.03, 0.08)
		sky_mat.sky_horizon_color = Color(0.08, 0.08, 0.15)
		sky_mat.ground_horizon_color = Color(0.05, 0.05, 0.08)
		env.ambient_light_energy = 0.15
	else:
		sky_mat.sky_top_color = Color(0.25, 0.45, 0.8).lerp(Color(0.2, 0.15, 0.35), dusk * 0.8)
		sky_mat.sky_horizon_color = Color(0.65, 0.78, 0.92).lerp(Color(1.0, 0.55, 0.35), dusk)
		sky_mat.ground_horizon_color = sky_mat.sky_horizon_color.darkened(0.2)
		env.ambient_light_energy = 0.2 + 0.3 * elev
	var on := lights_on and not Game.power_out
	var all_lights := bool(Sfx.gfx.lights)   # low graphics: every other ceiling light, a bit brighter
	for i in range(interior_lights.size()):
		var l = interior_lights[i]
		if is_instance_valid(l):
			l.visible = on and (all_lights or i % 2 == 0)
			if not l.has_meta("e0"):
				l.set_meta("e0", l.light_energy)
			l.light_energy = l.get_meta("e0") * (1.0 if all_lights else 1.5)

func _on_open_changed(open: bool) -> void:
	if sign_label == null:
		return
	var txt := "OPEN" if open else "CLOSED"
	var col := Color(0.3, 1, 0.4) if open else Color(1, 0.3, 0.3)
	sign_label.text = txt
	sign_label.modulate = col
	var o: Label3D = sign_label.get_parent().get_node("Outside")
	o.text = txt
	o.modulate = col
	if open:
		Game.emit_signal("notify", "The store is OPEN! Customers will start arriving.", Color(0.5, 1, 0.6))

var _last_exp := 0
func _on_state_changed() -> void:
	if not world_ready:
		return
	if Game.expansion != _last_exp:
		_last_exp = Game.expansion
		_build_shell()
		_rebuild_markers()
		rebake_nav()
	if store_sign and is_instance_valid(store_sign):
		store_sign.text = Game.store_name
	if staff_nodes.size() != Game.employees.size():
		refresh_staff()
	if Game.upgrade_level("comfy_queue") > 0:
		register.add_lounge()
	for s in shelves:
		s.refresh_all()
	refresh_storage_vis()

## Called when the player dismisses the night report.
func sleep_and_start_next_day() -> void:
	for t in tanks:
		t.sim(11.0, true)
	Game.start_next_day()
	report_shown = false
	lights_on = true
	for t in tanks:
		t.refresh_visuals()
		t.refresh_equipment()
	refresh_staff()
	save_now()

func _on_new_day(_d: int) -> void:
	spawn_t = 3.0

func save_now() -> void:
	var bs := []
	for b in box_root.get_children():
		if b.has_method("to_save") and not b.is_queued_for_deletion():
			bs.append(b.to_save())
	if player and player.held != null and is_instance_valid(player.held):
		var d: Dictionary = player.held.to_save()
		d.pos = [player.global_position.x, 0.5, player.global_position.z]
		bs.append(d)
	Game.save_game(bs)
	Game.emit_signal("notify", "Game saved.", Color(0.7, 0.9, 1))
