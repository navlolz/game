extends Control
## The player's phone (press P): a slim modern smartphone. A home screen with widgets, apps and a dock, an island at the
## top that opens up when a text comes in, and apps: FinFeed, Camera, Messages, Weather, Tank Monitor, Bank and Orders.

const W := 408.0
const H := 836.0
const BEZEL := 11.0
const SW := W - BEZEL * 2.0          # screen size
const SH := H - BEZEL * 2.0
const RADIUS := 46.0
const TOP := 52.0                    # status bar
const WALL := preload("res://assets/phone_wall.jpg")
const LINK := Color(0.04, 0.52, 1.0)
const DIM := Color(0.62, 0.62, 0.66)
const CELL := Color(0.11, 0.11, 0.12)
const GOOD := Color(0.19, 0.82, 0.35)
const WARN := Color(1.0, 0.62, 0.04)
const BAD := Color(1.0, 0.27, 0.23)

const APPS := [
	{"id": "finfeed", "name": "FinFeed", "icon": "fish", "col": Color(0.1, 0.6, 0.86)},
	{"id": "camera", "name": "Camera", "icon": "camera", "col": Color(0.42, 0.43, 0.46)},
	{"id": "messages", "name": "Messages", "icon": "message", "col": Color(0.16, 0.76, 0.32)},
	{"id": "weather", "name": "Weather", "icon": "cloud", "col": Color(0.2, 0.56, 0.96)},
	{"id": "monitor", "name": "Tanks", "icon": "pulse", "col": Color(0.1, 0.66, 0.66)},
	{"id": "bank", "name": "Bank", "icon": "bank", "col": Color(0.12, 0.14, 0.2)},
	{"id": "orders", "name": "Orders", "icon": "cart", "col": Color(1.0, 0.5, 0.05)},
]
const DOCK := ["finfeed", "messages", "camera", "orders"]
const SKY := {"sunny": "sun", "partly": "cloud", "cloudy": "cloudy", "foggy": "fog", "rainy": "rain", "storm": "storm"}

var hud
var main
var screen: Control
var content: Control
var status_time: Label
var app := ""
var order_search := ""
var wallpaper: TextureRect
var back: Panel                       # behind an app
var island: Panel
var island_text: Label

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
	offset_top = -H * 0.5
	offset_bottom = H * 0.5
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
	tw.tween_property(self, "position:y", position.y - 120.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.15)

func _exit_tree() -> void:
	if Game.message_received.is_connected(_on_message):
		Game.message_received.disconnect(_on_message)
	if Game.state_changed.is_connected(_on_state):
		Game.state_changed.disconnect(_on_state)
	if get_tree().node_added.is_connected(_photo_click):
		get_tree().node_added.disconnect(_photo_click)

# ------------------------------------------------------------------ body
class Frame extends Control:
	## A titanium band, the black border round the screen, side buttons and the shadow.
	func _draw() -> void:
		var metal := Color(0.56, 0.55, 0.53)
		for q in [Rect2(size.x - 2, 210, 5, 92), Rect2(-3, 150, 5, 32), Rect2(-3, 206, 5, 58), Rect2(-3, 276, 5, 58)]:
			draw_style_box(Fun.flat(metal.darkened(0.25), 2, 0.0), q)
		var r := Rect2(Vector2.ZERO, size)
		var body := Fun.flat(metal, 58, 0.0)
		body.shadow_color = Color(0, 0, 0, 0.45)
		body.shadow_size = 30
		body.shadow_offset = Vector2(0, 12)
		draw_style_box(body, r)
		draw_style_box(Fun.flat(metal.lightened(0.3), 57, 0.0), r.grow(-1.0))
		draw_style_box(Fun.flat(metal.darkened(0.35), 56, 0.0), r.grow(-2.5))
		draw_style_box(Fun.flat(Color(0.005, 0.005, 0.008), 55, 0.0), r.grow(-3.5))

