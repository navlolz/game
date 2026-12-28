class_name DeskTank
extends Control
## The shop computer's wallpaper: a living pixel aquarium. Fish swim, shy away from a quick mouse, come to look at a
## slow one, and rush for the food you drop with a click. A chest opens now and then, a snail crawls over the gravel,
## and it gets dark when it's night in the store.

const PX := 5.0
const ART := {
	"clown": ["....ookoo.....", "...oowoowoo...", "o..owwooowoo..", "oo.owwooowookk", "ooooowwoowooko", "oo.owwooowoooo", "o..owwooowoo..", "...oowoowoo...", "....ookoo....."],
	"tetra": ["....sssss..", "s..bbbbbbs.", "ssbbbbbbbks", "ssrrrrrsss.", "s..rrrss..."],
	"gold": ["......yy......", ".....yyyy.....", "yy..oooooooo..", "yyyooooooooko.", ".yyoooooooooo.", "yyyooooooooo..", "yy..oooooo....", ".....yy......."],
	"angel": ["......s....", ".....ss....", "....sks....", "s..sskss...", "ssssskssks.", "ssssskssss.", "s..sskss...", "....sks....", ".....ss....", "......s...."],
	"blue": ["....bbbb....", "y..BbbbbBb..", "yyBbBBBbbbk.", "yyBbBBBbbbbb", "y..BBbbbBb..", "....bbbb...."],
	"puffer": ["....yyyy...", "...yyYyyyy.", "O.yYyyyYykk", "OOyyyYyyyky", "O.wwwwwwwww", "..wwwwwwww.", "....wwww..."],
}
const COUNT := {"clown": 2, "tetra": 6, "gold": 1, "angel": 2, "blue": 2, "puffer": 1}
const CHEST_SHUT := ["..........", "..........", ".nnnnnnnn.", "nNNNNNNNNn", "nnnnyynnnn", "nNNNyyNNNn", "nnnnnnnnnn"]
const CHEST_OPEN := [".nnnnnnnn.", "nNNNNNNNNn", "nkkkkkkkkn", "nyywyyywyn", "nnnnnnnnnn", "nNNNNNNNNn", "nnnnnnnnnn"]
const SNAIL := ["...nnn...", "..nNnNn.c", "..nnNnn.c", "ccncnccc.", ".ccccccc."]

var fish := []
var food := []               # [pos, colour, speed]
var bubbles := []            # [pos, size, phase]
var t := 0.0
var _frame := 0.0
var _mouse := Vector2(-999, -999)
var _speed := 0.0
var _tex := {}
var _snail := 40.0
var _wall: ColorRect

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	_wall = ColorRect.new()
	_wall.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wall.show_behind_parent = true
	_wall.material = ShaderMaterial.new()
	_wall.material.shader = preload("res://shaders/desktop.gdshader")
	add_child(_wall)
	for k in ART:
		_tex[k] = [_make(ART[k], 0), _make(ART[k], 1), _make(ART[k], 0, true), _make(ART[k], 1, true)]
	for q in [["shut", CHEST_SHUT], ["open", CHEST_OPEN], ["snail", SNAIL]]:
		_tex[q[0]] = [_make(q[1], -1)]
	for k in COUNT:
		for i in range(COUNT[k]):
			var p := Vector2(randf_range(20, _w() - 20), randf_range(24, _bed() - 14))
			fish.append({"k": k, "p": p, "v": Vector2(randf_range(-9, 9), 0), "goal": p, "wait": randf() * 3.0, "right": randf() < 0.5, "ph": randf() * TAU, "full": 0.0, "lead": i == 0})

func _w() -> float:
	return size.x / PX

func _bed() -> float:
	return size.y / PX - 13.0

