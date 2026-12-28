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
const HAND := Vector3(0.3, -0.42, -0.8)      # carried boxes sit low on the right, out of the way of the view
const STAND_EYE := 1.62
const CROUCH_EYE := 0.98
var crouch_toggle := false
var crouching := false
var eye_h := STAND_EYE
var pushing = null                 # the hand truck, while its handle is in our hands
var bumper: CollisionShape3D       # its outline, so it can't be pushed through things

func setup(p_main) -> void:
	main = p_main
	collision_layer = 8
	collision_mask = 1 | 16
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.875
	add_child(cs)
	bumper = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.96, 0.86, 1.0)
	bumper.shape = bs
	bumper.disabled = true
	add_child(bumper)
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
	hand.position = HAND
	hand.scale = Vector3.ONE * 0.62
	hand.rotation = Vector3(0.1, 0.24, 0.0)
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
	elif main.mover.input(event):
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move"):
		_use("move")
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

var _load_t := 0.0      # E held down next to a pile of boxes: they keep going onto the hand truck

func start_pushing(t) -> void:
	pushing = t
	bumper.disabled = false
	ray.target_position.z = -3.2      # reach over the truck
	_load_t = 0.0

func stop_pushing() -> void:
	pushing = null
	bumper.disabled = true
	ray.target_position.z = -2.6

func _hold_load(delta: float) -> void:
	if pushing == null or _load_t <= 0.0:
		return
	if not enabled or not (Input.is_action_pressed("interact") or Input.is_action_pressed("click")):
		_load_t = 0.0
		return
	_load_t -= delta
	if _load_t > 0.0:
		return
	var best = _box_near_truck(2.6)
	if best != null and pushing.load_box(best):
		_load_t = 0.16

## The closest loose box that still fits on the truck in our hands.
func _box_near_truck(near: float):
	var best = null
	for b in main.box_root.get_children():
		if b.is_queued_for_deletion() or b.collision_layer != 4 or b.has_meta("claimed") or not pushing.has_room(b):
			continue
		var d: float = pushing.global_position.distance_to(b.global_position)
		if d < near:
			near = d
			best = b
	return best

func _use(action: String) -> void:
	_hold_shelf = null
	if main.placer.active:
		main.placer.use(action)
		return
	if main.mover.takes(action):
		main.mover.use(action)
		return
	if action == "move":
		if held != null:
			Game.emit_signal("notify", "Put down what you're carrying first.", Color(1, 0.85, 0.5))
		elif main.mover.can_move(look_target):
			main.mover.start_move(look_target)
		elif look_target != null and is_instance_valid(look_target) and look_target.has_meta("decor"):
			look_target.interact(self, "pack", look_hit)
		return
	if pushing != null:
		var t = look_target
		if t == null or not is_instance_valid(t):
			return
		if t.get_parent() == main.box_root:
			if action == "interact" and pushing.load_box(t):
				_load_t = 0.35
			return
		if action == "secondary" and t.has_meta("storage_rack"):
			t.interact(self, action, look_hit)
			return
		pushing.let_go()      # hands free for whatever this is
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
		if main.mover.active and (Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_DOWN)):
			input = Vector2.ZERO      # the arrows nudge the furniture now
	var dir := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	# crouch: C toggles, holding Ctrl crouches (not on the web, where Ctrl+W closes the tab)
	var hold_crouch := enabled and not OS.has_feature("web") and Input.is_action_pressed("crouch_hold")
	crouching = crouch_toggle or hold_crouch
	var spd := 5.2 if Input.is_action_pressed("sprint") else 3.3
	if pushing != null:
		spd = minf(spd, 4.2)
	if crouching:
		spd = 1.6
	if pushing != null:
		pushing.follow(delta)
	velocity.x = dir.x * spd
	velocity.z = dir.z * spd
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	elif enabled and Input.is_action_just_pressed("jump"):
		if crouching:
			crouch_toggle = false   # Space stands back up
		else:
			velocity.y = 4.5
	var stood := global_position
	move_and_slide()
	if unwedge and pushing == null and dir != Vector3.ZERO and velocity.y <= 0.0 \
			and Vector2(global_position.x - stood.x, global_position.z - stood.z).length() < spd * delta * 0.1:
		# Touching a wall and the flat ground at the same moment, the physics can blame the ground and refuse to slide along
		# the wall: the player froze on the spot. So slide by hand, one direction at a time, just clear of the floor.
		position.y = maxf(position.y, 0.0) + 0.02
		move_and_collide(Vector3(dir.x * spd * delta, 0, 0))
		move_and_collide(Vector3(0, 0, dir.z * spd * delta))
		if Vector2(global_position.x - stood.x, global_position.z - stood.z).length() < 0.001:
			global_position -= dir * 0.003      # a touch too deep in the corner: back out of it
	if pushing != null:
		pushing.place()
	eye_h = move_toward(eye_h, CROUCH_EYE if crouching else STAND_EYE, delta * 4.0)
	if dir.length() > 0.1 and is_on_floor():
		step_t += delta * spd * 2.2
	cam.position.y = eye_h + (sin(step_t) * (0.012 if crouching else 0.025) if dir.length() > 0.1 else 0.0)
	_update_look()
	_hold_stock(delta)
	_hold_load(delta)
	if held != null and is_instance_valid(held):
		hand.position.y = HAND.y + sin(step_t * 0.5) * 0.01

var unwedge := true

func _update_look() -> void:
	_look_at_what()
	if pushing != null and (look_target == null or look_target == pushing):
		look_target = _box_near_truck(1.7)      # no need to aim over the truck: the box next to it will do
	# you can walk right up to people, and then you'd look straight through the one with a question
	if look_target == null and held == null and main.jobs != null and is_instance_valid(main.jobs.asker):
		var d: Vector3 = main.jobs.asker.global_position - global_position
		if Vector2(d.x, d.z).length() < 0.6:
			look_target = main.jobs.asker

	# a box of goods opens up in front of a shelf it can go on
	if held != null and is_instance_valid(held) and held.content.type == "product" and look_target is Shelf and not look_target.from_behind(self) and look_target.accepts(held.content.id):
		held.set_open(true)

func _look_at_what() -> void:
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
	if main.placer.active:
		return main.placer.prompt()
	if main.mover.active and main.mover.takes(""):
		return main.mover.prompt()
	if look_target != null and is_instance_valid(look_target) and look_target.has_method("get_prompt"):
		var t: String = look_target.get_prompt(self, look_hit)
		if t != "":
			return t
	if pushing != null:
		return "Hand truck  (%d / %d loaded)   [Q] Let go" % [pushing.used(), pushing.CAP]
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
	if main.placer.active:
		main.placer.cancel()
		return
	if main.mover.active and main.mover.box == null:
		main.mover.cancel()
		return
	if pushing != null:
		pushing.let_go()
		return
	if held == null or not is_instance_valid(held):
		held = null
		return
	if look_target != null and is_instance_valid(look_target) and (look_target == main.hand_truck \
			or (look_target.has_method("truck") and look_target.truck() != null)) and main.hand_truck.has_room(held):
		main.hand_truck.interact(self, "interact")      # set it down on the truck instead of throwing it there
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
	gt.basis = gt.basis.orthonormalized()
	box.global_transform = gt
	box.collision_layer = 4
	box.collision_mask = 1 | 4 | 16
	box.freeze = false
	box.linear_velocity = -cam.global_transform.basis.z * 2.0 + velocity * 0.5
	Sfx.play("drop", -8.0)
	main.on_held_changed()

func release_held() -> void:
	if held != null and is_instance_valid(held):
		held.queue_free()
	held = null
	main.on_held_changed()
