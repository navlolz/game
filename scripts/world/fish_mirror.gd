class_name FishMirror
extends Node
## The real things in the tank reflections. For the tanks nearest the viewer the fish, plants, ornaments, heater,
## filter and gravel are drawn a second time, mirrored behind the glass they reflect in, into a see-through picture
## of its own. The reflection rays (tank_rays.gdshader) look them up in there: same meshes, same materials, so
## every fin beat, leaf and stone is in the mirror too. Tanks further off keep the simple shapes.

const MAX_FISH := 32
const SETS := [[0], [1], [2], [3], [4], [0, 2], [1, 2]]      # panes: left, right, surface, back, front; then the corners
const STONES := [0, 1, 4]                                    # loose stones only where you see them well: they are many
const EXTRA := 0.03                                         # ripples bend the rays a little

class Slot:
	var vp: SubViewport
	var cam: Camera3D
	var lamps: Array[SpotLight3D] = []      # the tank light, once in every pane
	var env: Environment
	var busy := false              # has a tank (one that was sold counts as null, so ask this instead)
	var tank = null
	var fish := {}                 # instance id of the fish -> Copy (a fish that is gone can still be looked up)
	var still := {}                # the same for everything that stands in the tank: plants, ornaments, equipment, gravel
	var was := []                  # where viewer and tank were when those were last put in place
	var age := 0
	var backs := []                # the painted back pane, mirrored along: it hides what hangs behind the tank
	var back_quad: QuadMesh
	var back_mat: StandardMaterial3D
	var turn := 0

class Copy:
	var parts := []                # [node, mesh, materials]
	var radius := 0.05
	var mid := Vector3.ZERO        # middle of the whole fish, in its own space
	var sets := {}                 # set number -> [RID ...]
	var shown := {}                # set number -> true

var main
var slots: Array[Slot] = []
var force := false                 # tests: also without a screen
static var off := false             # tests: compare with the simple shapes
var drawn := 0                     # mirrored parts on show right now
var live := 0                      # and all there are

func _ready() -> void:
	RenderingServer.frame_pre_draw.connect(_sync)

func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(_sync)
	for s in slots:
		_let_go(s)

func _wanted() -> int:
	if DisplayServer.get_name() == "headless" and not force:
		return 0
	if off or OS.has_feature("web") or not bool(Sfx.gfx.get("raytrace", true)):
		return 0
	return 2 if float(Sfx.gfx.effects) > 0.9 else 1

func _make_slot() -> Slot:
	var s := Slot.new()
	s.vp = SubViewport.new()
	s.vp.own_world_3d = true
	s.vp.transparent_bg = true
	s.vp.positional_shadow_atlas_size = 0
	s.vp.msaa_3d = Viewport.MSAA_4X
	s.vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	s.vp.gui_disable_input = true
	s.cam = Camera3D.new()
	s.env = Environment.new()
	s.env.background_mode = Environment.BG_COLOR
	s.env.background_color = Color(0, 0, 0, 0)
	s.env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	s.env.ambient_light_color = Color(0.93, 0.97, 1.0)
	s.cam.environment = s.env
	s.vp.add_child(s.cam)
	for i in SETS.size():
		var l := SpotLight3D.new()
		l.visible = false
		s.lamps.append(l)
		s.vp.add_child(l)
	add_child(s.vp)
	s.cam.make_current()
	return s

func _let_go(s: Slot) -> void:
	for c in s.fish.values():
		_drop(c)
	s.fish.clear()
	for c in s.still.values():
		_drop(c)
	s.still.clear()
	s.was = []
	for r in s.backs:
		RenderingServer.free_rid(r)
	s.backs.clear()
	if is_instance_valid(s.tank) and s.tank._mirror_mat:
		s.tank.real_mirror = false
		s.tank._mirror_mat.set_shader_parameter("real_fish", false)
		s.tank._mirror_mat.set_shader_parameter("fish_pic", null)
		if s.tank._mirror_k > 0.0:
			s.tank._update_mirrors(true)
	s.tank = null
	s.busy = false
	s.vp.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _drop(c: Copy) -> void:
	for k in c.sets:
		for r in c.sets[k]:
			RenderingServer.free_rid(r)
			live -= 1
	c.sets.clear()
	c.shown.clear()

