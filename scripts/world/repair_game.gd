extends Node3D
## Repairing something a customer brought in, on the workbench. Take it apart (screws spin out first), pick up each part
## and scrub the gunk off with the brush until it gleams, swap what is broken for a new one, put it back together and
## switch it on. No clock: leave whenever you like, finished parts stay finished.
## Lives under the job bench, so positions are in the bench's space.

const FOV := 38.0
const SPOT := Vector3(-0.2, JobBench.TOP + 0.007, -0.06)          # where the thing stands
const SLOTS := [Vector3(0.09, 0, -0.15), Vector3(0.33, 0, -0.15), Vector3(0.09, 0, 0.13), Vector3(0.33, 0, 0.13), Vector3(0.52, 0, 0.0)]
const ENOUGH := 0.84            # so clean that the last specks go by themselves

var main
var job := {}
var gear := {}
var parts := []                 # {d, node, mat, map, on, done, broken, screws, r, lay}
var hold_at := Vector3(0.08, JobBench.TOP + 0.4, 0.1)      # where your hands are
var big := false                # an aquarium that takes up the whole bench
var root: Node3D                # the thing being put together
var cam: Camera3D
var overlay: Control
var held = null
var hover = null
var brush: Node3D
var suds: CPUParticles3D
var bits                        # flakes of gunk and drops of water (repair_bits.gd)
var _hair: ShaderMaterial       # the bristles
var _small: Node3D              # the two brushes: one for parts you hold in your hand,
var _large: Node3D              # and one for the panes of a big aquarium
var _drag := Vector2.ZERO
var _tilt := Vector3(0, 0, 1)
var _drip := 0.0
var _idle := 0.0                # seconds since anything came off
var _over := false
var gunk := 0.0                 # how full of dirt the brush is, 0-1
var _lumps := []
var _mud := Color(0.24, 0.2, 0.12)
var finished := false
var ready_to_work := false
var moving := 0                 # parts in the air
var running := -1.0             # seconds since it went on the test aquarium
var power := false
var _on := 0.0                  # seconds since the power went on
var scrubbing := false
var spraying := false
var bottle: SprayBottle
var water: SprayWater
var _nozzle := Vector3.INF
var pack: RepairPack            # boxing it up, once it works
var _before := []               # what was here before the test aquarium came
var turning := false
var spin := Vector2.ZERO
var zoom := 1.0
var _basis := Basis.IDENTITY
var _mouse := Vector2.ZERO
var _last := Vector2.ZERO
var _at := Vector3.INF          # where the brush touches, in the held part's space
var _cam_at := Vector3.ZERO
var _cam_look := Vector3.ZERO
var _rub_t := 0.0
var _stroke := 0.0
var _note := 0
var _chimed := 0.0
var _press := 0.0
var _flash := 0.0
var _dish: Node3D
var _clamps := []
var _flakes := 0.0
var _spun := 0
var _hum: AudioStreamPlayer
static var _star: ArrayMesh

func setup(p_main, j: Dictionary) -> void:
	main = p_main
	job = j
	gear = RepairBuild.of(j)
	big = RepairBuild.big(j)
	if big:
		hold_at = Vector3(0.16, JobBench.TOP + 0.52, 0.34)
	_mat()
	root = Node3D.new()
	root.position = SPOT + (Vector3(0, 0, -0.1) if big else Vector3.ZERO)
	add_child(root)
	_lamp()
	_make_brush()
	bottle = SprayBottle.new()
	add_child(bottle)
	water = SprayWater.new()
	water.game = self
	add_child(water)
	_make_camera()
	_make_panel()
	_make_parts()

# ------------------------------------------------------------------ building the scene
## A green cutting mat to work on, and a little steel dish for the screws.
func _mat() -> void:
	var g := Pen.new()
	g.box(Vector3(1.12, 0.006, 0.62), Vector3(0.12, JobBench.TOP + 0.003, 0.0), Color.WHITE, 0.002)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/cutting_mat.gdshader")
	g.commit(self, m)
	_dish = Node3D.new()
	_dish.position = Vector3(-0.36, JobBench.TOP + 0.006, 0.23)
	add_child(_dish)
	var d := Pen.new()
	d.lathe([[0, 0], [0.034, 0], [0.042, 0.012], [0.0405, 0.0125], [0.033, 0.002], [0, 0.002]], RepairBuild.STEEL, 32)
	d.commit(_dish, RepairBuild.clean_mat())
	_dish.visible = job.gear != "tank"          # no screws in those

## The bench lamp: warm light from the upper left that throws real shadows.
func _lamp() -> void:
	var l := SpotLight3D.new()
	l.light_color = Color(1.0, 0.93, 0.82)
	l.light_energy = 1.0
	l.spot_range = 2.4
	l.spot_angle = 58.0
	l.spot_angle_attenuation = 1.4
	l.spot_attenuation = 0.7
	l.shadow_enabled = true
	l.shadow_bias = 0.02
	l.shadow_normal_bias = 0.6
	l.shadow_blur = 1.6
	add_child(l)
	l.look_at_from_position(to_global(Vector3(-0.5, JobBench.TOP + 1.05, 0.6)), to_global(Vector3(0.1, JobBench.TOP + 0.05, -0.02)))
	bits = Node3D.new()
	bits.set_script(preload("res://scripts/world/repair_bits.gd"))
	add_child(bits)
	bits.setup(JobBench.TOP + 0.0063)

func _make_brush() -> void:
	brush = Node3D.new()
	add_child(brush)
	_hair = ShaderMaterial.new()
	_hair.shader = preload("res://shaders/brush.gdshader")
	_small = Node3D.new()
	brush.add_child(_small)
	if big:
		_make_scrubber()
	var g := Pen.new()          # bristles point to -Z, the handle leans back to the lower right
	var hand := Color(0.09, 0.33, 0.45)
	var grip := Color(0.12, 0.12, 0.13, RepairBuild.RUBBER)
	g.box(Vector3(0.0245, 0.0148, 0.0034), Vector3(0, 0, 0.0128), hand, 0.0016)
	g.box(Vector3(0.0215, 0.0118, 0.0022), Vector3(0, 0, 0.0148), hand.lightened(0.06), 0.001)
	g.tube([Vector3(0.004, -0.0025, 0.0148), Vector3(0.012, -0.007, 0.0165), Vector3(0.024, -0.0145, 0.0195), Vector3(0.036, -0.022, 0.0245), Vector3(0.06, -0.04, 0.036), Vector3(0.12, -0.085, 0.066)], [0.0022, 0.0034, 0.003, 0.0027, 0.004, 0.0044], hand, 18)
	g.tube([Vector3(0.066, -0.0445, 0.039), Vector3(0.068, -0.046, 0.04), Vector3(0.102, -0.0715, 0.057), Vector3(0.104, -0.073, 0.058)], [0.004, 0.0048, 0.0048, 0.004], grip, 18)
	for k in range(9):          # ridges to hold on to
		var q := Vector3(0.0705, -0.0479, 0.04125).lerp(Vector3(0.0995, -0.0696, 0.05575), k / 8.0)
		var d := Vector3(0.0290, -0.0217, 0.0145).normalized() * 0.0007
		g.tube([q - d * 1.4, q - d * 0.7, q + d * 0.7, q + d * 1.4], [0.0047, 0.0053, 0.0053, 0.0047], grip.lightened(0.05), 18)
	g.commit(_small, RepairBuild.clean_mat(0.3))
	var hair := Pen.new()          # tufts of bristles, each a few hairs that fan out
	for x in range(9):
		for y in range(5):
			var p := Vector3((x - 4) * 0.0027, (y - 2) * 0.0029, 0.0)
			for k in range(4):
				var o := Vector3(cos(k * 1.57 + x), sin(k * 1.57 + x), 0) * 0.0007
				var tip := p * 1.1 + o * 1.9 + Vector3(0, 0, 0.0006 * ((x * 3 + y * 5 + k) % 3))
				hair.tube([p + o * 0.6 + Vector3(0, 0, 0.0115), p * 1.03 + o + Vector3(0, 0, 0.007), p * 1.06 + o * 1.4 + Vector3(0, 0, 0.0035), tip], [0.00042, 0.0004, 0.00036, 0.0002], Color(0.97, 0.97, 0.95) if x % 3 else Color(0.35, 0.78, 0.95), 4)
	hair.commit(_small, _hair)
	# lumps that hang on the brush once it is full
	for k in range(9):
		var g2 := Pen.new()
		g2.rock(Vector3(0.0022, 0.0015, 0.0017) * randf_range(0.7, 1.2), Vector3.ZERO, Color.WHITE, k * 3.0, 0.7, 8)
		var m := StandardMaterial3D.new()
		m.roughness = 0.3
		var lump := g2.commit(brush, m)
		lump.position = Vector3(randf_range(-0.0125, 0.0125), [-0.0075, 0.0075][k % 2] * randf_range(0.8, 1.05), randf_range(0.002, 0.007))
		lump.scale = Vector3.ONE * 0.001
		_lumps.append(lump)
	brush.visible = false
	suds = _spray(Color(0.95, 0.98, 1.0), Vector3(0, -0.12, 0), 0.0013, 30, 0.6)

