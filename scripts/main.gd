extends Node3D
## Builds the store world and runs the moment-to-moment simulation.

const PlayerScript := preload("res://scripts/player.gd")
const TankScript := preload("res://scripts/world/tank.gd")
const ShelfScript := preload("res://scripts/world/shelf.gd")
const BasketRackScript := preload("res://scripts/world/basket_rack.gd")
const HandTruckScript := preload("res://scripts/world/hand_truck.gd")
const DecorItemScript := preload("res://scripts/world/decor_item.gd")
const DecorPlacerScript := preload("res://scripts/world/decor_placer.gd")
const VendingScript := preload("res://scripts/world/vending.gd")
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
var sky_mat: ShaderMaterial
var sun: DirectionalLight3D
var shell: Node3D
var fixture_root: Node3D
var box_root: Node3D
var people_root: Node3D
var register
var water: WaterSim          # real waves on the aquarium you're standing at
var social
var interior_lights := []
var tanks := []
var shelves := []
var basket_rack               # shopping baskets just inside the door
var hand_truck                # carries up to eight boxes in one trip
var jobs                      # special orders, repairs, aquariums built to order
var job_bench                 # the workbench and jobs board in the back room
var decor_root: Node3D
var placer                    # moves decorations around
var mover: FixturePlacer      # and shelves, aquariums and machines
var vendors := []             # snack machines
var customers := []
var staff_nodes := []
var stock_claims := {}
var truck = null
var spawn_t := 3.0
var lights_on := true          # false once the day is over
var ceil_mat: StandardMaterial3D
var retro := true                # the neon look: dark ceiling, warm downlights, tubes round the walls
var self_lit := []               # materials that work out the ceiling lamps themselves
var shop_tv: Node3D
var report_shown := false
var exit_point := Vector3(-14, 0, 10)
var storage_point := Vector3(-3.5, 0, -9.6)
var storage_rack_pos := Vector3(-3.5, 0, -10.5)
var storage_vis: Node3D
var _store_box_mat: ShaderMaterial
var sign_label: Label3D
var store_sign: Label3D
var sign_sides := []
var neon_mat: StandardMaterial3D
var neon_glow_mat: ShaderMaterial
var sign_lamps := []
var door_panels := []
var door_sensor_led: MeshInstance3D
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
func start_game(load_save: bool, how_hard := 1) -> void:
	if load_save:
		if not Game.load_game():
			Game.new_game(how_hard)
	else:
		Game.new_game(how_hard)
	_build_world()
	hud.show_game_ui()
	Game.emit_signal("notify", "Welcome to %s! Press H for help." % Game.store_name, Color(0.6, 0.9, 1))

func _build_environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = preload("res://shaders/sky.gdshader")   # gradient, sun, clouds, stars and moon
	sky.sky_material = sky_mat
	# the clouds drift all the time, so the sky's reflections are never finished: refresh a small copy a
	# bit at a time instead of redrawing a big one every frame (that alone took a third of the frame)
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.92, 0.9, 0.86)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_hdr_threshold = 1.4   # only real highlights bloom; keeps lit gravel from smearing into a white blob
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_angular_distance = 0.55   # size of the sun disc in the sky
	sun.shadow_enabled = true
	sun.shadow_bias = 0.08
	sun.shadow_normal_bias = 2.5
	sun.directional_shadow_max_distance = 50.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS   # each split redraws the scene
	if Sfx.is_web():
		# one shadow map instead of four cascades: each cascade redraws the whole town
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 32.0
	add_child(sun)
	_update_daylight()
	Sfx.graphics_changed.connect(_apply_graphics)
	_apply_graphics()

## Graphics settings that live in the store: shadows, glow, the extra ceiling lights, tank effects.
func _apply_graphics() -> void:
	if env:
		env.glow_enabled = bool(Sfx.gfx.glow)
		# in HDR the brights keep going up instead of flattening out at white
		env.tonemap_mode = Environment.TONE_MAPPER_REINHARDT if Sfx.hdr_on else Environment.TONE_MAPPER_FILMIC
		env.tonemap_exposure = 1.9 if Sfx.hdr_on else 1.0        # the middle tones come out as they do without HDR
		env.tonemap_white = 10.0 if Sfx.hdr_on else 1.0
		env.glow_hdr_threshold = 2.6 if Sfx.hdr_on else 1.4      # the screen does the shining: less bloom
		env.glow_intensity = 0.25 if Sfx.hdr_on else 0.4
	if sun:
		sun.shadow_enabled = bool(Sfx.gfx.shadows)
	if sky_mat:
		_update_daylight()
	for t in tanks:
		if is_instance_valid(t):
			t.refresh_equipment()

func _build_world() -> void:
	_build_outdoors()
	shell = Node3D.new()
	add_child(shell)
	fixture_root = Node3D.new()
	add_child(fixture_root)
	box_root = Node3D.new()
	add_child(box_root)
	people_root = Node3D.new()
	add_child(people_root)
	_build_shell()
	decor_root = Node3D.new()
	add_child(decor_root)
	build_decor()
	placer = Node3D.new()
	placer.set_script(DecorPlacerScript)
	add_child(placer)
	placer.setup(self)
	mover = FixturePlacer.new()
	add_child(mover)
	mover.setup(self)
	_build_backroom()
	if Sfx.is_web():
		# the roof already keeps the sun out: in the browser, stop everything inside (tanks, shelves,
		# boxes) from being redrawn into the sun's shadow map every frame
		get_tree().node_added.connect(_web_no_sun_shadow)
	social = Node.new()
	social.set_script(SocialScript)
	add_child(social)
	social.setup(self)
	jobs = Jobs.new()
	add_child(jobs)
	var fish_mirror := FishMirror.new()
	fish_mirror.name = "FishMirror"
	fish_mirror.main = self
	add_child(fish_mirror)
	jobs.setup(self)
	job_bench.refresh()
	water = WaterSim.new()
	water.main = self
	add_child(water)
	register = Node3D.new()
	register.set_script(RegisterScript)
	register.position = Vector3(-6.0, 0, 3.0)
	add_child(register)
	register.setup(self)
	basket_rack = Node3D.new()
	basket_rack.set_script(BasketRackScript)
	basket_rack.position = Vector3(-1.85, 0, 5.67)      # its back to the front wall
	basket_rack.rotation.y = PI * 0.5
	add_child(basket_rack)
	basket_rack.setup(self)
	for f in Game.fixtures:
		_spawn_fixture(f)
	hand_truck = Node3D.new()
	hand_truck.set_script(HandTruckScript)
	add_child(hand_truck)
	hand_truck.setup(self)
	hand_truck.from_save(Game.hand_truck)
	for b in Game.boxes:
		var nb = spawn_box(b, Vector3(b.pos[0], b.pos[1], b.pos[2]))
		if b.get("truck", false):
			hand_truck.load_box(nb, true)
	player = CharacterBody3D.new()
	player.set_script(PlayerScript)
	add_child(player)
	player.setup(self)
	player.position = Vector3(-1.6, 0.1, -1.7)      # first thing you see: the big aquarium on the back wall
	player.rotation.y = 0.16
	player.pitch = -0.17
	player.cam.rotation.x = -0.17
	refresh_staff()
	rebake_nav()
	Game.store_open_changed.connect(_on_open_changed)
	Game.state_changed.connect(_on_state_changed)
	Game.decor_changed.connect(func():
		_build_shell()
		build_decor()
		rebake_nav())
	Game.new_day.connect(_on_new_day)
	_on_open_changed(false)
	_last_exp = Game.expansion
	world_ready = true

const OUTDOOR_SHADER := preload("res://shaders/outdoor.gdshader")
const GRASS_BLADE_SHADER := preload("res://shaders/grass_blades.gdshader")
var street_lights := []     # [SpotLight3D, lens MeshInstance3D]

var outdoor_mats: Array = []      # every street/sidewalk/grass/brick material: the weather wets them
var window_rain_mat: ShaderMaterial
var weather_fx: Node
const WeatherFxScript := preload("res://scripts/world/weather_fx.gd")
const WINDOW_RAIN_SHADER := preload("res://shaders/window_rain.gdshader")

## A raindrop layer on the outside of a pane of glass (size in metres, centred at pos).
func _rain_pane(parent: Node3D, size: Vector2, pos: Vector3) -> void:
	if window_rain_mat == null:
		window_rain_mat = ShaderMaterial.new()
		window_rain_mat.shader = WINDOW_RAIN_SHADER
	var q := QuadMesh.new()
	q.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = window_rain_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	parent.add_child(mi)

func _omat(mode: int, tint := Color.WHITE, slab := 1.5) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	outdoor_mats.append(m)
	m.shader = OUTDOOR_SHADER
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("slab", slab)
	return m

## Street, sidewalk, grass, neighbouring shops, parked cars, trees and street lights.
## Front of the store is at z = 6.1; sidewalk z 7..11; curb; road z 11..20; far sidewalk; grass.
func _build_outdoors() -> void:
	var g := Node3D.new()
	add_child(g)
	var grass := _omat(2)
	var asphalt := _omat(0)
	var concrete := _omat(1, Color.WHITE, 1.5)
	var curb_m := _omat(4, Color(1.05, 1.05, 1.02))
	# ground: grass everywhere except the road, which sits a little lower between two curbs
	Mk.box(g, Vector3(220, 0.2, 113), grass, Vector3(0, -0.1, 7.0 - 56.5))
	Mk.box(g, Vector3(220, 0.2, 100), grass, Vector3(0, -0.1, 22.0 + 50.0))
	var ground := Mk.collider(g, Vector3(200, 4, 200), Vector3(0, -2, 0))      # thick, so nothing can be squeezed through
	ground.name = "Ground"
	Mk.box(g, Vector3(220, 0.04, 3.96), concrete, Vector3(0, 0.0, 8.98))                 # sidewalk (store side)
	Mk.box(g, Vector3(220, 0.04, 1.96), concrete, Vector3(0, 0.0, 21.02))                # far sidewalk
	Mk.box(g, Vector3(220, 0.2, 9.0), asphalt, Vector3(0, -0.22, 15.5))                 # road, top at -0.12
	for cz in [11.0, 20.0]:                                                            # curbs
		Mk.box(g, Vector3(219.9, 0.17, 0.16), curb_m, Vector3(0, -0.055, cz + (0.08 if cz > 15 else -0.08)))   # top 3 cm, clear of the sidewalk
	# road markings: double yellow centre line, white edge lines, parking bays, a crosswalk
	var yellow := Mk.mat(Color(0.85, 0.7, 0.15), 0.7)
	var white := Mk.mat(Color(0.85, 0.85, 0.82), 0.7)
	for zz in [15.42, 15.58]:
		Mk.box(g, Vector3(220, 0.006, 0.1), yellow, Vector3(0, -0.114, zz))
	for zz in [13.4, 17.6]:
		Mk.box(g, Vector3(220, 0.006, 0.1), white, Vector3(0, -0.114, zz))
	for i in range(-30, 31):
		Mk.box(g, Vector3(0.1, 0.004, 2.2), white, Vector3(i * 6.0 + 3.0, -0.118, 12.25))
		Mk.box(g, Vector3(0.1, 0.004, 2.2), white, Vector3(i * 6.0 + 3.0, -0.118, 18.75))
	for k in range(8):
		Mk.box(g, Vector3(0.45, 0.004, 9.0), white, Vector3(-11.0 + k * 0.9, -0.117, 15.5))
	Mk.box(g, Vector3(220, 0.04, 6), asphalt, Vector3(0, 0.0, TRUCK_Z))               # back alley
	_build_neighbours(g)
	_build_cars(g)
	_build_trees(g)
	_build_street_lights(g)
	_build_grass_blades(g)
	# thousands of little static pieces -> a few dozen big meshes (the browser draws each piece separately)
	var lenses := []
	for sl in street_lights:
		lenses.append(sl[1])
	StaticBatch.merge(g, 24.0, lenses)
	Surf.dress(g, 0.8, lenses)

const LEAF_SHADER := preload("res://shaders/leaves.gdshader")
var _leaf_meshes := []

## A clump of leaf cards scattered through an ellipsoid, facing every way. Vertex colour carries
## wind amount (r), a random seed (g) and how far out from the centre it is (b, for self-shading).
func _leaf_clump(seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(110):
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.7, 1), rng.randf_range(-1, 1))
		if d.length() > 1.0:
			d = d.normalized() * rng.randf_range(0.6, 1.0)
		var c := d * Vector3(1.0, 0.75, 1.0)
		var b := Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU))
		var sz := rng.randf_range(0.28, 0.42)
		var u := b.x * sz
		var v := b.y * sz
		var col := Color(1.0, rng.randf(), clampf(d.length() * 0.8 + 0.2 + d.y * 0.2, 0.0, 1.0))
		var q := [[c - u - v, Vector2(0, 1)], [c + u - v, Vector2(1, 1)], [c + u + v, Vector2(1, 0)], [c - u + v, Vector2(0, 0)]]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_color(col)
			st.set_uv(q[k][1])
			st.set_normal(d.normalized())     # normals point out of the canopy, for soft, rounded lighting
			st.add_vertex(q[k][0])
	return st.commit()