## Which tanks get the real fish: the nearest ones in view. One that has it keeps it unless another is clearly nearer.
func _choose(cam: Camera3D) -> void:
	var n := _wanted()
	while slots.size() < n:
		slots.append(_make_slot())
	var near := []
	if n > 0:
		for t in main.tanks:
			if not is_instance_valid(t) or t._mirror == null or t._mirror_k <= 0.0:
				continue
			if not t.is_visible_in_tree() or not _in_view(cam, t):
				continue
			near.append([t.cam_d - (0.3 if t.real_mirror else 0.0), t])
		near.sort_custom(func(a, b): return a[0] < b[0])
	var pick := near.slice(0, n).map(func(e): return e[1])
	for s in slots:
		if s.busy and (not is_instance_valid(s.tank) or not s.tank in pick):
			_let_go(s)
	for t in pick:
		if slots.any(func(s): return s.busy and s.tank == t):
			continue
		for s in slots:
			if not s.busy:
				s.busy = true
				s.tank = t
				t.real_mirror = true
				s.vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
				t._mirror_mat.set_shader_parameter("fish_pic", s.vp.get_texture())
				t._mirror_mat.set_shader_parameter("real_fish", true)
				break

func _in_view(cam: Camera3D, t) -> bool:
	var g: Transform3D = t._mirror.global_transform
	var half: Vector3 = t._mirror.mesh.size * 0.5
	for p in cam.get_frustum():
		var reach := absf(p.normal.dot(g.basis.x)) * half.x + absf(p.normal.dot(g.basis.y)) * half.y + absf(p.normal.dot(g.basis.z)) * half.z
		if p.distance_to(g.origin) > reach:
			return false
	return true

## Just before the picture is drawn, when everything has moved to where it will be this frame.
func _sync() -> void:
	if main == null or not is_inside_tree():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		for s in slots:
			if s.busy:
				_let_go(s)
		return
	_choose(cam)
	drawn = 0
	var full := Vector2(get_viewport().size) * float(Sfx.gfx.scale)
	for s in slots:
		if not s.busy:
			continue
		var size := Vector2i((full * 0.8).clamp(Vector2(64, 64), Vector2(2560, 1440)))
		if s.vp.size != size:
			s.vp.size = size
		if s.cam.projection != cam.projection or s.cam.fov != cam.fov or s.cam.near != cam.near or s.cam.keep_aspect != cam.keep_aspect:
			s.cam.projection = cam.projection
			s.cam.fov = cam.fov
			s.cam.keep_aspect = cam.keep_aspect
			s.cam.near = cam.near
		s.cam.far = 20.0
		var eye := cam.get_camera_transform()
		RenderingServer.camera_set_transform(s.cam.get_camera_rid(), eye)
		_light(s)
		_place(s, eye)

func _light(s: Slot) -> void:
	var on: bool = s.tank.lamp_on()
	s.env.ambient_light_energy = 0.55 if on else 0.06

## A point mirrored in a set's panes (tank-local, from the water's centre).
static func flipped(p: Vector3, half: Vector3, panes: Array) -> Vector3:
	for k in panes:
		match k:
			0: p.x = -2.0 * half.x - p.x
			1: p.x = 2.0 * half.x - p.x
			2: p.y = 2.0 * half.y - p.y
			3: p.z = -2.0 * half.z - p.z
			4: p.z = 2.0 * half.z - p.z
	return p

static func _flip(half: Vector3, panes: Array) -> Transform3D:
	var b := Vector3.ONE
	for k in panes:
		b[[0, 0, 1, 2, 2][k]] = -1.0
	return Transform3D(Basis.from_scale(b), flipped(Vector3.ZERO, half, panes))

## Can the viewer (at c) see this pane from inside, and does the line to the mirrored fish at v pass through it?
static func _through(c: Vector3, v: Vector3, half: Vector3, pane: int, r: float) -> bool:
	var ax: int = [0, 0, 1, 2, 2][pane]
	var side := -1.0 if pane == 0 or pane == 3 else 1.0
	if c[ax] * side >= half[ax]:
		return false                                       # it's the near face from here
	var k := (half[ax] * side - c[ax]) / (v[ax] - c[ax])
	var p := c + (v - c) * k
	for o in 3:
		if o != ax and absf(p[o]) > half[o] + r:
			return false
	return true

