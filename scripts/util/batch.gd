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

# ------------------------------------------------------------------ fusing small props
## Plain coloured materials that differ only in colour can share one mesh: the colour goes into the
## vertices. That turns a desk, a till or a fish built from dozens of little shapes into one or two
## draws. fuse() replaces the pieces under root (it stays movable as a whole); bake() only returns the
## meshes, for things drawn many times over. Pieces inside "keep" nodes, scripted nodes or click zones
## are left alone, and see-through ones are too unless alpha is on.
static var _fused_mats := {}

static func fuse(root: Node3D, keep: Array = [], alpha := false) -> void:
	if not enabled:
		return
	var found := []
	_collect(root, Transform3D.IDENTITY, keep, alpha, found)
	if found.size() < 2:
		return
	for part in _build_fused(found):
		var mi := MeshInstance3D.new()
		mi.mesh = part[0]
		mi.material_override = part[1]
		mi.cast_shadow = part[2]
		root.add_child(mi)
	for f in found:
		var mi: MeshInstance3D = f[0]
		if not f[3]:
			continue
		mi.mesh = null
		if mi.get_child_count() == 0:
			mi.get_parent().remove_child(mi)
			mi.free()

## [[Mesh, Material, cast_shadow, Transform3D], ...] for everything drawn under root.
static func bake(root: Node3D) -> Array:
	var found := []
	if enabled:
		_collect(root, Transform3D.IDENTITY, [], false, found)
	var out := []
	for part in _build_fused(found):
		out.append([part[0], part[1], part[2], Transform3D.IDENTITY])
	var used := {}
	for f in found:
		if f[3]:
			used[f[0]] = true
	_rest(root, Transform3D.IDENTITY, used, out)
	return out

static func _rest(n: Node, xf: Transform3D, used: Dictionary, out: Array) -> void:
	for c in n.get_children():
		if not (c is Node3D) or not c.visible:
			continue
		var cx: Transform3D = xf * c.transform
		if c is MeshInstance3D and c.mesh != null and not used.has(c):
			out.append([c.mesh, c.material_override, c.cast_shadow, cx])
		_rest(c, cx, used, out)

static func _collect(n: Node, xf: Transform3D, keep: Array, alpha: bool, found: Array) -> void:
	for c in n.get_children():
		if not (c is Node3D) or not c.visible or c in keep or c.get_script() != null or c is CollisionObject3D \
				or c.is_queued_for_deletion():
			continue
		var cx: Transform3D = xf * c.transform
		if c is MeshInstance3D and c.mesh != null and _plain(c, alpha):
			found.append([c, cx, c.material_override, false])
		_collect(c, cx, keep, alpha, found)

static func _plain(mi: MeshInstance3D, alpha: bool) -> bool:
	var m = mi.material_override
	if not (m is StandardMaterial3D) or mi.transparency > 0.0 or mi.visibility_range_end > 0.0:
		return false
	if mi.mesh is ArrayMesh and mi.mesh.get_surface_count() != 1:
		return false
	if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and not alpha:
		return false
	return m.albedo_texture == null and not m.vertex_color_use_as_albedo and m.next_pass == null \
		and not m.normal_enabled and not m.rim_enabled and not m.clearcoat_enabled and not m.no_depth_test \
		and m.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED and m.render_priority == 0

static func _build_fused(found: Array) -> Array:
	var groups := {}
	for f in found:
		var mi: MeshInstance3D = f[0]
		var arr: Array = mi.mesh.get_mesh_arrays() if mi.mesh is PrimitiveMesh else mi.mesh.surface_get_arrays(0)
		if arr.size() < Mesh.ARRAY_MAX or arr[Mesh.ARRAY_VERTEX] == null or arr[Mesh.ARRAY_NORMAL] == null:
			continue
		var m: StandardMaterial3D = f[2]
		var emit: String = "%s*%.2f*%.1f" % [m.emission.to_html(), m.emission_energy_multiplier, Mk.glow] if m.emission_enabled else ""
		var key := "%d_%d_%d_%.1f_%.1f_%.1f_%s" % [m.transparency, m.cull_mode, m.shading_mode, m.roughness, m.metallic, m.metallic_specular, emit]
		var gk := "%s|%d" % [key, mi.cast_shadow]
		if not groups.has(gk):
			groups[gk] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array(), _fused_mat(key, m), mi.cast_shadow]
		var g: Array = groups[gk]
		var xf: Transform3D = f[1]
		var nb := xf.basis.inverse().transposed()
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var start: int = g[0].size()
		var cols := PackedColorArray()
		cols.resize(vs.size())
		cols.fill(m.albedo_color)
		for i in range(ns.size()):
			ns[i] = (nb * ns[i]).normalized()
		g[0].append_array(xf * vs)
		g[1].append_array(ns)
		g[2].append_array(cols)
		var idx = arr[Mesh.ARRAY_INDEX]
		if idx == null or idx.is_empty():
			idx = PackedInt32Array(range(vs.size()))
		for i in range(idx.size()):
			idx[i] += start
		g[3].append_array(idx)
		f[3] = true
	var out := []
	for gk in groups:
		var g: Array = groups[gk]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = g[0]
		a[Mesh.ARRAY_NORMAL] = g[1]
		a[Mesh.ARRAY_COLOR] = g[2]
		a[Mesh.ARRAY_INDEX] = g[3]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.append([am, g[4], g[5]])
	return out

static func _fused_mat(key: String, like: StandardMaterial3D) -> StandardMaterial3D:
	if _fused_mats.has(key):
		return _fused_mats[key]
	var m: StandardMaterial3D = like.duplicate()
	m.albedo_color = Color.WHITE
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	_fused_mats[key] = m
	if m.emission_enabled:
		Mk.glowing(m)
	return m
