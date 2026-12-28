extends Control
## The player's phone (press P), a chunky 90s handset with real keys and a sharp colour screen: a clock, a menu, and apps:
## FinFeed, Camera, Messages, Weather, Tank Monitor, Bank and Orders.

const W := 440.0
const H := 812.0
const SX := 24.0                      # where the screen sits in the body
const SY := 84.0
const SW := 392.0                     # screen size
const SH := 544.0
const TOP := 34.0                     # status line on the screen
const WALL := preload("res://assets/phone_wall.jpg")
const PLASTIC := Color(0.15, 0.42, 0.45)

const APPS := [
	{"id": "finfeed", "name": "FinFeed", "c0": Color(0.16, 0.7, 0.85), "c1": Color(0.08, 0.36, 0.7)},
	{"id": "camera", "name": "Camera", "c0": Color(0.42, 0.44, 0.48), "c1": Color(0.2, 0.21, 0.24)},
	{"id": "messages", "name": "Messages", "c0": Color(0.36, 0.88, 0.42), "c1": Color(0.12, 0.62, 0.25)},
	{"id": "weather", "name": "Weather", "c0": Color(0.38, 0.72, 1.0), "c1": Color(0.12, 0.38, 0.85)},
	{"id": "monitor", "name": "Tanks", "c0": Color(0.25, 0.86, 0.78), "c1": Color(0.05, 0.45, 0.48)},
	{"id": "bank", "name": "Bank", "c0": Color(0.98, 0.78, 0.3), "c1": Color(0.85, 0.45, 0.08)},
	{"id": "orders", "name": "Orders", "c0": Color(1.0, 0.45, 0.45), "c1": Color(0.75, 0.15, 0.3)},
]

var hud
var main
var screen: Control
var content: Control
var status_time: Label
var app := ""
var home_clock: Label
var order_search := ""

func setup(p_hud, start_app := "") -> void:
	hud = p_hud
	main = hud.main
	custom_minimum_size = Vector2(W, H)
	anchor_left = 0.74
	anchor_right = 0.74
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -W * 0.5
	offset_right = W * 0.5
	offset_top = -H * 0.5 + 22.0           # room for the antenna
	offset_bottom = H * 0.5 + 22.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_body()
	Game.message_received.connect(_on_message)
	Game.state_changed.connect(_on_state)
	if start_app != "":
		open_app(start_app)
	else:
		go_home()
	# slide up into view
	position.y += 120.0
	modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "position:y", position.y - 120.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.15)

func _exit_tree() -> void:
	if Game.message_received.is_connected(_on_message):
		Game.message_received.disconnect(_on_message)
	if Game.state_changed.is_connected(_on_state):
		Game.state_changed.disconnect(_on_state)
	if get_tree().node_added.is_connected(_screen_style):
		get_tree().node_added.disconnect(_screen_style)

# ------------------------------------------------------------------ body
class Frame extends Control:
	## A chunky plastic handset: stubby antenna, moulded body, earpiece slots and the dark window round the screen.
	func _box(r: Rect2, c: Color, rad: int, line := Color.TRANSPARENT, w := 0) -> void:
		var b := StyleBoxFlat.new()
		b.bg_color = c
		b.set_corner_radius_all(rad)
		b.border_color = line
		b.set_border_width_all(w)
		draw_style_box(b, r)
	func _draw() -> void:
		var c := PLASTIC
		# antenna: a rubber stub on a collar
		_box(Rect2(size.x - 96, -46, 34, 110), Color(0.1, 0.1, 0.12), 15)
		for i in range(6):
			draw_rect(Rect2(size.x - 94, -26 + i * 7, 30, 2), Color(0.22, 0.22, 0.25))
		draw_rect(Rect2(size.x - 90, -36, 5, 50), Color(1, 1, 1, 0.1))
		_box(Rect2(size.x - 102, -4, 46, 30), c.darkened(0.3), 8)
		# volume rocker
		_box(Rect2(-6, 150, 14, 92), c.darkened(0.45), 5)
		draw_rect(Rect2(-6, 194, 8, 3), c.darkened(0.65))
		# body: dark underside, then the shell, then a lighter moulded edge
		var sh := StyleBoxFlat.new()
		sh.bg_color = c.darkened(0.55)
		sh.set_corner_radius_all(58)
		sh.shadow_color = Color(0, 0, 0, 0.45)
		sh.shadow_size = 24
		sh.shadow_offset = Vector2(0, 10)
		draw_style_box(sh, Rect2(Vector2(0, 5), size))
		_box(Rect2(Vector2.ZERO, size - Vector2(0, 3)), c, 58, c.lightened(0.22), 3)
		_box(Rect2(Vector2(9, 9), size - Vector2(18, 21)), Color(0, 0, 0, 0), 50, c.darkened(0.14), 2)
		# the light catching the plastic along the left and the top
		_box(Rect2(14, 60, 5, 380), Color(1, 1, 1, 0.13), 3)
		_box(Rect2(70, 11, 180, 4), Color(1, 1, 1, 0.2), 2)
		# earpiece
		for i in range(5):
			_box(Rect2(size.x * 0.5 - 44 + i * 20, 24, 8, 16), Color(0.03, 0.08, 0.09), 4)
		# window
		_box(Rect2(SX - 17, SY - 32, SW + 34, SH + 50), Color(0.05, 0.05, 0.07), 24, Color(0.55, 0.62, 0.62), 2)
		var f := preload("res://assets/righteous.woff2")
		draw_string(f, Vector2(SX, SY - 11), "FINTEL", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.95, 0.95, 0.9))
		draw_string(f, Vector2(SX + 72, SY - 11), "90", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1.0, 0.35, 0.62))
		draw_circle(Vector2(SX + SW - 8, SY - 17), 4.0, Color(0.3, 1.0, 0.45))
		# the store's three stripes, printed under the window
		for i in range(3):
			draw_rect(Rect2(26, SY + SH + 24 + i * 5, size.x - 52, 3), [Color(1.0, 0.27, 0.62), Color(0.55, 0.28, 0.85), Color(0.2, 0.8, 0.75)][i])
		# microphone
		for i in range(3):
			draw_circle(Vector2(size.x * 0.5 - 12 + i * 12, size.y - 19), 2.5, Color(0.03, 0.08, 0.09))

