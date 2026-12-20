extends Node
## A guppy swimming into the hollow skull: its tail folds shut at the opening (screenshot + check).
var main
var f := 0
var t
var cam: Camera3D
var skull
var saved := false

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	for i in range(4):
		await get_tree().process_frame
	print("world ready ", main.world_ready)
	main.hud.help_panel.visible = false
	main.hud.game_ui.visible = false
	Game.minutes = 12 * 60
	t = main.tanks[0]
	t.add_decor("skull")
	skull = t.decor_nodes[-1]
	for d in t.decor_nodes:
		if d != skull:
			d.visible = false
	skull.position.x = 0.0
	skull.position.z = 0.0
	skull.rotation.y = -0.3
	for i in range(1):
		t.add_fish("guppy")
	cam = Camera3D.new()
	main.add_child(cam)
	cam.fov = 40
	cam.make_current()

func _process(_d: float) -> void:
	if skull == null:
		return
	f += 1
	if f % 120 == 1:
		for fn in t.fish_nodes:
			if fn.data.sp == "guppy" and fn.state not in ["go_door", "go_hide", "hiding"]:
				for k in range(40):
					var hp = t.get_hide_point(fn.L)
					if hp != null and hp.node == skull:
						fn._start_hide(hp, 12.0)
						break
	var sp: Vector3 = skull.global_position + Vector3(0, 0.07, 0)
	if true:
		cam.global_position = sp + skull.global_basis * Vector3(-0.08, 0.03, 0.42)
	else:
		cam.global_position = sp + skull.global_basis * Vector3(0.1, 0.28, -0.3)   # from behind and above
	cam.look_at(sp)
	if f % 60 == 0:
		print("frame ", f)
	if f == 200:
		for c in main.hud.get_children():
			if c is ColorRect:
				c.visible = false
	for fn in t.fish_nodes:
		if fn.data.sp == "guppy" and fn.state == "go_hide" and f > 200 and not saved:
			saved = true
			print("guppy entering, fold %.2f" % fn.fin_fold)
			assert(fn.fin_fold > 0.6, "tail not folded while squeezing in")
			get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("skull_guppy.png"))
			print("SKULLGUPPY OK")
			get_tree().quit()
	if f == 2000:
		print("guppy never entered the skull")
		get_tree().quit()