func _place(s: Slot, eye: Transform3D) -> void:
	var t = s.tank
	var g: Transform3D = t._mirror.global_transform
	var back := g.affine_inverse()
	var half: Vector3 = t._mirror.mesh.size * 0.5
	var c := back * eye.origin
	var look := (back.basis * -eye.basis.z).normalized()
	var flips := []
	for q in SETS:
		flips.append(g * _flip(half, q) * back)
	var world := s.vp.find_world_3d().scenario
	var alive := {}
	var many := 0
	for f in t.fish_nodes:
		if many >= MAX_FISH:
			break
		if not is_instance_valid(f) or f.is_queued_for_deletion() or not f.visible:
			continue
		var id: int = f.get_instance_id()
		alive[id] = true
		if not s.fish.has(id):
			s.fish[id] = _collect(f)
		var fc: Copy = s.fish[id]
		var gt: Transform3D = f.global_transform
		var at: Vector3 = back * (gt * fc.mid)
		var r: float = fc.radius * gt.basis.get_scale().x
		many += 1
		_mirrored(fc, at, r, c, look, half, flips, world, SETS.size())
	for f in s.fish.keys():
		if not alive.has(f):
			_drop(s.fish[f])
			s.fish.erase(f)
	# fish grow, open their gills and change their look: check one of them each frame
	if not s.fish.is_empty():
		s.turn = (s.turn + 1) % s.fish.size()
		var f: int = s.fish.keys()[s.turn]
		var now := _collect(instance_from_id(f))
		if not _same(now.parts, s.fish[f].parts):
			_drop(s.fish[f])
			s.fish[f] = now
	_still(s, t, eye, g, back, c, look, half, flips, world)
	for i in SETS.size():
		var l := s.lamps[i]
		l.visible = t.light.visible
		if l.visible:
			var L: SpotLight3D = t.light
			l.light_color = L.light_color
			l.light_energy = L.light_energy
			l.spot_range = L.spot_range
			l.spot_angle = L.spot_angle
			l.spot_angle_attenuation = L.spot_angle_attenuation
			l.spot_attenuation = L.spot_attenuation
			var lt: Transform3D = L.global_transform
			var down: Vector3 = (flips[i].basis * -lt.basis.z).normalized()
			l.transform = Transform3D(Basis.looking_at(down, lt.basis.x.normalized()), flips[i] * lt.origin)
	var m: ShaderMaterial = t._mirror_mat
	m.set_shader_parameter("to_clip", s.cam.get_camera_projection() * Projection(eye.affine_inverse() * g))

## One thing in every pane it can be seen in from here.
func _mirrored(fc: Copy, at: Vector3, r: float, c: Vector3, look: Vector3, half: Vector3, flips: Array, world: RID, sets: int, only := []) -> void:
	for i in sets:
		var v := flipped(at, half, SETS[i])
		var see: bool = (v - c).dot(look) > -r and (only.is_empty() or i in only)
		if see:
			see = false
			for pane in SETS[i]:
				if _through(c, v, half, pane, r + EXTRA):
					see = true
		if see:
			if not fc.sets.has(i):
				fc.sets[i] = _instances(fc, world)
			var rids: Array = fc.sets[i]
			var on: bool = fc.shown.has(i)
			for j in rids.size():
				var node = fc.parts[j][0]
				if is_instance_valid(node):
					RenderingServer.instance_set_transform(rids[j], flips[i] * node.global_transform)
					if not on:
						RenderingServer.instance_set_visible(rids[j], true)
			fc.shown[i] = true
			drawn += rids.size()
		elif fc.shown.has(i):
			for r2 in fc.sets[i]:
				RenderingServer.instance_set_visible(r2, false)
			fc.shown.erase(i)