var _tree_back := 99.0   # street trees: the furthest a branch may lean toward the shops (local +z)
## Branches: a few limbs splitting off the trunk, each carrying leaf clumps.
func _branch(t: Node3D, from: Vector3, dir: Vector3, length: float, r: float, depth: int, bark: Material,
		leaf_m: Material, rng: RandomNumberGenerator) -> void:
	var to := from + dir * length
	var seg := Mk.cyl(t, r * 0.7, r, length, bark, (from + to) * 0.5, 7)
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	seg.look_at_from_position(t.to_global((from + to) * 0.5), t.to_global(to), up)
	seg.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	if depth == 0:
		var mi := MeshInstance3D.new()
		mi.mesh = _leaf_meshes[rng.randi() % _leaf_meshes.size()]
		mi.material_override = leaf_m
		mi.position = to + Vector3(0, 0.25, 0)
		mi.rotation.y = rng.randf() * TAU
		mi.scale = Vector3.ONE * rng.randf_range(0.9, 1.3) * (0.8 if _tree_back < 1.0 else 1.0)
		t.add_child(mi)
		return
	var n := 2 if depth > 1 else 3
	for k in range(n):
		var d2 := (dir + Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(0.0, 0.6), rng.randf_range(-0.9, 0.9))).normalized()
		d2.z = minf(d2.z, _tree_back)
		d2 = d2.normalized()
		_branch(t, to, d2, length * rng.randf_range(0.6, 0.8), r * 0.6, depth - 1, bark, leaf_m, rng)

func _build_trees(g: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	if _leaf_meshes.is_empty():
		for k in range(4):
			_leaf_meshes.append(_leaf_clump(100 + k))
	var bark := ShaderMaterial.new()
	bark.shader = preload("res://shaders/wood.gdshader")
	bark.set_shader_parameter("color", Color(0.3, 0.25, 0.2))
	bark.set_shader_parameter("mode", 0)
	bark.set_shader_parameter("contrast", 1.2)
	var leaf_mats := []
	for c in [Color(0.2, 0.38, 0.13), Color(0.26, 0.42, 0.15), Color(0.18, 0.33, 0.14), Color(0.3, 0.4, 0.14)]:
		var lm := ShaderMaterial.new()
		lm.shader = LEAF_SHADER
		lm.set_shader_parameter("base", c)
		leaf_mats.append(lm)
	var spots := []
	for i in range(14):
		spots.append(Vector3(rng.randf_range(-60, 70), 0, rng.randf_range(36, 50)))
	for i in range(8):
		spots.append(Vector3(-56 + i * 15.0 + rng.randf_range(-2, 2), 0, 20.6))     # street trees on the far sidewalk
	var detail := clampf(float(Sfx.gfx.get("effects", 1.0)), 0.35, 1.0)
	for p in spots:
		var t := Node3D.new()
		t.position = p
		t.rotation.y = rng.randf() * TAU
		# street trees stand in front of the shops: keep every branch growing away from the walls
		var street: bool = p.z < 22.0
		_tree_back = 0.05 if street else 99.0
		if street:
			t.rotation.y = 0.0
		g.add_child(t)
		var hgt := rng.randf_range(2.2, 3.2)
		Mk.cyl(t, 0.13, 0.22, hgt, bark, Vector3(0, hgt * 0.5, 0), 10)
		# root flare
		for k in range(4):
			var root := Mk.cyl(t, 0.02, 0.09, 0.5, bark, Vector3(0, 0.12, 0), 6)
			root.rotation = Vector3(1.2, k * TAU / 4.0 + 0.4, 0)
			root.translate_object_local(Vector3(0, 0.22, 0))
		var lm: Material = leaf_mats[rng.randi() % leaf_mats.size()]
		var limbs := 3 if detail > 0.6 else 2
		for k in range(limbs):
			var a := k * TAU / limbs + rng.randf_range(-0.4, 0.4)
			if street:
				a = PI + (float(k) / maxf(1.0, limbs - 1.0) - 0.5) * PI * 0.9 + rng.randf_range(-0.2, 0.2)   # toward the road
			var d := Vector3(cos(a) * 0.6, 1.0, sin(a) * 0.6)
			if street:
				d = Vector3(sin(a - PI) * 0.6, 1.0, -absf(cos(a - PI)) * 0.45)
			d = d.normalized()
			_branch(t, Vector3(0, hgt * rng.randf_range(0.75, 0.95), 0), d, rng.randf_range(1.0, 1.4), 0.12,
				2 if detail > 0.6 else 1, bark, lm, rng)
		# a crown clump on top so the canopy is full
		var top := MeshInstance3D.new()
		top.mesh = _leaf_meshes[0]
		top.material_override = lm
		top.position = Vector3(0, hgt + 1.6, -0.35 if street else 0.0)
		top.scale = Vector3.ONE * 1.4
		t.add_child(top)
		if p.z < 22:
			Mk.box(g, Vector3(1.2, 0.07, 1.1), Mk.mat(Color(0.25, 0.18, 0.12), 0.95), p + Vector3(0, 0, 0.05 if p.z > 15.0 else -0.05))   # tree pit

## Realistic street lights: a tapered steel pole on a base, a curved arm reaching over the road and a
## cobra-head lamp. They switch on at dusk and throw a warm pool of light on the ground.
func _build_street_lights(g: Node3D) -> void:
	street_lights.clear()
	var steel := Mk.mat(Color(0.42, 0.44, 0.46), 0.4, 0.7)
	for i in range(-4, 6):
		var lx := i * 12.0 + 6.0
		var p := Node3D.new()
		p.position = Vector3(lx, 0, 10.6)
		g.add_child(p)
		Mk.cyl(p, 0.16, 0.2, 0.5, Mk.mat(Color(0.5, 0.5, 0.5), 0.8), Vector3(0, 0.25, 0), 12)      # base
		Mk.cyl(p, 0.06, 0.1, 6.5, steel, Vector3(0, 3.75, 0), 12)
		# curved arm: short segments bending out over the road
		var prev := Vector3(0, 6.9, 0)
		for k in range(1, 9):
			var a := float(k) / 8.0 * PI * 0.45
			var nxt := Vector3(0, 6.9 + sin(a) * 0.55, (1.0 - cos(a)) * 0.55 + float(k) / 8.0 * 1.2)
			var mid := (prev + nxt) * 0.5
			var seg := Mk.cyl(p, 0.04, 0.045, prev.distance_to(nxt) + 0.02, steel, mid, 8)
			seg.look_at_from_position(p.to_global(mid), p.to_global(nxt), Vector3.UP)
			seg.rotate_object_local(Vector3.RIGHT, PI * 0.5)
			prev = nxt
		var head := Node3D.new()
		head.position = prev + Vector3(0, -0.02, 0.35)
		p.add_child(head)
		Mk.sphere(head, 0.3, Mk.mat(Color(0.35, 0.37, 0.4), 0.35, 0.6), Vector3.ZERO, Vector3(0.75, 0.32, 1.4), 14)
		var lens := Mk.sphere(head, 0.25, Mk.mat(Color(0.85, 0.82, 0.7), 0.3), Vector3(0, -0.06, 0.02), Vector3(0.7, 0.15, 1.25), 14)
		var sl := SpotLight3D.new()
		sl.position = head.position + Vector3(0, -0.15, 0)
		sl.rotation.x = -PI * 0.5
		sl.spot_range = 10.0
		sl.spot_angle = 55.0
		sl.spot_attenuation = 0.8
		sl.light_color = Color(1.0, 0.82, 0.55)
		sl.light_energy = 3.0
		sl.shadow_enabled = false
		sl.visible = false
		p.add_child(sl)
		street_lights.append([sl, lens])

## Shops on either side of the store, so it sits on a real street. The right-hand ones start past the
## largest expansion.
func _build_neighbours(g: Node3D) -> void:
	# [left, right, shop (TownArt.SHOPS), wall finish, height]
	for sh in [[-31.0, -20.5, "donut", 4, 4.9], [-20.0, -8.6, "video", 3, 6.6], [32.8, 43.0, "arcade", 3, 5.0], [43.5, 56.0, "hardware", 1, 6.6]]:
		_build_shop(g, sh)
	# the row across the road faces the store: built the same way, turned around. A shop built with
	# its front at local z 6.1 ends up with its front at world z 22.3, just behind the far sidewalk.
	var across := Node3D.new()
	across.rotation.y = PI
	across.position = Vector3(0, 0, 28.4)
	g.add_child(across)
	for sh in [[-58.0, -46.0, "market", 3, 5.2], [-45.5, -36.0, "pizza", 4, 6.8], [-34.0, -24.0, "photo", 4, 4.9], [-23.5, -12.5, "barber", 3, 6.6],
			[-12.0, -2.0, "records", 4, 5.0], [0.5, 11.0, "cinema", 3, 7.2], [11.5, 22.0, "wok", 4, 4.9], [24.0, 35.0, "laundry", 4, 5.0],
			[35.5, 46.0, "computer", 3, 6.6], [46.5, 58.0, "lanes", 4, 6.8]]:
		_build_shop(across, sh)

func _build_shop(g: Node3D, sh: Array) -> void:
	var tint := Color(1, 1, 1) if sh[3] == 3 else Color(0.95, 0.9, 0.8)
	TownArt.build(g, sh[0], sh[1], sh[2], _omat(sh[3], tint, 1.5), sh[4], _omat(1, Color(0.92, 0.9, 0.86), 1.5))

func _build_cars(g: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	# [kind, period paint]: every parked car is a different one
	var cars := [["wagon", Color(0.62, 0.6, 0.48)], ["muscle", Color(0.72, 0.05, 0.04)], ["cruiser", Color(0.1, 0.25, 0.3)], ["box", Color(0.85, 0.66, 0.1)],
		["suv", Color(0.09, 0.16, 0.36)], ["cruiser", Color(0.45, 0.06, 0.09)], ["box", Color(0.32, 0.58, 0.62)], ["muscle", Color(0.9, 0.4, 0.05)],
		["wagon", Color(0.2, 0.26, 0.16)], ["box", Color(0.88, 0.87, 0.8)], ["suv", Color(0.5, 0.2, 0.08)], ["cruiser", Color(0.75, 0.68, 0.5)]]
	# bay lines are at x = 6k + 3, so bay centres are at multiples of 6 (and none on the crosswalk, x -11..-4.5)
	var n := 0
	for q in [[12.25, [-30.0, -18.0, 6.0, 18.0, 30.0, 36.0, 48.0]], [18.75, [-36.0, -24.0, 0.0, 12.0, 42.0]]]:
		for x in q[1]:
			var yaw := -PI * 0.5 if q[0] > 15.0 or rng.randf() < 0.3 else PI * 0.5
			CarBuild.build(g, Vector3(x, -0.12, q[0]), yaw, cars[n % cars.size()][1], cars[n % cars.size()][0])
			n += 1

## Real 3D grass: clumps of blades swaying in the wind on the lawns you can see from the store.
var grass_blades: MultiMeshInstance3D
var grass_from := 0.0            # the lawn beside the store starts here
func _build_grass_blades(g: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for k in range(9):
		var a := rng.randf() * TAU
		var o := Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
		var d := Vector3(cos(a), 0, sin(a)) * 0.012
		var hgt := rng.randf_range(0.09, 0.18)
		var lean := Vector3(rng.randf_range(-0.04, 0.04), 0, rng.randf_range(-0.04, 0.04))
		st.set_uv(Vector2(0, 0)); st.add_vertex(o - d)
		st.set_uv(Vector2(1, 0)); st.add_vertex(o + d)
		st.set_uv(Vector2(0.5, 1)); st.add_vertex(o + lean + Vector3(0, hgt, 0))
	st.generate_normals()
	var mesh := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = GRASS_BLADE_SHADER
	mesh.surface_set_material(0, mat)
	grass_from = right_x() + 0.4
	var count := int(9000 * clampf(float(Sfx.gfx.get("effects", 1.0)), 0.2, 1.0))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	for i in range(count):
		var p: Vector3
		var r := rng.randf()
		if r < 0.55:
			p = Vector3(rng.randf_range(grass_from, 32.6), 0, rng.randf_range(-6.0, 6.9))   # empty lot beside the store
		elif r < 0.8:
			p = Vector3(rng.randf_range(-8.3, 32.5), 0, rng.randf_range(6.35, 6.95))  # strip along the store front
			if absf(p.x) < 1.7:
				p.x += 3.4 * signf(p.x + 0.001)                                        # keep the entrance path clear
		else:
			p = Vector3(rng.randf_range(-40, 50), 0, rng.randf_range(-30, -18))
		var s := rng.randf_range(0.7, 1.4)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), p))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(mmi)
	grass_blades = mmi