class StatusIcons extends Control:
	## Signal bars, wifi and battery in the status bar.
	func _draw() -> void:
		var c := Color(1, 1, 1, 0.95)
		for i in range(4):
			var h := 4.0 + i * 2.5
			draw_rect(Rect2(i * 5.0, 13.0 - h, 3.5, h), c)
		for i in range(3):
			draw_arc(Vector2(33, 14), 4.0 + i * 4.0, -PI * 0.75, -PI * 0.25, 8, c, 1.8)
		var b := Rect2(48, 3, 24, 11)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0)
		sb.border_color = Color(1, 1, 1, 0.6)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(3)
		draw_style_box(sb, b)
		draw_rect(Rect2(50, 5, 17, 7), c)
		draw_rect(Rect2(73, 6, 2, 5), Color(1, 1, 1, 0.6))

class AppIcon extends Control:
	## A rounded, gradient app tile with a drawn glyph and an optional red badge.
	var id := ""
	var c0 := Color.WHITE
	var c1 := Color.GRAY
	var badge := 0
	var hover := false
	func _init() -> void:
		custom_minimum_size = Vector2(66, 66)
		mouse_entered.connect(func(): hover = true; queue_redraw())
		mouse_exited.connect(func(): hover = false; queue_redraw())
	func _draw() -> void:
		var s := size.x
		var y := 0.0
		# vertical gradient tile with rounded corners (drawn as strips)
		var r := 15.0
		while y < s:
			var ins := 0.0
			if y < r:
				ins = r - sqrt(maxf(0.0, r * r - (r - y) * (r - y)))
			elif y > s - r:
				var yy := s - y
				ins = r - sqrt(maxf(0.0, r * r - (r - yy) * (r - yy)))
			draw_rect(Rect2(ins, y, s - ins * 2.0, 1.0), c0.lerp(c1, y / s).lightened(0.12 if hover else 0.0))
			y += 1.0
		var w := Color(1, 1, 1)
		var m := Vector2(s, s) * 0.5
		match id:
			"finfeed":
				var body := PackedVector2Array()
				for k in range(20):
					var a := TAU * k / 20.0
					body.append(m + Vector2(4 + cos(a) * 17.0, sin(a) * 10.0))
				draw_colored_polygon(body, w)
				draw_colored_polygon(PackedVector2Array([m + Vector2(-11, 0), m + Vector2(-24, -11), m + Vector2(-24, 11)]), w)
				draw_circle(m + Vector2(13, -2), 2.6, c1)
			"camera":
				var sb := StyleBoxFlat.new()
				sb.bg_color = Color(0.12, 0.12, 0.14)
				sb.set_corner_radius_all(6)
				draw_style_box(sb, Rect2(m + Vector2(-21, -12), Vector2(42, 28)))
				draw_rect(Rect2(m + Vector2(-8, -17), Vector2(16, 6)), Color(0.12, 0.12, 0.14))
				draw_circle(m + Vector2(0, 2), 10.0, Color(0.85, 0.87, 0.9))
				draw_circle(m + Vector2(0, 2), 6.5, Color(0.15, 0.3, 0.55))
				draw_circle(m + Vector2(-2, 0), 2.0, Color(1, 1, 1, 0.8))
			"messages":
				var sb := StyleBoxFlat.new()
				sb.bg_color = w
				sb.set_corner_radius_all(14)
				draw_style_box(sb, Rect2(m + Vector2(-20, -15), Vector2(40, 27)))
				draw_colored_polygon(PackedVector2Array([m + Vector2(-12, 8), m + Vector2(-18, 19), m + Vector2(-3, 11)]), w)
			"weather":
				draw_circle(m + Vector2(6, -6), 11.0, Color(1.0, 0.85, 0.25))
				for k in range(8):
					var a := TAU * k / 8.0
					draw_line(m + Vector2(6, -6) + Vector2(cos(a), sin(a)) * 14.0, m + Vector2(6, -6) + Vector2(cos(a), sin(a)) * 18.0, Color(1.0, 0.85, 0.25), 2.5)
				for p in [Vector3(-8, 8, 9), Vector3(2, 4, 11), Vector3(12, 9, 8)]:
					draw_circle(m + Vector2(p.x, p.y), p.z, w)
				draw_rect(Rect2(m + Vector2(-16, 8), Vector2(36, 9)), w)
			"monitor":
				var pts := PackedVector2Array([m + Vector2(-22, 4), m + Vector2(-10, 4), m + Vector2(-5, -12), m + Vector2(2, 16), m + Vector2(8, -2), m + Vector2(12, 4), m + Vector2(22, 4)])
				draw_polyline(pts, w, 3.2, true)
			"bank":
				var f := ThemeDB.fallback_font
				draw_string(f, m + Vector2(-11, 14), "$", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, w)
			"orders":
				draw_polyline(PackedVector2Array([m + Vector2(-22, -14), m + Vector2(-15, -14), m + Vector2(-8, 8), m + Vector2(16, 8), m + Vector2(21, -8), m + Vector2(-12, -8)]), w, 3.0, true)
				draw_circle(m + Vector2(-5, 15), 3.5, w)
				draw_circle(m + Vector2(13, 15), 3.5, w)
		if badge > 0:
			var bc := Vector2(s - 4, 4)
			draw_circle(bc, 11.0, Color(1.0, 0.23, 0.2))
			var f2 := ThemeDB.fallback_font
			var txt := str(badge) if badge < 10 else "9+"
			var tw := f2.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			draw_string(f2, bc + Vector2(-tw * 0.5, 5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)

class Key extends Button:
	## A rubber key that goes down when pressed.
	var face := Color(0.88, 0.86, 0.78)
	var ink := Color(0.12, 0.12, 0.16)
	var label := ""
	var small := ""
	var arrow := 0              # 1 up, -1 down
	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		for sg in [mouse_entered, mouse_exited, button_down, button_up]:
			sg.connect(queue_redraw)
	func _draw() -> void:
		var dn := 3.0 if button_pressed else 0.0
		var b := StyleBoxFlat.new()
		b.set_corner_radius_all(int(minf(size.x, size.y) * 0.42))
		b.bg_color = PLASTIC.darkened(0.6)
		draw_style_box(b, Rect2(-2, -1, size.x + 4, size.y + 5))
		b = b.duplicate()
		b.bg_color = face.darkened(0.3)
		draw_style_box(b, Rect2(0, 3, size.x, size.y - 1))
		b = b.duplicate()
		b.bg_color = face.lightened(0.12 if is_hovered() else 0.0)
		draw_style_box(b, Rect2(0, dn, size.x, size.y - 3))
		var f := preload("res://assets/righteous.woff2")
		var m := Vector2(size.x * 0.5, size.y * 0.5 + dn - 1.5)
		if arrow != 0:
			draw_colored_polygon(PackedVector2Array([m + Vector2(-9, 5 * arrow), m + Vector2(9, 5 * arrow), m + Vector2(0, -7 * arrow)]), ink)
			return
		var fs := 21 if label.length() < 2 else 16
		var wd := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var ws := f.get_string_size(small, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var x := m.x - (wd + (ws + 5.0 if small != "" else 0.0)) * 0.5
		draw_string(f, Vector2(x, m.y + fs * 0.36), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		if small != "":
			draw_string(f, Vector2(x + wd + 5.0, m.y + 4), small, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ink.lightened(0.25))

var wallpaper: TextureRect

func _build_body() -> void:
	var frame := Frame.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	screen = Control.new()
	screen.position = Vector2(SX, SY)
	screen.size = Vector2(SW, SH)
	screen.clip_contents = true
	add_child(screen)
	screen.theme = _screen_theme()
	get_tree().node_added.connect(_screen_style)
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.08, 0.11)
	bg.size = screen.size
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(bg)
	wallpaper = TextureRect.new()
	wallpaper.texture = WALL
	wallpaper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wallpaper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	wallpaper.size = screen.size
	wallpaper.modulate = Color(0.72, 0.76, 0.82)      # calm enough to read the names on
	wallpaper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(wallpaper)
	content = Control.new()
	content.position = Vector2(0, TOP)
	content.size = Vector2(SW, SH - TOP)
	screen.add_child(content)
	status_time = hud._lbl("", 17, Color.WHITE)
	status_time.position = Vector2(14, 4)
	screen.add_child(status_time)
	var icons := StatusIcons.new()
	icons.position = Vector2(SW - 88, 8)
	icons.size = Vector2(84, 20)
	icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(icons)
	# a hint of light on the glass
	var glass := TextureRect.new()
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0.07), Color(1, 1, 1, 0.015), Color(1, 1, 1, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.32, 0.34])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_to = Vector2(1, 1)
	glass.texture = gt
	glass.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glass.size = screen.size
	glass.z_index = 1
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(glass)
	# keys: menu, up and down on the left, the number pad on the right, hang up at the bottom
	var ky := SY + SH + 42.0
	_key(Rect2(32, ky, 128, 34), "MENU", "", go_home, Color(0.24, 0.74, 0.7))
	_key(Rect2(32, ky + 44, 60, 34), "", "", func(): _scroll_by(-120), Color(0.88, 0.86, 0.78), 1)
	_key(Rect2(100, ky + 44, 60, 34), "", "", func(): _scroll_by(120), Color(0.88, 0.86, 0.78), -1)
	_key(Rect2(32, ky + 88, 128, 34), "HANG UP", "", func(): hud.close_panel(), Color(0.93, 0.27, 0.42))
	for i in range(9):
		var n := i + 1
		var nm: String = ["", "ABC", "DEF", "GHI", "JKL", "MNO", "PQRS", "TUV", "WXYZ"][i]
		@warning_ignore("integer_division")
		_key(Rect2(182 + (i % 3) * 76, ky + (i / 3) * 44, 68, 34), str(n), nm, func(): _press(n), Color(0.88, 0.86, 0.78))
	_update_status()

