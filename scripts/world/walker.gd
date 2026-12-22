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

static var _mat_cache := {}

## Shared materials (one per colour), so a store full of people doesn't create thousands of them.
static func _m(c: Color, rough: float) -> StandardMaterial3D:
	var key := "%s|%.2f" % [c.to_html(), rough]
	if not _mat_cache.has(key):
		_mat_cache[key] = Mk.mat(c, rough)
	return _mat_cache[key]

static func _cloth(c: Color) -> StandardMaterial3D:
	return _m(c, 0.9)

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
	var iris: Color = [Color(0.35, 0.22, 0.1), Color(0.2, 0.12, 0.06), Color(0.25, 0.45, 0.7), Color(0.3, 0.45, 0.25),
		Color(0.45, 0.35, 0.15)].pick_random()
	var fem := randf()   # body shape: 0 = straighter, broader shoulders; 1 = narrower waist, wider hips
	var cuff_m := _cloth(shirt.darkened(0.25))
	# legs: thigh, knee pivot, shin, shoe (sole + upper + toe cap)
	for s in [-1, 1]:
		var leg := Node3D.new()
		leg.position = Vector3(s * (0.09 + fem * 0.012), 0.88, 0)
		body_root.add_child(leg)
		Mk.cyl(leg, 0.08 + fem * 0.008, 0.058, 0.46, pants_m, Vector3(0, -0.22, 0), 12)
		var knee := Node3D.new()
		knee.position = Vector3(0, -0.44, 0)
		leg.add_child(knee)
		Mk.sphere(knee, 0.059, pants_m, Vector3.ZERO, Vector3.ONE, 10)
		Mk.cyl(knee, 0.056, 0.046, 0.38, pants_m, Vector3(0, -0.19, 0), 12)
		Mk.cyl(knee, 0.049, 0.05, 0.025, pants_m.albedo_color.darkened(0.15), Vector3(0, -0.37, 0), 12)   # hem
		var sole_m := _m(Color(0.12, 0.12, 0.12) if shoe_m.albedo_color.v > 0.5 else Color(0.85, 0.84, 0.8), 0.9)
		Mk.box(knee, Vector3(0.088, 0.022, 0.25), sole_m, Vector3(0, -0.428, -0.045))
		Mk.sphere(knee, 0.05, shoe_m, Vector3(0, -0.405, -0.02), Vector3(0.88, 0.62, 1.45), 12)
		Mk.sphere(knee, 0.044, shoe_m, Vector3(0, -0.41, -0.11), Vector3(0.95, 0.6, 1.05), 10)
		legs.append(leg)
		knees.append(knee)
		# arms: shoulder pivot, upper arm, elbow pivot, forearm, hand with thumb
		var arm := Node3D.new()
		arm.position = Vector3(s * (0.205 - fem * 0.02), 1.41, 0)
		body_root.add_child(arm)
		Mk.sphere(arm, 0.054, sleeve_m, Vector3(0, -0.02, 0), Vector3(1.0, 1.05, 1.0), 12)
		Mk.cyl(arm, 0.05, 0.042, 0.29, sleeve_m, Vector3(0, -0.15, 0), 12)
		var sleeve_long := long_sleeves or jacket
		if not sleeve_long:
			Mk.cyl(arm, 0.052, 0.05, 0.03, cuff_m, Vector3(0, -0.2, 0), 12)   # short sleeve cuff
			Mk.cyl(arm, 0.04, 0.038, 0.12, skin_m, Vector3(0, -0.24, 0), 10)
		var elbow := Node3D.new()
		elbow.position = Vector3(0, -0.3, 0)
		arm.add_child(elbow)
		Mk.sphere(elbow, 0.04, sleeve_m if sleeve_long else skin_m, Vector3.ZERO, Vector3.ONE, 10)
		Mk.cyl(elbow, 0.04, 0.031, 0.26, sleeve_m if sleeve_long else skin_m, Vector3(0, -0.13, 0), 12)
		if sleeve_long:
			Mk.cyl(elbow, 0.036, 0.036, 0.02, cuff_m if not jacket else jacket_m, Vector3(0, -0.25, 0), 10)
		Mk.sphere(elbow, 0.036, skin_m, Vector3(0, -0.31, -0.004), Vector3(0.68, 1.2, 0.5), 10)   # palm + fingers
		Mk.sphere(elbow, 0.013, skin_m, Vector3(-s * 0.018, -0.29, -0.02), Vector3(0.9, 1.7, 0.9), 6)   # thumb
		arms.append(arm)
		elbows.append(elbow)
		var hold := Node3D.new()
		hold.name = "Hold"
		hold.position = Vector3(0, -0.64, 0)
		arm.add_child(hold)
		holds.append(hold)
	# hips and torso: smooth lathed shapes (waist, chest and shoulders) instead of a plain capsule
	var w := 1.0 - fem * 0.08
	_lathe(body_root, pants_m, [[0.82, 0.03, 0.03], [0.85, 0.15 + fem * 0.02, 0.095], [0.93, 0.158 + fem * 0.025, 0.1],
		[1.0, 0.148 + fem * 0.012, 0.096]])
	Mk.cyl(body_root, 0.157 + fem * 0.012, 0.157 + fem * 0.012, 0.03, _m(Color(0.12, 0.1, 0.08), 0.5),
		Vector3(0, 1.0, 0), 18).scale = Vector3(1.0, 1.0, 0.67)   # belt
	Mk.box(body_root, Vector3(0.035, 0.028, 0.01), Mk.mat(Color(0.75, 0.68, 0.45), 0.3, 0.7), Vector3(0, 1.0, -0.106))  # buckle
	var top_m: StandardMaterial3D = jacket_m if jacket else shirt_m
	torso_node = _lathe(body_root, top_m, [[0.99, 0.15 + fem * 0.012, 0.098], [1.08, 0.142 - fem * 0.02, 0.094],
		[1.2, 0.158 * w + 0.01, 0.1 + fem * 0.012], [1.31, 0.17 * w + 0.012, 0.106 + fem * 0.006],
		[1.4, 0.19 * w + 0.01, 0.098], [1.46, 0.15, 0.08], [1.5, 0.07, 0.055], [1.52, 0.055, 0.05]])
	if jacket:
		# open jacket: the shirt shows down the front, with lapels
		Mk.box(body_root, Vector3(0.1, 0.44, 0.02), shirt_m, Vector3(0, 1.22, -0.098))
		for s in [-1, 1]:
			var lap := Mk.box(body_root, Vector3(0.035, 0.18, 0.012), jacket_m, Vector3(s * 0.06, 1.38, -0.098))
			lap.rotation.z = s * 0.35
	else:
		Mk.box(body_root, Vector3(0.006, 0.22, 0.012), cuff_m, Vector3(0, 1.36, -0.104))   # placket / button line
	# collar
	for s in [-1, 1]:
		var col := Mk.box(body_root, Vector3(0.06, 0.035, 0.012), cuff_m if not jacket else shirt_m, Vector3(s * 0.04, 1.49, -0.055))
		col.rotation = Vector3(0.4, s * 0.5, s * 0.5)
	if hat:
		# staff apron with a name badge and a pocket
		Mk.box(body_root, Vector3(0.3, 0.52, 0.015), _cloth(Color(0.1, 0.2, 0.24)), Vector3(0, 1.06, -0.112))
		Mk.box(body_root, Vector3(0.14, 0.08, 0.006), _cloth(Color(0.08, 0.16, 0.2)), Vector3(0, 0.98, -0.122))
		Mk.box(body_root, Vector3(0.12, 0.08, 0.01), _cloth(Color(0.85, 0.85, 0.8)), Vector3(0.07, 1.24, -0.12))
	# neck and head
	Mk.cyl(body_root, 0.048, 0.055, 0.13, skin_m, Vector3(0, 1.53, 0), 12)
	var head := Node3D.new()
	head.position = Vector3(0, 1.665, 0)
	body_root.add_child(head)
	head_node = head
	Mk.sphere(head, 0.105, skin_m, Vector3.ZERO, Vector3(0.93, 1.16, 1.03), 16)
	Mk.sphere(head, 0.02, skin_m, Vector3(0, -0.012, -0.106), Vector3(0.8, 1.1, 1.0), 8)      # nose
	for s in [-1, 1]:
		Mk.sphere(head, 0.026, skin_m, Vector3(s * 0.099, 0.0, 0.005), Vector3(0.45, 1.0, 0.75), 8)   # ear
		Mk.sphere(head, 0.016, _m(Color(0.96, 0.96, 0.94), 0.4), Vector3(s * 0.037, 0.018, -0.094), Vector3(1.1, 0.7, 0.5), 10)
		Mk.sphere(head, 0.0085, _m(iris, 0.3), Vector3(s * 0.037, 0.017, -0.1), Vector3(1, 1, 0.6), 8)
		Mk.sphere(head, 0.0045, _m(Color(0.03, 0.03, 0.03), 0.2), Vector3(s * 0.037, 0.017, -0.1048), Vector3(1, 1, 0.5), 6)
		var lid := Mk.sphere(head, 0.0175, skin_m, Vector3(s * 0.037, 0.024, -0.093), Vector3(1.15, 0.45, 0.55), 8)   # upper eyelid
		lid.name = "Lid"
		var brow := Mk.box(head, Vector3(0.036, 0.007, 0.01), _m(hair.darkened(0.2), 0.8), Vector3(s * 0.038, 0.045, -0.094))
		brow.rotation.z = s * -0.12
	var lip_m := _m(skin.lerp(Color(0.7, 0.3, 0.3), 0.35), 0.5)
	Mk.sphere(head, 0.02, lip_m, Vector3(0, -0.052, -0.098), Vector3(1.0, 0.25, 0.4), 8)   # upper lip
	Mk.sphere(head, 0.018, lip_m, Vector3(0, -0.059, -0.097), Vector3(1.0, 0.3, 0.42), 8)  # lower lip
	Mk.sphere(head, 0.05, skin_m, Vector3(0, -0.07, -0.05), Vector3(0.95, 0.7, 1.0), 10)    # jaw / chin
	var hair_m := _m(hair, 0.75)
	var fringe := randf() < 0.5
	var style: String = ["short", "short", "long", "ponytail", "buzz", "bun", "curly", "bald"].pick_random()
	if hat:
		style = ["short", "buzz", "ponytail"].pick_random()
	match style:
		"short":
			Mk.sphere(head, 0.111, hair_m, Vector3(0, 0.05, 0.02), Vector3(0.96, 0.82, 1.0), 14)
			if fringe:   # swept fringe over the forehead
				var fr := Mk.sphere(head, 0.06, hair_m, Vector3(0.02, 0.075, -0.07), Vector3(1.4, 0.45, 0.8), 10)
				fr.rotation.z = -0.25
		"buzz":
			Mk.sphere(head, 0.108, hair_m, Vector3(0, 0.055, 0.018), Vector3(0.95, 0.7, 1.0), 14)
		"long":
			Mk.sphere(head, 0.112, hair_m, Vector3(0, 0.048, 0.022), Vector3(0.98, 0.86, 1.0), 14)
			for sd in [-1, 1]:   # side locks framing the face
				Mk.sphere(head, 0.04, hair_m, Vector3(sd * 0.085, -0.04, -0.02), Vector3(0.6, 2.0, 0.9), 8)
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
	# each limb's little shapes become one mesh; the joints keep moving
	var joints := legs + arms + knees + elbows + holds + [head, torso_node, head_node]
	for j in [body_root] + joints:
		if j != null and is_instance_valid(j):
			StaticBatch.fuse(j, joints)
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
	_around_truck(delta)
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

## Someone left the hand truck in the way: step around it. Only the body moves aside, the route stays.
var _aside := Vector3.ZERO
func _around_truck(delta: float) -> void:
	var want := Vector3.ZERO
	var t = main.hand_truck
	if t != null and not arrived and face_dir.length() > 0.01:
		var to: Vector3 = global_position - t.global_position
		to.y = 0.0
		if to.length() < 1.5:
			var dir := face_dir.normalized()
			var side := Vector3(-dir.z, 0, dir.x)
			var off := to.dot(side)
			var ahead := absf(to.dot(dir))
			if absf(off) < 0.95 and ahead < 1.4:
				if _aside.length() > 0.05:
					side *= signf(_aside.dot(side))
				elif off < 0.0:
					side = -side
				want = side * (0.95 - to.dot(side)) * clampf((1.4 - ahead) / 0.6, 0.0, 1.0)
	if want != Vector3.ZERO or _aside.length() > 0.001:
		_aside = _aside.move_toward(want, delta * 1.6)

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
	if face_dir.length() > 0.01:
		var target_yaw := atan2(-face_dir.x, -face_dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 8.0, 0, 1))
	if moving:
		walk_t += delta * walk_speed * 5.0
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