## The outside of the store: brick below the windows and up the sides, a parapet with a stone
## coping hiding the roof, a striped awning over the windows, and a backlit sign box with
## gooseneck lamps that come on at night.
func _build_facade(lx: float, rx: float, h: float, accent: Color) -> void:
	var brick := _omat(3, Color.WHITE, 1.5)
	var fz := 6.21
	var width := rx - lx
	var cx := (lx + rx) * 0.5
	var stone := Mk.mat(Color(0.72, 0.7, 0.66), 0.85)
	for seg in [[lx - 0.22, -1.25], [1.25, rx + 0.22]]:
		var a: float = seg[0]
		var b: float = seg[1]
		Mk.box(shell, Vector3(b - a, 0.9, 0.02), brick, Vector3((a + b) * 0.5, 0.45, fz))       # brick knee wall
		Mk.box(shell, Vector3(b - a + 0.012, 0.06, 0.12), stone, Vector3((a + b) * 0.5, 0.92, fz + 0.04))   # sill
	# parapet across the front, above the windows and roof line
	var ph := h + 1.25
	Mk.box(shell, Vector3(width + 0.44, ph - 2.6, 0.02), brick, Vector3(cx, 2.6 + (ph - 2.6) * 0.5, fz))
	Mk.box(shell, Vector3(width + 0.6, 0.14, 0.42), stone, Vector3(cx, ph + 0.07, 6.12))             # coping
	Mk.box(shell, Vector3(width + 0.45, 0.08, 0.1), stone, Vector3(cx, 2.62, fz + 0.04))              # lintel band
	# side walls outside
	for x in [lx - 0.215, rx + 0.215]:
		Mk.box(shell, Vector3(0.02, ph, 12.2), brick, Vector3(x, ph * 0.5, 0.0))
		Mk.box(shell, Vector3(0.42, 0.14, 12.6), stone, Vector3(x - signf(x - cx) * 0.08, ph + 0.07, 0.0))
	# awnings over the two window runs, in the store's accent colour
	for seg in [[lx - 0.1, -1.35], [1.35, rx + 0.1]]:
		var a: float = seg[0]
		var b: float = seg[1]
		var w := b - a
		var aw := Node3D.new()
		aw.position = Vector3((a + b) * 0.5, 2.9, fz + 0.5)
		aw.rotation.x = 0.4
		shell.add_child(aw)
		var n := maxi(2, int(w / 0.55))
		for k in range(n):
			var c := accent if k % 2 == 0 else Color(0.95, 0.95, 0.93)
			var m := Mk.mat(c, 0.85)
			Mk.box(aw, Vector3(w / n, 0.02, 1.1), m, Vector3(-w * 0.5 + (k + 0.5) * w / n, 0, 0))
			Mk.box(aw, Vector3(w / n, 0.2, 0.02), m, Vector3(-w * 0.5 + (k + 0.5) * w / n, -0.09, 0.55))
	# sign box on the parapet: dark frame, lit face and letters
	var sw := minf(9.0, width - 2.0)
	var sy := h + 0.55
	var frame_m := Mk.mat(Color(0.55, 0.57, 0.6), 0.3, 0.9)
	Mk.box(shell, Vector3(sw, 1.0, 0.12), Mk.mat(Color(0.025, 0.04, 0.07), 0.35, 0.3), Vector3(0, sy, 6.3))    # backer panel
	for d in [[Vector3(sw + 0.1, 0.05, 0.16), Vector3(0, sy + 0.525, 6.31)], [Vector3(sw + 0.1, 0.05, 0.16), Vector3(0, sy - 0.525, 6.31)],
			[Vector3(0.05, 1.1, 0.16), Vector3(-sw * 0.5 - 0.025, sy, 6.31)], [Vector3(0.05, 1.1, 0.16), Vector3(sw * 0.5 + 0.025, sy, 6.31)]]:
		Mk.box(shell, d[0], frame_m, d[1])                                                                  # brushed metal frame
	# soft halo washing the panel behind the letters
	var halo := Mk.sphere(shell, 0.5, Mk.mat(Color(0.05, 0.25, 0.35), 0.5, 0.0, 0.35), Vector3(0, sy, 6.36), Vector3(sw * 0.8, 0.55, 0.01), 16)
	halo.visible = false
	# raised channel letters: dark sides stacked behind a glowing face
	sign_sides.clear()
	for k in range(5):
		var side := Mk.label(shell, Game.store_name, 160, Vector3(0, sy - 0.004 * k, 6.37 + k * 0.012), Color(0.08, 0.25, 0.32))
		side.outline_size = 10
		side.outline_modulate = Color(0.05, 0.15, 0.2)
		sign_sides.append(side)
	store_sign = Mk.label(shell, Game.store_name, 160, Vector3(0, sy + 0.004, 6.44), Color(0.7, 0.97, 1.0))
	store_sign.outline_size = 6
	store_sign.outline_modulate = Color(0.85, 1.0, 1.0)
	store_sign.modulate = Color(1.4, 1.6, 1.7)
	_build_neon(lx, rx, h, accent, sw, sy)

## A glowing neon tube between two points.
func _neon(a: Vector3, b: Vector3) -> void:
	var len := a.distance_to(b)
	var t := Mk.cyl(shell, 0.022, 0.022, len, neon_mat, (a + b) * 0.5, 8)
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# soft coloured glow sleeve around the bright tube
	var g := Mk.cyl(shell, 0.065, 0.065, len, neon_glow_mat, (a + b) * 0.5, 10)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if absf(a.y - b.y) < 0.001:
		t.rotation.z = PI * 0.5      # horizontal run along x
		g.rotation.z = PI * 0.5
	# little mounting clips
	for k in range(int(len / 0.6) + 1):
		var c := a.lerp(b, float(k) / maxf(1.0, int(len / 0.6)))
		Mk.box(shell, Vector3(0.03, 0.03, 0.03), Mk.mat(Color(0.2, 0.2, 0.22), 0.5, 0.6), c + Vector3(0, 0, -0.02))

## Neon outlining the shop windows and the roofline, and lamps lighting the sign at night.
func _build_neon(lx: float, rx: float, h: float, accent: Color, sw: float, sy: float) -> void:
	neon_mat = StandardMaterial3D.new()
	# saturated electric colour: a pale core with a strongly tinted glow, like real neon
	var nc := Color.from_hsv(accent.h, 0.85, 1.0)
	neon_mat.albedo_color = nc.lerp(Color.WHITE, 0.5)
	neon_mat.emission_enabled = true
	neon_mat.emission = nc.lerp(Color.WHITE, 0.25)
	neon_mat.emission_energy_multiplier = 2.5 * Mk.glow
	Mk.glowing(neon_mat)
	neon_glow_mat = ShaderMaterial.new()
	neon_glow_mat.shader = preload("res://shaders/neon_glow.gdshader")
	neon_glow_mat.set_shader_parameter("color", nc)
	var z := 6.26
	for seg in [[lx, -1.2], [1.2, rx]]:
		var a: float = seg[0] + 0.08
		var b: float = seg[1] - 0.08
		var w: float = seg[1] - seg[0]
		_neon(Vector3(a, 0.98, z), Vector3(b, 0.98, z))
		_neon(Vector3(a, 2.55, z), Vector3(b, 2.55, z))
		var mullions := int(w / 2.0)
		var xs := [a, b]
		for m in range(1, mullions + 1):
			xs.append(seg[0] + m * w / (mullions + 1))
		for x in xs:
			_neon(Vector3(x, 0.98, z), Vector3(x, 2.55, z))
	# roofline, just under the coping, and a frame around the sign
	var ph := h + 1.25
	_neon(Vector3(lx - 0.1, ph - 0.08, 6.25), Vector3(rx + 0.1, ph - 0.08, 6.25))
	var sz := 6.4
	_neon(Vector3(-sw * 0.5 - 0.12, sy + 0.62, sz), Vector3(sw * 0.5 + 0.12, sy + 0.62, sz))
	_neon(Vector3(-sw * 0.5 - 0.12, sy - 0.62, sz), Vector3(sw * 0.5 + 0.12, sy - 0.62, sz))
	_neon(Vector3(-sw * 0.5 - 0.12, sy - 0.62, sz), Vector3(-sw * 0.5 - 0.12, sy + 0.62, sz))
	_neon(Vector3(sw * 0.5 + 0.12, sy - 0.62, sz), Vector3(sw * 0.5 + 0.12, sy + 0.62, sz))
	# small lamps under the sign that wash it with warm light at night
	sign_lamps.clear()
	for k in [-1, 0, 1]:
		var lx2: float = k * sw * 0.33
		Mk.box(shell, Vector3(0.16, 0.05, 0.12), Mk.mat(Color(0.12, 0.12, 0.13), 0.4, 0.6), Vector3(lx2, sy - 0.62, 6.62))
		var lens := Mk.box(shell, Vector3(0.12, 0.012, 0.08), Mk.mat(Color(1.0, 0.85, 0.6), 0.3, 0.0, 3.0), Vector3(lx2, sy - 0.59, 6.62))
		var sl := SpotLight3D.new()
		sl.position = Vector3(lx2, sy - 0.58, 6.75)
		sl.rotation.x = PI * 0.5 - 0.25     # pointing up and back at the sign
		sl.spot_range = 2.2
		sl.spot_angle = 38.0
		sl.light_color = Color(1.0, 0.85, 0.6)
		sl.light_energy = 3.0
		sl.visible = false
		shell.add_child(sl)
		sign_lamps.append([sl, lens])

func _web_no_sun_shadow(n: Node) -> void:
	if n is GeometryInstance3D and (fixture_root.is_ancestor_of(n) or box_root.is_ancestor_of(n)
			or (register != null and register.is_ancestor_of(n))):
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

var _br_mats := {}
func _backroom_mat(mode: int) -> ShaderMaterial:
	if not _br_mats.has(mode):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/backroom.gdshader")
		m.set_shader_parameter("mode", mode)
		m.set_shader_parameter("stone", preload("res://assets/stone_detail.png"))
		_br_mats[mode] = m
	return _br_mats[mode]

func right_x() -> float:
	return 8.0 + 8.0 * Game.expansion