class StatusIcons extends Control:
	## Signal, wifi and battery.
	func _draw() -> void:
		var c := Color(1, 1, 1, 0.96)
		for i in range(4):
			var h := 4.0 + i * 2.6
			draw_style_box(Fun.flat(c, 1, 0.0), Rect2(i * 5.0, 13.0 - h, 3.4, h))
		for i in range(3):
			draw_arc(Vector2(33, 13.5), 2.0 + i * 4.0, -PI * 0.76, -PI * 0.24, 10, c, 2.2, true)
		var b := Fun.flat(Color(0, 0, 0, 0), 4, 0.0)
		b.border_color = Color(1, 1, 1, 0.5)
		b.set_border_width_all(1)
		draw_style_box(b, Rect2(48, 1, 25, 13))
		draw_style_box(Fun.flat(c, 2, 0.0), Rect2(50, 3, 17, 9))
		draw_style_box(Fun.flat(Color(1, 1, 1, 0.5), 1, 0.0), Rect2(74, 5, 2, 5))

func _build_body() -> void:
	var frame := Frame.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	get_tree().node_added.connect(_photo_click)
	screen = Control.new()
	screen.position = Vector2(BEZEL, BEZEL)
	screen.size = Vector2(SW, SH)
	screen.clip_contents = true
	add_child(screen)
	wallpaper = TextureRect.new()
	wallpaper.texture = WALL
	wallpaper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wallpaper.stretch_mode = TextureRect.STRETCH_SCALE
	wallpaper.size = screen.size
	wallpaper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wallpaper.material = ShaderMaterial.new()
	wallpaper.material.shader = preload("res://shaders/round_photo.gdshader")
	wallpaper.material.set_shader_parameter("size", screen.size)
	wallpaper.material.set_shader_parameter("rad", RADIUS)
	wallpaper.material.set_shader_parameter("shade", 0.22)
	screen.add_child(wallpaper)
	screen.add_child(Fun.look_again())        # the dock and the widgets are glass over the wallpaper
	back = Panel.new()
	back.add_theme_stylebox_override("panel", Fun.flat(Color.BLACK, int(RADIUS), 0.0))
	back.size = screen.size
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.visible = false
	screen.add_child(back)
	content = Control.new()
	content.position = Vector2(0, TOP)
	content.size = Vector2(SW, SH - TOP - 24)
	screen.add_child(content)
	status_time = Fun.head("", 16, Color.WHITE)
	status_time.position = Vector2(38, 15)
	screen.add_child(status_time)
	var icons := StatusIcons.new()
	icons.position = Vector2(SW - 108, 18)
	icons.size = Vector2(80, 18)
	icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(icons)
	island = Panel.new()
	island.add_theme_stylebox_override("panel", Fun.flat(Color.BLACK, 17, 0.0))
	island.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	island.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			open_app("messages"))
	island.clip_contents = true
	screen.add_child(island)
	_island_size(Vector2(112, 33))
	island_text = Fun.head("", 13, Color.WHITE)
	island_text.position = Vector2(52, 0)
	island_text.size = Vector2(SW - 90, 54)
	island_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	island_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	island_text.max_lines_visible = 2
	island_text.modulate.a = 0.0
	island.add_child(island_text)
	# the bar at the bottom: click it to go back to the home screen
	var home := Button.new()
	home.focus_mode = Control.FOCUS_NONE
	home.position = Vector2(SW * 0.5 - 80, SH - 22)
	home.size = Vector2(160, 20)
	home.tooltip_text = "Home"
	home.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "hover", "pressed"]:
		home.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var bar := Panel.new()
	bar.add_theme_stylebox_override("panel", Fun.flat(Color(1, 1, 1, 0.9), 3, 0.0))
	bar.position = Vector2(12, 9)
	bar.size = Vector2(136, 5)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	home.add_child(bar)
	home.pressed.connect(go_home)
	screen.add_child(home)
	_update_status()

func _island_size(s: Vector2) -> void:
	island.size = s
	island.position = Vector2((SW - s.x) * 0.5, 10)

