extends Node3D
## Base for people that walk on the navigation mesh (customers & employees).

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
var arms := []
var holds := []          # per-arm attachment nodes that stay upright (things carried in hands)
var arm_swing := [0.4, 0.4]
var arm_out := [0.0, 0.0]
var face_dir := Vector3.ZERO

func build_person(shirt: Color, pants: Color, skin: Color, hair: Color, hat := false) -> void:
	body_root = Node3D.new()
	add_child(body_root)
	for s in [-1, 1]:
		var leg := Node3D.new()
		leg.position = Vector3(s * 0.1, 0.85, 0)
		body_root.add_child(leg)
		Mk.box(leg, Vector3(0.13, 0.85, 0.15), pants, Vector3(0, -0.42, 0))
		Mk.box(leg, Vector3(0.14, 0.08, 0.24), Color(0.12, 0.1, 0.1), Vector3(0, -0.82, -0.04))
		legs.append(leg)
		var arm := Node3D.new()
		arm.position = Vector3(s * 0.27, 1.42, 0)
		body_root.add_child(arm)
		Mk.box(arm, Vector3(0.1, 0.6, 0.11), shirt, Vector3(0, -0.28, 0))
		Mk.sphere(arm, 0.055, skin, Vector3(0, -0.62, 0), Vector3.ONE, 8)
		arms.append(arm)
		var hold := Node3D.new()
		hold.name = "Hold"
		hold.position = Vector3(0, -0.64, 0)
		arm.add_child(hold)
		holds.append(hold)
	Mk.box(body_root, Vector3(0.44, 0.62, 0.24), shirt, Vector3(0, 1.16, 0))
	Mk.cyl(body_root, 0.06, 0.06, 0.08, skin, Vector3(0, 1.5, 0), 8)
	Mk.sphere(body_root, 0.13, skin, Vector3(0, 1.64, 0), Vector3(1, 1.1, 1), 12)
	Mk.sphere(body_root, 0.135, hair, Vector3(0, 1.69, 0.02), Vector3(1.02, 0.85, 1.02), 12)
	for s in [-1, 1]:
		Mk.sphere(body_root, 0.018, Color(0.05, 0.05, 0.05), Vector3(s * 0.045, 1.66, -0.12), Vector3.ONE, 6)
	if hat:
		Mk.cyl(body_root, 0.14, 0.14, 0.07, shirt.darkened(0.3), Vector3(0, 1.78, 0), 12)
		Mk.box(body_root, Vector3(0.2, 0.015, 0.12), shirt.darkened(0.3), Vector3(0, 1.75, -0.16))
	bubble = Mk.label(self, "", 34, Vector3(0, 2.1, 0), Color(1, 1, 1), true)
	bubble.visible = false

func say(text: String, dur := 3.0, col := Color.WHITE) -> void:
	bubble.text = text
	bubble.modulate = col
	bubble.visible = true
	bubble_t = dur

var goal := Vector3.ZERO
var repath_t := 0.0
var waiting_path := false

func go_to(target: Vector3) -> void:
	goal = target
	path_i = 0
	arrived = false
	path = PackedVector3Array()
	waiting_path = true
	_try_path()

func _try_path() -> void:
	var p := PackedVector3Array()
	if NavigationServer3D.map_get_iteration_id(main.nav_map) > 0:
		p = NavigationServer3D.map_get_path(main.nav_map, global_position, goal, true)
	if p.is_empty():
		repath_t = 0.4
		return
	waiting_path = false
	path = p
	path_i = 0
	if path.size() > 0 and Vector2(path[-1].x, path[-1].z).distance_to(Vector2(goal.x, goal.z)) > 0.6:
		path.append(goal)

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
	if not arrived:
		if path_i >= path.size():
			arrived = true
		else:
			var tgt: Vector3 = path[path_i]
			tgt.y = global_position.y
			var to := tgt - global_position
			var step := walk_speed * delta
			if to.length() <= step:
				global_position = tgt
				path_i += 1
				if path_i >= path.size():
					arrived = true
			else:
				global_position += to.normalized() * step
				face_dir = to
				moving = true
	_animate(moving, delta)

var _wait_total := 0.0

func _animate(moving: bool, delta: float) -> void:
	if face_dir.length() > 0.01:
		var target_yaw := atan2(-face_dir.x, -face_dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 8.0, 0, 1))
	if moving:
		walk_t += delta * walk_speed * 5.0
	else:
		walk_t = lerpf(walk_t, round(walk_t / PI) * PI, clampf(delta * 6.0, 0, 1))
	for i in range(legs.size()):
		var sgn := 1.0 if i == 0 else -1.0
		legs[i].rotation.x = sin(walk_t) * 0.5 * sgn
		arms[i].rotation.x = -sin(walk_t) * arm_swing[i] * sgn
		arms[i].rotation.z = arm_out[i] * (-1.0 if i == 0 else 1.0)
		if holds[i].get_child_count() > 0:
			holds[i].global_basis = body_root.global_basis
