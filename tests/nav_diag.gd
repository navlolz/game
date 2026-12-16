extends Node
## Diagnostic: checks the navigation mesh and watches customers for wall clipping.
var main
var f := 0
var crossings := 0
var last := {}

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	Game.sec_per_game_min = 0.02

func _bad(p: Vector3) -> String:
	# inside a wall band?
	if absf(p.z - 6.1) < 0.12 and absf(p.x) > 1.25:
		return "front wall"
	if absf(p.z + 6.1) < 0.12 and absf(p.x) > 1.05:
		return "back wall"
	if absf(p.x + 8.1) < 0.12 and p.z > -11 and p.z < 6:
		return "left wall"
	if absf(p.x - main.right_x() - 0.1) < 0.12 and p.z > -6 and p.z < 6:
		return "right wall"
	return ""

func _physics_process(_d: float) -> void:
	f += 1
	if f == 200:
		var m = main.nav_map
		for pair in [[Vector3(-12, 0, 9), Vector3(2.5, 0, 1.4)], [Vector3(12, 0, 9), Vector3(-2.5, 0, -4.3)],
				[Vector3(-5, 0, 3.6), Vector3(-14, 0, 10)]]:
			var path := NavigationServer3D.map_get_path(m, pair[0], pair[1], true)
			print("path ", pair, " -> ", path.size(), " pts ", path)
		print("closest to (0,0,0): ", NavigationServer3D.map_get_closest_point(m, Vector3(0,0,0)), " closest to (-12,0,9): ", NavigationServer3D.map_get_closest_point(m, Vector3(-12,0,9)))
		var nm: NavigationMesh = main.nav_region.navigation_mesh
		var vs := nm.get_vertices()
		var mn := Vector3(1e9,1e9,1e9); var mx := -mn
		for v in vs:
			mn = mn.min(v); mx = mx.max(v)
		print("navmesh verts=", vs.size(), " bounds ", mn, " .. ", mx, " cell ", nm.cell_size, " map cell ", NavigationServer3D.map_get_cell_size(m))
		print("regions=", NavigationServer3D.map_get_regions(m).size(), " polys? ", main.nav_region.navigation_mesh.get_polygon_count())
		Game.set_open(true)
	for c in main.customers:
		if not is_instance_valid(c):
			continue
		var b := _bad(c.global_position)
		if b != "" and not last.get(c, false):
			crossings += 1
			print("CLIP ", b, " at ", c.global_position, " state=", c.state, " path=", c.path.size())
		last[c] = b != ""
	if f == 4000 or Game.closing:
		print("crossings=", crossings, " frames=", f)
		get_tree().quit()