var _island_tw: Tween
## The island opens up, shows something for a moment and closes again.
func island_show(icon: String, col: Color, text: String) -> void:
	if _island_tw:
		_island_tw.kill()
	for c in island.get_children():
		if c != island_text:
			c.queue_free()
	var b := Fun.badge(icon, col, 32)
	b.position = Vector2(12, 11)
	b.modulate.a = 0.0
	island.add_child(b)
	island_text.text = text
	(island.get_theme_stylebox("panel") as StyleBoxFlat).set_corner_radius_all(27)
	_island_tw = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_island_tw.tween_method(_island_size, island.size, Vector2(SW - 24, 54), 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_island_tw.parallel().tween_property(island_text, "modulate:a", 1.0, 0.2).set_delay(0.15)
	_island_tw.parallel().tween_property(b, "modulate:a", 1.0, 0.2).set_delay(0.15)
	_island_tw.tween_interval(3.2)
	_island_tw.tween_property(island_text, "modulate:a", 0.0, 0.12)
	_island_tw.parallel().tween_property(b, "modulate:a", 0.0, 0.12)
	_island_tw.tween_method(_island_size, Vector2(SW - 24, 54), Vector2(112, 33), 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_island_tw.tween_callback(func(): (island.get_theme_stylebox("panel") as StyleBoxFlat).set_corner_radius_all(17))

## Number keys open the apps, 0 goes home.
func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo or get_viewport().gui_get_focus_owner() is LineEdit:
		return
	var n: int = e.keycode - KEY_0
	if n >= 0 and n <= 9:
		Sfx.play("click", -12.0, 1.6)
		if n == 0:
			go_home()
		elif n <= APPS.size():
			open_app(APPS[n - 1].id)
		get_viewport().set_input_as_handled()

## A click on a photo in the feed shows it large.
func _photo_click(n: Node) -> void:
	if n is TextureRect and n.has_meta("photo") and is_instance_valid(screen) and screen.is_ancestor_of(n):
		var tex: Texture2D = n.texture
		n.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		n.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				show_photo(tex))

var big_photo: Panel
## A photo from the feed, large, next to the phone. Click it to put it away.
func show_photo(tex: Texture2D) -> void:
	if is_instance_valid(big_photo):
		big_photo.queue_free()
	big_photo = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.085, 0.1)
	sb.set_corner_radius_all(26)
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
	if status_time:
		status_time.text = Game.fmt_time(Game.minutes).replace(" AM", "").replace(" PM", "")

func _clear() -> void:
	if is_instance_valid(big_photo):
		big_photo.queue_free()
	for c in content.get_children():
		c.queue_free()

func _on_message(m: Dictionary) -> void:
	island_show("message", APPS[2].col, "%s: %s" % [m.from, m.text])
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

func _money(v: float) -> String:
	return Mk.money(v)

# ------------------------------------------------------------------ home screen
func go_home() -> void:
	var came_back := app != ""
	app = ""
	back.visible = false
	_clear()
	var v := VBoxContainer.new()
	v.position = Vector2(20, 14)
	v.size = Vector2(SW - 40, 10)
	v.add_theme_constant_override("separation", 16)
	content.add_child(v)
	# widgets: the weather and today's business
	var wx: Dictionary = Game.WEATHER.get(Game.weather, Game.WEATHER.sunny)
	var two := HBoxContainer.new()
	two.add_theme_constant_override("separation", 16)
	v.add_child(two)
	var w1 := _widget(Color(0.12, 0.42, 0.85, 0.62), "weather")
	two.add_child(w1[0])
	w1[1].add_child(Fun.head("Day %d" % Game.day, 14, Color.WHITE))
	w1[1].add_child(_say("%d°" % int(wx.temp), 42, Color.WHITE))
	w1[1].add_child(_push())
	w1[1].add_child(_line([Fun.pic(SKY.get(Game.weather, "sun"), 20, Color.WHITE if Game.weather != "sunny" else Fun.YELLOW), Fun.head(wx.name, 14, Color.WHITE)], 6))
	var w2 := _widget(Color(0.08, 0.09, 0.12, 0.6), "bank")
	two.add_child(w2[0])
	w2[1].add_child(Fun.head("Balance", 13, Color(1, 1, 1, 0.7)))
	w2[1].add_child(Fun.cut(Fun.head(_money(Game.money), 23, Color.WHITE)))
	w2[1].add_child(_push())
	w2[1].add_child(Fun.head("Sales today", 12, Color(1, 1, 1, 0.7)))
	w2[1].add_child(Fun.head("+" + _money(float(Game.today.get("revenue", 0.0))), 17, GOOD))
	# the latest unread text
	var unread := Game.unread_count()
	if unread > 0:
		var m: Dictionary = Game.messages[0]
		var card := PanelContainer.new()
		Fun.glass(card, Color(0.1, 0.12, 0.17, 0.5), 22.0, 12.0)
		var words := VBoxContainer.new()
		words.add_theme_constant_override("separation", 1)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_child(_line([_grow(Fun.head(m.from, 14, Color.WHITE)), _say("%d new" % unread, 12, Color(1, 1, 1, 0.7))]))
		words.add_child(Fun.cut(_say(m.text, 14, Color(1, 1, 1, 0.92))))
		card.add_child(_line([Fun.badge("message", APPS[2].col, 38), words], 11))
		_tap(card, "messages")
		v.add_child(card)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 14)
	v.add_child(grid)
	for a in APPS:
		if not a.id in DOCK:
			grid.add_child(_app_icon(a, true))
	var dock := PanelContainer.new()
	Fun.glass(dock, Color(1, 1, 1, 0.16), 34.0, 14.0)
	dock.position = Vector2(12, content.size.y - 100)
	dock.size = Vector2(SW - 24, 94)
	content.add_child(dock)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	dock.add_child(row)
	for id in DOCK:
		for a in APPS:
			if a.id == id:
				row.add_child(_app_icon(a, false))
	if came_back:
		_arrive(0.96)