func _key(r: Rect2, label: String, small: String, cb: Callable, face: Color, arrow := 0) -> void:
	var k := Key.new()
	k.position = r.position
	k.size = r.size
	k.label = label
	k.small = small
	k.face = face
	k.arrow = arrow
	k.pressed.connect(func(): Sfx.play("click", -12.0, 1.6))
	k.pressed.connect(cb)
	add_child(k)

## Number keys open the apps, on the phone or on the keyboard.
func _press(n: int) -> void:
	if n >= 1 and n <= APPS.size():
		open_app(APPS[n - 1].id)

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo or get_viewport().gui_get_focus_owner() is LineEdit:
		return
	var n: int = e.keycode - KEY_0
	if n >= 0 and n <= 9:
		Sfx.play("click", -12.0, 1.6)
		if n == 0:
			go_home()
		else:
			_press(n)
		get_viewport().set_input_as_handled()

func _scroll_by(d: int) -> void:
	for sc in content.find_children("*", "ScrollContainer", true, false):
		if not sc.is_queued_for_deletion():
			sc.scroll_vertical += d

## Smooth letters and soft round buttons on this screen; the pixel look is for the shop computer.
func _screen_theme() -> Theme:
	var t := Theme.new()
	t.default_font = ThemeDB.fallback_font
	t.default_font_size = 16
	for st in [["normal", Color(0.13, 0.42, 0.72)], ["hover", Color(0.2, 0.54, 0.88)], ["pressed", Color(0.09, 0.3, 0.54)], ["disabled", Color(0.2, 0.23, 0.28)]]:
		var b := StyleBoxFlat.new()
		b.bg_color = st[1]
		b.set_corner_radius_all(9)
		b.set_content_margin_all(6)
		b.content_margin_left = 12
		b.content_margin_right = 12
		t.set_stylebox(st[0], "Button", b)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.6, 0.64, 0.7))
	var le := StyleBoxFlat.new()
	le.bg_color = Color(1, 1, 1, 0.1)
	le.set_corner_radius_all(10)
	le.set_content_margin_all(8)
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", StyleBoxEmpty.new())
	for st in ["scroll", "grabber", "grabber_highlight", "grabber_pressed"]:
		var b := StyleBoxFlat.new()
		b.bg_color = Color(1, 1, 1, 0.04 if st == "scroll" else (0.3 if st == "grabber" else 0.5))
		b.set_corner_radius_all(3)
		b.content_margin_left = 3
		b.content_margin_right = 3
		t.set_stylebox(st, "VScrollBar", b)
	return t

