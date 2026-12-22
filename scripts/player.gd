extends CharacterBody3D
## First-person player: walk, look, pick up and carry boxes, interact with the store.

var main
var cam: Camera3D
var ray: RayCast3D
var hand: Node3D
var held = null
var enabled := true
var look_target = null
var look_hit := Vector3.ZERO
var mouse_sens := 0.0025
var pitch := 0.0
var step_t := 0.0
const STAND_EYE := 1.62
const CROUCH_EYE := 0.98
var crouch_toggle := false
var crouching := false
var eye_h := STAND_EYE

func setup(p_main) -> void:
	main = p_main
	collision_layer = 8
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.875
	add_child(cs)
	cam = Camera3D.new()
	cam.position.y = 1.62
	cam.fov = clampf(float(Sfx.gfx.get("fov", 72.0)), 60.0, 95.0)
	Sfx.graphics_changed.connect(func(): if is_instance_valid(cam): cam.fov = clampf(float(Sfx.gfx.get("fov", 72.0)), 60.0, 95.0))
	cam.near = 0.05   # better depth precision far away: no flickering where surfaces meet
	add_child(cam)
	ray = RayCast3D.new()
	ray.target_position = Vector3(0, 0, -2.6)
	ray.collision_mask = 1 | 2 | 4
	ray.collide_with_areas = true
	cam.add_child(ray)
	hand = Node3D.new()
	hand.position = Vector3(0.0, -0.42, -0.75)
	cam.add_child(hand)

func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	# Browsers drop the mouse lock on Esc: a click puts it back.
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if event is InputEventMouseButton and event.pressed:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and event.relative.length() > 250.0:
		return  # ignore the jump some browsers send right after locking the mouse
	if event is InputEventMouseMotion:
		var sens := mouse_sens * Sfx.mouse_sens   # player-adjustable in the pause menu
		rotation.y -= event.relative.x * sens
		pitch = clampf(pitch - event.relative.y * sens, -1.45, 1.45)
		cam.rotation.x = pitch
	elif event.is_action_pressed("interact") or event.is_action_pressed("click"):
		_use("interact")
	elif event.is_action_pressed("secondary") or event.is_action_pressed("rclick"):
		_use("secondary")
	elif event.is_action_pressed("pack"):
		_use("pack")
	elif event.is_action_pressed("drop"):
		drop()
	elif event.is_action_pressed("crouch"):
		crouch_toggle = not crouch_toggle

var _hold_shelf = null           # stocking a shelf: keep the button down and the items keep going
var _hold_slot := -1
var _hold_action := ""
var _hold_t := 0.0

func _hold_stock(delta: float) -> void:
	if _hold_shelf == null:
		return
	var down := Input.is_action_pressed("interact") or Input.is_action_pressed("click")
	if _hold_action == "secondary":
		down = Input.is_action_pressed("secondary") or Input.is_action_pressed("rclick")
	if not enabled or not down or not is_instance_valid(_hold_shelf) or look_target != _hold_shelf \
			or not _hold_shelf.can_repeat(self, _hold_action, look_hit, _hold_slot):
		_hold_shelf = null
		return
	_hold_t -= delta
	if _hold_t <= 0.0:
		_hold_t = 0.085
		_hold_shelf.interact(self, _hold_action, look_hit)

func _use(action: String) -> void:
	_hold_shelf = null
	if action != "pack" and held != null and look_target != null and is_instance_valid(look_target) and look_target.has_method("can_repeat"):
		_hold_shelf = look_target
		_hold_slot = look_target.slot_at(look_hit)
		_hold_action = action
		_hold_t = 0.3
	if look_target != null and is_instance_valid(look_target) and look_target.has_method("interact"):
		look_target.interact(self, action, look_hit)

func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if enabled:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	# crouch: C toggles, holding Ctrl crouches (not on the web, where Ctrl+W closes the tab)
	var hold_crouch := enabled and not OS.has_feature("web") and Input.is_action_pressed("crouch_hold")
	crouching = crouch_toggle or hold_crouch
	var spd := 5.2 if Input.is_action_pressed("sprint") else 3.3
	if crouching:
		spd = 1.6
	velocity.x = dir.x * spd
	velocity.z = dir.z * spd
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	elif enabled and Input.is_action_just_pressed("jump"):
		if crouching:
			crouch_toggle = false   # Space stands back up
		else:
			velocity.y = 4.5
	move_and_slide()
	eye_h = move_toward(eye_h, CROUCH_EYE if crouching else STAND_EYE, delta * 4.0)
	if dir.length() > 0.1 and is_on_floor():
		step_t += delta * spd * 2.2
	cam.position.y = eye_h + (sin(step_t) * (0.012 if crouching else 0.025) if dir.length() > 0.1 else 0.0)
	_update_look()
	_hold_stock(delta)
	if held != null and is_instance_valid(held):
		hand.position.y = -0.42 + sin(step_t * 0.5) * 0.01

func _update_look() -> void:
	look_target = null
	if not ray.is_colliding():
		return
	var col = ray.get_collider()
	look_hit = ray.get_collision_point()
	var n = col
	while n != null and not (n is Node and n.has_meta("interact")):
		n = n.get_parent() if n is Node else null
		if n == main:
			n = null
	if n != null:
		look_target = n.get_meta("interact")

func prompt_text() -> String:
	if look_target != null and is_instance_valid(look_target) and look_target.has_method("get_prompt"):
		return look_target.get_prompt(self, look_hit)
	if held != null and is_instance_valid(held):
		return "Carrying: %s   [Q] Drop" % held.title()
	return ""

func pick_up(box) -> void:
	if held != null:
		return
	held = box
	box.content.erase("delivery")   # you've handled it: staff leave it alone now
	box.freeze = true
	box.collision_layer = 0
	box.collision_mask = 0
	box.get_parent().remove_child(box)
	hand.add_child(box)
	box.position = Vector3.ZERO
	box.rotation = Vector3.ZERO
	if box.content.type == "fixture":
		box.position = Vector3(0, -0.1, -0.3)
	Sfx.play("pickup", -6.0)
	main.on_held_changed()

func drop() -> void:
	if held == null or not is_instance_valid(held):
		held = null
		return
	var box = held
	held = null
	var gt: Transform3D = box.global_transform
	hand.remove_child(box)
	main.box_root.add_child(box)
	box.set_meta("dropped_ms", Time.get_ticks_msec())
	# held out at arm's length it can poke through a wall or the glass doors: let go of it on this side
	var from: Vector3 = cam.global_position
	var way: Vector3 = gt.origin - from
	var ray := PhysicsRayQueryParameters3D.create(from, from + way + way.normalized() * 0.35, 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		gt.origin = from + way.normalized() * maxf(0.0, from.distance_to(hit.position) - 0.35)
	box.global_transform = gt
	box.collision_layer = 4
	box.collision_mask = 1 | 4
	box.freeze = false
	box.linear_velocity = -cam.global_transform.basis.z * 2.0 + velocity * 0.5
	Sfx.play("drop", -8.0)
	main.on_held_changed()

func release_held() -> void:
	if held != null and is_instance_valid(held):
		held.queue_free()
	held = null
	main.on_held_changed()