func _wall(parent: Node, size: Vector3, pos: Vector3, col, nav := true) -> void:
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
	var wall_col: Color = Data.WALL_PAINTS.get(Game.decor.wall, Data.WALL_PAINTS.cream).color
	var accent: Color = Data.TRIMS.get(Game.decor.trim, Data.TRIMS.teal).color
	var facade := accent
	var h := 3.4
	self_lit.clear()
	retro = Data.MURALS.get(Game.decor.get("mural", "none"), Data.MURALS.none).mode == 6
	if retro:
		accent = Color(0.085, 0.07, 0.06)
	# floor
	var fm := ShaderMaterial.new()
	fm.shader = FLOOR_SHADER
	var fl: Dictionary = Data.FLOORS.get(Game.decor.floor, Data.FLOORS.caramel)
	fm.set_shader_parameter("a", fl.a)
	fm.set_shader_parameter("b", fl.b)
	fm.set_shader_parameter("tile", fl.tile)
	fm.set_shader_parameter("mode", fl.mode)
	var fmesh := Mk.box(shell, Vector3(width, 0.04, 12), fm, Vector3(cx, 0.0, 0))
	if fl.mode == 9:
		fm.shader = preload("res://shaders/carpet.gdshader")
		fm.set_shader_parameter("ground", fl.a)
		fm.set_shader_parameter("shop_r", rx)
		self_lit.append(fm)
		fmesh.layers = StoreDecor.SELF_LIT
	elif fl.mode == 10:
		fm.shader = preload("res://shaders/timber_floor.gdshader")
		fm.set_shader_parameter("photo", preload("res://assets/surf/oak_c.webp"))
		fm.set_shader_parameter("detail", preload("res://assets/surf/oak_d.webp"))
		fm.set_shader_parameter("shop_r", rx)
		self_lit.append(fm)
		fmesh.layers = StoreDecor.SELF_LIT
	Mk.box(shell, Vector3(16, 0.04, 5), _backroom_mat(1), Vector3(0, 0.0, -8.5))
	# ceiling + roof
	var ceiling := Mk.box(shell, Vector3(width - 0.01, 0.1, 12.2), Color(0.86, 0.84, 0.79), Vector3(cx, h, 0))
	if retro:
		var cm := ShaderMaterial.new()
		cm.shader = preload("res://shaders/ceiling.gdshader")
		cm.set_shader_parameter("shop_r", rx)
		self_lit.append(cm)
		ceiling.material_override = cm
		ceiling.layers = StoreDecor.SELF_LIT
	Mk.box(shell, Vector3(width + 0.6, 0.3, 12.8), Color(0.3, 0.3, 0.33), Vector3(cx, h + 0.25, 0))
	Mk.box(shell, Vector3(16.4, 0.3, 5.6), Color(0.3, 0.3, 0.33), Vector3(0, h + 0.25, -8.5))
	Mk.box(shell, Vector3(16, 0.1, 4.9), _backroom_mat(2), Vector3(0, h, -8.55))
	# the stockroom side of the shared wall: painted block like the rest of the back room, up to the door frame
	for sx in [-1.0, 1.0]:
		Mk.box(shell, Vector3(6.99, h, 0.008), _backroom_mat(0), Vector3(sx * 4.505, h * 0.5, -6.204))
	Mk.box(shell, Vector3(2.02, h - 2.41, 0.008), _backroom_mat(0), Vector3(0, 2.41 + (h - 2.41) * 0.5, -6.204))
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
	Mk.box(shell, Vector3(-1.012 - lx, 0.3, 0.05), accent, Vector3((lx - 1.012) * 0.5, 0.15, -5.98))
	Mk.box(shell, Vector3(rx - 1.012, 0.3, 0.05), accent, Vector3((rx + 1.012) * 0.5, 0.15, -5.98))
	if not retro:
		Mk.box(shell, Vector3(width, 0.5, 0.03), accent, Vector3(cx, 3.0, -5.99)).name = "Stripe"
	Mk.label(shell, "EMPLOYEES ONLY", 40, Vector3(0, 2.62, -5.98), Color(1, 1, 1))
	_build_staff_doors(shell)
	# front wall: windows + door at x in [-1.2, 1.2]
	for seg in [[lx, -1.2], [1.2, rx]]:
		var a: float = seg[0]
		var b: float = seg[1]
		var w := b - a
		var mx := (a + b) * 0.5
		Mk.box(shell, Vector3(w, 0.9, 0.2), wall_col, Vector3(mx, 0.45, 6.1))
		Mk.box(shell, Vector3(w, h - 2.6, 0.2), accent, Vector3(mx, 2.6 + (h - 2.6) * 0.5, 6.1))
		Mk.box(shell, Vector3(w, 1.7, 0.04), Mk.clear_mat(Color(0.7, 0.85, 0.95, 0.18)), Vector3(mx, 1.75, 6.1))
		_rain_pane(shell, Vector2(w, 1.7), Vector3(mx, 1.75, 6.125))
		Mk.collider(shell, Vector3(w, h, 0.2), Vector3(mx, h * 0.5, 6.1))
		var mullions := int(w / 2.0)
		for m in range(1, mullions + 1):
			Mk.box(shell, Vector3(0.06, 1.7, 0.08), Color(0.25, 0.25, 0.28), Vector3(a + m * w / (mullions + 1), 1.75, 6.1))
	Mk.box(shell, Vector3(2.4, h - 2.6, 0.2), accent, Vector3(0, 2.6 + (h - 2.6) * 0.5, 6.1))
	# automatic sliding doors: brushed aluminium frames around tinted glass, a header box with the
	# motor and a motion sensor, a threshold strip and an entrance mat
	var alu := Mk.mat(Color(0.72, 0.74, 0.76), 0.35, 0.85)
	var glass := Mk.clear_mat(Color(0.72, 0.86, 0.95, 0.2))
	Mk.box(shell, Vector3(2.5, 0.22, 0.26), alu, Vector3(0, 2.68, 6.1))                  # header / motor housing
	var sensor := Mk.box(shell, Vector3(0.22, 0.06, 0.08), Color(0.08, 0.08, 0.09), Vector3(0, 2.54, 5.96))
	sensor.name = "DoorSensor"
	door_sensor_led = Mk.sphere(shell, 0.008, Mk.mat(Color(0.2, 0.9, 0.3), 0.3, 0.0, 3.0), Vector3(0.08, 2.54, 5.918), Vector3.ONE, 6)
	# jambs: a little proud of the wall ends and brick on every side, so no faces share a plane (that flickers)
	Mk.box(shell, Vector3(0.09, 2.6, 0.27), alu, Vector3(-1.215, 1.3, 6.1))
	Mk.box(shell, Vector3(0.09, 2.6, 0.27), alu, Vector3(1.215, 1.3, 6.1))
	Mk.box(shell, Vector3(2.5, 0.015, 0.3), alu, Vector3(0, 0.025, 6.1))                 # threshold
	Mk.box(shell, Vector3(2.2, 0.012, 1.3), Mk.mat(Color(0.12, 0.13, 0.14), 0.95), Vector3(0, 0.026, 5.25))   # mat
	Mk.box(shell, Vector3(2.0, 0.013, 1.1), Mk.mat(Color(0.18, 0.2, 0.22), 0.95), Vector3(0, 0.027, 5.25))
	for s in [-1, 1]:
		var p := Node3D.new()
		p.position = Vector3(s * 0.6, 0.0, 6.02)
		shell.add_child(p)
		Mk.box(p, Vector3(1.12, 2.44, 0.018), glass, Vector3(0, 1.3, 0))
		_rain_pane(p, Vector2(1.12, 2.44), Vector3(0, 1.3, 0.012))
		Mk.box(p, Vector3(1.2, 0.08, 0.05), alu, Vector3(0, 0.08, 0))                     # bottom rail
		Mk.box(p, Vector3(1.2, 0.06, 0.05), alu, Vector3(0, 2.53, 0))                     # top rail
		Mk.box(p, Vector3(0.045, 2.5, 0.05), alu, Vector3(-0.58, 1.3, 0))                 # stiles
		Mk.box(p, Vector3(0.045, 2.5, 0.05), alu, Vector3(0.58, 1.3, 0))
		Mk.box(p, Vector3(0.014, 2.4, 0.03), Mk.mat(Color(0.05, 0.05, 0.05), 0.8), Vector3(-s * 0.605, 1.3, 0))   # rubber seal
		Mk.box(p, Vector3(0.7, 0.05, 0.002), Mk.mat(Color(0.9, 0.92, 0.95, 0.7), 0.5), Vector3(0, 1.05, 0.011))  # safety stripe
		var lb := Mk.label(p, "AUTOMATIC DOOR", 18, Vector3(0, 1.2, 0.012), Color(0.95, 0.95, 0.95))
		lb.rotation.y = PI
		door_panels.append(p)
	_build_facade(lx, rx, h, facade)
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
	_build_light_switch()
	# ceiling lights
	ceil_mat = Mk.mat(Color(1, 1, 0.97), 0.5, 0.0, 2.5).duplicate()
	var nx := int(width / 4.0)
	for i in range(nx):
		for z in [-3.0, 2.5]:
			var lp := Vector3(lx + (i + 0.5) * width / nx, h - 0.08, z)
			if retro:
				_ceiling_lamps(lx + i * 4.0, rx, z, h)
			else:
				Mk.box(shell, Vector3(1.2, 0.04, 0.3), ceil_mat, lp)
			if i % 2 == 0 or nx <= 4:
				var ol := OmniLight3D.new()
				ol.position = lp - Vector3(0, 0.3, 0)
				ol.omni_range = 7.0
				ol.light_energy = 0.75
				ol.light_color = Color(1.0, 0.86, 0.68) if retro else Color(1, 0.97, 0.92)
				if retro:
					ol.light_energy = 1.0
				if not self_lit.is_empty():
					ol.light_cull_mask = 0xFFFFF & ~StoreDecor.SELF_LIT
				shell.add_child(ol)
				interior_lights.append(ol)
	# expansion: decorative arch where old walls were
	for e in range(Game.expansion):
		var ex := 8.0 + 8.0 * e
		Mk.box(shell, Vector3(0.3, 0.4, 12), accent, Vector3(ex, h - 0.2, 0))
	if Game.upgrade_level("comfy_queue") > 0 and register:
		register.add_lounge()
	var mm := StoreDecor.mural(shell, rx, wall_col, accent)
	if mm:
		self_lit.append(mm)
	shop_tv = null
	if retro:
		_neon_cove(lx, rx)
		shop_tv = NeonArt.tv(shell, Vector3(lx + 0.5, 2.5, -5.45), PI * 0.27)
	# walls, trim, facade, posters... -> a few merged meshes; the doors, sign lamps and sensor light stay
	var keep: Array = door_panels.duplicate()
	keep.append(door_sensor_led)
	for sl in sign_lamps:
		keep.append(sl[1])
	keep.append_array(staff_doors)
	if shop_tv:
		keep.append(shop_tv)
	keep.append_array(shell.get_children().filter(func(n): return n is MeshInstance3D and n.layers == StoreDecor.SELF_LIT))
	StaticBatch.merge(shell, 30.0, keep)
	Surf.dress(shell, 1.0)
	_update_daylight()

## A recessed downlight in the middle of each 4 m bay and an old fluorescent panel between them. The pools of
## light they throw are part of the materials (shoplight.gdshaderinc), so keep the places the same.
func _ceiling_lamps(x: float, rx: float, row: float, h: float) -> void:
	var rim := Mk.mat(Color(0.16, 0.16, 0.18), 0.4, 0.5)
	var z := -3.4 if row < 0.0 else 2.3
	Mk.cyl(shell, 0.17, 0.17, 0.03, rim, Vector3(x + 2.0, h - 0.06, z), 24)
	Mk.cyl(shell, 0.12, 0.12, 0.012, ceil_mat, Vector3(x + 2.0, h - 0.082, z), 24)
	if x + 4.0 < rx - 0.5:
		z = -0.6 if row < 0.0 else 4.4
		Mk.box(shell, Vector3(1.22, 0.02, 0.42), rim, Vector3(x + 4.0, h - 0.055, z))
		Mk.box(shell, Vector3(1.12, 0.012, 0.32), ceil_mat, Vector3(x + 4.0, h - 0.068, z))

## Two neon tubes round the top of the walls.
func _neon_cove(lx: float, rx: float) -> void:
	for w in [[Vector3(lx + 0.012, 0, 0), PI * 0.5, -5.9, 5.9], [Vector3(0, 0, -5.988), 0.0, lx + 0.1, rx - 0.1], [Vector3(rx - 0.012, 0, 0), -PI * 0.5, -5.9, 5.9], [Vector3(0, 0, 5.988), PI, -rx + 0.1, -lx - 0.1]]:
		var n := Node3D.new()
		shell.add_child(n)
		n.position = w[0]
		n.rotation.y = w[1]
		var lines := []
		for t in [[3.27, Color(0.30, 0.74, 1.0)], [3.18, Color(0.16, 0.86, 0.86)]]:
			lines.append([[Vector3(w[2], t[0], 0.03), Vector3(w[3], t[0], 0.03)], t[1], 0.012])
		NeonArt.draw(n, lines)

## Rugs, plants, benches, posters and signs, wherever the player put them.
func build_decor() -> void:
	for c in decor_root.get_children():
		decor_root.remove_child(c)
		c.queue_free()
	_decor_name = Game.store_name
	var rugs := 0
	for it in Game.decor.items:
		if StoreDecor.on_wall(it.kind) and is_equal_approx(wrapf(float(it.yaw), -PI, PI), -PI * 0.5):
			it.x = right_x() - 0.012        # hangs on the right wall, which moves when the store grows
		var n := Node3D.new()
		n.set_script(DecorItemScript)
		decor_root.add_child(n)
		n.setup(self, it)
		if it.kind == "rug":
			n.position.y = 0.037 + 0.002 * (rugs % 8)      # a rug laid over another one lies on top
			rugs += 1
	_light_signs()
	var solid := []
	for it in Game.decor.items:
		if StoreDecor.solid(it.kind):
			solid.append([it.x, it.z, it.yaw, it.kind])
	if solid != _decor_solid:
		_decor_solid = solid
		if world_ready:
			rebake_nav()      # people walk around plants and benches

var _signs_dark := false
## The neon store name goes out in a power cut.
func _light_signs() -> void:
	_signs_dark = Game.power_out
	for n in decor_root.get_children():
		if n.item.kind == "sign":
			for l in n.find_children("*", "Label3D", true, false):
				if not l.has_meta("lit"):
					l.set_meta("lit", [l.modulate, l.outline_modulate])
				var c: Array = l.get_meta("lit")
				l.modulate = c[0].darkened(0.75) if Game.power_out else c[0]
				l.outline_modulate = (c[1].darkened(0.6) if c[1].a > 0.5 else Color(c[1], 0.0)) if Game.power_out else c[1]

var _decor_solid := []
var _decor_name := ""