## The windows' text sizes are made for the pixel letters; these letters are bigger.
func _screen_style(n: Node) -> void:
	if n is TextureRect and n.has_meta("photo") and is_instance_valid(screen) and screen.is_ancestor_of(n):
		var tex: Texture2D = n.texture
		n.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		n.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				show_photo(tex))
		return
	if n is Label and is_instance_valid(screen) and screen.is_ancestor_of(n) and not n.has_meta("sized"):
		n.set_meta("sized", true)
		n.add_theme_font_size_override("font_size", roundi(n.get_theme_font_size("font_size") / Retro.PX))

var big_photo: Panel
## A photo from the feed, large, next to the phone. Click it to put it away.
func show_photo(tex: Texture2D) -> void:
	if is_instance_valid(big_photo):
		big_photo.queue_free()
	big_photo = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.97, 0.96, 0.92)
	sb.set_corner_radius_all(4)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 18
	big_photo.add_theme_stylebox_override("panel", sb)
	var room := maxf(global_position.x - 60.0, 420.0)
	var w := minf(room, 980.0)
	big_photo.size = Vector2(w, (w - 28.0) * 9.0 / 16.0 + 28.0)
	big_photo.position = Vector2(-room - 20.0 + (room - w) * 0.5, (H - big_photo.size.y) * 0.5 - 20.0)
	var tr := TextureRect.new()
	tr.texture = tex
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.position = Vector2(14, 14)
	tr.size = big_photo.size - Vector2(28, 28)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	big_photo.add_child(tr)
	big_photo.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	big_photo.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			big_photo.queue_free())
	add_child(big_photo)

