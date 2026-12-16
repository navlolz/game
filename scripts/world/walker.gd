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

var knees := []

static var _mat_cache := {}

## Shared materials (one per colour), so a store full of people doesn't create thousands of them.
static func _m(c: Color, rough: float) -> StandardMaterial3D:
	var key := "%s|%.2f" % [c.to_html(), rough]
	if not _mat_cache.has(key):
		_mat_cache[key] = Mk.mat(c, rough)
	return _mat_cache[key]

static func _cloth(c: Color) -> StandardMaterial3D:
	return _m(c, 0.9)

## Builds a person from simple shapes with natural proportions: tapered limbs with knees and elbows,
## a shaped torso, a face (eyes, brows, nose, ears, mouth) and one of several hairstyles.
## `hat` = store staff: polo, apron and a store cap.
func build_person(shirt: Color, pants: Color, skin: Color, hair: Color, hat := false) -> void:
	body_root = Node3D.new()
	add_child(body_root)
	var build := randf_range(0.9, 1.15)          # how broad
	body_root.scale = Vector3(build * 0.97, randf_range(0.93, 1.06), 1.0)
	var skin_m := _m(skin, 0.6)
	var shirt_m := _cloth(shirt)
	var pants_m := _cloth(pants)
	var shoe_m := _m([Color(0.92, 0.92, 0.9), Color(0.08, 0.08, 0.09), Color(0.3, 0.2, 0.12),
		Color(0.35, 0.36, 0.4)].pick_random(), 0.7)
	var long_sleeves := randf() < 0.45
	var jacket := not hat and randf() < 0.3
	var jacket_m := _cloth([Color(0.2, 0.22, 0.25), Color(0.32, 0.25, 0.18), Color(0.25, 0.3, 0.22),
		Color(0.55, 0.5, 0.42), Color(0.15, 0.18, 0.3)].pick_random())
	var sleeve_m: StandardMaterial3D = jacket_m if jacket else shirt_m
	# legs: thigh, knee pivot, shin, shoe
	for s in [-1, 1]:
		var leg := Node3D.new()
		leg.position = Vector3(s * 0.095, 0.88, 0)
		body_root.add_child(leg)
		Mk.cyl(leg, 0.078, 0.06, 0.46, pants_m, Vector3(0, -0.22, 0), 10)
		var knee := Node3D.new()
		knee.position = Vector3(0, -0.44, 0)
		leg.add_child(knee)
		Mk.sphere(knee, 0.06, pants_m, Vector3.ZERO, Vector3.ONE, 8)
		Mk.cyl(knee, 0.058, 0.045, 0.4, pants_m, Vector3(0, -0.2, 0), 10)
		Mk.sphere(knee, 0.052, shoe_m, Vector3(0, -0.41, -0.04), Vector3(0.95, 0.55, 1.9), 10)
		legs.append(leg)
		knees.append(knee)
		# arms: shoulder pivot, upper arm, forearm, hand
		var arm := Node3D.new()
		arm.position = Vector3(s * 0.2, 1.41, 0)
		body_root.add_child(arm)
		Mk.sphere(arm, 0.05, sleeve_m, Vector3(0, -0.02, 0), Vector3(1.0, 1.1, 1.0), 10)
		Mk.cyl(arm, 0.047, 0.042, 0.3, sleeve_m, Vector3(0, -0.16, 0), 10)
		Mk.cyl(arm, 0.042, 0.034, 0.27, sleeve_m if (long_sleeves or jacket) else skin_m, Vector3(0, -0.43, -0.01), 10)
		Mk.sphere(arm, 0.04, skin_m, Vector3(0, -0.6, -0.01), Vector3(0.75, 1.15, 0.55), 8)
		arms.append(arm)
		var hold := Node3D.new()
		hold.name = "Hold"
		hold.position = Vector3(0, -0.64, 0)
		arm.add_child(hold)
		holds.append(hold)
	# hips and torso
	Mk.sphere(body_root, 0.16, pants_m, Vector3(0, 0.93, 0), Vector3(1.0, 0.52, 0.56), 12)
	Mk.box(body_root, Vector3(0.3, 0.035, 0.2), _m(Color(0.12, 0.1, 0.08), 0.5), Vector3(0, 1.0, 0))   # belt
	var chest := CapsuleMesh.new()
	chest.radius = 0.165
	chest.height = 0.62
	chest.radial_segments = 14
	var torso := Mk._mi(chest, jacket_m if jacket else shirt_m, Vector3(0, 1.22, 0), body_root)
	torso.scale = Vector3(1.0, 1.0, 0.64)
	if jacket:
		# open jacket: the shirt shows down the front
		Mk.box(body_root, Vector3(0.11, 0.46, 0.02), shirt_m, Vector3(0, 1.2, -0.1))
	if hat:
		# staff apron
		Mk.box(body_root, Vector3(0.3, 0.52, 0.015), _cloth(Color(0.1, 0.2, 0.24)), Vector3(0, 1.06, -0.108))
		Mk.box(body_root, Vector3(0.12, 0.08, 0.01), _cloth(Color(0.85, 0.85, 0.8)), Vector3(0.07, 1.22, -0.117))
	# neck and head
	Mk.cyl(body_root, 0.05, 0.056, 0.12, skin_m, Vector3(0, 1.5, 0), 10)
	var head := Node3D.new()
	head.position = Vector3(0, 1.64, 0)
	body_root.add_child(head)
	Mk.sphere(head, 0.105, skin_m, Vector3.ZERO, Vector3(0.93, 1.16, 1.03), 16)
	Mk.sphere(head, 0.02, skin_m, Vector3(0, -0.012, -0.106), Vector3(0.8, 1.1, 1.0), 8)      # nose
	for s in [-1, 1]:
		Mk.sphere(head, 0.026, skin_m, Vector3(s * 0.099, 0.0, 0.005), Vector3(0.45, 1.0, 0.75), 8)   # ear
		Mk.sphere(head, 0.016, _m(Color(0.96, 0.96, 0.94), 0.6), Vector3(s * 0.037, 0.018, -0.094), Vector3(1.1, 0.7, 0.5), 8)
		Mk.sphere(head, 0.0085, _m(Color(0.12, 0.08, 0.05), 0.6), Vector3(s * 0.037, 0.018, -0.1005), Vector3.ONE, 6)
		var brow := Mk.box(head, Vector3(0.036, 0.007, 0.01), _m(hair.darkened(0.2), 0.8), Vector3(s * 0.038, 0.045, -0.094))
		brow.rotation.z = s * -0.12
	Mk.box(head, Vector3(0.038, 0.006, 0.008), _m(skin.darkened(0.35), 0.6), Vector3(0, -0.055, -0.1))     # mouth
	var hair_m := _m(hair, 0.75)
	var style: String = ["short", "short", "long", "ponytail", "buzz", "bun", "curly", "bald"].pick_random()
	if hat:
		style = ["short", "buzz", "ponytail"].pick_random()
	match style:
		"short":
			Mk.sphere(head, 0.111, hair_m, Vector3(0, 0.05, 0.02), Vector3(0.96, 0.82, 1.0), 14)
		"buzz":
			Mk.sphere(head, 0.108, hair_m, Vector3(0, 0.055, 0.018), Vector3(0.95, 0.7, 1.0), 14)
		"long":
			Mk.sphere(head, 0.112, hair_m, Vector3(0, 0.048, 0.022), Vector3(0.98, 0.86, 1.0), 14)
			Mk.cyl(head, 0.1, 0.09, 0.26, hair_m, Vector3(0, -0.1, 0.045), 12).scale = Vector3(1.0, 1.0, 0.6)
		"ponytail":
			Mk.sphere(head, 0.111, hair_m, Vector3(0, 0.05, 0.02), Vector3(0.96, 0.82, 1.0), 14)
			Mk.sphere(head, 0.036, hair_m, Vector3(0, -0.02, 0.125), Vector3(1.0, 2.3, 1.0), 10)
		"bun":
			Mk.sphere(head, 0.111, hair_m, Vector3(0, 0.05, 0.02), Vector3(0.96, 0.82, 1.0), 14)
			Mk.sphere(head, 0.045, hair_m, Vector3(0, 0.13, 0.04), Vector3.ONE, 10)
		"curly":
			for k in range(9):
				var a := k * TAU / 9.0
				Mk.sphere(head, 0.05, hair_m, Vector3(cos(a) * 0.07, 0.07 + sin(k * 1.7) * 0.015, sin(a) * 0.07 + 0.015),
					Vector3.ONE, 8)
			Mk.sphere(head, 0.1, hair_m, Vector3(0, 0.06, 0.015), Vector3(1.0, 0.75, 1.0), 12)
	if not hat and style in ["short", "buzz", "bald"] and randf() < 0.3:
		Mk.sphere(head, 0.088, hair_m, Vector3(0, -0.07, -0.025), Vector3(1.0, 0.62, 0.92), 12)          # beard
		Mk.box(head, Vector3(0.038, 0.006, 0.008), _m(skin.darkened(0.35), 0.6), Vector3(0, -0.055, -0.108))
	if randf() < 0.18:
		# glasses
		var gm := _m(Color(0.08, 0.08, 0.09), 0.4)
		for s in [-1, 1]:
			Mk.box(head, Vector3(0.036, 0.026, 0.004), Mk.clear_mat(Color(0.7, 0.8, 0.9, 0.25)), Vector3(s * 0.038, 0.017, -0.113))
			Mk.box(head, Vector3(0.04, 0.004, 0.005), gm, Vector3(s * 0.038, 0.031, -0.113))
			Mk.box(head, Vector3(0.004, 0.004, 0.1), gm, Vector3(s * 0.096, 0.025, -0.062))
		Mk.box(head, Vector3(0.018, 0.004, 0.005), gm, Vector3(0, 0.024, -0.114))
	if hat:
		var cap_m := _cloth(shirt.darkened(0.35))
		Mk.sphere(head, 0.114, cap_m, Vector3(0, 0.068, 0.015), Vector3(0.98, 0.7, 1.03), 14)
		var brim := Mk.cyl(head, 0.075, 0.075, 0.012, cap_m, Vector3(0, 0.07, -0.1), 14)
		brim.scale = Vector3(1.0, 1.0, 0.75)
	elif style != "long" and style != "curly" and randf() < 0.12:
		# beanie
		Mk.sphere(head, 0.116, _cloth([Color(0.6, 0.15, 0.15), Color(0.2, 0.25, 0.3), Color(0.75, 0.7, 0.6)].pick_random()),
			Vector3(0, 0.068, 0.015), Vector3(0.98, 0.78, 1.03), 14)
	# only the body and legs cast shadows: head and arm shadows made the chest look two-toned
	for part in [head] + arms:
		for mi in part.find_children("*", "MeshInstance3D", true, false):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
		if i < knees.size():
			# bend the knee as the leg swings back and through
			knees[i].rotation.x = -maxf(0.0, -sin(walk_t) * sgn) * 0.9 - 0.04
		arms[i].rotation.x = -sin(walk_t) * arm_swing[i] * sgn
		arms[i].rotation.z = arm_out[i] * (-1.0 if i == 0 else 1.0)
		if holds[i].get_child_count() > 0:
			holds[i].global_basis = body_root.global_basis
