extends Node
## Vertical (9:16) marketing trailer, rendered with Godot's movie writer:
##   godot --path . --resolution 1080x1920 --fixed-fps 30 --write-movie out/frame.png res://tests/trailer.tscn
## Scripted shots with captions; the game runs normally underneath (fish, customers, day/night).
var main
var cine: Camera3D
var cap: Label
var sub: Label
var card: Control
var t := 0.0
var ready_ok := false
var reef
var planted
var jelly
var dirty
var shot := -1
var sg = null

# shot list: [start, end, name]
const SHOTS := [
	[0.0, 3.6, "reef"],
	[3.6, 7.0, "planted"],
	[7.0, 11.2, "siphon"],
	[11.2, 14.2, "jelly"],
	[14.2, 17.6, "store"],
	[17.6, 21.4, "night"],
	[21.4, 25.5, "card"],
]

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	for k in Data.LICENSES:
		Game.licenses[k] = true
	Game.money = 25000.0
	Game.minutes = 10 * 60
	Game.sec_per_game_min = 1000.0       # freeze the clock; shots set the time themselves
	_setup_store()
	Game.set_open(true)
	for k in range(7):
		main._spawn_customer()
	main.hud.visible = false
	main.player.enabled = false
	cine = Camera3D.new()
	cine.keep_aspect = Camera3D.KEEP_WIDTH
	cine.fov = 52
	cine.near = 0.03
	main.add_child(cine)
	cine.make_current()
	_build_overlay()
	print("TRAILER START frame ", Engine.get_frames_drawn())
	ready_ok = true

func _add_tank(type: String, slot: String):
	var f := {"uid": Game.next_uid(), "type": type, "slot": slot, "tank": Game.new_tank_data(type)}
	Game.fixtures.append(f)
	return main._spawn_fixture(f)

func _fill(tk, fish: Array, plants: Array, decor: Array) -> void:
	for d in decor:
		tk.add_decor(d)
	for p in plants:
		tk.add_plant(p)
	for s in fish:
		tk.add_fish(s)
	tk.td.dirt = 0.0
	tk.td.algae = 0.0
	tk.td.fed = 100.0
	tk.refresh_visuals()

func _setup_store() -> void:
	dirty = main.tanks[0]
	reef = _add_tank("reef_90", "back_1_0")
	jelly = _add_tank("jelly_30", "back_1_1")
	planted = _add_tank("tank_75", "isl_0_1_f")
	_fill(reef, ["clownfish", "clownfish", "blue_tang", "yellow_tang", "royal_gramma", "firefish", "green_chromis", "green_chromis", "flame_angel"],
		["coral_torch", "coral_hammer", "coral_brain", "coral_acro", "anemone_bta", "coral_zoa", "coral_monti", "coral_frogspawn"], ["rock_cave"])
	_fill(planted, ["neon_tetra", "neon_tetra", "neon_tetra", "neon_tetra", "neon_tetra", "neon_tetra", "neon_tetra", "neon_tetra",
		"angelfish", "angelfish", "guppy", "guppy", "guppy", "cory", "cory", "ram"],
		["amazon_sword", "vallisneria", "java_fern", "ludwigia", "rotala", "hairgrass", "anubias", "crypt", "water_wisteria"], ["skull", "driftwood"])
	_fill(jelly, ["moon_jelly", "moon_jelly", "moon_jelly", "blue_blubber", "spotted_lagoon_jelly"], [], [])
	_fill(dirty, ["guppy", "guppy", "platy", "zebra_danio", "zebra_danio"], ["java_fern", "anubias"], [])
	dirty.td.dirt = 85.0
	dirty.refresh_visuals()

func _lbl(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", int(size * 0.22))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	l.add_theme_constant_override("shadow_offset_y", int(size * 0.06))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _build_overlay() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 120
	add_child(cl)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(root)
	cap = _lbl(64)
	cap.anchor_left = 0.04
	cap.anchor_right = 0.96
	cap.anchor_top = 0.13
	cap.anchor_bottom = 0.27
	root.add_child(cap)
	sub = _lbl(40)
	sub.anchor_left = 0.06
	sub.anchor_right = 0.94
	sub.anchor_top = 0.27
	sub.anchor_bottom = 0.33
	sub.add_theme_color_override("font_color", Color(0.75, 0.95, 1.0))
	root.add_child(sub)
	# end card
	card = Control.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.modulate.a = 0.0
	root.add_child(card)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.03, 0.08, 0.55)
	card.add_child(dim)
	var title := _lbl(92)
	title.text = "AQUARIUM SHOP\nSIMULATOR"
	title.anchor_left = 0.03
	title.anchor_right = 0.97
	title.anchor_top = 0.28
	title.anchor_bottom = 0.46
	title.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0))
	card.add_child(title)
	var tag := _lbl(44)
	tag.text = "Run your own fish store"
	tag.anchor_left = 0.05
	tag.anchor_right = 0.95
	tag.anchor_top = 0.46
	tag.anchor_bottom = 0.52
	card.add_child(tag)
	var cta := _lbl(50)
	cta.text = "Play FREE on itch.io"
	cta.anchor_left = 0.05
	cta.anchor_right = 0.95
	cta.anchor_top = 0.56
	cta.anchor_bottom = 0.62
	cta.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	card.add_child(cta)
	var fol := _lbl(36)
	fol.text = "Follow for dev updates!"
	fol.anchor_left = 0.05
	fol.anchor_right = 0.95
	fol.anchor_top = 0.62
	fol.anchor_bottom = 0.67
	card.add_child(fol)

