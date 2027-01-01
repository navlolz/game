extends Node3D
## Base for people that walk about the shop (customers & employees). FootMap finds their way.

var main
var path := PackedVector3Array()
var path_i := 0
var walk_speed := 1.4
var arrived := true
var body_root: Node3D
var bubble: Label3D
var bubble_t := 0.0
var walk_t := 0.0
var legs := []
var hugging := false         # both arms around a box
var hug_k := 0.0
var arms := []
var holds := []          # per-arm attachment nodes that stay upright (things carried in hands)
var arm_swing := [0.4, 0.4]
var arm_out := [0.0, 0.0]
var face_dir := Vector3.ZERO

var knees := []
var elbows := []
var torso_node: Node3D
var head_node: Node3D
var idle_t := randf() * 10.0
var look_yaw := 0.0
var lids: Node3D             # shut eyes, for blinking
var talk: Node3D             # open mouth, for talking
var tall := 1.9              # top of the hair
var blink_t := randf() * 4.0
var talk_t := 0.0

## A smooth body part spun around the vertical axis: profile = [[y, half-width, half-depth], ...]
## from bottom to top, with elliptical cross-sections.
static func _lathe(parent: Node3D, m: Material, profile: Array, segs := 18) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in range(profile.size()):
		var pr: Array = profile[r]
		for k in range(segs + 1):
			var a := TAU * k / segs
			var v := Vector3(cos(a) * float(pr[1]), float(pr[0]), sin(a) * float(pr[2]))
			st.set_uv(Vector2(float(k) / segs, float(r) / (profile.size() - 1)))
			st.add_vertex(v)
	for r in range(profile.size() - 1):
		for k in range(segs):
			var i0 := r * (segs + 1) + k
			var i1 := i0 + segs + 1
			# clockwise as seen from outside (Godot's front face)
			st.add_index(i0); st.add_index(i0 + 1); st.add_index(i1)
			st.add_index(i0 + 1); st.add_index(i1 + 1); st.add_index(i1)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	parent.add_child(mi)
	return mi

## A goofy cartoon person (see ToonPerson). `hat` = store staff: polo, apron and a store cap.
func build_person(shirt: Color, pants: Color, skin: Color, hair: Color, hat := false) -> void:
	ToonPerson.build(self, shirt, pants, skin, hair, hat)
	bubble = Mk.label(self, "", 34, Vector3(0, maxf(2.0, tall + 0.12), 0), Color(1, 1, 1), true)
	bubble.visible = false

func say(text: String, dur := 3.0, col := Color.WHITE) -> void:
	bubble.text = text
	bubble.modulate = col
	bubble.visible = true
	bubble_t = dur
	talk_t = minf(dur, 0.4 + text.length() * 0.06)

var goal := Vector3.ZERO
var repath_t := 0.0
var waiting_path := false

func go_to(target: Vector3, short := 0.0) -> void:
	goal = target
	stop_short = short
	_nav_seen = main.nav_version
	path_i = 0
	arrived = false
	path = PackedVector3Array()
	waiting_path = true
	_try_path()

func _try_path() -> void:
	var p: PackedVector3Array = main.way(global_position, goal, self)
	if p.is_empty():
		repath_t = 0.4
		return
	waiting_path = false
	path = p
	for i in range(path.size()):
		path[i].y = global_position.y
	path_i = 0
	var end := path[-1]
	var on := Vector2(end.x - goal.x, end.z - goal.z).length()
	if stop_short > 0.0:
		_shorten(stop_short)
	elif on > 0.6 and _clear(end, goal):
		path.append(goal)          # off the map: the last bit straight on, but never through a shelf or a wall

var stop_short := 0.0        # stay this far from the goal (to pick up something that lies there)

func _shorten(by: float) -> void:
	while path.size() > 1 and Vector2(path[-2].x - goal.x, path[-2].z - goal.z).length() < by:
		path.resize(path.size() - 1)
	if path.size() < 2:
		if Vector2(global_position.x - goal.x, global_position.z - goal.z).length() < by + 0.05:
			path.clear()
		return
	var a := path[-2]
	for k in range(1, 21):
		var q := a.lerp(path[-1], k / 20.0)
		if Vector2(q.x - goal.x, q.z - goal.z).length() < by:
			path[-1] = q
			return

