extends Node3D
## Pictures of the parked cars, one of each kind.
func _ready() -> void:
	var i := 0
	for k in ["sedan", "hatch", "suv"]:
		CarBuild.build(self, Vector3((i - 1) * 3.0, 0, 0), 0.0, [Color(0.55, 0.04, 0.04), Color(0.5, 0.52, 0.55), Color(0.06, 0.16, 0.36)][i], k)
		i += 1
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
	for v in [["a", Vector3(3.4, 1.6, 5.6), Vector3(0.6, 0.6, 0.4)], ["b", Vector3(-3.4, 1.7, -5.8), Vector3(-0.6, 0.6, -0.4)], ["c", Vector3(-6.6, 1.3, 3.4), Vector3(-3.2, 0.7, 0.2)]]:
		cam.position = v[1]
		cam.look_at(v[2])
		for k in range(4):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("car_%s.png" % v[0]))
	print("saved")
	get_tree().quit()