func _process(_d: float) -> void:
	_update_status()

func _update_status() -> void:
	var tm := Game.fmt_time(Game.minutes).replace(" AM", "").replace(" PM", "")
	if status_time:
		status_time.text = tm
	if app == "" and is_instance_valid(home_clock):
		home_clock.text = tm

func _clear() -> void:
	if is_instance_valid(big_photo):
		big_photo.queue_free()
	for c in content.get_children():
		c.queue_free()

func _on_message(_m: Dictionary) -> void:
	if app == "" or app == "messages":
		_refresh()

func _on_state() -> void:
	if app in ["", "bank", "monitor"]:
		_refresh()

func _refresh() -> void:
	if app == "":
		go_home()
	else:
		open_app(app)

# ------------------------------------------------------------------ home screen
func go_home() -> void:
	app = ""
	wallpaper.visible = true
	_clear()
	var v := VBoxContainer.new()
	v.position = Vector2(16, 0)
	v.size = Vector2(SW - 32, content.size.y)
	v.add_theme_constant_override("separation", 6)
	content.add_child(v)
	# big lock-screen style clock
	var clock: Label = hud._lbl(Game.fmt_time(Game.minutes).replace(" AM", "").replace(" PM", ""), 58, Color(1, 1, 1))
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for l: Label in [clock]:
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
		l.add_theme_constant_override("shadow_offset_y", 3)
	v.add_child(clock)
	home_clock = clock
	var wx: Dictionary = Game.WEATHER.get(Game.weather, Game.WEATHER.sunny)
	var date: Label = hud._lbl("Day %d  -  %s %d°" % [Game.day, wx.name, int(wx.temp)], 18, Color(0.9, 0.97, 1))
	clock.custom_minimum_size.y = 62
	date.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	date.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(date)
	# a notification card for the latest unread text
	var unread := Game.unread_count()
	if unread > 0:
		var m: Dictionary = Game.messages[0]
		var card := _card(Color(0.05, 0.1, 0.16, 0.62))
		var cv := VBoxContainer.new()
		card.add_child(cv)
		cv.add_child(hud._lbl("MESSAGES  -  %d new" % unread, 13, Color(0.85, 0.95, 1)))
		var tl: Label = hud._lbl("%s: %s" % [m.from, m.text], 15, Color.WHITE)
		tl.custom_minimum_size.x = SW - 80
		tl.clip_text = true
		tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cv.add_child(tl)
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.set_anchors_preset(Control.PRESET_FULL_RECT)
		b.pressed.connect(func(): open_app("messages"))
		card.add_child(b)
		v.add_child(card)
	var gap := Control.new()
	gap.custom_minimum_size.y = 10
	v.add_child(gap)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 32)
	grid.add_theme_constant_override("v_separation", 12)
	v.add_child(grid)
	for a in APPS:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 4)
		var ic := AppIcon.new()
		ic.id = a.id
		ic.c0 = a.c0
		ic.c1 = a.c1
		ic.badge = _badge(a.id)
		ic.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var id: String = a.id
		ic.gui_input.connect(func(ev):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				Sfx.play("click", -10.0, 1.3)
				open_app(id))
		cell.add_child(ic)
		var nl: Label = hud._lbl(a.name, 13, Color.WHITE)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.custom_minimum_size.x = 66
		nl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
		cell.add_child(nl)
		grid.add_child(cell)

