extends Node3D
## Pictures of the delivery truck: front three-quarter, side, rear, all in one frame each.
func _ready() -> void:
	var tr := Node3D.new()
	tr.set_script(load("res://scripts/world/truck.gd"))
	add_child(tr)
	tr.setup(0.0, 0.0)
	tr.set_process(false)
	tr.position = Vector3.ZERO
	tr._spin(0.2)
	Mk.box(self, Vector3(60, 0.02, 60), Color(0.27, 0.27, 0.28), Vector3(0, -0.01, 0))
	var l := DirectionalLight3D.new()
	l.rotation = Vector3(-0.8, 0.6, 0)
	l.light_energy = 1.2
	l.shadow_enabled = true
	add_child(l)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_SKY
	we.environment.sky = Sky.new()
	we.environment.sky.sky_material = ProceduralSkyMaterial.new()
	we.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(we)
	var cam := Camera3D.new()
	cam.fov = 45
	add_child(cam)
	cam.make_current()
	for v in [["a", Vector3(6.2, 2.1, 5.0), Vector3(0.6, 1.4, 0)], ["b", Vector3(-6.6, 2.4, 4.6), Vector3(-0.3, 1.4, 0)], ["c", Vector3(2.6, 1.3, 3.6), Vector3(2.1, 1.1, 0)]]:
		cam.position = v[1]
		cam.look_at(v[2])
		for k in range(4):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("truck_%s.png" % v[0]))
	print("saved, draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	get_tree().quit()
