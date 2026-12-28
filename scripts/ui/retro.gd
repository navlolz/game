class_name Retro
extends RefCounted
## The theme of every window: Inter for the letters, glass and light cards (see Fun), soft pills, sliders and switches,
## and the shop's all-in-one computer.

const FONT := preload("res://assets/ui_text.tres")
const HEAD := preload("res://assets/ui_head.tres")
static func mono() -> Font:
	return FONT

const PX := 1.0

static func _dot(n: int, col: Color, shadow := 0.0) -> Image:
	var im := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var r := n * 0.5 - (3.0 if shadow > 0.0 else 0.5)
	for y in range(n):
		for x in range(n):
			var d := Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5).length()
			var a := clampf(r - d + 0.5, 0.0, 1.0)
			var c := Color(0, 0, 0, shadow * clampf((n * 0.5 - d) / 3.0, 0.0, 1.0)).lerp(col, a)
			c.a = maxf(c.a, a)
			im.set_pixel(x, y, c)
	return im

static func _knob(col: Color) -> ImageTexture:
	return ImageTexture.create_from_image(_dot(28, col, 0.22))

## An on/off switch: a pill with a white knob.
static func _switch(on: bool, dim := false) -> ImageTexture:
	var w := 50
	var h := 30
	var im := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var back: Color = Fun.GREEN if on else Color(0.55, 0.56, 0.6)
	var k := Vector2(w - h * 0.5 if on else h * 0.5, h * 0.5)
	for y in range(h):
		for x in range(w):
			var p := Vector2(x + 0.5, y + 0.5)
			var near := Vector2(clampf(p.x, h * 0.5, w - h * 0.5), h * 0.5)
			var c := back
			c = c.lerp(Color.WHITE, clampf(12.5 - p.distance_to(k), 0.0, 1.0))
			c.a = clampf(h * 0.5 - p.distance_to(near) + 0.5, 0.0, 1.0) * (0.45 if dim else 1.0)
			im.set_pixel(x, y, c)
	return ImageTexture.create_from_image(im)

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = FONT
	t.default_font_size = 16
	for c in ["Label", "Button", "LineEdit", "CheckButton", "CheckBox", "OptionButton"]:
		t.set_color("font_color", c, Color(0.98, 0.985, 1.0))
	t.set_color("default_color", "RichTextLabel", Color(0.98, 0.985, 1.0))
	t.set_stylebox("panel", "PanelContainer", Fun.flat(Color(0.1, 0.115, 0.15, 0.9), 22, 16.0))
	for c in ["Button", "OptionButton"]:
		var b := Fun.key(Button.new(), Fun.BLUE)
		for q in ["normal", "hover", "pressed", "disabled"]:
			t.set_stylebox(q, c, b.get_theme_stylebox(q))
		b.free()
		t.set_color("font_disabled_color", c, Color(1, 1, 1, 0.7))
		t.set_color("font_hover_color", c, Color.WHITE)
	for q in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(q, "CheckButton", StyleBoxEmpty.new())
	t.set_icon("checked", "CheckButton", _switch(true))
	t.set_icon("unchecked", "CheckButton", _switch(false))
	t.set_icon("checked_disabled", "CheckButton", _switch(true, true))
	t.set_icon("unchecked_disabled", "CheckButton", _switch(false, true))
	t.set_constant("h_separation", "CheckButton", 12)
	for q in [["slider", Color(0.5, 0.52, 0.58, 0.4)], ["grabber_area", Fun.BLUE], ["grabber_area_highlight", Fun.BLUE]]:
		var g := Fun.flat(q[1], 3, 0.0)
		g.content_margin_top = 3
		g.content_margin_bottom = 3
		t.set_stylebox(q[0], "HSlider", g)
	for q in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(q, "HSlider", _knob(Color.WHITE))
	var field := Fun.flat(Color(1, 1, 1, 0.92), 14, 7.0)
	field.content_margin_left = 14
	field.content_margin_right = 12
	field.set_border_width_all(1)
	field.border_color = Color(0.5, 0.52, 0.58, 0.3)
	t.set_stylebox("normal", "LineEdit", field)
	t.set_color("font_color", "LineEdit", Fun.INK)
	t.set_color("caret_color", "LineEdit", Fun.BLUE)
	t.set_color("font_placeholder_color", "LineEdit", Color(0.45, 0.46, 0.5, 0.85))
	t.set_color("clear_button_color", "LineEdit", Fun.SOFT)
	t.set_color("selection_color", "LineEdit", Color(Fun.BLUE, 0.3))
	t.set_stylebox("focus", "LineEdit", StyleBoxEmpty.new())
	for c in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", c, Fun.flat(Color(1, 1, 1, 0.05), 4, 4.0))
		for q in [["grabber", Color(1, 1, 1, 0.35)], ["grabber_highlight", Color(1, 1, 1, 0.55)], ["grabber_pressed", Color(1, 1, 1, 0.7)]]:
			t.set_stylebox(q[0], c, Fun.flat(q[1], 4, 4.0))
	var tip := Fun.flat(Color(0.1, 0.115, 0.15, 0.94), 10, 7.0)
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", Color.WHITE)
	return t