func _badge(id: String) -> int:
	match id:
		"messages":
			return Game.unread_count()
		"bank":
			return Game.unpaid_bills().size()
		"monitor":
			var n := 0
			for t in main.tanks:
				if not t.needs().is_empty():
					n += 1
			return n
		"orders":
			return 1 if not Game.deal.is_empty() and int(Game.deal.get("day", -1)) == Game.day else 0
	return 0

func _card(col: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	pc.add_theme_stylebox_override("panel", sb)
	return pc

# ------------------------------------------------------------------ apps
## App screen: a header with a back arrow, and the body returned for the app to fill.
func _app_frame(title: String, scroll := true) -> VBoxContainer:
	_clear()
	wallpaper.visible = false
	var outer := VBoxContainer.new()
	outer.position = Vector2(12, 2)
	outer.size = Vector2(SW - 24, content.size.y - 6)
	outer.add_theme_constant_override("separation", 8)
	content.add_child(outer)
	var head := HBoxContainer.new()
	var back: Button = hud._btn("< Menu", go_home)
	back.flat = true
	back.add_theme_color_override("font_color", Color(0.45, 0.8, 1.0))
	head.add_child(back)
	var t: Label = hud._lbl(title, 20, Color.WHITE)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(t)
	var sp := Control.new()
	sp.custom_minimum_size.x = 70
	head.add_child(sp)
	outer.add_child(head)
	if not scroll:
		return outer
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(sc)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	sc.add_child(body)
	return body

func _wrap(text: String, size := 15, col := Color.WHITE, width := SW - 64) -> Label:
	var l: Label = hud._lbl(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l

func open_app(id: String) -> void:
	app = id
	match id:
		"finfeed":
			var body := _app_frame("FinFeed", false)
			hud._feed_view(body, SW - 28)
		"camera":
			hud.start_photo_mode()
		"messages":
			_messages()
		"weather":
			_weather()
		"monitor":
			_monitor()
		"bank":
			_bank()
		"orders":
			_orders()

func _messages() -> void:
	var body := _app_frame("Messages")
	if Game.messages.is_empty():
		body.add_child(_wrap("No messages yet.", 16, Color(0.7, 0.75, 0.8)))
	for m in Game.messages:
		var col := Color(0.2, 0.25, 0.32)
		match m.get("kind", ""):
			"alert": col = Color(0.4, 0.22, 0.2)
			"job": col = Color(0.36, 0.28, 0.12)
			"deal": col = Color(0.18, 0.32, 0.22)
			"family": col = Color(0.3, 0.22, 0.36)
		var card := _card(col)
		var v := VBoxContainer.new()
		card.add_child(v)
		var top := HBoxContainer.new()
		var who: Label = hud._lbl(m.from, 15, Color(1, 1, 1) if m.read else Color(0.55, 0.9, 1.0))
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(who)
		top.add_child(hud._lbl("Day %d, %s" % [m.day, Game.fmt_time(float(m.min))], 12, Color(0.7, 0.75, 0.8)))
		v.add_child(top)
		v.add_child(_wrap(m.text, 15, Color(0.92, 0.95, 0.98), SW - 80))
		body.add_child(card)
	for m in Game.messages:
		m.read = true

func _weather_glyph(w: String) -> String:
	return String(Game.WEATHER.get(w, Game.WEATHER.sunny).name)

func _weather() -> void:
	var body := _app_frame("Weather")
	var wx: Dictionary = Game.WEATHER.get(Game.weather, Game.WEATHER.sunny)
	var big: Label = hud._lbl("%d°" % int(wx.temp), 76, Color.WHITE)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(big)
	var nm: Label = hud._lbl(wx.name, 26, Color(0.85, 0.95, 1))
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(nm)
	var note := _wrap(wx.note + "  (customers x%.2f)" % float(wx.mult), 15, Color(0.75, 0.85, 0.95))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(note)
	body.add_child(hud._lbl("Next days", 17, Color(0.7, 0.8, 0.9)))
	for i in range(Game.forecast.size()):
		var f: Dictionary = Game.WEATHER.get(Game.forecast[i], Game.WEATHER.sunny)
		var card := _card(Color(1, 1, 1, 0.08))
		var row := HBoxContainer.new()
		card.add_child(row)
		var d: Label = hud._lbl("Day %d" % (Game.day + i + 1), 16, Color.WHITE)
		d.custom_minimum_size.x = 80
		row.add_child(d)
		var n: Label = hud._lbl(f.name, 16, Color(0.85, 0.95, 1))
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(n)
		row.add_child(hud._lbl("%d°" % int(f.temp), 16, Color.WHITE))
		body.add_child(card)
	var rn := Game.rain_now()
	if rn > 0.01:
		body.add_child(_wrap("Raining now (%s)." % ("heavy" if rn > 0.7 else ("moderate" if rn > 0.35 else "light")), 14, Color(0.75, 0.85, 0.95)))
	body.add_child(_wrap("Tip: stock up before sunny days, and use rainy days to clean tanks.", 14, Color(0.65, 0.75, 0.85)))

func _bar(frac: float, col: Color) -> Control:
	var bg := ColorRect.new()
	bg.color = Color(1, 1, 1, 0.1)
	bg.custom_minimum_size = Vector2(SW - 90, 7)
	var fg := ColorRect.new()
	fg.color = col
	fg.size = Vector2((SW - 90) * clampf(frac, 0.0, 1.0), 7)
	bg.add_child(fg)
	return bg

func _monitor() -> void:
	var body := _app_frame("Tank Monitor")
	if main.tanks.is_empty():
		body.add_child(_wrap("No tanks yet. Buy one from the store computer.", 16))
	for i in range(main.tanks.size()):
		var t = main.tanks[i]
		var nd: Array = t.needs()
		var card := _card(Color(0.32, 0.16, 0.14, 0.9) if not nd.is_empty() else Color(1, 1, 1, 0.08))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 3)
		card.add_child(v)
		var top := HBoxContainer.new()
		var nm: Label = hud._lbl("Tank %d  -  %s" % [i + 1, Data.FIXTURES[t.fdata.type].name.replace(" Display Tank", "").replace(" Tank", "")], 15, Color.WHITE)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(nm)
		top.add_child(hud._lbl("%d fish" % t.living_fish().size(), 14, Color(0.75, 0.85, 0.95)))
		v.add_child(top)
		var q: float = t.quality()
		v.add_child(hud._lbl("Water quality %d%%" % int(q), 13, Color(0.75, 0.85, 0.95)))
		v.add_child(_bar(q / 100.0, Color(0.3, 0.85, 0.5) if q >= 60.0 else (Color(1.0, 0.75, 0.25) if q >= 40.0 else Color(1.0, 0.35, 0.3))))
		v.add_child(hud._lbl("Algae %d%%    Hunger %d%%    Sick %d" % [int(t.td.algae), int(t.avg_hunger()), t.sick_count()], 13, Color(0.75, 0.85, 0.95)))
		if not nd.is_empty():
			v.add_child(hud._lbl("Needs: " + ", ".join(nd).to_lower(), 14, Color(1.0, 0.7, 0.6)))
		else:
			v.add_child(hud._lbl("All good", 14, Color(0.5, 1.0, 0.6)))
		body.add_child(card)

func _bank() -> void:
	var body := _app_frame("Bank")
	var card := _card(Color(0.95, 0.6, 0.15, 0.25))
	var v := VBoxContainer.new()
	card.add_child(v)
	v.add_child(hud._lbl("Business checking", 14, Color(1, 0.9, 0.75)))
	v.add_child(hud._lbl(Mk.money(Game.money), 40, Color.WHITE))
	body.add_child(card)
	var t: Dictionary = Game.today
	var spent: float = float(t.get("stock_spent", 0.0)) + float(t.get("wages", 0.0)) + float(t.get("other_spent", 0.0)) + float(t.get("bills_paid", 0.0))
	body.add_child(hud._lbl("Today", 17, Color(0.7, 0.8, 0.9)))
	body.add_child(_row("Sales", "+" + Mk.money(float(t.get("revenue", 0.0))), Color(0.5, 1.0, 0.6)))
	body.add_child(_row("Spent", "-" + Mk.money(spent), Color(1.0, 0.6, 0.55)))
	body.add_child(_row("Customers", str(int(t.get("customers", 0))), Color.WHITE))
	body.add_child(hud._lbl("Bills", 17, Color(0.7, 0.8, 0.9)))
	var bills: Array = Game.unpaid_bills()
	if bills.is_empty():
		body.add_child(hud._lbl("All paid up!", 15, Color(0.5, 1.0, 0.6)))
	for b in bills:
		var bc := _card(Color(0.4, 0.15, 0.13, 0.9) if Game.day > int(b.due) else Color(1, 1, 1, 0.08))
		var row := HBoxContainer.new()
		bc.add_child(row)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(hud._lbl("%s  %s" % [b.kind, Mk.money(float(b.amount))], 15, Color.WHITE))
		var late: bool = Game.day > int(b.due)
		info.add_child(hud._lbl("LATE! was due day %d" % int(b.due) if late else "Due day %d" % int(b.due), 12, Color(1, 0.6, 0.55) if late else Color(0.75, 0.85, 0.95)))
		row.add_child(info)
		var bill: Dictionary = b
		row.add_child(hud._btn("Pay", func():
			if Game.pay_bill(bill):
				Sfx.play("kaching", -6.0)
			_bank(), not Game.can_afford(float(b.amount))))
		body.add_child(bc)

func _row(a: String, b: String, col: Color) -> HBoxContainer:
	var r := HBoxContainer.new()
	var l: Label = hud._lbl(a, 15, Color(0.85, 0.9, 0.95))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(l)
	r.add_child(hud._lbl(b, 15, col))
	return r

## Everything sellable that's on the shelves or in storage, as unit counts.
func _stock_counts() -> Dictionary:
	var out := {}
	for k in Game.backstock:
		out[k] = int(Game.backstock[k])
	for s in main.shelves + main.vendors:
		for sl in s.sd.slots:
			if sl.pid != "":
				out[sl.pid] = int(out.get(sl.pid, 0)) + int(sl.count)
	return out

func _orders() -> void:
	var body := _app_frame("Orders")
	if not Game.deal.is_empty() and int(Game.deal.get("day", -1)) == Game.day:
		var dc := _card(Color(0.18, 0.4, 0.24, 0.95))
		dc.add_child(_wrap("TODAY'S DEAL: %d%% off %s" % [int(float(Game.deal.pct) * 100), "live fish" if Game.deal.cat == "Fish" else Game.deal.cat.to_lower()], 15, Color(0.75, 1, 0.8)))
		body.add_child(dc)
	body.add_child(_wrap("Order on the go. Mobile orders cost %d%% extra; the store computer has no fee." % int(Game.MOBILE_FEE * 100), 13, Color(0.7, 0.8, 0.9)))
	var search := LineEdit.new()
	search.placeholder_text = "Search fish or supplies..."
	search.text = order_search
	search.clear_button_enabled = true
	body.add_child(search)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	body.add_child(list)
	var fill := func(q: String) -> void:
		order_search = q
		for c in list.get_children():
			c.queue_free()
		var stock := _stock_counts()
		var items := []
		q = q.strip_edges().to_lower()
		if q == "":
			# nothing typed: suggest what's running low
			for pid in stock:
				if Data.PRODUCTS.has(pid) and int(stock[pid]) < int(Data.PRODUCTS[pid].box) / 2:
					items.append(["product", pid])
			list.add_child(hud._lbl("Running low" if not items.is_empty() else "Nothing is running low. Search to order anything.", 14, Color(0.8, 0.9, 1.0)))
		else:
			for pid in Data.PRODUCTS:
				if Data.PRODUCTS[pid].name.to_lower().contains(q) or Data.PRODUCTS[pid].cat.to_lower().contains(q):
					items.append(["product", pid])
			for sp in Data.FISH:
				if Data.FISH[sp].name.to_lower().contains(q):
					items.append(["fish", sp])
		var shown := 0
		for it in items:
			if shown >= 30:
				break
			shown += 1
			list.add_child(_order_row(it[0], it[1], int(stock.get(it[1], 0))))
	search.text_changed.connect(fill)
	fill.call(order_search)

func _order_row(type: String, id: String, have: int) -> Control:
	var d: Dictionary = Data.PRODUCTS[id] if type == "product" else Data.FISH[id]
	var lic: String = d.get("lic", "")
	var card := _card(Color(1, 1, 1, 0.08))
	var row := HBoxContainer.new()
	card.add_child(row)
	row.add_theme_constant_override("separation", 8)
	row.add_child(Thumbs.rect(id, Vector2(48, 40)))
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var units: int = int(d.box) if type == "product" else int(d.batch)
	var nm := _wrap("%s  x%d" % [d.name, units], 14, Color.WHITE, SW - 226)
	info.add_child(nm)
	var cost := Game.unit_order_cost(type, id) * (1.0 + Game.MOBILE_FEE)
	var off := Game.deal_for(type, id)
	var sub := "%s%s" % [Mk.money(cost), ("  (-%d%% deal)" % int(off * 100)) if off > 0.0 else ""]
	if type == "product":
		sub += "   in stock: %d" % have
	info.add_child(hud._lbl(sub, 12, Color(0.6, 1.0, 0.7) if off > 0.0 else Color(0.75, 0.85, 0.95)))
	row.add_child(info)
	if not Game.is_unlocked(lic):
		row.add_child(hud._lbl("Locked", 13, Color(1, 0.6, 0.5)))
	else:
		row.add_child(hud._btn("Order", func():
			if Game.place_order([{"type": type, "id": id, "count": 1}], Game.MOBILE_FEE):
				Sfx.play("kaching", -8.0)
			else:
				Sfx.play("error", -6.0)
				Game.emit_signal("notify", "Not enough money for that order.", Color(1, 0.5, 0.4)), not Game.can_afford(cost)))
	return card