## The page grows into place.
func _arrive(from: float) -> void:
	content.pivot_offset = Vector2(SW * 0.5, content.size.y * 0.5)
	content.scale = Vector2.ONE * from
	content.modulate.a = 0.0
	var tw := content.create_tween().set_parallel(true)
	tw.tween_property(content, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(content, "modulate:a", 1.0, 0.14)

func _app_icon(a: Dictionary, named: bool) -> Control:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 5)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(66, 66)
	b.tooltip_text = a.name
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.add_child(Fun.badge(a.icon, a.col, 66))
	var n := _badge(a.id)
	if n > 0:
		var tag := Fun.chip(str(n) if n < 10 else "9+", BAD, Color.WHITE, "", 12)
		tag.get_theme_stylebox("panel").set_content_margin_all(3)
		tag.custom_minimum_size = Vector2(23, 21)
		tag.position = Vector2(50, -7)
		b.add_child(tag)
	Fun.juice(b)
	var id: String = a.id
	b.pressed.connect(func():
		Sfx.play("click", -10.0, 1.3)
		open_app(id))
	cell.add_child(b)
	if named:
		var l := _say(a.name, 12, Color.WHITE)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
		l.add_theme_constant_override("shadow_outline_size", 4)
		cell.add_child(l)
	return cell

## A square pane of glass on the home screen: [pane, column to fill].
func _widget(tint: Color, opens: String) -> Array:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2((SW - 56) * 0.5, 148)
	Fun.glass(p, tint, 28.0, 15.0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	p.add_child(v)
	_tap(p, opens)
	return [p, v]

func _tap(c: Control, opens: String) -> void:
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	c.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			Sfx.play("click", -10.0, 1.3)
			open_app(opens))
	c.child_entered_tree.connect(func(n): if n is Control: n.mouse_filter = Control.MOUSE_FILTER_IGNORE)
	for n in c.find_children("*", "Control", true, false):
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE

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

# ------------------------------------------------------------------ pieces
func _say(text: String, size := 15, col := Color.WHITE) -> Label:
	var l: Label = hud._lbl(text, size, col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _grow(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c

func _push() -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func _line(children: Array, sep := 8) -> HBoxContainer:
	var h: HBoxContainer = hud._hbox(children, sep)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return h

func _card(col := CELL) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Fun.flat(col, 20, 14.0))
	return pc

## A group of rows in one rounded card with hairlines between them, and a small heading above it.
func _group(body: Control, title: String, rows: Array) -> void:
	if title != "":
		var h := Fun.head(title, 19, Color.WHITE)
		body.add_child(h)
	var card := _card()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)
	for i in range(rows.size()):
		if i > 0:
			var line := ColorRect.new()
			line.color = Color(1, 1, 1, 0.09)
			line.custom_minimum_size.y = 1
			v.add_child(line)
		v.add_child(rows[i])
	body.add_child(card)