## Caption with a quick pop-in.
func _caption(text: String, subtitle := "") -> void:
	cap.text = text
	sub.text = subtitle
	cap.pivot_offset = cap.size * 0.5
	cap.scale = Vector2(0.6, 0.6)
	cap.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(cap, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(cap, "modulate:a", 1.0, 0.15)
	sub.modulate.a = 0.0
	tw.tween_property(sub, "modulate:a", 1.0, 0.3).set_delay(0.25)

func _front(tk, dist: float, dy := 0.0, dx := 0.0) -> Transform3D:
	var c: Vector3 = tk.water_root.global_position
	var fwd: Vector3 = tk.global_basis.z     # tanks face +z of their slot
	var eye := c + fwd * dist + Vector3(dx, dy, 0)
	return Transform3D(Basis.looking_at(c + Vector3(dx * 0.4, 0, 0) - eye, Vector3.UP), eye)

func _look(eye: Vector3, at: Vector3) -> Transform3D:
	return Transform3D(Basis.looking_at(at - eye, Vector3.UP), eye)

func _ease(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

func _process(delta: float) -> void:
	if not ready_ok:
		return
	t += delta
	var idx := -1
	for i in range(SHOTS.size()):
		if t >= SHOTS[i][0] and t < SHOTS[i][1]:
			idx = i
	if idx < 0:
		print("TRAILER DONE")
		get_tree().quit()
		return
	var s0: float = SHOTS[idx][0]
	var s1: float = SHOTS[idx][1]
	var u := (t - s0) / (s1 - s0)
	var name: String = SHOTS[idx][2]
	if idx != shot:
		_enter(name)
		shot = idx
	match name:
		"reef":
			cine.global_transform = _front(reef, lerpf(1.35, 0.95, _ease(u)), lerpf(0.12, 0.02, u), lerpf(-0.35, 0.15, _ease(u)))
		"planted":
			cine.global_transform = _front(planted, 1.05, 0.03, lerpf(0.45, -0.4, _ease(u)))
		"siphon":
			if sg:
				var W: float = dirty.W
				var D: float = dirty.D
				var k := u * 2.4
				var row := int(k) % 3
				var x := -W * 0.42 + W * 0.84 * (fmod(k, 1.0) if row % 2 == 0 else 1.0 - fmod(k, 1.0))
				sg.target = Vector3(x, sg.floor_top, -D * 0.25 + row * D * 0.2)
				sg.pressing = u > 0.06
		"jelly":
			Game.minutes = 10 * 60
			cine.global_transform = _front(jelly, lerpf(1.0, 0.75, _ease(u)), lerpf(-0.05, 0.08, u))
		"store":
			var eye := Vector3(lerpf(6.6, 4.2, _ease(u)), 2.5, 4.6)
			cine.global_transform = _look(eye, Vector3(-1.0, 0.9, -2.0))
		"night":
			Game.minutes = lerpf(19.3 * 60, 21.7 * 60, _ease(u))
			cine.global_transform = _look(Vector3(0.0, 1.7, lerpf(17.0, 13.0, _ease(u))), Vector3(0.0, 2.6, 6.0))
		"card":
			Game.minutes = 21.7 * 60
			cine.global_transform = _look(Vector3(0.0, 1.7, lerpf(13.0, 12.2, u)), Vector3(0.0, 2.6, 6.0))

func _enter(name: String) -> void:
	match name:
		"reef":
			_caption("I made a FISH STORE game", "reef tanks, corals, clownfish...")
		"planted":
			_caption("65+ fish species", "and they actually hide in the decor")
		"siphon":
			main.start_siphon(dirty)
			sg = main.siphon_game
			main.hud.visible = false
			if sg and sg.cam:
				sg.cam.keep_aspect = Camera3D.KEEP_WIDTH
				sg.cam.fov = 62
			_caption("Clean the gravel...", "the most satisfying part")
		"jelly":
			if sg:
				main.hud.close_panel()
				sg = null
			main.hud.visible = false
			cine.make_current()
			_caption("Jellyfish. Sharks. Reefs.", "build any setup you want")
		"store":
			_caption("Customers shop for real", "stock shelves, ring up sales, hire staff")
		"night":
			_caption("Grow your store", "day & night cycle, upgrades, expansions")
		"card":
			cap.text = ""
			sub.text = ""
			create_tween().tween_property(card, "modulate:a", 1.0, 0.5)