var _nav_seen := 0

func _clear(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a + Vector3.UP * 0.5, b + Vector3.UP * 0.5, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## The spot on the route `dist` further on: people look and turn towards where they are going to be, not at the next corner.
func _ahead(dist: float) -> Vector3:
	var at := global_position
	for i in range(path_i, path.size()):
		var p := Vector3(path[i].x, at.y, path[i].z)
		var d := at.distance_to(p)
		if d >= dist:
			return at + (p - at) * (dist / d)
		dist -= d
		at = p
	return at

var _pace := 0.0             # walking speed right now: people start and stop, they don't slide off at full speed

## Fallback route through the doors, used only if navigation is unavailable for a while.
func _door_route() -> PackedVector3Array:
	var out := PackedVector3Array()
	var p := global_position
	var outside_front := p.z > 6.1
	var goal_outside := goal.z > 6.1
	var in_back := p.z < -6.1
	var goal_back := goal.z < -6.1
	if outside_front != goal_outside:
		if outside_front:
			out.append(Vector3(0, 0, 7.4))
			out.append(Vector3(0, 0, 4.8))
		else:
			if in_back:
				out.append(Vector3(0, 0, -5.0))
			out.append(Vector3(0, 0, 4.8))
			out.append(Vector3(0, 0, 7.4))
	if in_back != goal_back and not outside_front:
		if in_back:
			out.append(Vector3(0, 0, -7.0))
			out.append(Vector3(0, 0, -5.0))
		else:
			out.append(Vector3(0, 0, -5.0))
			out.append(Vector3(0, 0, -7.0))
	out.append(goal)
	return out

func face(p: Vector3) -> void:
	face_dir = Vector3(p.x - global_position.x, 0, p.z - global_position.z)

func walk_process(delta: float) -> void:
	if bubble_t > 0.0:
		bubble_t -= delta
		if bubble_t <= 0.0:
			bubble.visible = false
	var moving := false
	if waiting_path and not arrived:
		repath_t -= delta
		if repath_t <= 0.0:
			_try_path()
			if waiting_path and repath_t > 0.0:
				_wait_total += 0.4
				if _wait_total > 6.0:
					path = _door_route()
					path_i = 0
					waiting_path = false
		if waiting_path:
			_animate(false, delta)
			return
	_wait_total = 0.0
	_look_ahead(delta)
	_give_way(delta)
	if not arrived and _nav_seen != main.nav_version:
		_nav_seen = main.nav_version
		_repath_in = 0.15          # somebody moved the furniture: look for the way again
	if _repath_in > 0.0:
		_repath_in -= delta
		if _repath_in <= 0.0 and not arrived and not waiting_path:
			_try_path()
	if not arrived:
		if path_i >= path.size():
			arrived = true
		else:
			var tgt: Vector3 = path[path_i]
			tgt.y = global_position.y
			var to := tgt - global_position
			var left := to.length() if path_i == path.size() - 1 else 1.0
			_pace = move_toward(_pace, minf(walk_speed, 0.45 + left * 3.5), delta * 5.0)
			var step := _pace * delta
			if to.length() <= step:
				global_position = tgt
				path_i += 1
				if path_i >= path.size():
					arrived = true
			else:
				global_position += to.normalized() * step
				face_dir = _ahead(0.45) - global_position
				if face_dir.length() < 0.05:
					face_dir = to
				moving = true
	if not moving and arrived:
		_pace = 0.0
	_animate(moving, delta)

var _repath_in := 0.0

## Every now and then: is something lying across the next few steps that wasn't there, or did somebody stop there?
var _look_t := randf() * 0.4
func _look_ahead(delta: float) -> void:
	_look_t -= delta
	if _look_t > 0.0 or arrived or waiting_path or path.is_empty():
		return
	_look_t = 0.4
	var here := Vector2(global_position.x, global_position.z)
	for t in main.in_the_way(self, goal):
		var at := Vector2(t[0].x, t[0].z)
		var r: float = t[1] - 0.12 if t[2] == INF else 0.42
		if at.distance_to(here) > 1.9 or at.distance_to(here) < r:
			continue
		for d: float in [0.35, 0.7, 1.05, 1.4]:
			var p := _ahead(d)
			if at.distance_to(Vector2(p.x, p.z)) < r:
				_try_path()
				_look_t = 0.8
				return

## A step aside for people who come the other way. Only the body moves aside, the route stays.
var _aside := Vector3.ZERO
func _give_way(delta: float) -> void:
	var want := Vector3.ZERO
	if polite and not arrived and face_dir.length() > 0.01:
		want = _around_people()
	if want != Vector3.ZERO or _aside.length() > 0.001:
		_aside = _aside.move_toward(want, delta * 1.2)
		for k in range(4):         # never into the furniture
			if main.floor_map == null or main.floor_map.room(global_position + _aside) >= FootMap.BODY or main.floor_map.room(global_position) < FootMap.BODY:
				break
			_aside *= 0.6

var polite := false          # steps round shoppers and colleagues (staff)

## Somebody stands or walks right in front: pass them on the side there is more room, as long as there is floor.
func _around_people() -> Vector3:
	var dir := face_dir.normalized()
	var side := Vector3(-dir.z, 0, dir.x)
	var best := Vector3.ZERO
	var near := 1.5
	for o in main.customers + main.staff_nodes + [main.player]:
		if o == self or not is_instance_valid(o):
			continue
		var to: Vector3 = o.global_position - global_position
		to.y = 0.0
		var ahead := to.dot(dir)
		var off := to.dot(side)
		if ahead < -0.4 or ahead > near or absf(off) > 0.62:
			continue
		near = maxf(ahead, 0.0)
		var s := -signf(off) if absf(off) > 0.08 else 1.0
		if _aside.length() > 0.05:
			s = signf(_aside.dot(side))
		best = side * s * (0.62 - s * off) * clampf((1.5 - ahead) / 0.7, 0.0, 1.0)
	if best == Vector3.ZERO:
		return best
	var p := global_position + best
	var q: Vector3 = main.floor_map.closest(p) if main.floor_map != null else global_position
	return Vector3(q.x - global_position.x, 0, q.z - global_position.z)

var _wait_total := 0.0
var reaching := false   # right arm held out in front
var reach_k := 0.0
var crouching := false  # squatting down to pick something up low in front
var crouch_k := 0.0

func _animate(moving: bool, delta: float) -> void:
	# alive when standing still: breathing, and now and then a glance around
	idle_t += delta
	if torso_node:
		var br := 1.0 + sin(idle_t * 1.7) * 0.012
		torso_node.scale = Vector3(br, 1.0, br)
	if head_node:
		if not moving and fmod(idle_t, 4.0) < delta:
			look_yaw = randf_range(-0.5, 0.5) if randf() < 0.6 else 0.0
		elif moving:
			look_yaw = 0.0
		head_node.rotation.y = lerpf(head_node.rotation.y, look_yaw, clampf(delta * 3.0, 0, 1))
		head_node.rotation.x = sin(idle_t * 0.6) * 0.03
		# cartoon walk: the head wobbles along a step behind the body
		var sway := sin(walk_t) if moving else 0.0
		head_node.rotation.z = lerpf(head_node.rotation.z, sway * 0.11, clampf(delta * 10.0, 0, 1))
		body_root.rotation.z = lerpf(body_root.rotation.z, -sway * 0.03, clampf(delta * 10.0, 0, 1))
	if lids:
		blink_t -= delta
		if blink_t < -0.13:
			blink_t = randf_range(1.5, 5.0)
		lids.visible = blink_t < 0.0
		talk_t = maxf(0.0, talk_t - delta)
		talk.visible = talk_t > 0.0 and fmod(talk_t, 0.24) > 0.11
	if face_dir.length() > 0.01:
		var target_yaw := atan2(-face_dir.x, -face_dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 8.0, 0, 1))
	if moving:
		walk_t += delta * maxf(_pace, 0.5) * 5.0
	else:
		walk_t = lerpf(walk_t, round(walk_t / PI) * PI, clampf(delta * 6.0, 0, 1))
	crouch_k = move_toward(crouch_k, 1.0 if crouching else 0.0, delta * 1.7)
	hug_k = move_toward(hug_k, 1.0 if hugging else 0.0, delta * 4.0)
	reach_k = move_toward(reach_k, 1.0 if reaching else 0.0, delta * 3.0)
	for i in range(legs.size()):
		var sgn := 1.0 if i == 0 else -1.0
		legs[i].rotation.x = sin(walk_t) * 0.5 * sgn
		if i < knees.size():
			# bend the knee as the leg swings back and through
			knees[i].rotation.x = -maxf(0.0, -sin(walk_t) * sgn) * 0.9 - 0.04
		arms[i].rotation.x = -sin(walk_t) * arm_swing[i] * sgn
		arms[i].rotation.z = arm_out[i] * (-1.0 if i == 0 else 1.0)
		if i < elbows.size():
			# relaxed bend at the elbow, a bit more on the forward swing; straighter when carrying something
			var carry: bool = holds[i].get_child_count() > 0
			elbows[i].rotation.x = 0.0 if carry else (0.18 + maxf(0.0, -sin(walk_t) * sgn) * 0.35 * float(moving))
		if i == 1 and reach_k > 0.0:
			# holding something out in front (paying at the register)
			var k := smoothstep(0.0, 1.0, reach_k)
			arms[i].rotation.x = lerpf(arms[i].rotation.x, 1.12, k)
			if i < elbows.size():
				elbows[i].rotation.x = lerpf(elbows[i].rotation.x, 0.12, k)
		if hug_k > 0.0:
			# both arms around a box: elbows bent, hands under its sides
			var hk := smoothstep(0.0, 1.0, hug_k)
			arms[i].rotation.x = lerpf(arms[i].rotation.x, 0.42 + sin(walk_t * 2.0) * 0.015, hk)
			arms[i].rotation.z = lerpf(arms[i].rotation.z, 0.1 * (-1.0 if i == 0 else 1.0), hk)
			if i < elbows.size():
				elbows[i].rotation.x = lerpf(elbows[i].rotation.x, 0.95, hk)
	if crouch_k > 0.0 or body_root.position != Vector3.ZERO:
		_squat(smoothstep(0.0, 1.0, crouch_k))
	if _aside != Vector3.ZERO:
		body_root.position += global_transform.basis.inverse() * _aside
	for h in holds:
		if h.get_child_count() > 0:
			h.global_basis = global_basis * Basis.from_scale(body_root.scale)

## Knees bent, heels up, leaning in with the right arm reaching forward and down. Feet stay where they are.
func _squat(k: float) -> void:
	var lean := 0.7 * k
	var th := 1.5 * k          # thigh forward, shin back
	var sh := 0.8 * k
	var sy := body_root.scale.y
	var hip := Vector3(0, (0.02 + 0.44 * cos(th) + 0.42 * cos(sh) + 0.13 * sin(sh)) * sy, 0.44 * sin(th) - 0.42 * sin(sh))
	body_root.rotation.x = -lean
	body_root.position = Vector3.ZERO if k <= 0.0 else hip - Basis(Vector3.RIGHT, -lean) * Vector3(0, 0.88 * sy, 0)
	for i in range(legs.size()):
		legs[i].rotation.x = lerpf(legs[i].rotation.x, th + lean, k)
		knees[i].rotation.x = lerpf(knees[i].rotation.x, -(th + sh), k)
		arms[i].rotation.x = lerpf(arms[i].rotation.x, 1.3 if i == 1 else 1.0, k)
		elbows[i].rotation.x = lerpf(elbows[i].rotation.x, 0.05 if i == 1 else 0.5, k)