## The top of a window: its picture, its name and a round button to close it.
static func title_bar(text: String, close: Callable, col := Fun.BLUE, icon := "") -> PanelContainer:
	var bar := PanelContainer.new()
	var sb := StyleBoxEmpty.new()
	sb.content_margin_left = 20
	sb.content_margin_right = 14
	sb.content_margin_top = 13
	sb.content_margin_bottom = 0
	bar.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	bar.add_child(h)
	if icon != "":
		h.add_child(Fun.badge(icon, col, 38))
	var l := Fun.head(text, 23, Color.WHITE)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var x := round_button("cross", close)
	x.tooltip_text = "Close (Esc)"
	h.add_child(x)
	bar.set_meta("close", x)
	bar.set_meta("title", l)
	return bar

## A small round button with a picture.
static func round_button(icon: String, cb: Callable, d := 36.0, col := Color(1, 1, 1, 0.16)) -> Button:
	var x := Button.new()
	x.focus_mode = Control.FOCUS_NONE
	x.custom_minimum_size = Vector2(d, d)
	x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Fun.key(x, col, Color.WHITE, 0.0)
	for q in ["normal", "hover", "pressed", "disabled"]:
		var s: StyleBoxFlat = x.get_theme_stylebox(q)
		s.set_content_margin_all(0)
		s.shadow_size = 0
		s.set_border_width_all(0)
		s.set_corner_radius_all(int(d * 0.5))
	x.add_theme_stylebox_override("hover", Fun.flat(Color(1, 1, 1, 0.32), int(d * 0.5), 0.0))
	var g := Fun.pic(icon, d * 0.5, Color.WHITE)
	g.position = Vector2(d, d) * 0.25
	x.add_child(g)
	Fun.juice(x)
	x.pressed.connect(cb)
	return x

## The shop computer: a thin all-in-one with a black border round the picture and an aluminium chin.
class Monitor extends Control:
	const RIM := 18.0
	const CHIN := 62.0
	func _box(r: Rect2, c: Color, rad: int, line := Color.TRANSPARENT, w := 0) -> void:
		var b := Fun.flat(c, rad, 0.0)
		b.border_color = line
		b.set_border_width_all(w)
		draw_style_box(b, r)
	func _draw() -> void:
		var sh := Fun.flat(Color(0.7, 0.72, 0.75), 26, 0.0)
		sh.shadow_color = Color(0, 0, 0, 0.5)
		sh.shadow_size = 34
		sh.shadow_offset = Vector2(0, 14)
		draw_style_box(sh, Rect2(Vector2.ZERO, size))
		_box(Rect2(Vector2.ZERO, size), Color(0.84, 0.855, 0.875), 26, Color(0.95, 0.96, 0.98), 2)
		var top := Fun.flat(Color(0.015, 0.015, 0.02), 24, 0.0)
		top.corner_radius_bottom_left = 0
		top.corner_radius_bottom_right = 0
		draw_style_box(top, Rect2(2, 2, size.x - 4, size.y - CHIN + RIM - 4))
		draw_circle(Vector2(size.x * 0.5, RIM * 0.5 + 1.0), 2.5, Color(0.1, 0.12, 0.18))
		var c := Vector2(size.x * 0.5, size.y - 23.0)
		draw_texture_rect(Fun.pix("fish"), Rect2(c - Vector2(13, 13), Vector2(26, 26)), false, Color(0.52, 0.54, 0.58))

## Behind the computer: the room, out of focus.
class Desk extends Panel:
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		Fun.glass(self, Color(0.05, 0.07, 0.1, 0.45), 0.0, 0.0, 5.0)
		material.set_shader_parameter("bend", 0.0)
