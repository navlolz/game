class_name Mk

## The stripes that run through the whole store: rust, gold, teal.
const STRIPES := [Color(0.82, 0.36, 0.13), Color(0.9, 0.66, 0.28), Color(0.08, 0.56, 0.57)]
## Small helpers to build primitive meshes / materials / colliders from code.

static var _mats := {}

static func mat(color: Color, rough := 0.8, metal := 0.0, emit := 0.0) -> StandardMaterial3D:
	var key := "%s_%.2f_%.2f_%.2f" % [color.to_html(), rough, metal, emit]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if color.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emit * glow
		glowing(m)
	_mats[key] = m
	return m

## In HDR everything that shines by itself shines brighter; this keeps track of who does.
static var glow := 1.0
static var _glowing := []

static func glowing(m: StandardMaterial3D) -> void:
	_glowing.append(weakref(m))

static func set_glow(k: float) -> void:
	for w in _glowing:
		var m = w.get_ref()
		if m:
			m.emission_energy_multiplier *= k / glow
	_glowing = _glowing.filter(func(w): return w.get_ref() != null)
	glow = k

## A lit sign or strip: like mat(), but it goes dark in a power cut.
static var _lit := {}
static var _powered := true

static func lit_mat(color: Color, emit: float) -> StandardMaterial3D:
	var key := "%s_%.2f" % [color.to_html(), emit]
	if not _lit.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.4
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emit * glow if _powered else 0.0
		glowing(m)
		_lit[key] = [m, emit]
	return _lit[key][0]

## Glowing lettering for a lit sign.
static func lit_label(parent: Node, text: String, size: int, pos: Vector3, px := 0.002) -> Label3D:
	var l := label(parent, text, size, pos, Color(1.35, 1.0, 0.4) if _powered else Color(0.3, 0.24, 0.14))
	l.font = preload("res://assets/righteous.woff2")
	l.outline_size = 0
	l.pixel_size = px
	l.add_to_group("lit_sign")
	return l

static func power(on: bool) -> void:
	if on == _powered:
		return
	_powered = on
	for k in _lit:
		_lit[k][0].emission_energy_multiplier = _lit[k][1] * glow if on else 0.0
	Engine.get_main_loop().call_group("lit_sign", "set_modulate", Color(1.35, 1.0, 0.4) if on else Color(0.3, 0.24, 0.14))

static func clear_mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.1
	m.metallic_specular = 0.8
	return m

static func _mi(mesh: Mesh, material: Material, pos: Vector3, parent: Node) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	if parent:
		parent.add_child(mi)
	return mi

static func box(parent: Node, size: Vector3, color, pos := Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _mi(m, color if color is Material else mat(color), pos, parent)

static func cyl(parent: Node, r_top: float, r_bot: float, h: float, color, pos := Vector3.ZERO, sides := 16) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bot
	m.height = h
	m.radial_segments = sides
	m.rings = 1
	return _mi(m, color if color is Material else mat(color), pos, parent)

static func sphere(parent: Node, r: float, color, pos := Vector3.ZERO, scl := Vector3.ONE, segs := 16) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = segs
	m.rings = maxi(segs / 2, 4)
	var mi := _mi(m, color if color is Material else mat(color), pos, parent)
	mi.scale = scl
	return mi

static func prism(parent: Node, size: Vector3, color, pos := Vector3.ZERO) -> MeshInstance3D:
	var m := PrismMesh.new()
	m.size = size
	return _mi(m, color if color is Material else mat(color), pos, parent)

static func quad(parent: Node, size: Vector2, color, pos := Vector3.ZERO) -> MeshInstance3D:
	var m := QuadMesh.new()
	m.size = size
	return _mi(m, color if color is Material else mat(color), pos, parent)

static func label(parent: Node, text: String, font_size: int, pos: Vector3, color := Color.WHITE,
		billboard := false) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = font_size
	l.pixel_size = 0.0025
	l.position = pos
	l.modulate = color
	l.outline_size = 6
	l.outline_modulate = Color(0, 0, 0, 0.85)
	if billboard:
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.double_sided = false
	if parent:
		parent.add_child(l)
	return l

## Static collider (layer 1). nav=true adds it to the navigation-mesh source group.
static func collider(parent: Node, size: Vector3, pos: Vector3, nav := true) -> StaticBody3D:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	sb.add_child(cs)
	sb.position = pos
	sb.collision_layer = 1
	sb.collision_mask = 0
	if nav:
		sb.add_to_group("navsrc")
	parent.add_child(sb)
	return sb

static func money(v: float) -> String:
	if v < 0:
		return "-$%.2f" % absf(v)
	return "$%.2f" % v

## Flat double-sided triangle-fan mesh. pts[0] is the hub.
static func fan(parent: Node, pts: Array, color: Color, pos := Vector3.ZERO) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, pts.size() - 1):
		st.add_vertex(pts[0])
		st.add_vertex(pts[i])
		st.add_vertex(pts[i + 1])
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.5
	if color.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return _mi(st.commit(), m, pos, parent)
