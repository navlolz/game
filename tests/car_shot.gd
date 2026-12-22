extends Node3D
## Pictures of the parked cars, one of each kind.
func _ready() -> void:
	var i := 0
	for k in ["cruiser", "wagon", "box", "muscle", "suv"]:
		CarBuild.build(self, Vector3((i - 2) * 3.0, 0, 0), 0.0, [Color(0.1, 0.25, 0.3), Color(0.62, 0.6, 0.48), Color(0.85, 0.66, 0.1), Color(0.72, 0.05, 0.04), Color(0.09, 0.16, 0.36)][i], k)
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
	for v in [["a", Vector3(8.5, 2.6, 9.5), Vector3(0.8, 0.5, 0)], ["b", Vector3(-8.5, 2.6, -9.5), Vector3(-0.8, 0.5, 0)], ["c", Vector3(-10.4, 1.5, 4.6), Vector3(-5.0, 0.75, 0.4)]]:
		cam.position = v[1]
		cam.look_at(v[2])
		for k in range(4):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("car_%s.png" % v[0]))
	print("saved")
	get_tree().quit()