## The big one: a scrubbing brush you hold with your whole hand, for the large panes.
func _make_scrubber() -> void:
	_large = Node3D.new()
	brush.add_child(_large)
	var g := Pen.new()
	var c := Color(0.86, 0.42, 0.1)
	var grip := Color(0.12, 0.12, 0.13, RepairBuild.RUBBER)
	g.box(Vector3(0.0275, 0.0145, 0.0022), Vector3(0, 0, 0.0076), c, 0.0008)
	g.box(Vector3(0.0255, 0.0125, 0.0012), Vector3(0, 0, 0.0091), c.lightened(0.08), 0.0005)
	g.tube([Vector3(-0.0112, 0, 0.0088), Vector3(-0.0108, 0, 0.0125), Vector3(-0.0085, 0, 0.0158), Vector3(-0.0045, 0, 0.0172), Vector3(0.0045, 0, 0.0172), Vector3(0.0085, 0, 0.0158), Vector3(0.0108, 0, 0.0125), Vector3(0.0112, 0, 0.0088)], 0.0017, c, 18)
	g.tube([Vector3(-0.0062, 0, 0.0168), Vector3(-0.0045, 0, 0.0172), Vector3(0.0045, 0, 0.0172), Vector3(0.0062, 0, 0.0168)], 0.0021, grip, 18)
	for k in range(7):
		g.tube([Vector3(-0.0044 + k * 0.00147, 0, 0.0172), Vector3(-0.0038 + k * 0.00147, 0, 0.0172)], 0.00228, grip.lightened(0.06), 18)
	g.commit(_large, RepairBuild.clean_mat(0.34))
	var hair := Pen.new()
	for x in range(15):
		for y in range(8):
			var p := Vector3((x - 7) * 0.00182, (y - 3.5) * 0.00178, 0.0)
			for k in range(3):
				var o := Vector3(cos(k * 2.1 + x), sin(k * 2.1 + x), 0) * 0.00038
				hair.tube([p + o * 0.6 + Vector3(0, 0, 0.0068), p * 1.03 + o + Vector3(0, 0, 0.0035), p * 1.07 + o * 1.9 + Vector3(0, 0, 0.0005 * ((x * 3 + y * 5 + k) % 3))], [0.00022, 0.0002, 0.00012], Color(0.96, 0.95, 0.9) if y % 7 else Color(1.0, 0.72, 0.4), 4)
	hair.commit(_large, _hair)

func _spray(col: Color, fall: Vector3, size: float, n: int, clear := 1.0) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.amount = n
	c.lifetime = 0.55 if fall.y < -1.0 else 0.9
	c.local_coords = false
	c.emitting = false
	c.direction = Vector3(0, 0.3, 1)
	c.spread = 70.0
	c.initial_velocity_min = 0.05
	c.initial_velocity_max = 0.22
	c.gravity = fall
	c.scale_amount_min = 0.35
	c.scale_amount_max = 1.2
	var m := SphereMesh.new()
	m.radius = size
	m.height = size * 2.0
	m.radial_segments = 12
	m.rings = 6
	m.material = Mk.mat(col, 0.2) if clear >= 1.0 else Mk.clear_mat(Color(col, clear))
	c.mesh = m
	add_child(c)
	return c

func _make_camera() -> void:
	cam = Camera3D.new()
	cam.fov = FOV
	cam.near = 0.02
	add_child(cam)
	var v := _view()
	_cam_at = v[0]
	_cam_look = v[1]
	cam.look_at_from_position(to_global(_cam_at), to_global(_cam_look))
	cam.make_current()

## Where the camera wants to be: over the whole mat, or close to the part in your hands. The panel covers the left.
func _view() -> Array:
	var vs := get_viewport().get_visible_rect().size
	var aspect := vs.x / maxf(vs.y, 1.0)
	var side := clampf(400.0 / maxf(vs.x, 1.0), 0.0, 0.45)
	var tn := tan(deg_to_rad(FOV * 0.5))
	var look := Vector3(0.08, JobBench.TOP + 0.09, 0.02)
	var dir := Vector3(0, 0.86, 1.0).normalized()
	if big:
		look += Vector3(0.11, 0.09, 0.0)
	var dist := maxf((1.62 if big else 1.02) / (2.0 * tn * aspect * (1.0 - side)), 0.98)
	if pack != null:
		look = pack.position + Vector3(0, pack.size.y * 0.62, 0)
		dir = Vector3(0, 0.72, 1.0).normalized()
		dist = maxf(pack.size.x * 1.35 / (2.0 * tn * aspect * (1.0 - side)), pack.size.y * 2.1 / (2.0 * tn)) + pack.size.z * 0.5
	elif running >= 0.0:
		look = SPOT + Vector3({"hob": 0.04, "tank": 0.04}.get(job.gear, 0.19), 0.12, 0.04)
		dir = Vector3(0, 0.42, 1.0).normalized()
		dist = 0.95 if job.gear in ["hob", "tank"] else 1.05
		if big:
			look.y += 0.1
			dist = 1.75
	elif held != null:
		look = hold_at
		dir = Vector3(0, 0.62, 1.0).normalized()
		dist = maxf(float(held.r) / (tn * 0.7), 0.16) * zoom
	look.x -= side * dist * tn * aspect
	return [look + dir * dist, look]

func _make_parts() -> void:
	var defs := RepairBuild.parts(job.gear, int(job.get("size", 0)))
	for i in range(defs.size()):
		var d: Dictionary = defs[i]
		var broken: bool = job.fault == d.id and not job.fixed
		var n := RepairBuild.part(job.gear, d, broken)
		n.position = d.home
		root.add_child(n)
		var box := n.mesh.get_aabb()
		var p := {"d": d, "node": n, "mat": n.material_override, "map": null, "on": true, "broken": broken, "screws": [], "r": box.size.length() * 0.5,
			"done": job.clean.has(d.id), "i": i}
		if d.has("turn"):
			n.rotation_degrees = d.turn
		p.mat.set_shader_parameter("whole", 0.0001 if p.done else (0.3 if broken else 0.6))
		for q in d.get("screws", []):
			var s := RepairBuild.screw()
			s.position = q
			s.rotation_degrees = d.get("facing", Vector3.ZERO)
			root.add_child(s)
			p.screws.append(s)
		parts.append(p)
	for p in parts:
		if p.d.has("clamps"):
			_clamps = RepairBuild.clamps(body().node)
			p.screws = _clamps.duplicate()
	_refresh()
	for p in parts:          # one a frame: working out the grid of a big part takes a moment
		if not is_inside_tree():
			return
		await get_tree().process_frame
		if finished:
			return
		p.map = _new_map(p)
	ready_to_work = true
	_refresh()

func _new_map(p: Dictionary) -> DirtMap:
	var amount: float = {"green": 0.72, "brown": 0.7, "lime": 0.75, "dust": 0.72}[p.d.dirt]
	if p.broken:            # you can see what is wrong with it
		amount = 0.32
	var m := DirtMap.new(p.node.mesh, 0.0 if p.done else amount, int(job.uid) * 7 + int(p.i), 40 if _is_large(p) else 30)
	if p.done:
		m.wipe_all()
	m.apply(p.mat)
	return m

# ------------------------------------------------------------------ what comes next
## The next part to take off (the body stays), or {} when it is all apart.
func next_off() -> Dictionary:
	for p in parts.slice(0, -1):
		if p.on:
			return p
	return {}

## The next part to put back on.
func next_on() -> Dictionary:
	for i in range(parts.size() - 2, -1, -1):
		if not parts[i].on:
			return parts[i]
	return {}

func body() -> Dictionary:
	return parts[-1]

func all_done() -> bool:
	return parts.all(func(p): return p.done and not p.broken)

func assembled() -> bool:
	return parts.all(func(p): return p.on)

## Everything on, clean and working: nothing left but the switch.
func can_switch() -> bool:
	return ready_to_work and all_done() and assembled() and held == null and moving == 0 and running < 0.0

func cleanliness() -> float:
	var n := 0.0
	for p in parts:
		n += float(job.clean.get(p.d.id, 0.0))
	return n / parts.size()

# ------------------------------------------------------------------ taking apart and putting together
func click(p: Dictionary) -> void:
	if not ready_to_work or held != null or running >= 0.0:
		return
	if p.on and not (p == body() and next_off().is_empty()):
		if all_done():
			return
		_take_off()
	elif not p.done or p.broken:
		pick_up(p)
	elif not p.on and p == next_on():
		_put_on(p)
	elif not p.on:
		_nope(p)

func _take_off() -> void:
	var p := next_off()
	if p.is_empty() or moving > 0:
		return
	if not p.screws.is_empty():
		_unscrew(p)
		return
	p.on = false
	_drop(p, 0.16)
	Sfx.play("fit", -15.0, 1.12)      # it comes loose
	_refresh()

func _lay(p: Dictionary) -> Vector3:
	return p.d.get("lay", Vector3.ZERO)

## Where a part lies on the mat, standing on its lowest point.
func _slot(p: Dictionary) -> Vector3:
	var at: Vector3 = p.d.get("slot", SLOTS[mini(int(p.i), SLOTS.size() - 1)])
	var b: AABB = Transform3D(Basis.from_euler(_lay(p) * PI / 180.0), Vector3.ZERO) * p.node.mesh.get_aabb()
	return Vector3(at.x, JobBench.TOP + 0.0075 - b.position.y, at.z)

