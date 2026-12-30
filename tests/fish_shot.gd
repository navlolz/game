extends Node
## Screenshot: a line-up of fish body shapes, side-on, for checking the models.
var main
var f := 0
var cam: Camera3D
var fishes := []
const SPECIES := ["neon_tetra", "platy", "guppy", "swordtail", "betta", "angelfish", "discus", "fancy_goldfish",
	"dwarf_gourami", "oscar", "blue_tang", "cory", "pleco", "clown_loach", "kuhli_loach", "coral_catshark"]

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	for i in range(4):
		await get_tree().process_frame
	main.hud.help_panel.visible = false
	main.hud.game_ui.visible = false
	Game.minutes = 12 * 60
	var FishScript = load("res://scripts/world/fish.gd")
	var root := Node3D.new()
	main.add_child(root)
	root.position = Vector3(0, 10, 0)
	var t = main.tanks[0]
	for i in range(SPECIES.size()):
		var fd := {"sp": SPECIES[i], "dead": false, "sick": false, "age": 999, "hunger": 0}
		var fn = Node3D.new()
		fn.set_script(FishScript)
		fn.tank = t
		fn.data = fd
		fn.sp = Data.FISH[fd.sp]
		fn.L = clampf(fn.sp.len * 1.7, 0.045, 0.5)
		fn.phase = 0.0
		fn._build()
		fn.set_process(false)
		fn.set_physics_process(false)
		root.add_child(fn)
		var s: float = 0.12 / fn.L
		fn.scale = Vector3.ONE * s
		fn.position = Vector3((i % 4) * 0.2 - 0.3, -(i / 4) * 0.15 + 0.22, 0)
		fn.rotation.y = -PI * 0.5
		fishes.append(fn)
	var l := DirectionalLight3D.new()
	root.add_child(l)
	l.rotation = Vector3(-0.6, -0.4, 0)
	cam = Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(0, 0, 0.95)
	cam.fov = 40
	cam.make_current()

func _process(_d: float) -> void:
	if cam == null:
		return
	f += 1
	for fn in fishes:
		if fn.tail_pivot:
			fn.tail_pivot.rotation.y = 0.35
			fn.body_mat.set_shader_parameter("swim", Vector4(0.0, 0.0, 0.35 * 0.22 * fn.L / maxf(fn._bw, 0.001), 6.28))
			fn.tail_pivot.position.x = 0.35 * 0.22 * fn.L * 0.85
	if f == 200:
		for c in main.hud.get_children():
			if c is ColorRect:
				c.visible = false
	if f == 230:
		for fn in fishes:
			fn.rotation.y = -PI * 0.5 + 0.6
	if f == 240:
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("fish.png"))
		print("saved fish")
		get_tree().quit()