func _row(a: String, b: String, col := DIM, icon := "", icol := LINK) -> HBoxContainer:
	var kids := [_grow(_say(a, 15)), _say(b, 15, col)]
	if icon != "":
		kids.push_front(Fun.badge(icon, icol, 30))
	return _line(kids, 11)

func _wrap(text: String, size := 15, col := Color.WHITE, width := SW - 64) -> Label:
	var l := _say(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l

## An app: a way back, its name in big letters, and the column to fill.
func _app_frame(title: String, scroll := true) -> VBoxContainer:
	_clear()
	back.visible = true
	var outer := VBoxContainer.new()
	outer.position = Vector2(16, 0)
	outer.size = Vector2(SW - 32, content.size.y)
	outer.add_theme_constant_override("separation", 8)
	content.add_child(outer)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	outer.add_child(top)
	var t := Fun.head(title, 30, Color.WHITE)
	top.add_child(_grow(t))
	var x := Retro.round_button("cross", go_home, 32.0, Color(1, 1, 1, 0.14))
	x.tooltip_text = "Home"
	top.add_child(x)
	if not scroll:
		return outer
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(sc)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	sc.add_child(body)
	return body

# ------------------------------------------------------------------ apps
func open_app(id: String) -> void:
	var fresh := app != id
	app = id
	(back.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Color(0.1, 0.36, 0.7) if id == "weather" else Color.BLACK
	match id:
		"finfeed":
			var body := _app_frame("FinFeed", false)
			hud._feed_view(body, SW - 32)
		"camera":
			hud.start_photo_mode()
			return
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
	if fresh:
		_arrive(0.9)

const KIND := {"alert": ["tank", BAD], "job": ["trophy", WARN], "deal": ["tag", GOOD], "family": ["heart", Color(1.0, 0.22, 0.4)]}
func _messages() -> void:
	var body := _app_frame("Messages")
	if Game.messages.is_empty():
		body.add_child(_wrap("No messages yet.", 16, DIM))
	for m in Game.messages:
		var k: Array = KIND.get(m.get("kind", ""), ["user", Color(0.45, 0.46, 0.5)])
		var words := VBoxContainer.new()
		words.add_theme_constant_override("separation", 2)
		_grow(words)
		words.add_child(_line([_grow(Fun.head(m.from, 15, Color.WHITE)), _say("Day %d, %s" % [m.day, Game.fmt_time(float(m.min))], 12, DIM)]))
		words.add_child(_wrap(m.text, 14, Color(0.8, 0.8, 0.84), SW - 140))
		var pic := Fun.badge(k[0], k[1], 40)
		pic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var card := _card()
		card.add_child(_line([pic, words], 11))
		if not m.read:
			(card.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Color(0.08, 0.17, 0.3)
		body.add_child(card)
	for m in Game.messages:
		m.read = true

func _weather() -> void:
	var body := _app_frame("Weather")
	var wx: Dictionary = Game.WEATHER.get(Game.weather, Game.WEATHER.sunny)
	var pane := Color(1, 1, 1, 0.14)
	var ic := Fun.pic(SKY.get(Game.weather, "sun"), 84, Fun.YELLOW if Game.weather == "sunny" else Color.WHITE)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(ic)
	for q in [[_say("%d°" % int(wx.temp), 74), 0], [Fun.head(wx.name, 21, Color.WHITE), 0], [_wrap(wx.note, 15, Color(1, 1, 1, 0.8)), 0]]:
		q[0].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(q[0])
	var rn := Game.rain_now()
	var card := _card(pane)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)
	v.add_child(Fun.head("Next days", 13, Color(1, 1, 1, 0.65)))
	for i in range(Game.forecast.size()):
		var f: Dictionary = Game.WEATHER.get(Game.forecast[i], Game.WEATHER.sunny)
		var d := Fun.head("Day %d" % (Game.day + i + 1), 16, Color.WHITE)
		d.custom_minimum_size.x = 76
		v.add_child(_line([d, Fun.pic(SKY.get(Game.forecast[i], "sun"), 26, Fun.YELLOW if Game.forecast[i] == "sunny" else Color.WHITE), _grow(_say(f.name, 15, Color(1, 1, 1, 0.85))), Fun.head("%d°" % int(f.temp), 17, Color.WHITE)], 10))
	body.add_child(card)
	var two := _line([], 10)
	for q in [["Customers", "x%.2f" % float(wx.mult)], ["Rain", "None" if rn <= 0.01 else ("Heavy" if rn > 0.7 else ("Moderate" if rn > 0.35 else "Light"))]]:
		var c := _card(pane)
		_grow(c)
		var cv := VBoxContainer.new()
		cv.add_child(Fun.head(q[0], 13, Color(1, 1, 1, 0.65)))
		cv.add_child(Fun.head(q[1], 24, Color.WHITE))
		c.add_child(cv)
		two.add_child(c)
	body.add_child(two)
	var tip := _card(pane)
	tip.add_child(_wrap("Stock up before sunny days, and use rainy days to clean tanks.", 14, Color(1, 1, 1, 0.85)))
	body.add_child(tip)

func _monitor() -> void:
	var body := _app_frame("Tanks")
	if main.tanks.is_empty():
		body.add_child(_wrap("No tanks yet. Buy one from the store computer.", 16, DIM))
	for i in range(main.tanks.size()):
		var t = main.tanks[i]
		var nd: Array = t.needs()
		var card := _card()
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 7)
		card.add_child(v)
		v.add_child(_line([_grow(Fun.cut(Fun.head("%d. %s" % [i + 1, Data.FIXTURES[t.fdata.type].name.replace(" Display Tank", "").replace(" Tank", "")], 16, Color.WHITE))),
			_say("%d fish" % t.living_fish().size(), 14, DIM)]))
		var q: float = t.quality()
		var alg := float(t.td.algae)
		var hun: float = t.avg_hunger()
		for r in [["drop", "Water", q / 100.0, GOOD if q >= 60.0 else (WARN if q >= 40.0 else BAD)], ["leaf", "Algae", alg / 100.0, GOOD if alg < 35.0 else (WARN if alg < 65.0 else BAD)],
				["food", "Hunger", hun / 100.0, GOOD if hun < 45.0 else (WARN if hun < 70.0 else BAD)]]:
			var nm := _say(r[1], 13, Color(0.82, 0.82, 0.86))
			nm.custom_minimum_size.x = 54
			var g := Fun.Gauge.new(r[2], r[3], 120, 14)
			var pc := _say("%d%%" % int(r[2] * 100.0), 13, DIM)
			pc.custom_minimum_size.x = 38
			pc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			v.add_child(_line([Fun.pic(r[0], 18, r[3]), nm, _grow(g), pc], 8))
		if nd.is_empty():
			v.add_child(_line([Fun.pic("check", 16, GOOD), _say("All good", 14, GOOD)], 6))
		else:
			v.add_child(_wrap("Needs: " + ", ".join(nd).to_lower(), 14, BAD, SW - 80))
		body.add_child(card)

func _bank() -> void:
	var body := _app_frame("Bank")
	var card := _card()
	var gr := GradientTexture2D.new()
	gr.gradient = Gradient.new()
	gr.gradient.colors = PackedColorArray([Color(0.13, 0.36, 0.86), Color(0.05, 0.55, 0.6)])
	gr.fill_to = Vector2(1, 1)
	var pic := TextureRect.new()
	pic.texture = gr
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.material = ShaderMaterial.new()
	pic.material.shader = preload("res://shaders/round_photo.gdshader")
	pic.material.set_shader_parameter("rad", 20.0)
	pic.resized.connect(func(): pic.material.set_shader_parameter("size", pic.size))
	var hold := MarginContainer.new()
	hold.add_child(pic)
	card.add_theme_stylebox_override("panel", Fun.flat(Color(0, 0, 0, 0), 20, 18.0))
	hold.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.add_child(_say("Business account", 14, Color(1, 1, 1, 0.8)))
	v.add_child(Fun.head(_money(Game.money), 36, Color.WHITE))
	v.add_child(Fun.cut(_say(Game.store_name, 14, Color(1, 1, 1, 0.8))))
	card.add_child(v)
	body.add_child(hold)
	var t: Dictionary = Game.today
	var spent: float = float(t.get("stock_spent", 0.0)) + float(t.get("wages", 0.0)) + float(t.get("other_spent", 0.0)) + float(t.get("bills_paid", 0.0))
	_group(body, "Today", [_row("Sales", "+" + _money(float(t.get("revenue", 0.0))), GOOD, "coin", GOOD), _row("Spent", "-" + _money(spent), Color.WHITE, "bag", LINK),
		_row("Customers", str(int(t.get("customers", 0))), Color.WHITE, "person", WARN)])
	var rows := []
	for b in Game.unpaid_bills():
		var late: bool = Game.day > int(b.due)
		var info := VBoxContainer.new()
		info.add_theme_constant_override("separation", 0)
		info.add_child(Fun.head("%s  %s" % [b.kind, _money(float(b.amount))], 15, Color.WHITE))
		info.add_child(_say("Late! It was due day %d" % int(b.due) if late else "Due day %d" % int(b.due), 13, BAD if late else DIM))
		var bill: Dictionary = b
		rows.append(_line([Fun.badge("drop" if b.kind == "Water" else ("house" if b.kind == "Rent" else "bolt"), LINK if b.kind == "Water" else (Color(0.62, 0.42, 0.24) if b.kind == "Rent" else WARN), 34),
			_grow(info), Fun.key(hud._btn("Pay", func():
			if Game.pay_bill(bill):
				Sfx.play("kaching", -6.0)
			_bank(), not Game.can_afford(float(b.amount))), LINK, Color.WHITE, 5.0)], 11))
	if rows.is_empty():
		rows.append(_line([Fun.pic("check", 18, GOOD), _say("All paid up", 15, GOOD)]))
	_group(body, "Bills", rows)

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
		var dc := _card(Color(0.08, 0.3, 0.15))
		dc.add_child(_line([Fun.badge("tag", GOOD, 34), _grow(_wrap("Today: %d%% off %s" % [int(float(Game.deal.pct) * 100), "live fish" if Game.deal.cat == "Fish" else Game.deal.cat.to_lower()], 16, Color.WHITE, 200))], 11))
		body.add_child(dc)
	body.add_child(_wrap("Order on the go. Mobile orders cost %d%% extra; the store computer has no fee." % int(Game.MOBILE_FEE * 100), 13, DIM))
	var search := LineEdit.new()
	search.placeholder_text = "Search"
	search.right_icon = null
	var sb := Fun.flat(Color(0.17, 0.17, 0.19), 12, 8.0)
	sb.content_margin_left = 14
	search.add_theme_stylebox_override("normal", sb)
	search.add_theme_color_override("font_color", Color.WHITE)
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
			list.add_child(_say("Running low" if not items.is_empty() else "Nothing is running low. Search to order anything.", 14, DIM))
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
	var card := _card()
	card.get_theme_stylebox("panel").set_content_margin_all(9)
	var photo := PanelContainer.new()
	photo.add_theme_stylebox_override("panel", Fun.flat(Color(0.93, 0.94, 0.96), 12, 3.0))
	photo.add_child(Thumbs.rect(id, Vector2(58, 48)))
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 1)
	_grow(info)
	var units: int = int(d.box) if type == "product" else int(d.batch)
	info.add_child(Fun.cut(Fun.head(d.name, 14, Color.WHITE)))
	var cost := Game.unit_order_cost(type, id) * (1.0 + Game.MOBILE_FEE)
	var off := Game.deal_for(type, id)
	info.add_child(_say("%s for %d%s" % [_money(cost), units, "  (-%d%%)" % int(off * 100) if off > 0.0 else ""], 13, GOOD if off > 0.0 else Color(0.8, 0.8, 0.84)))
	if type == "product":
		info.add_child(_say("%d in stock" % have, 12, DIM))
	var row := _line([photo, info], 11)
	card.add_child(row)
	if not Game.is_unlocked(lic):
		row.add_child(Fun.pic("lock", 22, DIM))
	else:
		row.add_child(Fun.key(hud._btn("Order", func():
			if Game.place_order([{"type": type, "id": id, "count": 1}], Game.MOBILE_FEE):
				Sfx.play("kaching", -8.0)
				island_show("truck", LINK, "%s is on its way" % d.name)
			else:
				Sfx.play("error", -6.0)
				Game.emit_signal("notify", "Not enough money for that order.", Color(1, 0.5, 0.4)), not Game.can_afford(cost)), LINK, Color.WHITE, 5.0))
	return card