func _unscrew(p: Dictionary) -> void:
	var s: Node3D = p.screws.pop_back()
	moving += 1
	if s in _clamps:              # flips open with a snap and stays on the canister
		Sfx.play("clamp", -8.0, randf_range(0.95, 1.05))
		var tc := s.create_tween()
		tc.tween_property(s, "rotation:z", -2.3, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tc.tween_callback(func():
			moving -= 1
			_refresh())
		_refresh()
		return
	Sfx.play("unscrew", -11.0, randf_range(0.96, 1.06))
	var up := s.basis.y
	var tw := s.create_tween()
	tw.tween_property(s, "position", s.position + up * 0.02, 0.36)
	tw.parallel().tween_method(func(a: float): s.basis = Basis(up, a) * Basis.from_euler(p.d.get("facing", Vector3.ZERO) * PI / 180.0), 0.0, TAU * 2.5, 0.36)
	var k := _spun
	_spun += 1
	var to := root.to_local(_dish.to_global(Vector3(sin(k * 2.0) * 0.018, 0.006 + 0.002 * k, cos(k * 2.0) * 0.018)))
	var from := s.position + up * 0.02
	tw.tween_method(func(t: float): s.position = from.lerp(to, t) + Vector3(0, 0.1 * sin(t * PI), 0), 0.0, 1.0, 0.26)
	tw.parallel().tween_property(s, "rotation", Vector3(1.4, k * 1.7, 0.3), 0.26)
	tw.tween_callback(func():
		Sfx.play("screw_drop", -15.0, 0.95 + 0.07 * (k % 3))
		moving -= 1
		_refresh())
	s.set_meta("part", p.i)
	_refresh()

func _put_on(p: Dictionary) -> void:
	p.on = true
	p["loose"] = true            # still on its way
	moving += 1
	_fly(p.node, _home(p), 0.12, 0.42, func():
		p.erase("loose")
		moving -= 1
		Sfx.play("fit", -8.0, randf_range(0.94, 1.03))
		_screws_back(p)
		_refresh())
	_refresh()

func _screws_back(p: Dictionary) -> void:
	if p.d.has("clamps"):
		for k in range(_clamps.size()):
			var c: Node3D = _clamps[k]
			p.screws.append(c)
			moving += 1
			var tc := c.create_tween()
			tc.tween_interval(0.12 + 0.22 * k)
			tc.tween_property(c, "rotation:z", 0.0, 0.16).set_ease(Tween.EASE_IN)
			tc.tween_callback(func():
				Sfx.play("clamp", -7.0, randf_range(0.88, 0.95))
				moving -= 1
				_refresh())
		return
	var want: Array = p.d.get("screws", [])
	var mine := root.get_children().filter(func(n): return n.has_meta("part") and int(n.get_meta("part")) == int(p.i) and not n in p.screws)
	for k in range(mini(mine.size(), want.size() - p.screws.size())):
		var s: Node3D = mine[k]
		p.screws.append(s)
		var to: Vector3 = want[k]
		var turn := Basis.from_euler(p.d.get("facing", Vector3.ZERO) * PI / 180.0)
		var from := s.position
		moving += 1
		var tw := s.create_tween()
		tw.tween_interval(0.2 * k)
		tw.tween_method(func(t: float):
			s.position = from.lerp(to + turn.y * 0.02, t) + Vector3(0, 0.08 * sin(t * PI), 0)
			s.basis = s.basis.orthonormalized().slerp(turn, t), 0.0, 1.0, 0.2)
		tw.tween_callback(func(): Sfx.play("screw_in", -12.0, randf_range(0.96, 1.04)))
		tw.tween_method(func(t: float):
			s.position = to + turn.y * 0.02 * (1.0 - t)
			s.basis = Basis(turn.y, -t * TAU * 2.0) * turn, 0.0, 1.0, 0.3)
		tw.tween_callback(func():
			moving -= 1
			_spun = maxi(0, _spun - 1)
			_refresh())

## Where it sits when it is on. The canister's impeller sits in the pump head, also while that lies upside down on the mat.
func _home(p: Dictionary) -> Transform3D:
	var at := Transform3D(Basis.from_euler(p.d.get("turn", Vector3.ZERO) * PI / 180.0), p.d.home)
	if p.d.has("in"):
		for q in parts:
			if q.d.id == p.d["in"]:
				return q.node.transform * Transform3D(Basis.IDENTITY, q.d.home).affine_inverse() * at
	return at

## Carries a part in an arc to a place (in the thing's own space).
func _fly(n: Node3D, to: Transform3D, high: float, secs: float, then := Callable()) -> void:
	if n.has_meta("tw") and n.get_meta("tw") is Tween and n.get_meta("tw").is_valid():
		n.get_meta("tw").kill()
	var from := n.transform.orthonormalized()
	var tw := n.create_tween()
	n.set_meta("tw", tw)
	tw.tween_method(func(t: float):
		var e := smoothstep(0.0, 1.0, t)
		n.transform = Transform3D(from.basis.slerp(to.basis, e), from.origin.lerp(to.origin, e) + Vector3(0, high * sin(e * PI), 0)), 0.0, 1.0, secs)
	tw.tween_callback(func():
		n.transform = to
		if then.is_valid():
			then.call()
		else:
			Sfx.play("place", -10.0, 1.1))

## Carried to its place on the mat and let go just above it: it falls, bounces, and rocks until it lies still.
func _drop(p: Dictionary, high: float) -> void:
	var n: Node3D = p.node
	var flat := Basis.from_euler(_lay(p) * PI / 180.0)
	var down := root.to_local(to_global(_slot(p)))
	var heavy := clampf(float(p.r) / 0.12, 0.35, 1.6)
	_fly(n, Transform3D(flat, down + Vector3(0, 0.035, 0)), high, 0.42, func(): _settle(n, flat, down, heavy))

## What a part sounds like when it touches the bench.
func _knock(n: Node3D, heavy: float, soft := 0.0) -> void:
	var id := ""
	for p in parts:
		if p.node == n:
			id = p.d.id
	var pitch := clampf(1.22 - 0.28 * heavy, 0.7, 1.2) * randf_range(0.96, 1.04)
	if id == "media":
		Sfx.play("squelch", -20.0 - soft, pitch)
	elif (id == "body" and job.gear in ["tank", "heater"]) or id == "ornament":
		Sfx.play("glass", -13.0 + 3.0 * heavy - soft, pitch)
	else:
		Sfx.play("plastic", -17.0 + 4.0 * heavy - soft, pitch)

func _settle(n: Node3D, flat: Basis, down: Vector3, heavy: float) -> void:
	var fall := sqrt(2.0 * 0.035 / 6.0)          # seconds until it touches
	var axis := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	var big := 0.075 / heavy
	var box: AABB = Transform3D(flat, Vector3.ZERO) * n.mesh.get_aabb()
	var half := (absf(axis.z) * box.size.x + absf(axis.x) * box.size.z) * 0.5
	var hit := [0]
	var tw := n.create_tween()
	n.set_meta("tw", tw)
	tw.tween_method(func(t: float):
		var h := 0.0
		var a := 0.0
		if t < fall:
			h = 0.035 - 3.0 * t * t
		else:
			if hit[0] == 0:
				hit[0] = 1
				_knock(n, heavy)
			var u := t - fall
			var hop := fall * 0.56              # one small bounce
			if u < hop:
				h = 3.0 * u * (hop - u)
			elif hit[0] == 1:                    # and down again, softer
				hit[0] = 2
				_knock(n, heavy, 9.0)
			a = big * exp(-u * 9.0) * sin(u * 34.0)
		n.transform = Transform3D(Basis(axis, a) * flat, down + Vector3(0, h + absf(sin(a)) * half, 0)), 0.0, fall + 0.6, fall + 0.6)
	tw.tween_callback(func(): n.transform = Transform3D(flat, down))

## Not this one yet: it shakes its head.
func _nope(p: Dictionary) -> void:
	Sfx.play("error", -18.0, 1.2)
	var n: Node3D = p.node
	var at := n.position
	var tw := n.create_tween()
	for k in range(4):
		tw.tween_property(n, "position:x", at.x + [0.008, -0.008, 0.005, 0.0][k], 0.05)
	_say("The %s goes on first" % String(next_on().d.name).to_lower())

# ------------------------------------------------------------------ in your hands
func pick_up(p: Dictionary) -> void:
	if held != null or p.map == null:
		return
	held = p
	zoom = 1.0
	spin = Vector2.ZERO
	_at = Vector3.INF
	_idle = 0.0
	_over = p.map.cleaned() > 0.5
	_note = 0
	_chimed = p.map.cleaned()
	# turned a little, so you see its shape
	_basis = Basis.from_euler(Vector3(0.35, -0.45, 0.0)) * Basis.from_euler(_lay(p) * PI / 180.0 * (0.0 if p.d.id in ["media", "tube"] else 1.0))
	if p.node.has_meta("tw") and p.node.get_meta("tw") is Tween and p.node.get_meta("tw").is_valid():
		p.node.get_meta("tw").kill()
	Sfx.play("plastic", -21.0, 1.2)
	_refresh()

func put_down(quiet := false) -> void:
	if held == null:
		return
	var p: Dictionary = held
	held = null
	scrubbing = false
	spraying = false
	if p.has("rinse") and not p.done:      # a few suds dry off by themselves
		p.done = true
		p.map.wipe_all()
	brush.visible = false
	bottle.visible = false
	bottle.work(1.0, false, 0.0)
	_nozzle = Vector3.INF
	get_parent().bottle.visible = true
	suds.emitting = false
	if p.on:
		_fly(p.node, _home(p), 0.05, 0.4)
	else:
		_drop(p, 0.05)
	if all_done():
		bits.sweep()
	_refresh()

## Clean enough for you: it stays the way it is.
func good_enough() -> void:
	if held == null or held.broken or held.done:
		return
	if held.has("rinse"):
		put_down()
		return
	held.done = true
	job.clean[held.d.id] = held.map.cleaned()
	put_down()

## The part came with the truck while you sit here: you can use it at once.
var _parts_now := ""
var _parts_t := 0.0
var _came := false

func _parts_state() -> String:
	var id := spare()
	return "%d|%s" % [main.jobs.stock(id), main.jobs.coming_at(id)] if id != "" else ""

func _watch_parts(delta: float) -> void:
	_parts_t -= delta
	if _parts_t > 0.0 or held == null or not held.broken:
		return
	_parts_t = 0.25
	if _parts_state() == _parts_now:
		return
	if main.jobs.stock(spare()) > 0 and int(_parts_now) < 1:
		_came = true
		Sfx.play("achievement", -13.0, 1.1)
	_refresh()

func spare() -> String:
	for f in gear.faults:
		if f[0] == job.fault:
			return f[2]
	return ""

## The broken part drops into the bin and a new one takes its place.
func swap() -> bool:
	if held == null or not held.broken or not main.jobs.use_spare(job):
		return false
	var p: Dictionary = held
	var old: MeshInstance3D = p.node
	var drop := old.create_tween()
	drop.tween_property(old, "position", old.position + Vector3(0.5, -0.5, 0.1), 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	drop.parallel().tween_property(old, "rotation", old.rotation + Vector3(2.0, 1.0, 3.0), 0.45)
	drop.tween_callback(old.queue_free)
	create_tween().tween_callback(func(): Sfx.play("plastic", -15.0, 0.8)).set_delay(0.42)      # into the bin
	p.broken = false
	p.done = true
	job.clean[p.d.id] = 1.0
	p.node = RepairBuild.part(job.gear, p.d, false)
	p.mat = p.node.material_override
	root.add_child(p.node)
	p.node.position = root.to_local(to_global(hold_at)) + Vector3(0, 0.3, 0)
	p.map = _new_map(p)
	_shine(p)
	_refresh()
	_later(0.9, p)
	return true

func _later(secs: float, p: Dictionary) -> void:
	var tw := create_tween()
	tw.tween_interval(secs)
	tw.tween_callback(func():
		if held == p:
			put_down(true))

## The gunk is off, what is left is soap.
func _scrubbed_off(p: Dictionary) -> void:
	job.clean[p.d.id] = 1.0
	p.map.scrubbed()
	p["rinse"] = maxf(p.map.soap, 1.0)
	if p.map.suds.size() < 12:
		_spotless(p)
		return
	Sfx.play("click", -16.0, 1.5)
	_refresh()

## The spray soaks gunk, or takes suds with it.
func _sprayed(n: Vector2i) -> void:
	var p: Dictionary = held
	if n.x + n.y > 0:
		_idle = 0.0
	if p.has("rinse") and p.map.soap < float(p.rinse) * 0.14:
		_spotless(p)
	elif n.x > 0 and not p.has("sprayed"):
		p["sprayed"] = true
		_hint()
	if Engine.get_process_frames() % 6 == 0:
		_update_meter()

## Spotless: a gleam runs over it and it goes back on the mat.
func _spotless(p: Dictionary) -> void:
	p.done = true
	p.map.wipe_all()
	job.clean[p.d.id] = 1.0
	scrubbing = false
	spraying = false
	_shine(p)
	Sfx.play("achievement", -9.0, 1.0 + 0.05 * p.i)
	_say(["Spotless!", "Good as new!", "Look at that shine!", "Sparkling!"].pick_random())
	_refresh()
	_later(1.0, p)

func _shine(p: Dictionary) -> void:
	var m: ShaderMaterial = p.mat
	var tw: Tween = p.node.create_tween()
	tw.tween_method(func(t: float): m.set_shader_parameter("gleam", t), -0.2, 1.2, 0.7)
	tw.tween_callback(func(): m.set_shader_parameter("gleam", -1.0))
	for k in range(8):
		var b: AABB = p.node.mesh.get_aabb()
		_sparkle(hold_at + (cam.basis * Vector3(randf_range(-1, 1), randf_range(-1, 1), 0.3)) * b.size.length() * 0.35, float(p.r) * randf_range(0.12, 0.3))

# ------------------------------------------------------------------ input
func _unhandled_input(event: InputEvent) -> void:
	if finished:
		return
	if pack != null and event is InputEventMouse:
		pack.mouse(event)
		return
	if event is InputEventKey and event.keycode == KEY_SPACE:
		if not event.echo:
			spraying = event.pressed and held != null and not held.done and not held.broken
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		var rel: Vector2 = event.position - _mouse
		_mouse = event.position
		if held != null and turning:
			_turn(rel)
		elif held != null and scrubbing:
			_scrub_to(event.position)
	elif event is InputEventMouseButton:
		_mouse = event.position
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if held != null and event.pressed:
				zoom = clampf(zoom * (0.9 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.11), 0.45, 1.5)
			get_viewport().set_input_as_handled()
			return
		if event.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			turning = event.pressed and held != null
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if held == null:
				if event.pressed:
					var p := _under(event.position)
					if not p.is_empty():
						click(p)
			elif event.pressed:
				_last = event.position       # only ever scrubs, also when it starts beside the part
				spin = Vector2.ZERO
				if held.has("rinse"):            # only the bottle is left to use: the left button works it too
					spraying = not held.done
				else:
					scrubbing = not held.done and not held.broken
			else:
				scrubbing = false
				if held.has("rinse"):
					spraying = Input.is_key_pressed(KEY_SPACE)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_E:
				if held != null:
					put_down()
				else:
					_act()
			KEY_F:
				_flash = 1.0
			_:
				return
		get_viewport().set_input_as_handled()

func _turn(rel: Vector2) -> void:
	spin = rel * 0.35
	_rotate(rel * 0.009)

func _rotate(a: Vector2) -> void:
	_basis = (Basis(cam.basis.y.normalized(), a.x) * Basis(cam.basis.x.normalized(), a.y) * _basis).orthonormalized()

## Which part is under the mouse; screws count as the part they hold.
func _under(mp: Vector2) -> Dictionary:
	var best := {}
	var near := INF
	for p in parts:
		if p.map == null:
			continue
		var h := _ray(p, mp)
		if h == Vector3.INF:
			continue
		var d: float = p.node.to_global(h).distance_to(cam.global_position)
		if d < near:
			near = d
			best = p
	return best

func _ray(p: Dictionary, mp: Vector2) -> Vector3:
	var inv: Transform3D = p.node.global_transform.affine_inverse()
	return p.map.hit(inv * cam.project_ray_origin(mp), inv.basis * cam.project_ray_normal(mp))

func brush_size(p: Dictionary) -> float:
	if _is_large(p):
		return float(p.r) * 0.17
	return clampf(float(p.r) * 0.29, 0.0075, 0.053)

func _is_large(p: Dictionary) -> bool:
	return big and float(p.r) > 0.3 and p.d.id != "lamp"

## Scrubs along the way from the last place to this one.
func _scrub_to(mp: Vector2) -> void:
	var p: Dictionary = held
	var way := mp - _last
	if way.length() < 3.0 or p.done or p.has("rinse"):
		return
	var n := clampi(int(way.length() / 16.0), 1, 12)
	var took := 0.0
	var touched := false
	var hard: float = {"green": 0.5, "brown": 0.42, "lime": 0.3, "dust": 0.5}[p.d.dirt]
	for k in range(1, n + 1):
		var h := _ray(p, _last + way * (float(k) / n))
		if h == Vector3.INF:
			continue
		_at = h
		touched = true
		took += p.map.scrub(h, brush_size(p), hard * clampf(way.length() / n / 16.0, 0.35, 1.0))
	_stroke += way.length()
	_drag = _drag.lerp(-Vector2(way.x, -way.y) / 30.0, 0.35).limit_length(1.0)
	_last = mp
	if not touched:
		return
	_rub += way.length()
	_grip = lerpf(_grip, 1.0 if took > 0.3 else 0.0, 0.25)
	if _rub_t <= 0.0 and p.d.id == "media":
		_rub_t = randf_range(0.45, 0.8)
		Sfx.play("squelch", -19.0, randf_range(0.9, 1.15))
	suds.emitting = took > 0.2
	var out := (global_transform.basis.inverse() * cam.global_basis.z).normalized()
	var here := to_local(p.node.to_global(_at))
	var sweep_dir := (cam.basis * Vector3(way.x, -way.y, 0)).normalized()
	var dirt: Array = RepairBuild.DIRT[p.d.dirt]
	_flakes += took * (0.35 if p.d.dirt == "green" else 0.55)
	gunk = minf(1.0, gunk + took * 0.0035)
	_mud = _mud.lerp(dirt[0].lerp(dirt[1], 0.45), minf(took * 0.05, 1.0))
	while _flakes >= 1.0:
		_flakes -= 1.0
		var col: Color = dirt[0].lerp(dirt[1], randf()) * randf_range(0.8, 1.15)
		bits.chip(here + out * 0.004, sweep_dir * randf_range(0.1, 0.5) + out * randf_range(0.05, 0.3) + Vector3(0, randf_range(0.0, 0.35), 0), float(p.map.cell) * randf_range(0.25, 0.6), Color(col, 1.0))
	if took > 0.2 and randf() < 0.3:
		bits.drop(here + out * 0.006, sweep_dir * 0.3 + out * 0.15, randf_range(0.0012, 0.0024), Color(_mud, 0.55))
	var c: float = p.map.cleaned()
	if c - _chimed > 0.055:          # a note higher for every bit that comes clean
		_chimed = c
		_note += 1
		Sfx.play("click", -21.0, 0.85 + _note * 0.06)
	_idle = 0.0 if took > 0.3 else _idle
	if (c > 0.5) != _over:
		_over = c > 0.5
		_hint()
	if c >= ENOUGH:
		_scrubbed_off(p)
	_update_meter()

# ------------------------------------------------------------------ every frame
func _process(delta: float) -> void:
	if finished:
		return
	_rub_t -= delta
	_watch_parts(delta)
	_brush_sound(delta)
	var v := _view()
	var k := 1.0 - exp(-delta * 7.0)
	_cam_at = _cam_at.lerp(v[0], k)
	_cam_look = _cam_look.lerp(v[1], k)
	cam.look_at_from_position(to_global(_cam_at), to_global(_cam_look))
	_flash = move_toward(_flash, 0.0, delta * 0.7)
	for p in parts:
		if p.map != null:
			p.map.process(delta)
			p.mat.set_shader_parameter("flash", _flash if held == null or held == p else 0.0)
	for p in parts:
		if p.d.has("in") and p.on and not p.has("loose"):
			p.node.transform = _home(p)
	if held != null:
		_hold(delta)
	elif ready_to_work and running < 0.0:
		_point_at()
	if running >= 0.0:
		_run(delta)

## The bristles: one long recording that gets louder and a touch higher the faster you scrub, and stops when you do.
## Crust and dust rasp; slime and algae are wet and soft; a clean spot is only a whisper.
var _rub := 0.0
var _rub_v := 0.0
var _grip := 0.0
var _strokes := {}
func _brush_sound(delta: float) -> void:
	_rub_v = lerpf(_rub_v, _rub / maxf(delta, 0.004), 1.0 - exp(-delta * 15.0))
	_rub = 0.0
	if _strokes.is_empty():
		for n in ["brush_wet", "brush_dry"]:
			var a := AudioStreamPlayer.new()
			a.bus = "SFX"
			a.stream = Sfx.sounds.get(n)
			a.volume_db = -80.0
			add_child(a)
			a.play()
			_strokes[n] = a
	var loud := pow(clampf(_rub_v / 1500.0, 0.0, 1.0), 0.8) * (0.55 + 0.45 * _grip) if _rub_v > 8.0 else 0.0
	var dry := 0.0
	if held != null and held.d.dirt in ["lime", "dust"]:
		dry = 0.25 + 0.6 * _grip
	for n in _strokes:
		var a: AudioStreamPlayer = _strokes[n]
		var v: float = loud * (sqrt(dry) if n == "brush_dry" else sqrt(1.0 - dry)) * 0.36
		a.volume_db = linear_to_db(maxf(v, 0.0001))
		a.pitch_scale = (0.8 if big and held != null and float(held.r) > 0.2 else 1.0) * (0.9 + 0.2 * clampf(_rub_v / 2500.0, 0.0, 1.0))

func _hold(delta: float) -> void:
	var p: Dictionary = held
	var keys := Vector2(Input.get_axis("move_left", "move_right"), Input.get_axis("move_forward", "move_back"))
	if keys != Vector2.ZERO:
		_rotate(keys * delta * 2.4)
	elif scrubbing:
		spin = Vector2.ZERO
	elif not turning and spin.length() > 0.02:
		_rotate(spin * delta)
		spin *= exp(-delta * 4.0)
	elif turning:
		spin *= exp(-delta * 10.0)
	var n: Node3D = p.node
	var k := 1.0 - exp(-delta * 11.0)
	# looking for the last bits: what is left lights up by itself
	_idle += delta
	if _idle > 1.6 and p.map.cleaned() > 0.45 and not p.has("rinse") and not p.done and not p.broken:
		_idle = 0.4
		_flash = 0.8
	var want := Transform3D(root.basis.inverse() * _basis, root.to_local(to_global(hold_at)))      # it lies still under the brush
	# wet from the brush: it drips from its lowest point
	_drip -= delta
	if _drip <= 0.0 and p.map.foam.size() > 25:
		_drip = randf_range(0.25, 0.8)
		var low := Vector3(0, INF, 0)
		var b: AABB = p.node.mesh.get_aabb()
		for q in range(8):
			var e := to_local(n.to_global(b.get_center() + (b.get_endpoint(q) - b.get_center()) * 0.82))
			if e.y < low.y:
				low = e
		bits.drop(low, Vector3.ZERO, randf_range(0.0014, 0.0022))
	n.transform = Transform3D(n.basis.orthonormalized().slerp(want.basis.orthonormalized(), k), n.position.lerp(want.origin, k))
	p.mat.set_shader_parameter("glow", 0.0)
	_press = move_toward(_press, 1.0 if scrubbing else 0.0, delta * 9.0)
	brush.visible = not p.done and not p.broken and not turning and not p.has("rinse") and (scrubbing or not spraying)
	bottle.visible = not p.done and not p.broken and not turning and (spraying or p.has("rinse"))
	get_parent().bottle.visible = not bottle.visible
	_aim_bottle(delta)
	_small.visible = not _is_large(p)
	if _large != null:
		_large.visible = _is_large(p)
	if not brush.visible:
		suds.emitting = false
		return
	var size := brush_size(p) / 0.0145
	var h := _ray(p, _mouse)
	var at: Vector3
	if h != Vector3.INF:
		at = to_local(n.to_global(h))
	else:          # beside it: the brush hangs in the air at the same distance
		var o := to_local(cam.project_ray_origin(_mouse))
		at = o + (to_local(o_to(_mouse)) - o).normalized() * _cam_at.distance_to(hold_at)
	var jig := sin(_stroke * 0.09) * 0.12 * _press
	# it leans along with the surface, and the bristles trail behind the stroke
	var face := Vector3(0, 0, 1)
	if h != Vector3.INF:
		var h1 := _ray(p, _mouse + Vector2(9, 0))
		var h2 := _ray(p, _mouse + Vector2(0, 9))
		if h1 != Vector3.INF and h2 != Vector3.INF:
			var c: Vector3 = (h2 - h).cross(h1 - h)
			if c.length() > 0.0:
				face = (cam.global_basis.inverse() * (n.global_basis * c)).normalized()
				face = face if face.z > 0.0 else -face
	_tilt = _tilt.lerp(Vector3(0, 0, 1).lerp(face, 0.45).normalized(), 1.0 - exp(-delta * 14.0)).normalized()
	_drag = _drag.lerp(Vector2.ZERO, 1.0 - exp(-delta * 9.0))
	_hair.set_shader_parameter("press", _press)
	_brush_dirt(delta)
	_hair.set_shader_parameter("drag", _drag)
	var lean := Basis(Quaternion(Vector3(0, 0, 1), _tilt))
	brush.basis = (cam.basis * lean * Basis.from_euler(Vector3(0.12, -0.1, jig))).scaled(Vector3.ONE * size)
	brush.position = brush.position.lerp(at + cam.basis.z * (0.02 * (1.0 - _press) - 0.0008) * size, 1.0 - exp(-delta * 30.0))
	suds.position = brush.position
	if not scrubbing:
		suds.emitting = false

## The bottle hovers to the lower right of the place you point at. It takes a moment to follow, like a hand does, but the
## nozzle and the water always go exactly to the mouse.
func _aim_bottle(delta: float) -> void:
	var p: Dictionary = held
	var far := _cam_at.distance_to(hold_at)
	var o := to_local(cam.project_ray_origin(_mouse))
	if gunk <= 0.0:              # the colour of what is on this part
		var dirt: Array = RepairBuild.DIRT[p.d.dirt]
		_mud = dirt[0].lerp(dirt[1], 0.45)
	var h := _ray(p, _mouse)
	var at := to_local(p.node.to_global(h)) if h != Vector3.INF else o + (to_local(o_to(_mouse)) - o).normalized() * far
	var c := (global_basis.inverse() * cam.global_basis).orthonormalized()
	var want := at + c * Vector3(0.15, -0.015, 0.16) * far
	_nozzle = want if _nozzle == Vector3.INF or not bottle.visible else _nozzle.lerp(want, 1.0 - exp(-delta * 13.0))
	var x := (_nozzle - at).normalized()
	var z := x.cross(c.y).normalized()
	bottle.basis = Basis(x, z.cross(x).normalized(), z).scaled(Vector3.ONE * far * 0.95)
	bottle.position = _nozzle + x * 0.004 * bottle.power * far
	var on := spraying and bottle.visible
	var power := bottle.work(delta, on, water.hits / float(SprayWater.RAYS))
	var n := water.step(delta, p, power if on else 0.0, bottle.position, at, float(p.r) * (0.62 if p.has("rinse") else 0.5))
	if on:
		_sprayed(n)

## A full brush stays dirty while you scrub; let go and it rinses itself: muddy water and lumps drop out.
func _brush_dirt(delta: float) -> void:
	if not scrubbing and gunk > 0.0:
		var was := gunk
		gunk = maxf(0.0, gunk - delta * 1.1)
		if was > 0.12 and randf() < delta * 40.0:
			var at := brush.to_global(Vector3(randf_range(-0.01, 0.01), -0.006, 0.003))
			bits.drop(to_local(at), Vector3(randf_range(-0.05, 0.05), 0, 0.03), randf_range(0.0014, 0.003), Color(_mud, 0.7))
			if randf() < 0.4:
				bits.chip(to_local(at), Vector3(randf_range(-0.06, 0.06), 0, 0.04), float(held.map.cell) * 0.5, _mud)
	_hair.set_shader_parameter("gunk", gunk)
	var a := _mud.srgb_to_linear()
	_hair.set_shader_parameter("gunk_a", Vector3(a.r, a.g, a.b) * 0.9)
	_hair.set_shader_parameter("gunk_b", Vector3(a.r, a.g, a.b) * 2.2)
	for k in range(_lumps.size()):
		var full := clampf((gunk - 0.35 - k * 0.06) * 5.0, 0.0, 1.0)
		_lumps[k].visible = full > 0.0
		_lumps[k].scale = Vector3.ONE * maxf(full, 0.01)
		_lumps[k].material_override.albedo_color = _mud.darkened(0.08 * (k % 4))

func o_to(mp: Vector2) -> Vector3:
	return cam.project_ray_origin(mp) + cam.project_ray_normal(mp)

## The part under the mouse lights up and its name shows.
func _point_at() -> void:
	var p := _under(_mouse) if moving == 0 else {}
	if not p.is_empty() and p.on and not (p == body() and next_off().is_empty()):
		p = next_off() if not all_done() else {}
	if p != hover and not (hover == null and p.is_empty()):
		for q in parts:
			q.mat.set_shader_parameter("glow", 1.0 if not p.is_empty() and q == p else 0.0)
		hover = p if not p.is_empty() else null
		_hint()

# ------------------------------------------------------------------ switching it on
func switch_on() -> void:
	if not can_switch():
		return
	running = 0.0
	hover = null
	_before = get_children() + root.get_children()
	for q in parts:
		q.mat.set_shader_parameter("glow", 0.0)
	bits.sweep()
	_hum = AudioStreamPlayer.new()
	_hum.stream = Sfx.sounds.get("run_pump" if job.gear == "pump" else "run_water")
	_hum.bus = "SFX"
	_hum.volume_db = -60.0
	add_child(_hum)
	if job.gear == "tank":
		_power()
	else:
		_dish.visible = false
		_bring_tank()
		var tw := create_tween()
		tw.tween_interval(0.95)
		tw.tween_callback(_into_place)
		tw.tween_interval(0.15 if job.gear in ["canister", "pump"] else 0.75)
		tw.tween_callback(func():
			_cord()
			_hoses()
			if job.gear == "pump":
				_fly(parts[0].node, Transform3D(Basis.IDENTITY, Vector3(0.305, 0.022, 0.0)), 0.14, 0.4))
		tw.tween_interval(0.5)
		tw.tween_callback(_power)
	_refresh()

func can_pack() -> bool:
	return pack == null and not draining and _on >= 1.3

var draining := false

## It works: into a box with it.
func pack_up() -> void:
	if not can_pack():
		return
	var tw := create_tween()
	tw.tween_property(_hum, "volume_db", -60.0, 0.3)
	Sfx.play("switch", -10.0, 0.9)
	if job.gear == "tank":
		_drain()
	else:
		_box_it()

## Nobody carries an aquarium full of water: the lamp goes off, the water runs out, the last drops are wiped away.
func _drain() -> void:
	draining = true
	_light.light_energy = 0.0
	_tube.visible = false
	Sfx.play("siphon", -15.0, 1.0)
	_refresh()
	var s: Vector3 = body().d.size
	var low := 0.012
	var tall: float = s.y - 0.06
	var tw := create_tween()
	tw.tween_method(func(k: float):
		if is_instance_valid(_water):
			_water.scale.y = maxf(k, 0.004)
			_water.position.y = low + tall * 0.5 * maxf(k, 0.004)
			# it swirls and sways while it sinks
			_water.rotation.z = sin(k * 26.0) * 0.012 * k, 1.0, 0.0, 1.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		_water.queue_free()
		_shine(body()))
	tw.tween_interval(0.5)
	tw.tween_callback(func():
		draining = false
		_box_it())

var _water: MeshInstance3D       # in the aquarium that is being tried out
var _light: OmniLight3D
var _tube: MeshInstance3D

func _box_it() -> void:
	for n in root.get_children():            # light and water of an aquarium, the glow of a heater
		if not n in _before:
			n.queue_free()
	for n in get_children():                 # the test aquarium, hoses and cords slide off to the right
		if n is Node3D and not n in _before and not n.is_queued_for_deletion():
			if n is CPUParticles3D:
				n.emitting = false
			var t: Tween = n.create_tween()
			t.tween_property(n, "position:x", n.position.x + 1.6, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			t.tween_callback(n.queue_free)
	if job.gear == "pump":
		_fly(parts[0].node, _home(parts[0]), 0.1, 0.35, func(): pass)
	pack = RepairPack.new()
	var now := parts.map(func(p): return p.node.transform)         # measured with everything in its place
	for p in parts:
		p.node.transform = _home(p)
	pack.size = RepairPack.size_for(root)
	for i in range(parts.size()):
		parts[i].node.transform = now[i]
	add_child(pack)
	pack.setup(self)
	_refresh()

## Things for water are tried in water: a little aquarium is carried over, and whatever has to go in goes in.
## Everything here is in the bench's space, counted from SPOT.
func _bring_tank() -> void:
	var at: Vector3 = {"hob": Vector3(0.02, 0, 0.1625), "canister": Vector3(0.32, 0, 0.0), "pump": Vector3(0.32, 0, 0.0), "heater": Vector3(0.34, 0, 0.02)}[job.gear]
	_tank = Node3D.new()
	add_child(_tank)
	var g := Pen.new()
	var edge := Color(0.55, 0.8, 0.72, 0.34)
	var pane := Color(0.82, 0.95, 0.94, 0.1)
	var t := 0.004
	for z in [-1.0, 1.0]:
		g.box(Vector3(TANK.x, TANK.y, t), Vector3(0, TANK.y * 0.5, z * (TANK.z - t) * 0.5), pane)
		g.box(Vector3(TANK.x, 0.0012, t), Vector3(0, TANK.y, z * (TANK.z - t) * 0.5), edge)
	for x in [-1.0, 1.0]:
		g.box(Vector3(t, TANK.y, TANK.z - t * 2.0), Vector3(x * (TANK.x - t) * 0.5, TANK.y * 0.5, 0), pane)
		g.box(Vector3(t, 0.0012, TANK.z), Vector3(x * (TANK.x - t) * 0.5, TANK.y, 0), edge)
		for z in [-1.0, 1.0]:          # beads of silicone in the corners
			g.box(Vector3(t, TANK.y - 0.002, t), Vector3(x * (TANK.x - t * 2.6) * 0.5, TANK.y * 0.5, z * (TANK.z - t * 2.6) * 0.5), Color(0.9, 0.95, 0.95, 0.3))
	g.box(Vector3(TANK.x, t, TANK.z), Vector3(0, t * 0.5, 0), edge)
	var gm := StandardMaterial3D.new()
	gm.vertex_color_use_as_albedo = true
	gm.vertex_color_is_srgb = true
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.roughness = 0.05
	gm.metallic_specular = 0.9
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	gm.render_priority = 2
	g.commit(_tank, gm).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var body_m := Mk.clear_mat(Color(0.36, 0.66, 0.76, 0.2))
	Mk.box(_tank, Vector3(TANK.x - 0.01, LEVEL - 0.005, TANK.z - 0.01), body_m, Vector3(0, LEVEL * 0.5 + 0.003, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var top := PlaneMesh.new()
	top.size = Vector2(TANK.x - 0.01, TANK.z - 0.01)
	top.subdivide_width = 40
	top.subdivide_depth = 28
	var tm := ShaderMaterial.new()
	tm.shader = preload("res://shaders/test_water.gdshader")
	tm.render_priority = 1
	_tank.set_meta("top", tm)
	Mk._mi(top, tm, Vector3(0, LEVEL + 0.001, 0), _tank).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# carried over from the right and set down
	var tw := create_tween()
	tw.tween_method(func(q: float):
		var e := smoothstep(0.0, 1.0, q)
		_tank.position = SPOT + at + Vector3(0.75 * (1.0 - e), 0.16 * sin(e * PI) + 0.05 * (1.0 - e), 0), 0.0, 1.0, 0.75)
	tw.tween_callback(func():
		Sfx.play("glass", -8.0, 0.8)
		Sfx.play("water_in", -22.0, 0.85)
		tm.set_shader_parameter("slosh", 1.0))
	tw.tween_method(func(q: float): tm.set_shader_parameter("slosh", q), 1.0, 0.0, 1.6)

## Hangs the filter on the rim, or lowers the heater into the water.
func _into_place() -> void:
	var from := root.transform
	var to := Transform3D(Basis.IDENTITY, SPOT)
	var hop := 0.05
	if job.gear == "hob":
		to.origin += Vector3(0, 0.046, 0)
	elif job.gear == "heater":      # leaning against the back glass, held by its suction cups, the dial above the water
		to = Transform3D(Basis(Vector3(0, 0, 1), -0.61), SPOT + Vector3(0.335, 0.078, -0.036))
		hop = 0.26
	else:
		return
	_stand = to.origin
	var tw := create_tween()
	tw.tween_method(func(q: float):
		var e := smoothstep(0.0, 1.0, q)
		root.transform = Transform3D(from.basis.slerp(to.basis, e), from.origin.lerp(to.origin, e) + Vector3(0, hop * sin(e * PI), 0)), 0.0, 1.0, 0.6)
	tw.tween_callback(func():
		root.transform = to
		if job.gear == "heater":
			Sfx.play("water_in", -12.0, 1.05)
			_tank.get_meta("top").set_shader_parameter("slosh", 0.6)
		else:
			Sfx.play("fit", -9.0, 0.9))

func _hoses() -> void:
	var clear := Mk.clear_mat(Color(0.72, 0.9, 0.82, 0.3))
	if job.gear == "canister":
		var dark := RepairBuild.clean_mat()
		var z := -0.06
		# out of the right one, over the rim, to a nozzle just under the water
		var out := [Vector3(0.034, 0.287, -0.03), Vector3(0.036, 0.288, -0.06), Vector3(0.075, 0.283, -0.09), Vector3(0.15, 0.262, z - 0.015), Vector3(0.2, 0.236, z), Vector3(0.207, 0.19, z), Vector3(0.207, 0.15, z)]
		# into the left one, from a strainer near the bottom
		var into := [Vector3(-0.034, 0.287, -0.03), Vector3(-0.034, 0.29, -0.065), Vector3(0.02, 0.305, -0.115), Vector3(0.2, 0.295, z - 0.05), Vector3(0.38, 0.25, z - 0.004), Vector3(0.425, 0.2, z), Vector3(0.428, 0.12, z), Vector3(0.428, 0.09, z)]
		for q in [out, into]:
			var hose := RepairBuild.line(q, 0.0112, clear, Color.WHITE, 18)
			hose.position = SPOT
			add_child(hose)
			var inside := RepairBuild.line(q, 0.0086, Mk.clear_mat(Color(0.5, 0.8, 0.92, 0.35)), Color.WHITE, 14)
			inside.position = SPOT
			add_child(inside)
		var g := Pen.new()
		g.tube([Vector3(0.207, 0.155, z), Vector3(0.207, 0.135, z), Vector3(0.21, 0.126, z + 0.002), Vector3(0.22, 0.123, z + 0.005), Vector3(0.234, 0.123, z + 0.01)], [0.0118, 0.0105, 0.0105, 0.0105, 0.0115], RepairBuild.DARK, 16)
		g.tube([Vector3(0.428, 0.1, z), Vector3(0.428, 0.07, z)], 0.0105, RepairBuild.DARK, 16)
		g.at = Transform3D(Basis.IDENTITY, Vector3(0.428, 0.018, z))
		g.lathe([[0, 0], [0.012, 0.001], [0.0145, 0.006], [0.0145, 0.05], [0.0105, 0.056]], RepairBuild.DARK, 28, 1.0, 14, 0.0026)
		g.commit(self, dark).position = SPOT
	elif job.gear == "pump":
		var air := RepairBuild.line([Vector3(0.079, 0.024, 0), Vector3(0.1, 0.03, 0.0), Vector3(0.125, 0.12, 0.0), Vector3(0.158, 0.212, 0.0), Vector3(0.186, 0.19, 0.0), Vector3(0.2, 0.09, 0.0), Vector3(0.215, 0.038, 0.0), Vector3(0.227, 0.026, 0.0)], 0.0032, RepairBuild.clean_mat(), Color(0.62, 0.74, 0.76, RepairBuild.RUBBER), 10)
		air.position = SPOT
		add_child(air)

## Where the surface is stirred, from the middle of the tank (-1 to 1), and how much.
func _ripple(at: Vector2, how: float) -> void:
	var m: ShaderMaterial = _tank.get_meta("top")
	m.set_shader_parameter("stir_at", at)
	create_tween().tween_method(func(q: float): m.set_shader_parameter("stir", q), 0.0, how, 0.5)

func _cord() -> void:
	var on := RepairBuild.clean_mat()
	var pts: Array
	match job.gear:
		"hob": pts = [Vector3(0.082, 0.085, -0.074), Vector3(0.088, 0.072, -0.096), Vector3(0.12, 0.012, -0.12), Vector3(0.2, 0.0036, -0.1), Vector3(0.34, 0.0036, -0.12), Vector3(0.44, 0.0036, -0.27)]
		"canister": pts = [Vector3(0.0, 0.236, -0.055), Vector3(-0.01, 0.245, -0.09), Vector3(-0.05, 0.1, -0.13), Vector3(-0.1, 0.0036, -0.15), Vector3(-0.14, 0.0036, -0.27)]
		"pump": pts = [Vector3(-0.04, 0.022, -0.045), Vector3(-0.045, 0.018, -0.07), Vector3(-0.07, 0.0036, -0.11), Vector3(-0.12, 0.0036, -0.16), Vector3(-0.13, 0.0036, -0.27)]
		"heater":
			var cap: Vector3 = root.transform * Vector3(-0.166, 0.034, 0) - SPOT
			pts = [cap, cap + Vector3(-0.014, 0.014, -0.01), Vector3(cap.x - 0.03, 0.225, -0.075), Vector3(cap.x - 0.05, 0.12, -0.13), Vector3(cap.x - 0.07, 0.0036, -0.15), Vector3(cap.x - 0.1, 0.0036, -0.27)]
	var n := RepairBuild.line(pts, 0.0034, on)
	n.position = SPOT
	add_child(n)

const TANK := Vector3(0.3, 0.2, 0.2)       # the little test aquarium: 3 gallons
const LEVEL := 0.165                        # how high its water stands
var _tank: Node3D
var _stand := SPOT              # where the thing stands while it runs
func _effects() -> void:
	match job.gear:
		"hob":
			_sheet(Vector3(-0.0325, 0.221, 0.0885), 0.145, 0.221 - LEVEL)
			_ripple(Vector2(-0.35, -0.6), 0.9)
		"canister":
			_ripple(Vector2(-0.6, -0.4), 0.8)
			var jet := _spray(Color(0.9, 0.98, 1.0), Vector3(0, 0.12, 0), 0.0015, 70, 0.6)
			jet.position = SPOT + Vector3(0.235, 0.125, -0.06)
			jet.direction = Vector3(1, 0.05, 0.35)
			jet.spread = 11.0
			jet.initial_velocity_min = 0.14
			jet.initial_velocity_max = 0.26
			jet.damping_min = 0.12
			jet.damping_max = 0.2
			jet.emitting = true
		"pump":
			_ripple(Vector2(0.32, 0.12), 0.8)
			for q in [0.0, 0.012, 0.024, 0.034]:
				var b := _spray(Color(0.95, 0.99, 1.0), Vector3(0, 0.3, 0), 0.0019, 34, 0.75)
				b.position = SPOT + Vector3(0.349 + q, 0.03, 0.012)
				b.direction = Vector3.UP
				b.spread = 16.0
				b.initial_velocity_min = 0.03
				b.initial_velocity_max = 0.07
				b.lifetime = 0.78
				b.emitting = true
		"heater":
			var glow := OmniLight3D.new()
			glow.light_color = Color(1.0, 0.45, 0.15)
			glow.omni_range = 0.3
			glow.light_energy = 0.0
			glow.position = Vector3(0.02, 0.034, 0.05)
			root.add_child(glow)
			create_tween().tween_property(glow, "light_energy", 0.5, 1.4)
			# the wire itself starts to glow, and warm water rises in slow streaks
			var coil := Mk.cyl(root, 0.0086, 0.0086, 0.14, Mk.mat(Color(1.0, 0.35, 0.08), 0.5, 0.0, 2.2), Vector3(0.02, 0.034, 0), 14)
			coil.rotation.z = PI * 0.5
			coil.transparency = 1.0
			coil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			create_tween().tween_property(coil, "transparency", 0.45, 1.4)
			for x in [-0.04, 0.02, 0.08]:
				var w := _spray(Color(0.95, 0.98, 1.0), Vector3(0, 0.05, 0), 0.0009, 14, 0.5)
				w.position = root.transform * Vector3(x, 0.05, 0)
				w.direction = Vector3.UP
				w.spread = 8.0
				w.initial_velocity_min = 0.02
				w.initial_velocity_max = 0.04
				w.lifetime = 1.3
				w.emitting = true
			_ripple(Vector2(0.0, 0.0), 0.25)
		"tank":
			var s: Vector3 = body().d.size
			var water := Mk.box(root, Vector3(s.x - 0.02, s.y - 0.06, s.z - 0.02), Mk.clear_mat(Color(0.35, 0.7, 0.85, 0.2)), Vector3(0, 0.012, 0))
			water.scale.y = 0.02
			_water = water
			water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var tw := create_tween()
			tw.tween_property(water, "scale:y", 1.0, 1.5)
			tw.parallel().tween_property(water, "position:y", 0.012 + (s.y - 0.06) * 0.5, 1.5)
			Sfx.play("water_in", -10.0, 0.7)
			var l := OmniLight3D.new()
			l.light_color = Color(0.95, 0.98, 1.0)
			l.omni_range = maxf(s.x, 0.45) * 1.05
			l.light_energy = 0.0
			l.position = Vector3(0, s.y - 0.03, 0)
			root.add_child(l)
			_light = l
			var tube := Mk.box(root, Vector3(s.x - 0.08, 0.004, 0.02), Mk.mat(Color(1, 1, 1), 0.5, 0.0, 3.0), Vector3(0, s.y - 0.0045, 0))
			tube.visible = false
			_tube = tube
			for t in [0.5, 0.62, 0.9]:      # it flickers once before it stays on
				tw.parallel().tween_callback(func():
					tube.visible = not tube.visible
					l.light_energy = 0.55 if tube.visible else 0.0
					Sfx.play("switch", -20.0, 1.5)).set_delay(t)

## The switch: it hums, and the water moves.
func _power() -> void:
	power = true
	Sfx.play("switch", -8.0, 1.0)
	if job.gear in ["hob", "canister", "pump"] and _hum.stream != null:
		_hum.play()
	_effects()

## Water pouring over a lip.
func _sheet(at: Vector3, w: float, fall: float) -> void:
	# two curved sheets of running water, with a little spray in front
	for k in range(2):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(10):
			for q in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var t: float = (i + q[1]) / 10.0
				st.set_uv(Vector2(q[0], t))
				st.add_vertex(Vector3((q[0] - 0.5) * w * (1.0 - 0.12 * t), -fall * t, 0.014 * sqrt(t) + 0.003 * k))
		var fm := ShaderMaterial.new()
		fm.shader = preload("res://shaders/pour.gdshader")
		fm.set_shader_parameter("opacity", 0.8 - 0.3 * k)
		fm.set_shader_parameter("speed", 0.9 + 0.25 * k)
		var sheet := Mk._mi(st.commit(), fm, SPOT + at, self)
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sheet.scale.y = 0.02
		create_tween().tween_property(sheet, "scale:y", 1.0, 0.35)
	var c := _spray(Color(0.8, 0.93, 1.0), Vector3(0, -2.2, 0), 0.0017, 60, 0.6)
	c.position = SPOT + at - Vector3(0, fall - 0.004, -0.014)
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = Vector3(w * 0.5, 0.003, 0.004)
	c.direction = Vector3(0, 1, 0.4)
	c.spread = 40.0
	c.initial_velocity_min = 0.08
	c.initial_velocity_max = 0.2
	c.lifetime = 0.2
	c.emitting = true

func _run(delta: float) -> void:
	running += delta
	if not power or pack != null or draining:
		return
	_on += delta
	_hum.volume_db = lerpf(-40.0, -9.0, clampf(_on * 1.6, 0.0, 1.0)) - 30.0 * clampf(_on - 5.0, 0.0, 1.0)
	if job.gear in ["hob", "canister", "pump"]:
		root.position = _stand + Vector3(sin(_on * 190.0), 0, cos(_on * 230.0)) * 0.00022
	if _on - delta < 1.3 and _on >= 1.3:
		Sfx.play("achievement", -6.0)
		for k in range(12):
			_sparkle(SPOT + Vector3(randf_range(-0.16, 0.3), randf_range(0.02, 0.26), 0.28), randf_range(0.01, 0.028))
		_refresh()

func _sparkle(p: Vector3, size: float) -> void:
	if _star == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in range(8):
			var a0 := TAU * k / 8.0
			var a1 := TAU * (k + 1) / 8.0
			for q in [Vector3.ZERO, Vector3(cos(a1), sin(a1), 0) * (1.0 if k % 2 == 1 else 0.16), Vector3(cos(a0), sin(a0), 0) * (1.0 if k % 2 == 0 else 0.16)]:
				st.add_vertex(q)
		_star = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = true
	m.albedo_color = Color(1, 1, 0.94, 0.95)
	var mi := Mk._mi(_star, m, p, self)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.basis = cam.basis * Basis(Vector3(0, 0, 1), randf() * 0.5)
	mi.scale = Vector3.ONE * size * 0.1
	var tw := mi.create_tween()
	tw.tween_interval(randf() * 0.35)
	tw.tween_property(mi, "scale", Vector3.ONE * size, 0.14).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "scale", Vector3.ONE * size * 0.05, 0.32)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.32)
	tw.tween_callback(mi.queue_free)

# ------------------------------------------------------------------ the panel
var box: VBoxContainer
var list: VBoxContainer
var info: Label
var bar: Fun.Gauge
var num: Label
var meter: Control
var keys_box: VBoxContainer
var act: Button
var act2: Button
var rows := []
var _said := ""

func _make_panel() -> void:
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := Fun.game_panel(Jobs.title(job), "gear", Fun.ORANGE, 372)
	overlay.add_child(r[0])
	box = r[1]
	box.add_child(Fun.wrap(Fun.small("\"%s\"" % Jobs.complaint(job), Color(1, 1, 1, 0.8), 18), 336))
	keys_box = VBoxContainer.new()
	box.add_child(keys_box)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Fun.card(Fun.PAPER, 10.0))
	card.add_child(list)
	box.add_child(card)
	var m := Fun.meter("sponge", "Clean", Fun.TEAL)
	meter = m[0]
	bar = m[1]
	num = m[2]
	box.add_child(meter)
	info = Fun.wrap(Fun.head("", 17, Color.WHITE), 336)
	info.custom_minimum_size.y = 46
	box.add_child(info)
	act = Fun.done(Button.new())
	act.pressed.connect(_act)
	box.add_child(act)
	act2 = main.hud._btn("Leave it for later [Esc]", main.hud.close_panel)
	Fun.key(act2, Color(1, 1, 1, 0.16))
	box.add_child(act2)
	act.focus_mode = Control.FOCUS_NONE        # Space is for the spray bottle
	act2.focus_mode = Control.FOCUS_NONE
	main.hud._open(overlay)
	overlay.set_meta("on_close", finish)

func _act() -> void:
	if held != null:
		if held.broken:
			if main.jobs.stock(spare()) < 1 and main.jobs.coming(spare()) < 1 and main.jobs.order(spare(), "product", 1):
				Sfx.play("click", -10.0)
				_refresh()
			elif not swap():
				Sfx.play("error", -10.0)
				_refresh()
		elif not held.done:
			good_enough()
		else:
			put_down()
	elif can_switch():
		switch_on()
	elif can_pack():
		pack_up()
	elif pack != null and pack.taping:
		pack.by_itself = true

func _refresh() -> void:
	if finished or list == null:
		return
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	for p in parts:
		var word := "Spotless" if float(job.clean.get(p.d.id, 0.0)) > 0.99 else "Clean"
		var col: Color = Fun.GREEN
		if p.broken:
			word = "Broken" if not p.on or held == p else "?"
			col = Fun.RED if word == "Broken" else Fun.GREY
		elif not p.done:
			word = "Dirty"
			col = Fun.ORANGE
		var name_l := Fun.head(p.d.name, 16, Fun.INK if held == null or held == p else Fun.SOFT)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row := HBoxContainer.new()
		row.add_child(name_l)
		row.add_child(Fun.chip(word, col, Color.WHITE, "check" if p.done and not p.broken else "", 13))
		list.add_child(row)
	for c in keys_box.get_children():
		keys_box.remove_child(c)
		c.queue_free()
	if held != null and not held.broken:
		keys_box.add_child(Fun.keys([[["Space"], "hold to spray"], [["Left click"], "spray" if held.has("rinse") else "scrub with the big brush" if _is_large(held) else "scrub"], [["Right click"], "turn it"], [["Wheel"], "zoom"], [["F"], "show the dirt"]]))
	meter.visible = held != null and not held.broken
	act.visible = held != null or can_switch() or can_pack() or (pack != null and pack.taping)
	act2.visible = (running < 0.0 or can_pack()) and held == null
	act2.text = "Hand it over as it is [Esc]" if can_pack() else "Leave it for later [Esc]"
	act.disabled = false
	if held != null:
		if held.broken:
			var id := spare()
			var n: int = main.jobs.stock(id)
			act.text = "Fit a new one (%d x %s)" % [n, Data.item_name(id)] if n > 0 else "No %s in stock" % Data.item_name(id)
			act.disabled = n < 1
			if n < 1:
				if main.jobs.coming(id) > 0:
					act.text = "On its way: here %s" % main.jobs.coming_at(id)
				elif main.jobs.can_order(id):
					act.text = "Order one for %s" % Mk.money(Game.unit_order_cost("product", id))
					act.disabled = false
			_parts_now = _parts_state()
		else:
			act.text = ("Leave the suds" if held.has("rinse") else "Good enough") if not held.done else "Put it down [E]"
	elif can_switch():
		act.text = "Switch it on [E]"
	elif can_pack():
		act.text = "Pack it up [E] (tip!)"
	elif pack != null:
		act.text = "Tape it for me [E]"
	_update_meter()
	_hint()

func _update_meter() -> void:
	if held != null and held.has("rinse") and not held.done:
		var w: float = clampf((1.0 - held.map.soap / float(held.rinse)) / 0.86, 0.0, 1.0)
		bar.put(w, Fun.BLUE)
		num.text = "%d%%" % int(w * 100.0)
	elif held != null and held.map != null:
		var c: float = minf(1.0, held.map.cleaned() / ENOUGH) if not held.done else 1.0
		bar.put(c, Fun.TEAL if c < 0.99 else Fun.GREEN)
		num.text = "%d%%" % int(c * 100.0)

func _say(t: String) -> void:
	_said = t
	_hint()
	var tw := create_tween()
	tw.tween_interval(1.6)
	tw.tween_callback(func():
		if _said == t:
			_said = ""
			_hint())

func _hint() -> void:
	if finished or info == null:
		return
	var t := ""
	if _said != "":
		t = _said
	elif not ready_to_work:
		t = "Clearing the bench..."
	elif draining:
		t = "Letting the water out..."
	elif pack != null:
		t = "Packed! %s will love that." % job.who if pack.done else ("Hold the left button and pull the tape to the right" if pack.taping else "Into the box with it...")
	elif running >= 0.0:
		t = "It works! %s will be here soon." % job.who if _on >= 1.3 else ("Into the test aquarium with it..." if not power and job.gear != "tank" else "Here goes...")
	elif held != null:
		if held.broken:
			t = "That's the problem. This one can't be saved."
			if main.jobs.stock(spare()) < 1:
				t += " The new one is on the truck." if main.jobs.coming(spare()) > 0 else " Order a new one right here."
			elif _came:
				t = "The new part is here!"
		elif held.done:
			t = "Shiny!"
		elif held.has("rinse"):
			t = "All scrubbed! Rinse the suds off: hold the left button or Space"
		elif not held.has("sprayed"):
			t = "Spray it first: hold Space. Soaked gunk comes off much faster"
		else:
			t = "Scrub it until it shines" if held.map.cleaned() < 0.5 else "Turn it: is there dirt on the other side?"
	elif can_switch():
		t = "All together. Will it run?"
	elif hover != null:
		var p: Dictionary = hover
		if p.on and not (p == body() and next_off().is_empty()):
			t = "%s: click to take it off" % p.d.name if p.screws.is_empty() else ("%s: %d screws to go" if not p.d.has("clamps") else "%s: open the clamps (%d)") % [p.d.name, p.screws.size()]
		elif p.broken:
			t = "%s: broken. Take a look" % p.d.name
		elif not p.done:
			t = "%s: click to clean it" % p.d.name
		else:
			t = "%s: %s" % [p.d.name, "click to put it back" if p == next_on() else "clean"]
	elif all_done():
		t = "Everything is ready. Put it back together: %s first" % String(next_on().d.name).to_lower() if not next_on().is_empty() else ""
	elif not next_off().is_empty():
		t = "Click it to take it apart"
	else:
		t = "Click a dirty part to clean it"
	info.text = t

# ------------------------------------------------------------------ done
func finish() -> void:
	if finished:
		return
	finished = true
	if power:
		main.jobs.finish_repair(job, cleanliness(), pack != null)
	get_parent().bottle.visible = true
	if main.player and main.player.cam:
		main.player.cam.make_current()
	get_parent().repair_closed()
	queue_free()