func _make(art: Array, wag: int, flip := false) -> ImageTexture:
	var w: int = art[0].length()
	var im := Image.create(w, art.size() + 2, false, Image.FORMAT_RGBA8)
	for y in range(art.size()):
		for x in range(mini(w, String(art[y]).length())):
			var ch: String = art[y][x]
			if Fun.PAL.has(ch):
				var dy := 1
				if wag >= 0 and x < 3:             # the tail beats
					dy = 0 if wag == 0 else 2
				im.set_pixel(w - 1 - x if flip else x, y + dy, Fun.PAL[ch])
	return ImageTexture.create_from_image(im)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse = event.position / PX
		_speed = maxf(_speed, event.relative.length() / PX)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if food.size() < 40:
			for i in range(5):
				food.append([event.position / PX + Vector2(randf_range(-5, 5), randf_range(-3, 3)), [Fun.PAL.o, Fun.PAL.r, Fun.PAL.y, Fun.PAL.g][randi() % 4], randf_range(5.0, 9.0)])
			Sfx.play("plip", -14.0, randf_range(0.9, 1.2))

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	delta = minf(delta, 0.05)
	t += delta
	_speed = move_toward(_speed, 0.0, delta * 40.0)
	_wall.material.set_shader_parameter("night", clampf((Game.minutes - 1080.0) / 150.0, 0.0, 1.0) if Game.minutes > 720.0 else clampf((400.0 - Game.minutes) / 60.0, 0.0, 1.0))
	_snail = fmod(_snail + delta * 0.8, _w() + 20.0)
	for f in food:
		f[0] += Vector2(sin(t * 3.0 + f[2] * 9.0) * 3.0, f[2]) * delta
	food = food.filter(func(f): return f[0].y < _bed() + 2.0)
	var open := fmod(t, 11.0) > 8.5
	if randf() < delta * (9.0 if open else 1.2):
		bubbles.append([Vector2((_w() * 0.2 if open else _w() * 0.87) + randf_range(-3, 3), _bed() - 5.0), randi() % 3 + 1, randf() * TAU])
	for b in bubbles:
		b[0] += Vector2(sin(t * 3.0 + b[2]) * 3.0, -13.0 - b[1] * 2.0) * delta
	bubbles = bubbles.filter(func(b): return b[0].y > -4.0)
	var leader := Vector2.ZERO
	for f in fish:
		if f.k == "tetra" and f.lead:
			leader = f.p
	for f in fish:
		_swim(f, delta, leader)
	_frame += delta
	if _frame > 0.045:           # about twenty pictures a second suits big pixels
		_frame = 0.0
		queue_redraw()

func _swim(f: Dictionary, delta: float, leader: Vector2) -> void:
	f.full = maxf(0.0, f.full - delta)
	var fast := 9.0
	var goal: Vector2 = f.goal
	var bite = null
	if f.full <= 0.0:
		var near := 80.0
		for q in food:
			var d: float = f.p.distance_to(q[0])
			if d < near:
				near = d
				bite = q
	var m: float = f.p.distance_to(_mouse)
	if bite != null:
		goal = bite[0]
		fast = 34.0
		if f.p.distance_to(bite[0]) < 5.0:
			food.erase(bite)
			f.full = randf_range(0.3, 1.6)
	elif m < 26.0 and _speed > 7.0:           # too quick: away
		goal = f.p + (f.p - _mouse).normalized() * 40.0
		f.goal = goal
		fast = 46.0
	elif m < 60.0 and m > 14.0 and _speed < 2.0 and f.k in ["clown", "puffer", "gold"]:
		goal = _mouse                         # and what is this?
		fast = 13.0
	elif f.k == "tetra" and not f.lead:
		goal = leader + Vector2(cos(f.ph * 5.0) * 16.0, sin(f.ph * 7.0) * 9.0)
		fast = 14.0
	else:
		f.wait -= delta
		if f.wait <= 0.0 or f.p.distance_to(f.goal) < 4.0:
			f.wait = randf_range(3.0, 9.0)
			f.goal = Vector2(randf_range(12, _w() - 12), randf_range(20, _bed() - 9))
	goal.x = clampf(goal.x, 8.0, _w() - 8.0)
	goal.y = clampf(goal.y, 8.0, _bed() - 5.0)
	var to: Vector2 = goal - f.p
	f.v = f.v.lerp(to.limit_length(1.0) * fast if to.length() > 1.5 else Vector2.ZERO, 1.0 - exp(-delta * 2.6))
	f.p += f.v * delta
	if absf(f.v.x) > 1.5:
		f.right = f.v.x > 0.0

func _draw() -> void:
	var bed := _bed()
	var open := fmod(t, 11.0) > 8.5
	_put(_tex["open" if open else "shut"][0], Vector2(_w() * 0.2, bed - 2.0))
	_put(_tex.snail[0], Vector2(_snail - 10.0, bed + 1.0))
	for b in bubbles:
		var p := (b[0] as Vector2).floor() * PX
		var r: float = b[1] * PX
		draw_rect(Rect2(p, Vector2(r, r)), Color(0.85, 0.97, 1.0, 0.35))
		draw_rect(Rect2(p, Vector2(PX, PX)), Color(1, 1, 1, 0.75))
	for q in food:
		draw_rect(Rect2((q[0] as Vector2).floor() * PX, Vector2(PX, PX)), q[1])
	for f in fish:
		var beat := int(t * (3.0 + f.v.length() * 0.35) + f.ph) % 2
		_put(_tex[f.k][beat + (0 if f.right else 2)], f.p + Vector2(0, sin(t * 1.3 + f.ph) * 1.2))

func _put(tex: Texture2D, at: Vector2) -> void:
	var s := tex.get_size()
	draw_texture_rect(tex, Rect2((at - s * 0.5).floor() * PX, s * PX), false)
