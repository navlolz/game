class_name FishMirror
extends Node
## The real fish in the tank reflections. For the tanks nearest the viewer every fish model is drawn a second
## time, mirrored behind the glass it reflects in, into a see-through picture of its own. The reflection rays
## (tank_rays.gdshader) look their fish up in there: same meshes, same materials, so every fin beat, mouth
## and marking is in the mirror too. Tanks further off keep the simple shapes.

const MAX_FISH := 32
const SETS := [[0], [1], [2], [3], [4], [0, 2], [1, 2]]      # panes: left, right, surface, back, front; then the corners
const EXTRA := 0.03                                         # ripples bend the rays a little

class Slot:
	var vp: SubViewport
	var cam: Camera3D
	var sun: DirectionalLight3D
	var env: Environment
	var busy := false              # has a tank (one that was sold counts as null, so ask this instead)
	var tank = null
	var fish := {}                 # instance id of the fish -> Copy (a fish that is gone can still be looked up)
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
	s.sun = DirectionalLight3D.new()          # the lamp in the hood
	s.sun.rotation_degrees = Vector3(-78, 12, 0)
	s.sun.shadow_enabled = false
	s.vp.add_child(s.sun)
	add_child(s.vp)
	s.cam.make_current()
	return s

func _let_go(s: Slot) -> void:
	for c in s.fish.values():
		_drop(c)
	s.fish.clear()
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
			if not is_instance_valid(t) or t._mirror == null or t._mirror_k <= 0.0 or t.fish_nodes.is_empty():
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
	s.sun.light_energy = 1.0 if on else 0.0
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
	var balls := PackedVector4Array()
	for f in t.fish_nodes:
		if balls.size() >= MAX_FISH:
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
		balls.append(Vector4(at.x, at.y, at.z, r))
		for i in SETS.size():
			var v := flipped(at, half, SETS[i])
			var see := (v - c).dot(look) > -r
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
	var m: ShaderMaterial = t._mirror_mat
	m.set_shader_parameter("fish_n", balls.size())
	if not balls.is_empty():
		m.set_shader_parameter("ball", balls)
	m.set_shader_parameter("to_clip", s.cam.get_camera_projection() * Projection(eye.affine_inverse() * g))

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
		if p[2][0]:
			RenderingServer.instance_geometry_set_material_override(r, p[2][0].get_rid())
		for i in range(1, p[2].size()):
			if p[2][i]:
				RenderingServer.instance_set_surface_override_material(r, i - 1, p[2][i].get_rid())
		out.append(r)
		live += 1
	return out