## New furniture goes in: anything of yours standing right there is put away first.
func _clear_decor_at(pos: Vector3, rot: float, hx: float, hz: float) -> void:
	var gone := []
	for it in Game.decor.items:
		if StoreDecor.solid(it.kind):
			var h := StoreDecor.half(it.kind, it.id)
			var l := (Vector3(float(it.x), 0, float(it.z)) - pos).rotated(Vector3.UP, -rot)
			if absf(l.x) < hx + minf(h.x, h.z) and absf(l.z) < hz + minf(h.x, h.z):
				gone.append(it)
	if gone.is_empty():
		return
	Game.decor.items = Game.decor.items.filter(func(x): return not gone.any(func(q): return is_same(q, x)))
	Game.emit_signal("notify", "%s was in the way and has been put away." % Data.DECOR_KINDS[gone[0].kind][gone[0].id].name, Color(1, 0.85, 0.5))
	build_decor()

## Wall plate beside the back-room doors: one rocker for the store's lights, one for every aquarium's.
var _rockers := []
func _build_light_switch() -> void:
	var sw := Node3D.new()
	sw.name = "LightSwitch"
	sw.set_script(InteractScript)
	sw.position = Vector3(1.32, 1.25, -5.994)
	shell.add_child(sw)
	var plate := Mk.mat(Color(0.42, 0.44, 0.46), 0.4, 0.6)      # brushed steel, so it stands out on the wall
	Mk.box(sw, Vector3(0.15, 0.13, 0.008), plate, Vector3(0, 0, 0.002))
	Mk.box(sw, Vector3(0.142, 0.122, 0.004), plate, Vector3(0, 0, 0.007))
	_rockers = []
	for i in range(2):
		var x := -0.034 + i * 0.068
		Mk.box(sw, Vector3(0.04, 0.074, 0.003), Mk.mat(Color(0.55, 0.55, 0.53), 0.6), Vector3(x, 0.006, 0.0085))
		var r := Mk.box(sw, Vector3(0.036, 0.07, 0.009), Mk.mat(Color(0.96, 0.96, 0.94), 0.25), Vector3(x, 0.006, 0.011))
		_rockers.append(r)
		var l := Mk.label(sw, ["STORE", "TANKS"][i], 20, Vector3(x, -0.046, 0.0095), Color(0.97, 0.97, 0.97))
		l.pixel_size = 0.0005
		l.outline_size = 0
	for sy in [-1.0, 1.0]:
		var scr := Mk.cyl(sw, 0.0035, 0.0035, 0.002, Mk.mat(Color(0.6, 0.6, 0.6), 0.3, 0.8), Vector3(0, sy * 0.05, 0.0095), 10)
		scr.rotation.x = PI * 0.5
	var sb := Mk.collider(sw, Vector3(0.3, 0.34, 0.08), Vector3.ZERO, false)
	sb.set_meta("interact", sw)
	sw.prompt_fn = func(_p, _h):
		return "[E] Store lights %s   [F] Aquarium lights %s" % ["off" if Game.store_lights else "on", "off" if _any_tank_lamp() else "on"]
	sw.interact_fn = func(_p, action, _h):
		if action == "interact":
			Game.store_lights = not Game.store_lights
			_update_daylight()
		elif action == "secondary":
			var on := not _any_tank_lamp()
			for t in tanks:
				t.set_lamp(on)
		else:
			return
		Sfx.play_3d("click", sw.global_position, -4.0, 0.8)
		_pose_rockers()
	_pose_rockers()

func _any_tank_lamp() -> bool:
	return tanks.any(func(t): return is_instance_valid(t) and int(t.td.light) > 0 and not t.td.get("lamp_off", false))

func _pose_rockers() -> void:
	if _rockers.size() == 2 and is_instance_valid(_rockers[0]):
		_rockers[0].rotation.x = -0.12 if Game.store_lights else 0.12
		_rockers[1].rotation.x = -0.12 if _any_tank_lamp() else 0.12

## Double swing doors that hide the back room, like the ones to a supermarket's stockroom: they push
## open by themselves for the player and staff (they never block the way) and swing shut again.
var staff_doors := []       # hinge nodes, left then right
var _staff_angle := 0.0     # current swing, + = into the back room
var _staff_vel := 0.0
var _staff_side := 1.0
var _staff_open := false

func _build_staff_doors(shell: Node3D) -> void:
	var steel := Mk.mat(Color(0.5, 0.52, 0.55), 0.4, 0.7)
	var kick := Mk.mat(Color(0.66, 0.68, 0.7), 0.32, 0.85)
	var paint := Mk.mat(Color(0.09, 0.31, 0.32), 0.55, 0.0)
	var seal := Mk.mat(Color(0.06, 0.06, 0.07), 0.9)
	# frame
	for sx in [-1.0, 1.0]:
		Mk.box(shell, Vector3(0.07, 2.4, 0.27), steel, Vector3(sx * 0.975, 1.2, -6.1))
	Mk.box(shell, Vector3(2.04, 0.07, 0.27), steel, Vector3(0, 2.375, -6.1))
	staff_doors.clear()
	for sx in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.position = Vector3(sx * 0.935, 0, -6.1)
		shell.add_child(hinge)
		staff_doors.append(hinge)
		var mid: float = -sx * 0.464
		Mk.box(hinge, Vector3(0.92, 0.94, 0.045), paint, Vector3(mid, 0.5, 0))
		Mk.box(hinge, Vector3(0.92, 0.5, 0.045), paint, Vector3(mid, 2.08, 0))
		# window opening: stiles either side of a frosted pane, so light shows but not the clutter
		for e in [-1.0, 1.0]:
			Mk.box(hinge, Vector3(0.28, 0.86, 0.045), paint, Vector3(mid + e * 0.32, 1.4, 0))
		Mk.box(hinge, Vector3(0.36, 0.86, 0.012), Mk.mat(Color(0.72, 0.8, 0.83), 0.25), Vector3(mid, 1.4, 0))
		for e in [-1.0, 1.0]:
			Mk.box(hinge, Vector3(0.025, 0.91, 0.056), seal, Vector3(mid + e * 0.1825, 1.4, 0))
			Mk.box(hinge, Vector3(0.39, 0.029, 0.058), seal, Vector3(mid, 1.4 + e * 0.4425, 0))
			# scuffed steel kick plate, push plate and a sign, on both faces
			Mk.box(hinge, Vector3(0.86, 0.42, 0.004), kick, Vector3(mid, 0.27, e * 0.0245))
			Mk.box(hinge, Vector3(0.1, 0.3, 0.004), kick, Vector3(-sx * 0.84, 1.15, e * 0.0245))
		Mk.box(hinge, Vector3(0.012, 2.28, 0.05), seal, Vector3(-sx * 0.927, 1.19, 0))   # rubber edge
		Mk.box(hinge, Vector3(0.4, 0.13, 0.004), Mk.mat(Color(0.75, 0.12, 0.1), 0.5), Vector3(mid, 2.06, 0.0245))
		var l := Mk.label(hinge, "EMPLOYEES\nONLY", 26, Vector3(mid, 2.06, 0.029), Color(1, 1, 1))
		l.pixel_size = 0.0017
		l.outline_size = 0
		for y in [0.3, 1.2, 2.1]:
			Mk.cyl(hinge, 0.014, 0.014, 0.11, steel, Vector3(0, y, 0), 8)

func _animate_staff_doors(delta: float) -> void:
	if staff_doors.is_empty():
		return
	var who = null
	var best := 1.7
	for n in [player] + staff_nodes:
		if n == null or not is_instance_valid(n) or absf(n.global_position.x) > 1.6:
			continue
		var d: float = Vector2(n.global_position.x, n.global_position.z + 6.1).length()
		if d < best:
			best = d
			who = n
	if who != null and not _staff_open:
		# swing away from whoever is coming, unless it's still swinging from the last person
		if absf(_staff_angle) < 0.25:
			_staff_side = 1.0 if who.global_position.z > -6.1 else -1.0
		Sfx.play_3d("drop", Vector3(0, 1.2, -6.1), -18.0, 0.7)
	_staff_open = who != null
	# a sprung hinge: quick push open, then closes with a small overswing
	var target := _staff_side * 1.65 if _staff_open else 0.0
	var dt := minf(delta, 0.03)
	_staff_vel += ((target - _staff_angle) * (60.0 if _staff_open else 26.0) - _staff_vel * (14.0 if _staff_open else 6.0)) * dt
	_staff_angle = clampf(_staff_angle + _staff_vel * dt, -1.75, 1.75)
	if not _staff_open and absf(_staff_angle) < 0.002 and absf(_staff_vel) < 0.01:
		_staff_angle = 0.0
		_staff_vel = 0.0
	staff_doors[0].rotation.y = _staff_angle
	staff_doors[1].rotation.y = -_staff_angle

func _build_backroom() -> void:
	var br := Node3D.new()
	add_child(br)
	var wall_col := _backroom_mat(0)
	var h := 3.4
	_wall(br, Vector3(0.2, h, 4.99), Vector3(-8.1, h * 0.5, -8.505), wall_col)
	_wall(br, Vector3(0.2, h, 4.99), Vector3(8.1, h * 0.5, -8.505), wall_col)
	# back wall with loading door x in [3, 6]
	_wall(br, Vector3(11.0, h, 0.2), Vector3(-2.5, h * 0.5, -11.1), wall_col)
	_wall(br, Vector3(2.0, h, 0.2), Vector3(7.0, h * 0.5, -11.1), wall_col)
	Mk.box(br, Vector3(3.0, h - 2.8, 0.2), wall_col, Vector3(4.5, 2.8 + (h - 2.8) * 0.5, -11.1))
	# roll-up loading door: the coil under a steel hood, the last slats showing, tracks, and rubber bumpers
	var galv := Mk.mat(Color(0.56, 0.57, 0.57), 0.45, 0.6)
	var dark := Mk.mat(Color(0.07, 0.07, 0.07), 0.85)
	var roll := Node3D.new()
	br.add_child(roll)
	Mk.box(roll, Vector3(3.24, 0.36, 0.34), galv, Vector3(4.5, 2.97, -10.87))
	for k in range(4):
		Mk.cyl(roll, 0.032, 0.032, 2.96, galv, Vector3(4.5, 2.76 - k * 0.052, -10.96), 10).rotation.z = PI * 0.5
	Mk.box(roll, Vector3(2.96, 0.06, 0.05), Mk.mat(Color(0.75, 0.55, 0.08), 0.6), Vector3(4.5, 2.56, -10.96))
	for sx in [-1.0, 1.0]:
		Mk.box(roll, Vector3(0.09, 2.8, 0.07), galv, Vector3(4.5 + sx * 1.54, 1.4, -10.965))
		Mk.box(roll, Vector3(0.1, 0.5, 0.05), dark, Vector3(4.5 + sx * 1.54, 0.3, -10.91))
		for k in range(4):
			Mk.cyl(roll, 0.012, 0.012, 0.02, dark, Vector3(4.5 + sx * 1.54, 0.8 + k * 0.6, -10.925), 6).rotation.x = PI * 0.5
	Mk.cyl(roll, 0.008, 0.008, 1.7, dark, Vector3(6.13, 1.95, -10.9), 6)          # pull chain
	StaticBatch.fuse(roll)
	Surf.dress(roll)
	Mk.collider(br, Vector3(3.0, h, 0.2), Vector3(4.5, h * 0.5, -11.1), false)   # player can't walk out
	Mk.label(br, "DELIVERIES", 50, Vector3(4.5, 2.97, -10.69), Color(1, 0.85, 0.3))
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
	OfficeBuild.desk(comp)
	OfficeBuild.chair(comp, Vector3(-0.1, 0, 0.75), 0.25)
	StaticBatch.fuse(comp)
	Surf.dress(comp)
	Mk.label(comp, "ORDER COMPUTER", 30, Vector3(0, 1.5, -0.2), Color(0.7, 0.9, 1))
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
	OfficeBuild.rack(rack, 3.0, 0.6, 4, 0.6)
	StaticBatch.fuse(rack)
	Surf.dress(rack)
	storage_vis = Node3D.new()
	rack.add_child(storage_vis)
	Mk.label(rack, "STORAGE", 40, Vector3(0, 2.85, 0.31), Color(1, 0.8, 0.4))
	var rb := Mk.collider(rack, Vector3(3.0, 2.1, 0.6), Vector3(0, 1.05, 0))
	rb.set_meta("interact", rack)
	rack.set_meta("storage_rack", true)
	rack.prompt_fn = func(p, _h):
		if p.pushing != null and p.pushing.products() > 0:
			return "[F] Store all %d boxes from the hand truck   [E] Open storage" % p.pushing.products()
		if p.held == null:
			return "[E] Open storage (%d items stored)" % _backstock_total()
		if p.held.content.type == "product":
			return "[E] Put %s into storage" % p.held.title()
		return "Only products can go in storage"
	rack.interact_fn = func(p, action, _h):
		if action == "secondary" and p.pushing != null:
			var n: int = p.pushing.store_all()
			if n > 0:
				Game.emit_signal("notify", "Stored %d boxes from the hand truck." % n, Color(0.7, 0.9, 1))
				Sfx.play("drop", -10.0)
				refresh_storage_vis()
			return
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
	recycling = Recycling.new()
	recycling.position = Vector3(-1.2, 0.02, -10.6)
	add_child(recycling)
	recycling.setup(self)
	job_bench = JobBench.new()
	job_bench.position = Vector3(7.62, 0, -8.35)
	job_bench.rotation.y = -PI * 0.5
	add_child(job_bench)
	job_bench.setup(self)

