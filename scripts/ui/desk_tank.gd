class_name DeskTank
extends Control
## The shop computer's wallpaper: a living aquarium. Fish swim, shy away from a quick mouse, come to look at a slow one,
## and rush for the food you drop with a click. It gets dark when it's night in the store.

const WALL := preload("res://assets/desk_wall.jpg")
const COUNT := {"clownfish": [2, 96.0], "neon_tetra": [6, 74.0], "fancy_goldfish": [1, 150.0], "angelfish": [2, 132.0], "blue_tang": [1, 140.0], "yellow_tang": [1, 122.0]}
const FLAKES := [Color(0.95, 0.5, 0.18), Color(0.86, 0.24, 0.2), Color(0.95, 0.78, 0.3), Color(0.45, 0.62, 0.28)]

var fish := []
var food := []               # [pos, colour, speed, turn]
var bubbles := []            # [pos, radius, phase]
var t := 0.0
var _mouse := Vector2(-999, -999)
var _speed := 0.0
var _wall: TextureRect

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_wall = TextureRect.new()
	_wall.texture = WALL
	_wall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_wall.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_wall.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wall.show_behind_parent = true
	_wall.material = ShaderMaterial.new()
	_wall.material.shader = preload("res://shaders/desktop.gdshader")
	add_child(_wall)
	for k in COUNT:
		for i in range(COUNT[k][0]):
			var far := randf()
			var tex := Thumbs.photo(k)
			var n := Sprite2D.new()
			n.texture = ImageTexture.create_from_image(tex.get_image())       # its own picture, so the shader sees only this fish
			n.show_behind_parent = true
			n.material = ShaderMaterial.new()
			n.material.shader = preload("res://shaders/swim.gdshader")
			n.material.set_shader_parameter("dim", far * 0.4)
			var big: float = COUNT[k][1] * lerpf(1.0, 0.62, far)
			n.scale = Vector2.ONE * big / tex.get_size().x
			n.z_index = 0
			add_child(n)
			var p := Vector2(randf_range(120, size.x - 120), randf_range(120, _bed() - 60))
			fish.append({"k": k, "n": n, "s": n.scale.x, "big": big, "p": p, "v": Vector2(randf_range(-40, 40), 0), "goal": p, "wait": randf() * 3.0,
				"face": 1.0 if randf() < 0.5 else -1.0, "right": randf() < 0.5, "ph": randf() * TAU, "full": 0.0, "lead": i == 0})

func _bed() -> float:
	return size.y * 0.8

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse = event.position
		_speed = maxf(_speed, event.relative.length())
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if food.size() < 40:
			for i in range(5):
				food.append([event.position + Vector2(randf_range(-26, 26), randf_range(-14, 14)), FLAKES[randi() % 4], randf_range(24.0, 44.0), randf() * TAU])
			Sfx.play("plip", -14.0, randf_range(0.9, 1.2))

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	delta = minf(delta, 0.05)
	t += delta
	_speed = move_toward(_speed, 0.0, delta * 200.0)
	_wall.material.set_shader_parameter("night", clampf((Game.minutes - 1080.0) / 150.0, 0.0, 1.0) if Game.minutes > 720.0 else clampf((400.0 - Game.minutes) / 60.0, 0.0, 1.0))
	for f in food:
		f[0] += Vector2(sin(t * 2.4 + f[3]) * 16.0, f[2]) * delta
	food = food.filter(func(f): return f[0].y < _bed() + 60.0)
	if randf() < delta * 2.2:
		bubbles.append([Vector2(size.x * 0.9 + randf_range(-10, 10), _bed()), randf_range(2.0, 6.0), randf() * TAU])
	for b in bubbles:
		b[0] += Vector2(sin(t * 3.0 + b[2]) * 14.0, -60.0 - b[1] * 8.0) * delta
	bubbles = bubbles.filter(func(b): return b[0].y > -10.0)
	var leader := Vector2.ZERO
	for f in fish:
		if f.k == "neon_tetra" and f.lead:
			leader = f.p
	for f in fish:
		_swim(f, delta, leader)
	queue_redraw()

