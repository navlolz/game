extends Node3D
## Draws the same fish, shelf, corals, box and person built from separate pieces and then merged
## (scripts/util/batch.gd), saves both pictures; they should look the same.
const FISH := ["neon_tetra", "platy", "guppy", "swordtail", "betta", "angelfish", "discus", "fancy_goldfish",
	"dwarf_gourami", "oscar", "blue_tang", "cory", "pleco", "clown_loach", "kuhli_loach", "coral_catshark", "cownose_ray", "cherry_shrimp"]

func _build() -> Node3D:
	seed(3)
	var root := Node3D.new()
	add_child(root)
	var i := 0
	for sp in FISH:
		if not Data.FISH.has(sp):
			print("no ", sp)
			continue
		var fn := Node3D.new()
		fn.set_script(load("res://scripts/world/fish.gd"))
		fn.data = {"sp": sp, "dead": false, "sick": false, "age": 999, "hunger": 0}
		fn.sp = Data.FISH[sp]
		fn.L = clampf(fn.sp.len * 1.7, 0.045, 0.5)
		fn._build()
		root.add_child(fn)
		fn.set_process(false)
		fn.scale = Vector3.ONE * 0.26 / fn.L
		fn.position = Vector3(-1.75 + (i % 6) * 0.33, 1.75 - (i / 6) * 0.3, 0)
		fn.rotation.y = -PI * 0.5 + 0.4
		i += 1
	var sh := Node3D.new()
	sh.set_script(load("res://scripts/world/shelf.gd"))
	root.add_child(sh)
	var sd := Game.new_shelf_data("shelf_small")
	var pids: Array = Data.PRODUCTS.keys()
	var step: int = maxi(1, pids.size() / sd.slots.size())
	for k in range(sd.slots.size()):
		sd.slots[k].pid = pids[(k * step) % pids.size()]
		sd.slots[k].count = 7
	sh.setup(null, {"type": "shelf_small", "shelf": sd})
	sh.position = Vector3(1.2, 0, -0.3)
	i = 0
	for c in Data.PLANTS:
		if Data.PLANTS[c].kind == "coral" and i < 12:
			var n := AquaBuild.plant(c, 0.8)
			root.add_child(n)
			n.position = Vector3(-1.85 + (i % 6) * 0.28, 0.75 - (i / 6) * 0.25, 0.1)
			n.scale = Vector3.ONE * 1.4
			i += 1
	var w := Node3D.new()
	w.set_script(load("res://scripts/world/walker.gd"))
	root.add_child(w)
	w.body_root = Node3D.new() if w.body_root == null else w.body_root
	if w.body_root.get_parent() == null:
		w.add_child(w.body_root)
	seed(9)
	w.build_person(Color(0.7, 0.3, 0.2), Color(0.2, 0.25, 0.4), Color(0.85, 0.65, 0.5), Color(0.3, 0.2, 0.1))
	w.set_process(false)
	w.position = Vector3(0.25, 0, 0)
	w.rotation.y = PI
	var b := RigidBody3D.new()
	b.set_script(load("res://scripts/world/box.gd"))
	root.add_child(b)
	b.setup(null, {"type": "product", "id": pids[2], "count": 5})
	b.position = Vector3(-0.6, 0.2, 0.3)
	b.freeze = true
	return root

func _ready() -> void:
	Game.new_game()
	Engine.time_scale = 0.0
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.45, 0.5, 0.52)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.92, 0.9, 0.86)
	we.environment.ambient_light_energy = 0.5
	add_child(we)
	var l := DirectionalLight3D.new()
	l.rotation = Vector3(-0.7, 0.4, 0)
	add_child(l)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.0, 2.6)
	cam.fov = 48
	add_child(cam)
	cam.current = true
	for on in [false, true]:
		StaticBatch.enabled = on
		var r := _build()
		for k in range(4):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("fused_%s.png" % ("on" if on else "off")))
		print("saved fused ", on, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		r.free()
	get_tree().quit()