## Everything that stays in its place. Nothing to do while neither the viewer nor the tank moves, apart from a look
## now and then whether something was added or taken away.
func _still(s: Slot, t, eye: Transform3D, g: Transform3D, back: Transform3D, c: Vector3, look: Vector3, half: Vector3, flips: Array, world: RID) -> void:
	s.age += 1
	var here := [eye, g, half]
	if s.was == here and s.age % 12 != 0:
		return
	s.was = here
	var things: Array = [t.substrate]
	if t.bed != null and is_instance_valid(t.bed) and t.bed.mmi:
		things.append(t.bed.mmi)
	things.append_array(t.plant_nodes)
	things.append_array(t.decor_nodes)
	for e in t.equip_root.get_children():
		if e is Node3D and not (e is MeshInstance3D and e.material_override == t._surf_mat):
			things.append(e)
	var alive := {}
	for n in things:
		if not is_instance_valid(n) or n.is_queued_for_deletion() or not n.is_visible_in_tree():
			continue
		var id: int = n.get_instance_id()
		var fc: Copy = s.still.get(id)
		if fc == null:
			fc = _collect(n)
			if fc.parts.is_empty():
				continue
			s.still[id] = fc
		alive[id] = true
		var gt: Transform3D = n.global_transform
		var scl := gt.basis.get_scale()
		_mirrored(fc, back * (gt * fc.mid), fc.radius * maxf(scl.x, maxf(scl.y, scl.z)), c, look, half, flips, world, SETS.size(),
			STONES if n is MultiMeshInstance3D else [])
	for id in s.still.keys():
		if not alive.has(id):
			_drop(s.still[id])
			s.still.erase(id)
	if not s.still.is_empty():
		var id: int = s.still.keys()[s.age % s.still.size()]
		var now := _collect(instance_from_id(id))
		if not _same(now.parts, s.still[id].parts):
			_drop(s.still[id])
			s.still.erase(id)
			s.was = []
	if s.back_quad == null:
		s.back_quad = QuadMesh.new()
		s.back_mat = StandardMaterial3D.new()
		s.back_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		s.back_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	s.back_quad.size = Vector2(half.x, half.y) * 2.0
	var bc = t._mirror_mat.get_shader_parameter("back")
	if bc != null:
		s.back_mat.albedo_color = Color(bc.x, bc.y, bc.z).linear_to_srgb()
	for i in SETS.size():
		if s.backs.size() <= i:
			var r := RenderingServer.instance_create2(s.back_quad.get_rid(), world)
			RenderingServer.instance_geometry_set_material_override(r, s.back_mat.get_rid())
			s.backs.append(r)
		RenderingServer.instance_set_transform(s.backs[i], flips[i] * g * Transform3D(Basis.IDENTITY, Vector3(0, 0, -half.z)))
		RenderingServer.instance_set_visible(s.backs[i], not (3 in SETS[i] or 4 in SETS[i]) and c.z > -half.z)

func _same(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if a[i][0] != b[i][0] or a[i][1] != b[i][1] or a[i][2] != b[i][2]:
			return false
	return true

func _collect(f: Node3D) -> Copy:
	var c := Copy.new()
	var box := AABB()
	var inv := f.global_transform.affine_inverse()
	var todo: Array = [f]
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		if n is Node3D and not n.visible:
			continue
		if n is MultiMeshInstance3D and n.multimesh:
			c.parts.append([n, n.multimesh, [n.material_override]])
			box = n.custom_aabb
		if n is MeshInstance3D and n.mesh:
			var mats := [n.material_override]
			for i in n.mesh.get_surface_count():
				mats.append(n.get_surface_override_material(i))
			c.parts.append([n, n.mesh, mats])
			var b: AABB = (inv * n.global_transform) * n.mesh.get_aabb()
			box = b if c.parts.size() == 1 else box.merge(b)
		todo.append_array(n.get_children())
	c.mid = box.get_center()
	c.radius = box.size.length() * 0.55
	return c

func _instances(c: Copy, world: RID) -> Array:
	var out := []
	for p in c.parts:
		var r := RenderingServer.instance_create2(p[1].get_rid(), world)
		RenderingServer.instance_geometry_set_cast_shadows_setting(r, RenderingServer.SHADOW_CASTING_SETTING_OFF)
		if p[1] is MultiMesh:
			RenderingServer.instance_set_custom_aabb(r, p[0].custom_aabb)
		if p[2][0]:
			RenderingServer.instance_geometry_set_material_override(r, p[2][0].get_rid())
		for i in range(1, p[2].size()):
			if p[2][i]:
				RenderingServer.instance_set_surface_override_material(r, i - 1, p[2][i].get_rid())
		out.append(r)
		live += 1
	return out