func _swim(f: Dictionary, delta: float, leader: Vector2) -> void:
	f.full = maxf(0.0, f.full - delta)
	var fast := 46.0
	var goal: Vector2 = f.goal
	var bite = null
	if f.full <= 0.0:
		var near := 420.0
		for q in food:
			var d: float = f.p.distance_to(q[0])
			if d < near:
				near = d
				bite = q
	var m: float = f.p.distance_to(_mouse)
	if bite != null:
		goal = bite[0]
		fast = 170.0
		if f.p.distance_to(bite[0]) < f.big * 0.4:
			food.erase(bite)
			f.full = randf_range(0.3, 1.6)
	elif m < 130.0 and _speed > 35.0:           # too quick: away
		goal = f.p + (f.p - _mouse).normalized() * 200.0
		f.goal = goal
		fast = 230.0
	elif m < 300.0 and m > 90.0 and _speed < 10.0 and f.k in ["clownfish", "fancy_goldfish"]:
		goal = _mouse                         # and what is this?
		fast = 62.0
	elif f.k == "neon_tetra" and not f.lead:
		goal = leader + Vector2(cos(f.ph * 5.0) * 120.0, sin(f.ph * 7.0) * 62.0)
		fast = 70.0
	else:
		f.wait -= delta
		if f.wait <= 0.0 or f.p.distance_to(f.goal) < 20.0:
			f.wait = randf_range(3.0, 9.0)
			f.goal = Vector2(randf_range(80, size.x - 80), randf_range(90, _bed() - 40))
	goal.x = clampf(goal.x, 60.0, size.x - 60.0)
	goal.y = clampf(goal.y, 50.0, _bed() - 10.0)
	var to: Vector2 = goal - f.p
	f.v = f.v.lerp(to.limit_length(1.0) * fast if to.length() > 8.0 else Vector2.ZERO, 1.0 - exp(-delta * 2.2))
	f.p += f.v * delta
	if absf(f.v.x) > 8.0:
		f.right = f.v.x > 0.0
	f.face = move_toward(f.face, -1.0 if f.right else 1.0, delta * 5.0)      # turning round, seen from the side
	f.ph += delta * (3.0 + f.v.length() * 0.09)
	var n: Sprite2D = f.n
	n.position = f.p + Vector2(0, sin(t * 1.3 + f.p.x * 0.01) * 5.0)
	n.scale.x = f.s * (f.face if absf(f.face) > 0.12 else 0.12 * (1.0 if f.face >= 0.0 else -1.0))
	n.rotation = clampf(f.v.y / 260.0, -0.35, 0.35) * (1.0 if f.right else -1.0)
	n.material.set_shader_parameter("phase", f.ph)
	n.material.set_shader_parameter("amount", 0.025 + f.v.length() * 0.0003)

func _draw() -> void:
	for b in bubbles:
		draw_circle(b[0], b[1], Color(0.85, 0.97, 1.0, 0.16), true, -1.0, true)
		draw_arc(b[0], b[1], 0.0, TAU, 16, Color(0.92, 0.99, 1.0, 0.5), 1.0, true)
		draw_circle(b[0] - Vector2(b[1], b[1]) * 0.35, b[1] * 0.22, Color(1, 1, 1, 0.8), true, -1.0, true)
	for q in food:
		draw_set_transform(q[0], q[3] + sin(t * 1.7 + q[3]), Vector2(1.0, 0.45 + 0.35 * sin(t * 2.0 + q[3])))
		draw_colored_polygon(PackedVector2Array([Vector2(-5, -2), Vector2(-1, -5), Vector2(4, -3), Vector2(5, 2), Vector2(0, 4), Vector2(-4, 3)]), q[1])
	draw_set_transform(Vector2.ZERO)