var recycling: Recycling

func _backstock_total() -> int:
	var n := 0
	for k in Game.backstock:
		n += int(Game.backstock[k])
	return n

func refresh_storage_vis() -> void:
	if storage_vis == null:
		return
	var sig := str(Game.backstock)
	if storage_vis.get_meta("sig", "") == sig:
		return            # nothing went in or out
	storage_vis.set_meta("sig", sig)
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
			if _store_box_mat == null:
				_store_box_mat = ShaderMaterial.new()
				_store_box_mat.shader = preload("res://shaders/cardboard.gdshader")
				_store_box_mat.set_shader_parameter("color", Color(0.72, 0.55, 0.35))
				_store_box_mat.set_shader_parameter("size", Vector3(0.36, 0.3, 0.4))
			Mk.box(storage_vis, Vector3(0.36, 0.3, 0.4), _store_box_mat, Vector3(x, 0.36 + lvl * 0.6, 0))
			Mk.box(storage_vis, Vector3(0.362, 0.0015, 0.05), Mk.mat(Color(0.78, 0.62, 0.38), 0.2), Vector3(x, 0.511 + lvl * 0.6, 0))
			var pic := ItemArt.picture(storage_vis, k, 0.15, 0.15)
			if pic:
				pic.position = Vector3(x + 0.07, 0.41 + lvl * 0.6, 0.2008)
			Mk.box(storage_vis, Vector3(0.36, 0.06, 0.001), Data.PRODUCTS[k].color, Vector3(x, 0.32 + lvl * 0.6, 0.2006))
			Mk.box(storage_vis, Vector3(0.365, 0.07, 0.405), Data.PRODUCTS[k].color, Vector3(x, 0.3 + lvl * 0.6, 0))
			n += 1

# ================================================================= fixtures
func _spawn_fixture(f: Dictionary) -> Node3D:
	if not f.has("x"):               # saves from before you could place things anywhere
		var slot := Data.slot_by_id(Game.expansion, f.slot)
		if slot.is_empty():
			return null
		f.x = slot.pos.x
		f.z = slot.pos.z
		f.yaw = slot.rot
	var n := make_fixture(f, Vector3(float(f.x), 0, float(f.z)), float(f.yaw))
	_list_fixture(n, f)
	return n

func make_fixture(f: Dictionary, at: Vector3, yaw: float) -> Node3D:
	var n := Node3D.new()
	n.position = at
	n.rotation.y = yaw
	# attach the script before entering the tree, or Godot never turns on its _process
	var vending: bool = Data.FIXTURES[f.type].kind == "vending"
	n.set_script(TankScript if f.has("tank") else (VendingScript if vending else ShelfScript))
	fixture_root.add_child(n)
	n.setup(self, f)
	n.set_meta("slot", f.slot)
	return n

func _list_fixture(n: Node3D, f: Dictionary) -> void:
	if f.has("tank"):
		tanks.append(n)
		Game.track_max("tanks_owned", tanks.size())
	else:
		(vendors if Data.FIXTURES[f.type].kind == "vending" else shelves).append(n)

## Put down by hand: a new piece out of its box, or one that was moved.
func fixture_placed(n: Node3D, f: Dictionary, box) -> void:
	if box != null:
		Game.fixtures.append(f)
		_list_fixture(n, f)
		player.release_held()
		Game.emit_signal("notify", "Built %s!" % Data.FIXTURES[f.type].name, Color(0.6, 1, 0.7))
	if f.has("tank"):
		n.moved()
	for c in customers:              # whoever was on the way there goes to the new place
		if is_instance_valid(c) and c.state == "to_item" and c.target_node == n:
			c.go_to(n.approach_point())
	rebake_nav()

## The classic layout (used by helpers that build a store in one go): is something on or near that spot?
func slot_taken(id: String) -> bool:
	var slot: Dictionary = Data.slot_by_id(Game.expansion, id)
	for f in Game.fixtures:
		if f.slot == id:
			return true
		if not slot.is_empty() and String(f.slot).begins_with("at_"):
			var d := Vector3(float(f.x), 0, float(f.z)) - (slot.pos as Vector3)
			if absf(d.x) < 1.9 and absf(d.z) < 0.75:
				return true
	return false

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
	var built := _spawn_fixture(f)
	if built != null:
		_clear_decor_at(built.position, built.rotation.y, built.W * 0.5, 0.36)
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
		vendors.erase(node)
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
	var things := []
	for b in get_tree().get_nodes_in_group("navsrc"):
		if b.is_queued_for_deletion() or not b.is_inside_tree():
			continue
		for c in b.get_children():
			if c is CollisionShape3D and c.shape is BoxShape3D:
				var x: Transform3D = c.global_transform.orthonormalized()
				# edges and corner trims stick out a little further than the box people bump into, leaves a lot
				var brim := 0.14 if b.get_parent() is Node3D and b.get_parent().has_meta("decor") and b.get_parent().item.kind == "plant" else 0.04
				var half: Vector3 = c.shape.size * 0.5 + Vector3(brim, 0, brim)
				if x.origin.y + half.y > 0.15 and x.origin.y - half.y < 1.7:       # not the ground, not the ceiling
					things.append([x, half])
	_bake_id += 1
	if floor_map == null:
		_use_map(_draw_map(things, right_x()), _bake_id)      # the first one, behind the loading screen
	else:
		# on another thread: placing a plant or a shelf must not freeze the game
		var id := _bake_id
		var rx := right_x()
		_done_drawing(false)
		_drawing.append(WorkerThreadPool.add_task(func(): _use_map.call_deferred(_draw_map(things, rx), id)))

var _drawing := []           # maps being drawn on other threads

## Hands the finished jobs back; with all = true it waits for the rest too. The store must not go away under them.
func _done_drawing(all: bool) -> void:
	for t in _drawing.duplicate():
		if all or WorkerThreadPool.is_task_completed(t):
			WorkerThreadPool.wait_for_task_completion(t)
			_drawing.erase(t)

func _exit_tree() -> void:
	_done_drawing(true)

static func _draw_map(things: Array, rx: float) -> FootMap:
	var m := FootMap.new()
	m.build(things, rx)
	return m

var floor_map: FootMap
var _bake_id := 0
var nav_version := 0         # people on their way look for a new route when it changes

func _use_map(m: FootMap, id: int) -> void:
	if id != _bake_id:
		return      # a newer one is on its way
	floor_map = m
	nav_version += 1

## What lies or stands about right now, for somebody (`who`) on the way to `goal`: loose boxes and the hand truck
## can't be walked through; people who stand still are better given some room.
func in_the_way(who, goal: Vector3) -> Array:
	var out := []
	for b in box_root.get_children():
		if b.is_queued_for_deletion() or b == player.held or not b is Node3D or b.global_position.y > 1.2:
			continue
		var p: Vector3 = b.global_position
		if "collision_layer" in b and b.collision_layer == 0:
			continue          # in somebody's arms
		if Vector2(p.x - goal.x, p.z - goal.z).length() > 0.2:
			out.append([p, 0.47, INF])
	if hand_truck != null and hand_truck.is_inside_tree():
		out.append([hand_truck.global_position, 0.55, INF])
	for o in customers + staff_nodes + [player]:
		if o != who and is_instance_valid(o) and (o == player or o.arrived) and Vector2(o.global_position.x - goal.x, o.global_position.z - goal.z).length() > 0.3:
			out.append([o.global_position, 0.6, 7.0])
	return out

## The way from a to b for `who`. If boxes block every way, the way as it would be without them.
func way(a: Vector3, b: Vector3, who = null) -> PackedVector3Array:
	if floor_map == null:
		return PackedVector3Array()
	var p := floor_map.way(a, b, in_the_way(who, b))
	return p if not p.is_empty() else floor_map.way(a, b)

func on_held_changed() -> void:
	var b = player.held if player != null else null
	if b != null and is_instance_valid(b) and b.content.type == "fixture":
		mover.start_box(b)
	elif mover.active and mover.box != null:
		mover.cancel()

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

var truck_order := {}   # the order the truck on its way is carrying (saved with the game until it's unloaded)

func _send_truck(order: Dictionary) -> void:
	truck_order = order
	truck = Node3D.new()
	truck.set_script(TruckScript)
	add_child(truck)
	truck.setup(TRUCK_Z, DOCK_X)
	truck.unloaded.connect(func(): _unload(order))
	Game.emit_signal("notify", "A delivery truck is arriving at the back door!", Color(0.6, 0.85, 1))
	Sfx.play_3d("horn", Vector3(4.5, 1.5, -13.0), -4.0)

func _unload(order: Dictionary) -> void:
	truck_order = {}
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
	for b in box_root.get_children():      # or nobody would ever fetch the box again
		if b.has_meta("claimed"):
			b.remove_meta("claimed")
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
	# good fish keepers feed little and often, poor ones wait until the fish are begging
	var hungry: float = [40.0, 55.0, 48.0, 40.0, 34.0, 28.0][Staff.skill(emp.info, 1)] if emp is Node and "info" in emp else 40.0
	var best := {}
	var best_p := 0.0
	var here: Vector3 = emp.global_position if emp is Node3D else Vector3.ZERO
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
		elif t.avg_hunger() > hungry:
			p = 4; kind = "feed"; label = "Feeding fish"
		elif t.quality() < 75.0 and t.td.dirt > 10.0 and not Game.water_off:
			# only when the water itself is dirty: algae or a missing heater also lower quality, and a water
			# change can't fix those (it would loop forever, running up the water bill)
			p = 3; kind = "water"; label = "Changing water"
		elif t.td.algae > 20.0:
			p = 2; kind = "scrub"; label = "Scrubbing algae"
		elif not t.replant_spot().is_empty():
			p = 1; kind = "replant"; label = "Replanting"
		# equally urgent: the closest one first, instead of criss-crossing the shop
		var score := p - minf(here.distance_to(t.global_position), 60.0) * 0.015
		if p > 0 and score > best_p:
			best_p = score
			best = {"tank": t, "kind": kind, "label": label}
	if not best.is_empty():
		best.tank.set_meta("claimed", emp)
	return best

## The best free spot to work at a tank or shelf, for somebody coming from `from`: in front of it, or a step to the
## side when something (or somebody) is in the way.
func stand_at(piece, from: Vector3, who = null) -> Vector3:
	var mid: Vector3 = piece.approach_point()
	if floor_map == null:
		return mid
	var side: Vector3 = piece.global_basis.x.normalized()
	var room := 0.45
	if "W" in piece:
		room = maxf(0.3, piece.W * 0.5 - 0.15)
	var spots := []
	for k: float in [0.0, 0.5, -0.5, 1.0, -1.0]:
		var p := mid + side * room * k
		var q := floor_map.closest(p)
		var off := Vector2(q.x - p.x, q.z - p.z).length()
		if off > 0.3:
			continue
		q.y = mid.y
		var cost := absf(k) * 0.4 + off * 2.0 + from.distance_to(q)
		for o in customers + staff_nodes + [player]:
			if o != who and is_instance_valid(o) and Vector2(o.global_position.x - q.x, o.global_position.z - q.z).length() < 0.6:
				cost += 1.5
		for b in box_root.get_children():
			if Vector2(b.global_position.x - q.x, b.global_position.z - q.z).length() < 0.5 and b.global_position.y < 1.0:
				cost += 3.0
		spots.append([cost, q])
	spots.sort_custom(func(a, b): return a[0] < b[0])
	var best := mid
	for s in spots:
		var to := way(from, s[1], who)
		if not to.is_empty() and Vector2(to[-1].x - s[1].x, to[-1].z - s[1].z).length() < 0.3:
			best = s[1]
			break
	return best

## Where the aquarist waits when no tank needs work: the back room, next to the storage rack.
func aquarist_rest_point() -> Vector3:
	return storage_point + Vector3(1.3, 0, 0.3)

## Where the cashier waits while the player runs the register.
func cashier_rest_point() -> Vector3:
	return storage_point + Vector3(2.1, 0, 0.5)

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
	siphon_game = Node3D.new()
	siphon_game.set_script(SiphonGame)
	t.water_root.add_child(siphon_game)
	siphon_game.setup(t, self)

const ScrubGame := preload("res://scripts/world/scrub_game.gd")
var scrub_game = null

