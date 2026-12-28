class_name Surf
## Real surfaces for the plain-coloured furniture and fittings. dress(node) goes over everything drawn
## under a node and swaps each flat material for the same colour with paint or metal texture on it:
## orange peel, scuffs and hand marks, or brushed lines, scratches and dull patches. Projected from the
## piece's own space, so nothing stretches and it moves with the piece. Glossy things (car paint, chrome, glass), fish, products and people don't use it.
const TEX := {
	"paint": [preload("res://assets/surf/paint_c.webp"), preload("res://assets/surf/paint_n.webp"), preload("res://assets/surf/paint_r.webp")],
	"metal": [preload("res://assets/surf/metal_c.webp"), preload("res://assets/surf/metal_n.webp"), preload("res://assets/surf/metal_r.webp")],
}
static var _made := {}
static var enabled := true   # tests turn this off to compare speed

static func dress(root: Node, scale := 1.6, skip: Array = []) -> void:
	for c in root.get_children():
		if c in skip or c is CollisionObject3D:
			continue
		if c is MeshInstance3D and c.mesh != null:
			if c.material_override != null:
				c.material_override = textured(c.material_override, scale)
			else:
				for s in range(c.mesh.get_surface_count()):
					var m: Material = c.get_active_material(s)
					var t := textured(m, scale)
					if t != m:
						c.set_surface_override_material(s, t)
		dress(c, scale, skip)

## The same for a list from StaticBatch.bake()
static func dress_parts(parts: Array, scale := 1.6) -> void:
	for p in parts:
		p[1] = textured(p[1], scale)

static func textured(m: Material, scale := 1.6) -> Material:
	if not enabled or not (m is StandardMaterial3D) or m.albedo_texture != null or m.normal_enabled or m.uv1_triplanar \
			or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.emission_enabled \
			or m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or m.next_pass != null or m.roughness < 0.245:
		return m
	var key := "%d_%.2f" % [m.get_instance_id(), scale]
	if _made.has(key):
		return _made[key][1]
	var t: StandardMaterial3D = m.duplicate()
	var set: Array = TEX["metal" if m.metallic > 0.25 else "paint"]
	t.normal_scale = 0.45 if m.metallic > 0.25 else 0.22
	t.roughness = clampf(m.roughness * 1.25, 0.6 if m.metallic <= 0.25 else 0.4, 1.0)
	_paint(t, set)
	t.uv1_triplanar_sharpness = 6.0
	t.uv1_scale = Vector3.ONE * scale
	_made[key] = [m, t, set]         # keeps the original alive, so its id can't be handed to another material
	return t

static func _paint(t: StandardMaterial3D, set: Array) -> void:
	t.albedo_texture = set[0] if detail else null
	t.normal_enabled = detail
	t.normal_texture = set[1] if detail else null
	t.roughness_texture = set[2] if detail else null
	t.uv1_triplanar = true

## The "Detailed surfaces" graphics option: plain colours again on weaker computers.
static var detail := true
static func set_detail(on: bool) -> void:
	if on == detail:
		return
	detail = on
	for k in _made:
		_paint(_made[k][1], _made[k][2])
