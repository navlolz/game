extends Node
## Headless check for z-fighting: finds pairs of box faces that lie in the same plane, face the same way,
## overlap and have different materials (those flicker as the camera moves). Prints each pair.
const TOL := 0.0003
var main

func _colour(m: MeshInstance3D) -> String:
	var mat = m.material_override if m.material_override else m.mesh.surface_get_material(0)
	if mat is StandardMaterial3D:
		return mat.albedo_color.to_html() + str(mat.metallic)
	return str(mat.get_instance_id()) if mat else "-"

func _ready() -> void:
	StaticBatch.enabled = false
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	if OS.get_environment("SMALL") == "":
		# the biggest store possible: every kind of fixture, full shelves, every decoration, staff
		Game.xp = 1e6
		Game.money = 1e6
		Game.expansion = 3
		for u in Data.UPGRADES:
			Game.upgrades[u] = int(Data.UPGRADES[u].max)
		main._build_shell()
		var kinds: Array = Data.FIXTURES.keys()
		var prods: Array = Data.PRODUCTS.keys()
		var decs: Array = Data.DECOR.keys()
		var k := 0
		var pi := 0
		for sl in Data.get_slots(3):
			if main.slot_taken(sl.id):
				continue
			var type: String = kinds[k % kinds.size()]
			var f := {"uid": Game.next_uid(), "type": type, "slot": sl.id}
			if Data.FIXTURES[type].kind == "tank":
				f.tank = Game.new_tank_data(type)
				f.tank.filter = k % 4
				f.tank.light = 1 + k % 5
				f.tank.air = true
				f.tank.decor.append({"id": decs[k % decs.size()], "x": 0.0, "z": 0.0, "rot": 0.3})
			else:
				f.shelf = Game.new_shelf_data(type)
				for x in f.shelf.slots:
					x.pid = prods[pi % prods.size()]
					x.count = 5
					pi += 1
			Game.fixtures.append(f)
			main._spawn_fixture(f)
			k += 1
		for pid in prods.slice(0, 30):
			Game.backstock[pid] = 5
		main.refresh_storage_vis()
		for st in Data.STAFF:
			Game.hire(st)
		print("fixtures ", Game.fixtures.size())
	for i in range(8):
		await get_tree().process_frame
	var faces := {}   # plane key -> [[normal, d, basis u, v, rect, node]]
	for m in main.find_children("*", "MeshInstance3D", true, false):
		if not (m.mesh is BoxMesh) or not m.is_visible_in_tree():
			continue
		var half: Vector3 = m.mesh.size * 0.5
		var b: Basis = m.global_basis
		var sc := b.get_scale()
		var ob := b.orthonormalized()
		for ax in range(3):
			for sgn in [-1.0, 1.0]:
				var n: Vector3 = ob[ax] * sgn
				if n.y < -0.9:
					continue   # undersides are rarely seen
				var c: Vector3 = m.global_position + n * half[ax] * sc[ax]
				var ua: int = (ax + 1) % 3
				var va: int = (ax + 2) % 3
				var d := n.dot(c)
				var f := {"n": n, "d": d, "c": c, "u": ob[ua], "v": ob[va], "hu": half[ua] * sc[ua], "hv": half[va] * sc[va], "m": m}
				var k := "%d,%d,%d,%d" % [roundi(n.x * 40), roundi(n.y * 40), roundi(n.z * 40), floori(d / 0.02)]
				if not faces.has(k):
					faces[k] = []
				faces[k].append(f)
	var found := {}
	var boxes := []
	for m in main.find_children("*", "MeshInstance3D", true, false):
		if m.mesh is BoxMesh and m.is_visible_in_tree():
			boxes.append([m.global_transform.affine_inverse(), m.mesh.size * 0.5, m])
	for k in faces:
		var l: Array = faces[k]
		for i in range(l.size()):
			for j in range(i + 1, l.size()):
				var a: Dictionary = l[i]
				var b2: Dictionary = l[j]
				if a.m == b2.m or a.n.dot(b2.n) < 0.9999 or absf(a.d - b2.d) > TOL:
					continue
				if _colour(a.m) == _colour(b2.m):
					continue
				# overlap of b's extent in a's axes (exact when both are aligned, close enough otherwise)
				var o: Vector3 = b2.c - a.c
				var bu: float = absf(b2.u.dot(a.u)) * b2.hu + absf(b2.v.dot(a.u)) * b2.hv
				var bv: float = absf(b2.u.dot(a.v)) * b2.hu + absf(b2.v.dot(a.v)) * b2.hv
				var ou: float = minf(a.hu, o.dot(a.u) + bu) - maxf(-a.hu, o.dot(a.u) - bu)
				var ov: float = minf(a.hv, o.dot(a.v) + bv) - maxf(-a.hv, o.dot(a.v) - bv)
				if ou > 0.0055 and ov > 0.0055 and ou * ov > 0.00015:
					var mid: Vector3 = a.c + a.u * (maxf(-a.hu, o.dot(a.u) - bu) + ou * 0.5) + a.v * (maxf(-a.hv, o.dot(a.v) - bv) + ov * 0.5) + a.n * 0.004
					var buried: bool = mid.y < 0.0 or (a.n.y > 0.9 and absf(mid.y - 3.4) < 0.02)   # below ground, or wall tops under the roof
					for bx in boxes:
						var q: Vector3 = (bx[0] * mid).abs()
						if q.x < bx[1].x and q.y < bx[1].y and q.z < bx[1].z:
							buried = true
							break
					if buried:
						continue
					var key := "%s size %.3v at %.2v  |  %s size %.3v at %.2v" % [_name(a.m), a.m.mesh.size, a.m.global_position,
						_name(b2.m), b2.m.mesh.size, b2.m.global_position]
					found[key] = "%.4f m2 facing %.1v gap %.2f mm  " % [ou * ov, a.n, absf(a.d - b2.d) * 1000.0]
	for key in found:
		print("FLICKER ", found[key], key)
	print("pairs ", found.size())
	print("FLICKER OK" if found.is_empty() else "FLICKER FAIL")
	get_tree().quit(0 if found.is_empty() else 1)

func _name(m: Node) -> String:
	var p := m.get_parent()
	var s := ""
	while p != null and p != main:
		if not String(p.name).begins_with("@"):
			return String(p.name)
		if p.get_script() != null:
			return p.get_script().resource_path.get_file()
		p = p.get_parent()
	return s