## Hands-on glass cleaning on tank `t`.
func start_scrub(t) -> void:
	if float(t.td.algae) < 20.0:
		Game.emit_signal("notify", "The glass is still clear. No need to scrub yet.", Color(0.7, 1, 0.8))
		return
	scrub_game = Node3D.new()
	scrub_game.set_script(ScrubGame)
	t.water_root.add_child(scrub_game)
	scrub_game.setup(t, self)

const FeedGame := preload("res://scripts/world/feed_game.gd")
var feed_game = null

## Hands-on feeding mini-game on tank `t`.
func start_feeding(t) -> void:
	feed_game = Node3D.new()
	feed_game.set_script(FeedGame)
	t.water_root.add_child(feed_game)
	feed_game.setup(t, self)

const MedGame := preload("res://scripts/world/med_game.gd")
var med_game = null

## Hands-on medicine for tank `t`.
func start_medicine(t) -> void:
	if Game.backstock.get("medicine", 0) <= 0:
		Game.emit_signal("notify", "No Fish Medicine in storage! Order some and put it on the storage rack.", Color(1, 0.6, 0.4))
		return
	med_game = Node3D.new()
	med_game.set_script(MedGame)
	t.water_root.add_child(med_game)
	med_game.setup(t, self)

func do_tank_task(task: Dictionary, who := {}) -> void:
	var t = task.tank
	if Staff.has(who, "green_thumb"):
		t.tend_plants(0.015)
	match task.kind:
		"dead":
			t.remove_dead()
		"medicine":
			if Game.backstock.get("medicine", 0) > 0:
				Game.backstock["medicine"] = int(Game.backstock["medicine"]) - 1
				if Game.backstock["medicine"] <= 0:
					Game.backstock.erase("medicine")
				t.treat()
				t.nurse(0.12 * maxi(0, Staff.skill(who, 1) - 3) + (0.5 if Staff.has(who, "whisperer") else 0.0))
				refresh_storage_vis()
		"feed":
			t.feed()
		"water":
			if t.water_change():
				t.td.dirt *= [1.0, 1.6, 1.25, 1.0, 0.75, 0.5][Staff.skill(who, 0)]      # how much they get out
				if Staff.has(who, "splashy"):
					Game.today.water_changes += 1
		"scrub":
			t.scrub()
		"replant":
			while t.replant_sold() != "":
				pass
			refresh_storage_vis()

## Everything that is running out: goods on the shelves and in the snack machines, fish you sell, medicine.
## Counts what is in storage, in boxes and on the truck. [{type, id, left (0 empty .. 1)}], emptiest first.
func low_stock() -> Array:
	var have := {}
	var on_way := {}
	for b in box_root.get_children():
		if not b.is_queued_for_deletion() and b.content.get("type", "") in ["product", "fish"]:
			have[b.content.id] = int(have.get(b.content.id, 0)) + int(b.content.get("count", 1))
	for o in jobs._orders():
		for it in o.items:
			if it.type in ["product", "fish"]:
				var per: int = Data.PRODUCTS[it.id].box if it.type == "product" else Data.FISH[it.id].batch
				on_way[it.id] = int(on_way.get(it.id, 0)) + per * int(it.count)
	var out := []
	var room := {}
	for s in shelves + vendors:
		for sl in s.sd.slots:
			if sl.pid != "" and Data.PRODUCTS.has(sl.pid):
				var r: Array = room.get(sl.pid, [0, 0])
				room[sl.pid] = [r[0] + int(sl.count), r[1] + Data.slot_capacity(sl.pid)]
	for pid in room:
		if Game.is_unlocked(Data.PRODUCTS[pid].lic):
			var n: float = room[pid][0] + int(Game.backstock.get(pid, 0)) + int(have.get(pid, 0)) + int(on_way.get(pid, 0))
			if n <= room[pid][1] * 0.4:
				out.append({"type": "product", "id": pid, "left": n / maxf(room[pid][1], 1.0)})
	if not room.has("medicine") and Game.is_unlocked(Data.PRODUCTS.medicine.lic) and tanks.any(func(t): return t.sick_count() > 0) \
			and int(Game.backstock.get("medicine", 0)) + int(have.get("medicine", 0)) + int(on_way.get("medicine", 0)) == 0:
		out.append({"type": "product", "id": "medicine", "left": 0.0})
	var seen := {}
	for t in tanks:
		var here: Dictionary = t.species_counts()
		var free: float = float(t.spec.cap) * 1.05 - t.grown_bioload()
		for sp in t.td.get("kept", {}):
			if seen.has(sp) or not Data.FISH.has(sp) or not Game.is_unlocked(Data.FISH[sp].lic) or t.can_add_fish(sp) != "":
				continue
			var batch: int = Data.FISH[sp].batch
			var all := int(have.get(sp, 0)) + int(on_way.get(sp, 0))
			for t2 in tanks:
				all += int(t2.species_counts().get(sp, 0)) + int(t2.fry_counts().get(sp, 0))
			if all <= maxi(1, int(batch * 0.25)) and Data.FISH[sp].size * batch <= free:
				seen[sp] = true
				free -= Data.FISH[sp].size * batch
				out.append({"type": "fish", "id": sp, "left": float(all) / batch})
	out.sort_custom(func(a, b): return a.left < b.left)
	return out

func find_stock_task(_emp) -> Dictionary:
	# 1) top up labelled slots that are running low from the storage rack
	for s in shelves + vendors:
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
	# 2) products in storage that aren't on any shelf yet: put them in an empty slot. This comes before the hauling:
	# a big order used to keep the stocker carrying boxes all day while the new shelves stood empty.
	var on_shelf := {}
	var sold_out := {}
	for s in shelves + vendors:
		for sl in s.sd.slots:
			if sl.pid != "" and int(sl.count) > 0:
				on_shelf[sl.pid] = true
			elif sl.pid != "":
				sold_out[sl.pid] = true
	for pid in Game.backstock:
		if on_shelf.has(pid) or int(Game.backstock[pid]) <= 0 or not Data.PRODUCTS.has(pid):
			continue
		var spot := _free_slot_for(pid)
		if not spot.is_empty():
			return spot
		if not _no_space_warned.has(pid) and stock_claims.is_empty():
			_no_space_warned[pid] = true
			Game.emit_signal("notify", ("Stocker: no free shelf space for %s. Buy another shelf or clear a slot." if Data.PRODUCTS[pid].cat != "Snacks"
				else "Stocker: no free row for %s in a Snack Vending Machine.") % Data.item_name(pid), Color(1, 0.8, 0.45))
	# 3) delivery boxes left lying around: carry them to the storage rack
	var haul: Node = null
	for b in box_root.get_children():
		if b.is_queued_for_deletion() or b.has_meta("claimed") or b.content.type != "product":
			continue
		# a box the player set down themselves is left alone for a minute (they may be mid-stocking)
		if not b.content.get("delivery", false) and Time.get_ticks_msec() - int(b.get_meta("dropped_ms", 0)) < 60000:
			continue
		if not Data.PRODUCTS.has(b.content.id):
			continue
		if haul == null or _emp is Node3D and b.global_position.distance_to(_emp.global_position) < haul.global_position.distance_to(_emp.global_position):
			haul = b
		if sold_out.has(b.content.id):      # customers are asking for this one: it goes first
			haul = b
			break
	if haul != null:
		haul.set_meta("claimed", true)
		return {"kind": "haul", "box": haul}
	# flattened cartons left on the shop floor: into the bin with them
	var flat = recycling.next_loose(_emp.global_position) if _emp != null else null
	if flat != null:
		flat.set_meta("claimed", true)
		return {"kind": "trash", "flat": flat}
	# 4) nothing urgent: fill up the gaps on shelves that are only partly sold
	for s in shelves + vendors:
		for i in range(s.sd.slots.size()):
			var sl: Dictionary = s.sd.slots[i]
			var key := "%d_%d" % [s.fdata.uid, i]
			if sl.pid == "" or stock_claims.has(key) or int(Game.backstock.get(sl.pid, 0)) <= 0:
				continue
			var gap: int = Data.slot_capacity(sl.pid) - int(sl.count)
			if gap >= maxi(1, Data.slot_capacity(sl.pid) / 4):
				stock_claims[key] = true
				return {"kind": "stock", "shelf": s, "slot": i, "pid": sl.pid, "qty": gap, "key": key}
	return {}

## Another half-empty slot that storage can fill, nearest to `from`: the stocker takes it along on the same trip.
func next_gap(from: Vector3) -> Dictionary:
	var best := {}
	var near := INF
	for s in shelves + vendors:
		var d: float = s.global_position.distance_to(from)
		if d >= near:
			continue
		for i in range(s.sd.slots.size()):
			var sl: Dictionary = s.sd.slots[i]
			var key := "%d_%d" % [s.fdata.uid, i]
			if sl.pid == "" or stock_claims.has(key) or int(Game.backstock.get(sl.pid, 0)) <= 0:
				continue
			var gap: int = Data.slot_capacity(sl.pid) - int(sl.count)
			if gap >= maxi(1, Data.slot_capacity(sl.pid) / 4):
				near = d
				best = {"kind": "stock", "shelf": s, "slot": i, "pid": sl.pid, "qty": mini(gap, int(Game.backstock[sl.pid])), "key": key}
				break
	if not best.is_empty():
		stock_claims[best.key] = true
	return best

func stocker_rest_point(emp) -> Vector3:
	# side by side in the back room when there are two
	var n := 0
	for e in staff_nodes:
		if e == emp:
			break
		if is_instance_valid(e) and e.type == "stocker":
			n += 1
	return storage_point + Vector3(0.3 - 0.8 * n, 0, 0.9)

var _no_space_warned := {}

## An empty slot for a new product: a truly empty one first, else a sold-out slot whose
## old product has nothing left in storage (its label gets swapped).
func _free_slot_for(pid: String) -> Dictionary:
	# a sold-out label stays while more of it waits in a delivery box or is on order
	var due := {}
	for b in box_root.get_children():
		if not b.is_queued_for_deletion() and b.content.type == "product":
			due[b.content.id] = true
	for o in Game.pending_orders:
		for it in o.items:
			due[it.id] = true
	for pass_i in 2:
		for s in shelves + vendors:
			if not s.accepts(pid):
				continue
			for i in range(s.sd.slots.size()):
				var key := "%d_%d" % [s.fdata.uid, i]
				if stock_claims.has(key):
					continue
				var sl: Dictionary = s.sd.slots[i]
				var ok: bool = sl.pid == "" if pass_i == 0 else \
						(int(sl.count) <= 0 and int(Game.backstock.get(sl.pid, 0)) <= 0 and not due.has(sl.pid))
				if ok:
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

## A snack machine with something in it, or null.
func find_snacks():
	var opts := vendors.filter(func(v): return not v.busy() and not v.on_sale().is_empty())
	return null if opts.is_empty() else opts.pick_random()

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
		for pl in t.sellable_plants():
			var pid: String = "plant_" + pl
			if not seen.has(pid):
				seen[pid] = true
				out.append({"kind": "product", "id": pid})
	return out

## A tank with a grown plant of this product for sale (plants can be bought out of tanks too).
func find_tank_with_plant(pid: String):
	if not pid.begins_with("plant_"):
		return null
	var opts := []
	for t in tanks:
		if t.sellable_plants().has(pid.substr(6)):
			opts.append(t)
	return null if opts.is_empty() else opts.pick_random()

func _random_demand() -> Dictionary:
	if randf() < 0.5:
		var fl := []
		for k in Data.FISH:
			if Game.is_unlocked(Data.FISH[k].lic) and not Data.FISH[k].get("shark", false):
				fl.append(k)
		return {"kind": "fish", "id": fl.pick_random()}
	var pl := []
	for k in Data.PRODUCTS:
		if Game.is_unlocked(Data.PRODUCTS[k].lic) and Data.PRODUCTS[k].cat != "Snacks":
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

## Somebody comes in for an order from the jobs board.
func spawn_pickup(j: Dictionary) -> void:
	var c := Node3D.new()
	c.set_script(CustomerScript)
	c.job = j
	people_root.add_child(c)
	c.global_position = Vector3(-randf_range(8, 12), 0, randf_range(8.5, 10.0))
	c.setup(self, [])
	customers.append(c)

func customer_left(c) -> void:
	customers.erase(c)
	if basket_rack:
		basket_rack.refresh()

## The clock stops while closing up, so a shopper who got stuck somewhere would keep the night report
## from ever coming. After a while the stragglers give up (putting things back), and then simply go.
var closing_t := 0.0
func _closing_watchdog(delta: float) -> void:
	if not Game.closing or report_shown:
		closing_t = 0.0
		return
	closing_t += delta
	var served = register.cust if register else null
	if closing_t > 150.0 and closing_t - delta <= 150.0:
		for c in customers.duplicate():
			if is_instance_valid(c) and c != served and not c.state in ["leave", "return_basket", "drop_basket"]:
				c.say("Oh, you're closing - I'll come back tomorrow!", 3.0)
				c.give_up()
	if closing_t > 240.0:
		for c in customers.duplicate():
			if is_instance_valid(c):
				if c.state != "leave":
					c.give_up()
				register.leave(c)
				customers.erase(c)
				c.queue_free()
		customers = customers.filter(func(c): return is_instance_valid(c))
		basket_rack.refresh()

