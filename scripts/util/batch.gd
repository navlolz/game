class_name StaticBatch
## Merges the static pieces under a node into a few big meshes: one per material for each stretch of
## the street. The town is built from thousands of little boxes and cylinders; drawing them one by one
## is what made the browser version slow. Pieces that change at runtime (a lamp lens that lights up,
## anything with a script) are left alone.

## root: the node to merge under. chunk: metres along x per merged piece (so off-screen parts can
## still be skipped). keep: nodes that must stay separate.
static var enabled := true   # tests turn this off to look at the separate pieces

static func merge(root: Node3D, chunk := 24.0, keep: Array = []) -> int:
	if not enabled:
		return 0
	var keep_ids := {}
	for k in keep:
		if is_instance_valid(k):
			keep_ids[k.get_instance_id()] = true
	var groups := {}       # key -> [SurfaceTool, Material, cast_shadow]
	var merged := 0
	var inv := root.global_transform.affine_inverse()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree() or _kept(mi, root, keep_ids):
			continue
		if _scripted(mi, root) or mi.transparency > 0.0 or _origin_shader(mi):
			continue
		var mesh: Mesh = mi.mesh
		var xf: Transform3D = inv * mi.global_transform
		var ok := true
		if mesh is ArrayMesh:
			for s in range(mesh.get_surface_count()):
				if mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
					ok = false
		if not ok:
			continue
		for s in range(mesh.get_surface_count()):
			var mat: Material = mi.material_override
			if mat == null:
				mat = mi.get_surface_override_material(s)
			if mat == null:
				mat = mesh.surface_get_material(s)
			var cx := int(floor(xf.origin.x / chunk))
			# meshes with different vertex layouts (colours, UV2...) can't share one SurfaceTool
			var fmt: int = mesh.surface_get_format(s) & 0xFF if mesh is ArrayMesh else -1
			var key := "%d_%d_%d_%d" % [mat.get_instance_id() if mat else 0, cx, mi.cast_shadow, fmt]
			if not groups.has(key):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				groups[key] = [st, mat, mi.cast_shadow]
			groups[key][0].append_from(mesh, s, xf)
		mi.mesh = null            # drops out of rendering; the node stays so nothing that refers to it breaks
		merged += 1
	for key in groups:
		var g: Array = groups[key]
		var out := MeshInstance3D.new()
		out.mesh = g[0].commit()
		out.material_override = g[1]
		out.cast_shadow = g[2]
		root.add_child(out)
	return merged

## Shaders that sway or place things around each object's own origin can't be merged.
static func _origin_shader(mi: MeshInstance3D) -> bool:
	var m := mi.material_override
	if m == null and mi.mesh.get_surface_count() > 0:
		m = mi.mesh.surface_get_material(0)
	if m is ShaderMaterial and m.shader != null:
		return m.shader.resource_path.get_file().get_basename() in ORIGIN_SHADERS
	return false

const ORIGIN_SHADERS := ["grass_blades", "plant", "rain_splash", "rain_streak", "coin"]

static func _kept(n: Node, root: Node, keep_ids: Dictionary) -> bool:
	var p := n
	while p != null and p != root:
		if keep_ids.has(p.get_instance_id()) or p.is_queued_for_deletion():   # or left over from a rebuild
			return true
		p = p.get_parent()
	return false

static func _scripted(n: Node, root: Node) -> bool:
	var p := n
	while p != null and p != root:
		if p.get_script() != null or p.has_meta("no_batch"):
			return true
		p = p.get_parent()
	return false