## How many shoppers come and go at the same time. This, not customer_rate, is what fills a good store,
## so a good name and advertising have to count here too (they used to bring in nobody).
func crowd_limit() -> int:
	return 5 + 3 * Game.expansion + Game.upgrade_level("advertising") + (1 if Game.reputation >= 75.0 else 0)

func customer_rate() -> float:
	var kinds := available_items().size()
	var r := 2.0 + Game.reputation / 25.0 + 1.6 * Game.upgrade_level("advertising") + 1.2 * Game.expansion
	r += minf(Game.followers / 250.0, 2.5)   # FinFeed followers come to visit
	r *= clampf(0.4 + kinds * 0.12, 0.4, 1.4)
	r *= Game.weather_mult()
	r *= 0.42          # the day is longer, so the shop turns fewer away at the door: about as many served as before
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
		# the aquariums take turns (each a few times a second): the result is the same, the work is spread out
		_sim_turn += 1
		for i in range(tanks.size()):
			tanks[i].owed += hours
			if (i + _sim_turn) % 12 == 0:
				_catch_up(tanks[i])
	# auto feeders
	var mi := int(Game.minutes)
	if Game.upgrade_level("auto_feeders") > 0 and mi != last_feed_check:
		# "passed since the last look", not "exactly now": a slow frame can jump over a minute
		for at in [9 * 60, 17 * 60]:
			if last_feed_check >= 0 and last_feed_check < at and mi >= at:
				for t in tanks:
					t.feed()
		last_feed_check = mi
	_check_deliveries()
	_autosave(delta)
	# customers
	if Game.store_open and not Game.locked_out:
		spawn_t -= delta
		if spawn_t <= 0.0:
			var rate := customer_rate()
			spawn_t = 60.0 * Game.sec_per_game_min / rate * randf_range(0.6, 1.4)
			if customers.size() < crowd_limit():
				_spawn_customer()
	# closing
	_closing_watchdog(delta)
	if Game.closing and customers.is_empty() and not report_shown:
		report_shown = true
		lights_on = false
		hud.open_report()
	_animate_doors(delta)
	_animate_staff_doors(delta)
	_daylight_t -= delta
	if _daylight_t <= 0.0:
		_daylight_t = 0.1
		_update_daylight()
	if weather_fx == null:
		weather_fx = WeatherFxScript.new()
		weather_fx.main = self
		add_child(weather_fx)
	weather_fx.update(delta)
	_tank_alerts()

var _sim_turn := 0

func _catch_up(t) -> void:
	var hours: float = t.owed
	t.owed = 0.0
	t.sim(hours)

var _daylight_t := 0.0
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
		var tx := s * (1.75 if near else 0.6)
		# ease in and out like a real door operator
		var dist := absf(tx - p.position.x)
		p.position.x = move_toward(p.position.x, tx, delta * clampf(dist * 4.0 + 0.3, 0.3, 2.2))
	if door_sensor_led and is_instance_valid(door_sensor_led):
		door_sensor_led.material_override = Mk.mat(Color(1.0, 0.3, 0.2) if near else Color(0.2, 0.9, 0.3), 0.3, 0.0, 3.0)

# ------------------------------------------------------------------ weather and phone alerts
var _alerted := {}
var _alert_hour := -1
## Once an hour while the store is open, staff (or the tank monitor) text you about tanks that need care.
func _tank_alerts() -> void:
	var h := int(Game.minutes) / 60
	if h == _alert_hour or not Game.store_open:
		return
	_alert_hour = h
	var from := "Tank Monitor"
	for e in Game.employees:
		if e.type == "aquarist":
			from = "%s (Aquarist)" % e.name
			break
	for i in range(tanks.size()):
		var t = tanks[i]
		for need in t.needs():
			var key := "%d:%s:%d" % [t.fdata.uid, need, Game.day]
			if _alerted.has(key):
				continue
			_alerted[key] = true
			var tank_name: String = "Tank %d (%s)" % [i + 1, Data.FIXTURES[t.fdata.type].name.replace(" Display Tank", "")]
			var text := ""
			match need:
				"DEAD FISH": text = "There's a dead fish in %s. Please net it out before customers see!" % tank_name
				"SICK": text = "Some fish in %s look sick. They need medicine." % tank_name
				"DIRTY": text = "%s is getting dirty. Time for a water change and gravel clean." % tank_name
				"ALGAE": text = "Algae is building up on the glass of %s." % tank_name
				"HUNGRY": text = "The fish in %s are hungry!" % tank_name
				"BLEACHING": text = "Corals in %s are bleaching. Check the reef light!" % tank_name
			if text != "":
				Game.text_msg(from, text, "alert")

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
	sun.light_color = Color(1, 0.97, 0.92).lerp(Color(1.0, 0.55, 0.3), dusk)
	# the sky follows the real sun position, which keeps sinking after 8:30 PM
	var sky_t := clampf((m - 6.0 * 60) / (14.5 * 60), -0.25, 1.25)
	var sun_e := -0.5 if night else sin(sky_t * PI)
	var sb := Basis.from_euler(Vector3(-sun_e * 1.2, -0.6 + clampf(sky_t, 0.0, 1.0) * 1.6, 0))
	sky_mat.set_shader_parameter("sun_dir", sb.z)
	sky_mat.set_shader_parameter("day", smoothstep(-0.12, 0.15, sun_e))
	sky_mat.set_shader_parameter("dusk", clampf(1.0 - sun_e * 3.0, 0.0, 1.0))
	var wx: Dictionary = Game.WEATHER.get(Game.weather, Game.WEATHER.sunny)
	sky_mat.set_shader_parameter("cover", float(wx.cover))
	var storm := float(wx.get("storm", 0.0))
	sky_mat.set_shader_parameter("storm", storm)
	sun.light_energy *= lerpf(1.0, 0.12, storm) * (1.0 - 0.5 * Game.fog_now())
	sun.shadow_opacity = 1.0 - 0.85 * maxf(storm - 0.25, 0.0) / 0.75   # no hard shadows under heavy cloud
	if elev <= 0.0:
		env.ambient_light_energy = 0.15
	else:
		env.ambient_light_energy = 0.2 + 0.3 * elev + 0.25 * storm * elev   # overcast: soft light from the whole sky
	var dark_out := night or elev < 0.18
	if neon_mat:
		neon_mat.emission_energy_multiplier = (4.5 if dark_out else 1.6) * Mk.glow
		neon_glow_mat.set_shader_parameter("strength", 0.55 if dark_out else 0.05)
	TownArt.set_dark(dark_out)
	for sl in sign_lamps:
		if is_instance_valid(sl[0]):
			sl[0].visible = dark_out
	for sl in street_lights:
		if is_instance_valid(sl[0]):
			sl[0].visible = dark_out and bool(Sfx.gfx.lights)
			sl[1].material_override = Mk.mat(Color(1.0, 0.85, 0.6) if dark_out else Color(0.8, 0.8, 0.75), 0.3, 0.0,
				4.0 if dark_out else 0.0)
	var on := lights_on and Game.store_lights and not Game.power_out
	if ceil_mat:
		ceil_mat.emission_energy_multiplier = 2.5 if on else 0.0
		ceil_mat.albedo_color = (Color(1, 0.9, 0.74) if retro else Color(1, 1, 0.97)) if on else Color(0.7, 0.71, 0.7)
		ceil_mat.emission = ceil_mat.albedo_color
	for sm in self_lit:
		sm.set_shader_parameter("lamps", 1.0 if on else 0.0)
		sm.set_shader_parameter("neon", 0.0 if Game.power_out or not retro else (1.0 if on else 0.7))
	NeonArt.set_on(not Game.power_out)
	Mk.power(not Game.power_out)
	if _signs_dark != Game.power_out:
		_light_signs()
	if shop_tv and is_instance_valid(shop_tv):
		shop_tv.get_child(-1).material_override.set_shader_parameter("power", 0.0 if Game.power_out else 1.0)
	if retro:
		env.ambient_light_color = Color(1.0, 0.9, 0.86)
		env.ambient_light_energy = env.ambient_light_energy * 0.45 + 0.17
	else:
		env.ambient_light_color = Color(0.92, 0.9, 0.86)
	if not on:
		env.ambient_light_energy *= 0.6 if Game.store_lights else 0.45      # no light bouncing round the shop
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
		if grass_blades:             # the lawn makes way for the new floor
			var lawn := grass_blades.get_parent()
			grass_blades.free()
			_build_grass_blades(lawn)
		_build_shell()
		build_decor()
		rebake_nav()
	if _decor_name != Game.store_name:
		build_decor()
	if store_sign and is_instance_valid(store_sign):
		store_sign.text = Game.store_name
		for sd in sign_sides:
			if is_instance_valid(sd):
				sd.text = Game.store_name
	if staff_nodes.size() != Game.employees.size():
		refresh_staff()
	if Game.upgrade_level("comfy_queue") > 0:
		register.add_lounge()
	for s in shelves + vendors:
		s.refresh_all()
	refresh_storage_vis()

## Called when the player dismisses the night report.
func sleep_and_start_next_day() -> void:
	for t in tanks:
		_catch_up(t)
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
	recycling.empty()
	_no_space_warned.clear()      # remind the player again each day
	spawn_t = 3.0

## Quiet autosave every few minutes, only at a calm moment (no customers mid-shop, no mini-game or
## night report), and a save when the window is closed, so a crash or quit never costs a whole day.
var autosave_t := 180.0

func _autosave(delta: float) -> void:
	autosave_t -= delta
	if autosave_t > 0.0:
		return
	var busy: bool = (siphon_game != null and is_instance_valid(siphon_game)) or (feed_game != null and is_instance_valid(feed_game)) \
		or (scrub_game != null and is_instance_valid(scrub_game)) or (med_game != null and is_instance_valid(med_game)) or job_bench.busy()
	if customers.is_empty() and not report_shown and not hud.report_open and not busy and not Game.closing:
		save_now(true)
		autosave_t = 180.0
	else:
		autosave_t = 15.0   # try again shortly

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and world_ready and Game.running and not report_shown and not hud.report_open:
		save_now(true)

func save_now(quiet := false) -> void:
	var bs := []
	for b in box_root.get_children():
		if b.has_method("to_save") and not b.is_queued_for_deletion():
			bs.append(b.to_save())
	for b in hand_truck.boxes():
		var td: Dictionary = b.to_save()
		td.truck = true
		bs.append(td)
	Game.hand_truck = hand_truck.to_save()
	if player and player.held != null and is_instance_valid(player.held):
		var d: Dictionary = player.held.to_save()
		d.pos = [player.global_position.x, 0.5, player.global_position.z]
		bs.append(d)
	# a truck still on the road: its order is saved as pending, so a reload sends it again instead of losing it
	# stock a stocker is carrying to a shelf right now is saved as still on the rack
	var carried := []
	for st in staff_nodes:
		if is_instance_valid(st) and st.has_method("held_stock"):
			var hs: Array = st.held_stock()
			if not hs.is_empty():
				carried.append(hs)
				Game.backstock[hs[0]] = int(Game.backstock.get(hs[0], 0)) + hs[1]
	var bagged := []
	# so is anything still in an unpaid shopping basket (shoppers aren't saved)
	for c in customers:
		if is_instance_valid(c) and c.hands_mode != "paid" and c.job.is_empty():
			for it in c.cart:
				if it.kind == "product":
					carried.append([it.id, int(it.qty)])
					Game.backstock[it.id] = int(Game.backstock.get(it.id, 0)) + int(it.qty)
				elif it.kind == "fish":
					# bagged fish: saved as still swimming in the tank they came from
					var tk = it.get("tank")
					if not is_instance_valid(tk):
						tk = tank_for_fish(it.id, null)
					if tk != null and is_instance_valid(tk):
						for k in range(int(it.qty)):
							tk.td.fish.append(Game.new_fish(it.id))
							bagged.append(tk)
	var in_transit := not truck_order.is_empty() and not Game.pending_orders.has(truck_order)
	if in_transit:
		Game.pending_orders.insert(0, truck_order)
	Game.save_game(bs)
	if in_transit:
		Game.pending_orders.erase(truck_order)
	for tk in bagged:
		tk.td.fish.pop_back()
	for hs in carried:
		Game.backstock[hs[0]] = int(Game.backstock[hs[0]]) - hs[1]
		if Game.backstock[hs[0]] <= 0:
			Game.backstock.erase(hs[0])
	if not quiet:
		Game.emit_signal("notify", "Game saved.", Color(0.7, 0.9, 1))
