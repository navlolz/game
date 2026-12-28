extends CanvasLayer
## All 2D UI: HUD, computer, tank care, checkout, storage, report, menus.

var main
var root: Control
var theme_res: Theme
var top_label: Label
var sub_label: Label
var warn_label: Label
const PIXEL_FONT := preload("res://assets/vt323.woff2")
var prompt_label: Label
var crosshair: Label
var notif_box: VBoxContainer
var help_panel: Control
var current_panel: Control = null
var report_open := false
var main_menu: Control
var game_ui: Control

# computer
var cart := []   # [{type,id,count}]
var cart_box: VBoxContainer
var cart_total: Label
var order_cat := "Food"
var price_cat := "Fish"
# tank
var tank_ref = null
var tank_info: RichTextLabel
var tank_buttons: VBoxContainer
var tank_t := 0.0
var steps_t := 0.0
var steps_box: PanelContainer
var steps_label: RichTextLabel

func setup(p_main) -> void:
	main = p_main
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_make_theme()
	root.theme = theme_res
	game_ui = Control.new()
	game_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	game_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_ui.visible = false
	root.add_child(game_ui)
	_build_hud()
	Game.notify.connect(_on_notify)
	Game.message_received.connect(_on_text)
	Game.achievement_unlocked.connect(_on_achievement)
	Game.new_post.connect(_on_new_post)

func _make_theme() -> void:
	theme_res = Retro.theme()

# ================================================================= helpers
func _lbl(text: String, size := 17, col := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", roundi(size * Retro.PX))
	l.add_theme_color_override("font_color", col)
	return l

## Text like on an old computer, outlined so it reads over the store.
func _pixel(text: String, size: int, col: Color) -> Label:
	var l := _lbl(text, size, col)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_font_override("font", Retro.mono())
	l.add_theme_color_override("font_outline_color", Color(0.049, 0.0208, 0.0311, 0.9))
	l.add_theme_constant_override("outline_size", 6)
	return l

func _btn(text: String, cb: Callable, disabled := false) -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = disabled
	b.pressed.connect(cb)
	b.pressed.connect(func(): Sfx.play("click", -10.0))
	b.focus_mode = Control.FOCUS_NONE
	# a few pixels to spare: in a scaled window the size is rounded and the last letter would drop off
	b.ready.connect(func(): b.custom_minimum_size.x = maxf(b.custom_minimum_size.x, ceilf(b.get_minimum_size().x) + 4.0))
	return b

func _hbox(children: Array, sep := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	for c in children:
		h.add_child(c)
	return h

func _fixed(c: Control, w: float) -> Control:
	c.custom_minimum_size.x = w
	if c is Label:
		c.clip_text = true
	return c

func _clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()

func _make_panel(title: String, size: Vector2) -> Array:
	var pc := PanelContainer.new()
	pc.custom_minimum_size = size
	pc.set_anchors_preset(Control.PRESET_CENTER)
	pc.position = -size * 0.5
	pc.anchor_left = 0.5
	pc.anchor_top = 0.5
	pc.anchor_right = 0.5
	pc.anchor_bottom = 0.5
	pc.offset_left = -size.x * 0.5
	pc.offset_top = -size.y * 0.5
	pc.offset_right = size.x * 0.5
	pc.offset_bottom = size.y * 0.5
	pc.add_theme_stylebox_override("panel", Retro.box(Retro.FACE, true, 4, 5.0))
	pc.get_theme_stylebox("panel").content_margin_left = 5
	pc.get_theme_stylebox("panel").content_margin_right = 5
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 0)
	pc.add_child(all)
	var bar := Retro.title_bar(title, close_panel)
	all.add_child(bar)
	pc.set_meta("close", bar.get_meta("close"))
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 16)
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	all.add_child(pad)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pad.add_child(v)
	return [pc, v]

func _scroll(min_h := 300.0) -> Array:
	var sc := ScrollContainer.new()
	sc.custom_minimum_size.y = min_h
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	sc.add_child(v)
	return [sc, v]

func _open(panel: Control) -> void:
	close_panel(false)   # switching straight to another panel: don't grab the mouse in between
	current_panel = panel
	root.add_child(panel)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if main.player:
		main.player.enabled = false

## recapture: lock the mouse back for walking. Off when another panel opens right away; in a browser a
## lock-then-unlock in one frame lands late and leaves the cursor stuck until Esc.
func close_panel(recapture := true) -> void:
	if current_panel != null:
		if current_panel.has_meta("on_close"):
			current_panel.get_meta("on_close").call()
		current_panel.queue_free()
		current_panel = null
	tank_ref = null
	if recapture and game_ui.visible and not report_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if main.player:
			main.player.enabled = true
		get_tree().paused = false

# ================================================================= HUD
func _build_hud() -> void:
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.anchor_left = 1.0
	top.anchor_right = 1.0
	top.offset_left = -440
	top.offset_right = -16
	top.offset_top = 6
	game_ui.add_child(top)
	var tv := VBoxContainer.new()
	top.add_child(tv)
	top_label = _pixel("", 40, Color(1.0, 0.77, 0.25))
	sub_label = _pixel("", 24, Color(0.97, 0.95, 0.9))
	warn_label = _pixel("", 24, Color(1.0, 0.5, 0.38))
	for l in [top_label, sub_label, warn_label]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tv.add_child(l)
	tv.add_theme_constant_override("separation", -8)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair = _lbl("+", 24)
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.position = Vector2(-6, -16)
	crosshair.anchor_left = 0.5
	crosshair.anchor_top = 0.5
	game_ui.add_child(crosshair)
	prompt_label = _pixel("", 28, Color(1.0, 0.9, 0.62))
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.anchor_left = 0.0
	prompt_label.anchor_right = 1.0
	prompt_label.anchor_top = 0.62
	prompt_label.anchor_bottom = 0.62
	game_ui.add_child(prompt_label)
	notif_box = VBoxContainer.new()
	notif_box.anchor_left = 1.0
	notif_box.anchor_right = 1.0
	notif_box.offset_left = -520
	notif_box.offset_right = -12
	notif_box.offset_top = 88
	notif_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	notif_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_ui.add_child(notif_box)
	var hint := _pixel("", 21, Color(1.0, 0.86, 0.55))
	var set_hint := func():
		hint.text = "%s Help   %s Phone" % [Game.key_name("help"), Game.key_name("phone")]
	set_hint.call()
	Game.keybinds_changed.connect(set_hint)
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_top = -28
	hint.offset_left = 14
	hint.modulate.a = 0.75
	game_ui.add_child(hint)
	help_panel = _build_help()
	help_panel.visible = false
	game_ui.add_child(help_panel)
	# first-day checklist under the money panel (hides itself once everything is done)
	steps_box = PanelContainer.new()
	steps_box.position = Vector2(12, 12)
	steps_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	steps_box.modulate.a = 0.92
	steps_label = RichTextLabel.new()
	steps_label.bbcode_enabled = true
	steps_label.fit_content = true
	steps_label.scroll_active = false
	steps_label.custom_minimum_size = Vector2(270, 0)
	steps_label.add_theme_font_size_override("normal_font_size", 21)
	steps_label.add_theme_font_size_override("bold_font_size", 21)
	steps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	steps_box.add_child(steps_label)
	game_ui.add_child(steps_box)
	steps_box.visible = false

## The first-day goals: [text, done?]. Uses the starter boxes (guppies, java fern, skull).
func _first_steps() -> Array:
	var st: Dictionary = Game.stats
	var guppies := false
	for tk in main.tanks:
		for f in tk.td.fish:
			if f.sp == "guppy":
				guppies = true
	return [
		["Release the guppies into a tank (box in the back room)", guppies or st.get("fish_sold", 0) > 0],
		["Plant the Java fern in a tank", st.get("plants_planted", 0) > 0],
		["Put the skull in a tank", st.get("decor_placed", 0) > 0],
		["Flip the sign by the front door to OPEN", Game.store_open or st.get("customers", 0) > 0],
		["Check out a customer at the register", st.get("customers", 0) > 0],
		["Order stock on the back-room computer", st.get("orders", 0) > 0],
		["Clean a tank (scrub or water change)", st.get("cleanings", 0) > 0],
	]

var steps_shown := false
var _steps_seen := {}
var _step_done := ""
var _step_done_t := 0.0

func _refresh_steps() -> void:
	if Game.day > 3 or Game.stats.get("first_steps_done", 0) > 0:
		steps_box.visible = false
		return
	var steps := _first_steps()
	var done := 0
	var next := ""
	for i in range(steps.size()):
		if steps[i][1]:
			done += 1
			if not _steps_seen.has(i):
				_steps_seen[i] = true
				if steps_shown:
					_step_done = steps[i][0]
					_step_done_t = 5.0
		elif next == "":
			next = steps[i][0]
	steps_shown = true
	if done == steps.size():
		Game.stats["first_steps_done"] = 1
		Game.emit_signal("notify", "First steps done - you're running a real fish store now!", Color(0.6, 1, 0.6))
		steps_box.visible = false
		return
	# one goal at a time; the one just finished stays ticked off for a moment
	var s := "[color=#ffc440][b]Next  %d / %d[/b][/color]  [color=#889]%s: help[/color]\n" % [done + 1, steps.size(), Game.key_name("help")]
	if _step_done_t > 0.0:
		_step_done_t -= 0.5
		s += "[color=#6c6][s]%s[/s][/color]\n" % _step_done
	s += "[color=#eee]%s[/color]" % next
	if steps_label.text != s:
		steps_label.text = s
		steps_box.size.y = 0.0
	steps_box.visible = current_panel == null and not help_panel.visible

const HELP := {
	"Controls": """[b]W A S D[/b]  walk
[b]Shift[/b]  run
[b]{interact}[/b] or left click  use, pick up, talk
[b]{secondary}[/b] or right click  the other way to use it
[b]{drop}[/b]  put down what you carry
[b]{move}[/b]  move a shelf, tank or decoration (wheel turns it, arrow keys nudge it)
[b]{pack}[/b]  pack up a shelf or an empty tank
[b]{crouch}[/b]  crouch (Ctrl while held)
[b]Space[/b]  jump
[b]{phone}[/b]  phone
[b]{help}[/b]  this help
[b]Esc[/b]  menu""",
	"First day": """[b]Order stock[/b] at the [color=#9fe]computer in the back room[/color]. A delivery truck drops boxes in the back room soon after.

[b]Stock shelves:[/b] pick up a product box and press {interact} on a shelf slot to put items out. Customers buy what's on the shelves. {secondary} takes one back. A [b]Snack Vending Machine[/b] (Furniture tab) sells snacks (Snacks tab) by itself: fill its rows the same way.

[b]Live fish:[/b] carry a fish box to a tank and press {interact} to release one fish ({secondary} releases all). Saltwater fish need a saltwater tank, sharks need the 300 gal Shark Tank. Corals need a reef light or they bleach.

[b]Open the store:[/b] flip the sign by the front door. Check customers out at the register (scan items, then charge the card or count out the change).

[b]Night:[/b] you close up yourself: from 5 PM, turn the front door sign to CLOSED to end the day (it closes by itself at midnight). You get a report of earnings. Bills (electricity, water, rent) arrive every 3 days. Pay them on the computer or face late fees, power cuts and lock-outs! Short of money? The Bills app offers an emergency bank loan.""",
	"Tanks": """[b]Decorate:[/b] carry plants or decorations to a tank and press {interact}. Fish hide inside skulls, castles, caves and logs, and peck and play with live plants.

[b]Equipment:[/b] use filters, LED lights, heaters, air pumps, gravel, medicine and more directly on a tank ({interact} while carrying the box). {secondary} on a tank switches its light; the wall switch by the back-room doors does the store lights and all the tanks. Plants and corals need their light on to stay healthy.

[b]Tank care:[/b] look at a tank and press {interact}. Feed fish, scrub algae, change water, give medicine, remove dead fish. Dirty tanks make fish sick, and sick fish die without medicine!""",
	"Growing": """[b]Grow:[/b] buy more tanks and shelves (Furniture tab), then carry the box to any spot on the floor: the wheel turns the piece, the arrow keys nudge it, [b]{interact}[/b] puts it down. [b]{move}[/b] moves anything you already have, fish and all. Buy upgrades, licenses, store expansions, and hire staff any time from the Staff tab.

[b]Jobs only you can do:[/b] once a cashier works for you, shoppers with a yellow [b]?[/b] want advice: talk to them ({interact}) and pick the right answer, and they buy it. From day 3 people text you [b]special orders[/b], and from day 5 they ask for [b]aquariums built to order[/b]. Both are on the [color=#9fe]jobs board[/color] on the right-hand wall of the back room. They come in, pick it up and pay at the till.

[b]Hand truck:[/b] the red platform truck in the back room carries [b]8 boxes in one trip[/b]. {interact} takes the handle, {interact} on a box loads it (hold it down to load everything nearby), {drop} lets go. Then take boxes off it right by the shelf, or press {secondary} at the storage rack to store them all.

Unused stock can be put in the [b]storage rack[/b] (back room). Stockers carry delivery boxes to storage and refill shelves from it, and aquarists use medicine from storage. With empty hands, {interact} / {secondary} on a shelf slot takes one / all of its items out.""",
}
var help_page := "Controls"

func _build_help() -> Control:
	var r := _make_panel("How to run your fish store", Vector2(900, 700))
	var pc: PanelContainer = r[0]
	r[0].get_meta("close").pressed.disconnect(close_panel)
	r[0].get_meta("close").pressed.connect(func():
		help_panel.visible = false
		if current_panel == null:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
	var v: VBoxContainer = r[1]
	var tabs := VBoxContainer.new()
	v.add_child(tabs)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sc)
	var txt := RichTextLabel.new()
	txt.bbcode_enabled = true
	txt.fit_content = true
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt.add_theme_font_size_override("normal_font_size", 25)
	txt.add_theme_font_size_override("bold_font_size", 25)
	txt.add_theme_color_override("default_color", Color(0.978, 0.894, 0.82))
	sc.add_child(txt)
	v.add_child(_lbl("Left and right arrow turn the page", 15, Color(0.783, 0.674, 0.579)))
	var fill := func():
		var k := {}
		for a in ["interact", "secondary", "drop", "pack", "move", "crouch", "phone", "help"]:
			k[a] = Game.key_name(a)
		txt.text = String(HELP[help_page]).format(k).replace("[b]", "[color=#ffc64d]").replace("[/b]", "[/color]")
		_clear(tabs)
		tabs.add_child(_segments(HELP.keys(), help_page, func(nm):
			help_page = nm
			pc.get_meta("fill").call()))
	pc.set_meta("fill", fill)
	fill.call()
	Game.keybinds_changed.connect(fill)
	return pc

## The arrow keys turn the pages: the mouse is still busy looking around.
func _turn_help(by: int) -> void:
	var ks: Array = HELP.keys()
	help_page = ks[posmod(ks.find(help_page) + by, ks.size())]
	help_panel.get_meta("fill").call()

func show_main_menu() -> void:
	game_ui.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	main_menu = Control.new()
	main_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	# a dark wash from the left, so the menu reads well over the aquarium
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.01, 0.07, 0.09, 0.78), Color(0.01, 0.07, 0.09, 0.5), Color(0.01, 0.05, 0.07, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 4
	var wash := TextureRect.new()
	wash.texture = gt
	wash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wash.set_anchors_preset(Control.PRESET_FULL_RECT)
	wash.anchor_right = 0.5
	main_menu.add_child(wash)
	var cover := ColorRect.new()
	cover.color = Color(0.012, 0.045, 0.06)
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.show_behind_parent = true
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_menu.add_child(cover)
	main_menu.move_child(cover, 0)
	_title_scene(cover)
	var v := VBoxContainer.new()
	v.anchor_top = 0.5
	v.anchor_bottom = 0.5
	v.offset_left = 90
	v.offset_right = 510
	v.offset_top = -330
	v.add_theme_constant_override("separation", 12)
	main_menu.add_child(v)
	_logo(v)
	v.add_child(Control.new())
	var items := [["New Game", func(): _pick_difficulty(v)], ["Load Save File...", import_save_file],
		["Graphics Settings", _open_graphics], ["Controls / Keybinds", _open_keybinds]]
	if Game.has_save():
		items.push_front(["Continue", func(): _start(true)])
	if not OS.has_feature("web"):
		items.append(["Quit", func(): get_tree().quit()])
	for i in range(items.size()):
		v.add_child(_plate(items[i][0], items[i][1], Mk.STRIPES[1] if i == 0 else PLATE_TABS[i % 4], i == 0))
	var c := _lbl("WASD + mouse to move, E to interact, H for help in game", 15, Color(0.85, 0.85, 0.78))
	v.add_child(c)
	root.add_child(main_menu)

var title_scene
## The menu shows at once; the tank is built right after and fades in.
func _title_scene(cover: ColorRect) -> void:
	for i in range(3):
		await get_tree().process_frame
	if main_menu == null or main_menu.has_meta("loading") or not is_instance_valid(cover):
		return
	title_scene = Node3D.new()
	title_scene.set_script(preload("res://scripts/ui/title_scene.gd"))
	main.add_child(title_scene)
	title_scene.setup(main)
	for i in range(3):
		await get_tree().process_frame
	if is_instance_valid(cover):
		var tw := cover.create_tween()
		tw.tween_property(cover, "color:a", 0.0, 1.2)
		tw.tween_callback(cover.hide)

func _logo(v: VBoxContainer) -> void:
	var a := _lbl("Aquarium Shop", 76, Color(1.0, 0.9, 0.7))
	a.add_theme_font_override("font", preload("res://assets/lobster.woff2"))
	a.add_theme_color_override("font_shadow_color", Color(0.55, 0.14, 0.1))
	a.add_theme_constant_override("shadow_offset_x", 4)
	a.add_theme_constant_override("shadow_offset_y", 5)
	v.add_child(a)
	for c in Mk.STRIPES:
		var r := ColorRect.new()
		r.color = c
		r.custom_minimum_size = Vector2(420, 7)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if c.r < 0.95:
			var pull := MarginContainer.new()
			pull.add_theme_constant_override("margin_top", -9)
			pull.add_child(r)
			v.add_child(pull)
		else:
			v.add_child(r)
	var b := _lbl("SIMULATOR", 34, Color(0.45, 0.85, 0.85))
	b.add_theme_font_override("font", preload("res://assets/righteous.woff2"))
	v.add_child(b)

## A title screen button: a cream plate with a stripe in the logo's colours, that slides out when pointed at.
func _plate(text: String, cb: Callable, tab: Color, main_one := false) -> Button:
	var b := _btn(text, cb)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = 54 if main_one else 44
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", preload("res://assets/righteous.woff2"))
	b.add_theme_font_size_override("font_size", 25 if main_one else 20)
	var paper := Color(0.84, 0.12, 0.46) if main_one else Color(0.97, 0.9, 0.75)
	var ink := Color(1.0, 0.95, 0.83) if main_one else Color(0.2, 0.11, 0.07)
	for q in [["normal", paper, 14.0], ["hover", paper.lightened(0.16) if main_one else Color(1.0, 0.78, 0.9), 26.0], ["pressed", paper.darkened(0.16), 20.0]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = q[1]
		sb.set_corner_radius_all(9)
		sb.border_color = tab
		sb.border_width_left = int(q[2])
		sb.content_margin_left = q[2] + 16.0
		sb.content_margin_right = 16.0
		sb.shadow_color = Color(0.02, 0.05, 0.06, 0.55)
		sb.shadow_size = 1
		sb.shadow_offset = Vector2(3, 4)
		b.add_theme_stylebox_override(q[0], sb)
	for n in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(n, ink)
	return b

const PLATE_TABS := [Color(0.5, 0.2, 0.95), Color(1.0, 0.16, 0.55), Color(0.05, 0.72, 0.74), Color(0.93, 0.66, 0.22)]

## New Game: how tough should it be? The menu buttons make way for three choices.
func _pick_difficulty(menu: VBoxContainer) -> void:
	if main_menu == null or main_menu.has_meta("loading"):
		return
	menu.visible = false
	var v := VBoxContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		v.set("anchor_" + side, 0.5)
	v.anchor_left = 0.0
	v.anchor_right = 0.0
	v.offset_left = 90
	v.offset_right = 600
	v.offset_top = -210
	v.add_theme_constant_override("separation", 12)
	main_menu.add_child(v)
	var t := _lbl("How tough should business be?", 32, Color(1.0, 0.9, 0.7))
	t.add_theme_font_override("font", preload("res://assets/righteous.woff2"))
	v.add_child(t)
	if Game.has_save():
		var w := _lbl("This replaces your saved store as soon as the new one is saved.", 16, Color(1, 0.8, 0.5))
		v.add_child(w)
	for i in range(Data.DIFFICULTY.size()):
		var d: Dictionary = Data.DIFFICULTY[i]
		var b := _plate("%s  -  start with %s" % [d.name, Mk.money(d.money)], func(): _start(false, i), [PLATE_TABS[3], PLATE_TABS[0], PLATE_TABS[2]][i], i == 1)
		b.name = "Diff%d" % i
		v.add_child(b)
		var l := _lbl(d.desc, 16, Color(0.92, 0.9, 0.82))
		v.add_child(l)
	v.add_child(_plate("Back", func():
		v.queue_free()
		menu.visible = true, PLATE_TABS[1]))

func _start(load_save: bool, how_hard := 1) -> void:
	if main_menu == null or main_menu.has_meta("loading"):
		return
	main_menu.set_meta("loading", true)
	# cover the menu with a loading screen and let it show before the store gets built
	var load_scr := ColorRect.new()
	load_scr.color = Color(0.03, 0.15, 0.17)
	load_scr.set_anchors_preset(Control.PRESET_FULL_RECT)
	var l := _lbl("Loading your store..." if load_save else "Setting up your new store...", 34, Color(1.0, 0.9, 0.7))
	l.add_theme_font_override("font", preload("res://assets/righteous.woff2"))
	l.set_anchors_preset(Control.PRESET_CENTER)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.grow_vertical = Control.GROW_DIRECTION_BOTH
	load_scr.add_child(l)
	var tip := _lbl("The first start in a browser can take a few seconds.", 18, Color(0.7, 0.8, 0.9))
	tip.set_anchors_preset(Control.PRESET_CENTER)
	tip.position.y += 50
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	load_scr.add_child(tip)
	add_child(load_scr)
	await get_tree().process_frame
	await get_tree().process_frame
	main_menu.queue_free()
	main_menu = null
	if title_scene != null:
		title_scene.leave()
		title_scene = null
	main.start_game(load_save, how_hard)
	# the first frames of the store are the slow ones (the graphics get prepared): keep the loading
	# screen up until the game is actually drawing smoothly, then fade it out
	var calm := 0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 6000:   # never longer than 6 s, even on a slow computer
		await get_tree().process_frame
		calm = calm + 1 if get_process_delta_time() < 0.1 else 0
		if calm >= 5:
			break
	var tw := load_scr.create_tween()
	tw.tween_property(load_scr, "modulate:a", 0.0, 0.4)
	tw.tween_callback(load_scr.queue_free)

func show_game_ui() -> void:
	game_ui.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_notify(text: String, col: Color) -> void:
	var l := _lbl(text, 17, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 500
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_constant_override("line_spacing", -4)
	l.set_meta("t", 6.0)
	notif_box.add_child(l)
	while notif_box.get_child_count() > 4:
		notif_box.get_child(0).queue_free()
		notif_box.remove_child(notif_box.get_child(0))

func _process(delta: float) -> void:
	if main_menu != null:
		return
	if not game_ui.visible:
		return
	steps_t -= delta
	if steps_t <= 0.0:
		steps_t = 0.5
		_refresh_steps()
	for l in notif_box.get_children():
		var t: float = l.get_meta("t") - delta
		l.set_meta("t", t)
		l.modulate.a = clampf(t, 0.0, 1.0)
		if t <= 0.0:
			l.queue_free()
	var status := "OPEN" if Game.store_open else ("CLOSING" if Game.closing else "CLOSED")
	top_label.text = Mk.money(Game.money)
	var unpaid := Game.unpaid_bills().size()
	var warn := ""
	if Game.power_out:
		warn += "  POWER OUT!"
	if Game.water_off:
		warn += "  WATER OFF!"
	if Game.locked_out:
		warn += "  LOCKED OUT!"
	sub_label.text = "Day %d  %s  %s" % [Game.day, Game.fmt_time(Game.minutes), status]
	if unpaid > 0:
		warn = "%d bill%s due%s" % [unpaid, "" if unpaid == 1 else "s", warn]
	if warn_label.text != warn.strip_edges():
		warn_label.text = warn.strip_edges()
	warn_label.visible = warn != ""
	if main.player and current_panel == null:
		prompt_label.text = Game.localize_keys(main.player.prompt_text())
	else:
		prompt_label.text = ""
	crosshair.visible = current_panel == null
	var comp: bool = current_panel is Retro.Monitor
	top_label.get_parent().visible = not comp
	notif_box.offset_top = 10.0 if comp else (116.0 if warn_label.visible else 90.0)
	if comp and comp_bar_left:
		_comp_status()
	if tank_ref != null and is_instance_valid(tank_ref):
		tank_t -= delta
		if tank_t <= 0.0:
			tank_t = 0.5
			_refresh_tank()

func _unhandled_input(event: InputEvent) -> void:
	if main_menu != null or not game_ui.visible:
		return
	if event.is_action_pressed("pause"):
		if report_open:
			return
		if current_panel != null:
			close_panel()
		else:
			_open_pause()
		get_viewport().set_input_as_handled()
	elif current_panel != null and current_panel.has_meta("advice") and event is InputEventKey and event.pressed and not event.echo:
		# 1 / 2 / 3 answer, the interact key closes it afterwards
		var picks: Array = current_panel.get_meta("picks", [])
		var k: int = event.keycode - KEY_1
		if k >= 0 and k < picks.size() and not picks[k].disabled:
			picks[k].pressed.emit()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("interact") and not picks.is_empty() and picks[0].disabled:
			close_panel()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("phone") and not report_open:
		if current_panel != null and (current_panel.has_meta("feed") or current_panel.has_meta("phone")):
			close_panel()
		elif current_panel == null:
			open_phone()
		get_viewport().set_input_as_handled()
	elif help_panel.visible and event is InputEventKey and event.pressed and event.keycode in [KEY_LEFT, KEY_RIGHT]:
		_turn_help(1 if event.keycode == KEY_RIGHT else -1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("help") and current_panel == null:
		help_panel.visible = not help_panel.visible

# ================================================================= pause
func _open_pause() -> void:
	var r := _make_panel("Paused", Vector2(470, 440))
	var v: VBoxContainer = r[1]
	var go := _btn("Back to the store", close_panel)
	go.custom_minimum_size.y = 52
	v.add_child(go)
	for row in [["Music", Sfx.music_volume, true], ["Sound effects", Sfx.sfx_volume, false]]:
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.value = row[1]
		sl.custom_minimum_size.x = 240
		var is_music: bool = row[2]
		sl.value_changed.connect(func(val):
			if is_music:
				Sfx.set_volumes(val, Sfx.sfx_volume)
			else:
				Sfx.set_volumes(Sfx.music_volume, val)
				Sfx.play("click", -6.0))
		var l := _lbl(row[0])
		l.custom_minimum_size.x = 150
		v.add_child(_hbox([l, sl]))
	# mouse look speed: 10% .. 300%, shown as a percentage
	var ms := HSlider.new()
	ms.min_value = 0.1
	ms.max_value = 3.0
	ms.step = 0.05
	ms.value = Sfx.mouse_sens
	ms.custom_minimum_size.x = 170
	var ms_val := _lbl("%d%%" % roundi(Sfx.mouse_sens * 100))
	ms_val.custom_minimum_size.x = 60
	ms.value_changed.connect(func(val):
		Sfx.set_mouse_sens(val)
		ms_val.text = "%d%%" % roundi(val * 100))
	var ml := _lbl("Mouse sensitivity")
	ml.custom_minimum_size.x = 150
	v.add_child(_hbox([ml, ms, ms_val]))
	for pair in [[_btn("Graphics", _open_graphics), _btn("Controls", _open_keybinds)],
			[_btn("Save game", func(): main.save_now()), _btn("Help", func():
				close_panel()
				help_panel.visible = true)],
			[_btn("Export save", export_save_file), _btn("Import save", import_save_file)]]:
		for b in pair:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size.y = 42
		v.add_child(_hbox(pair))
	var out := [_btn("Main menu", save_and_quit_to_menu)]
	if not OS.has_feature("web"):
		out.append(_btn("Quit game", func():
			main.save_now()
			get_tree().quit()))
	for b in out:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 42
	v.add_child(_hbox(out))
	v.add_child(_lbl("Leaving always saves first.", 14, Color(0.865, 0.741, 0.633)))
	_open(r[0])
	get_tree().paused = true

## Saves, then goes back to the title screen (a fresh copy of the main scene shows the main menu).
func save_and_quit_to_menu() -> void:
	main.save_now()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(main.scene_file_path if main.scene_file_path != "" else "res://scenes/main.tscn")

## Controls screen: click an action's key, then press the new key. Esc cancels.
var rebinding := ""
var rebind_btn: Button
func _open_keybinds() -> void:
	var r := _make_panel("Controls / Keybinds", Vector2(560, 700))
	var v: VBoxContainer = r[1]
	v.add_child(_lbl("Click a key, then press the new key (Esc cancels). A key already in use swaps over.", 14, Color(0.75, 0.85, 0.95)))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(520, 470)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	for pair in Game.REBINDABLE:
		var act: String = pair[0]
		var l := _lbl(pair[1])
		l.custom_minimum_size.x = 260
		var b := _btn(Game.key_name(act), func(): pass)
		b.custom_minimum_size.x = 160
		b.pressed.connect(func():
			if rebind_btn and is_instance_valid(rebind_btn):
				rebind_btn.text = Game.key_name(rebinding)
			rebinding = act
			rebind_btn = b
			b.text = "Press a key...")
		b.set_meta("action", act)
		list.add_child(_hbox([l, b]))
	var fixed := _lbl("Fixed: Esc = menu, mouse = look / click to interact, ` = dev console", 13, Color(0.65, 0.7, 0.75))
	v.add_child(fixed)
	var refresh := func():
		for row in list.get_children():
			var bt: Button = row.get_child(1)
			bt.text = Game.key_name(bt.get_meta("action"))
	v.add_child(_btn("Reset to defaults", func():
		Game.reset_keybinds()
		rebinding = ""
		refresh.call()))
	Game.keybinds_changed.connect(refresh)
	r[0].tree_exiting.connect(func():
		rebinding = ""
		if Game.keybinds_changed.is_connected(refresh):
			Game.keybinds_changed.disconnect(refresh))
	_open(r[0])

func _capture_rebind(event: InputEvent) -> bool:
	if rebinding == "" or not (event is InputEventKey) or not event.pressed or event.echo:
		return false
	var k: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if k != KEY_ESCAPE and k != KEY_QUOTELEFT:
		Game.rebind(rebinding, k)
	if rebind_btn and is_instance_valid(rebind_btn):
		rebind_btn.text = Game.key_name(rebinding)
	rebinding = ""
	get_viewport().set_input_as_handled()
	return true

## Graphics options: a quality preset plus each setting on its own, for weaker computers.
func _open_graphics() -> void:
	var from_menu := main_menu != null
	var r := _make_panel("Graphics Settings", Vector2(560, 640))
	var v: VBoxContainer = r[1]
	v.add_child(_lbl("Lower settings run faster on weaker computers.", 15, Color(0.75, 0.85, 0.95)))
	var presets: Array = []
	for pn in ["Low", "Medium", "High"]:
		presets.append(_btn(pn, func():
			Sfx.set_gfx_preset(pn)
			close_panel()
			_open_graphics()))
	var pl := _lbl("Quality preset")
	pl.custom_minimum_size.x = 170
	v.add_child(_hbox([pl] + presets))
	var row := func(label: String, ctl: Control) -> void:
		var l := _lbl(label)
		l.custom_minimum_size.x = 170
		v.add_child(_hbox([l, ctl]))
	for item in [["Shadows", "shadows"], ["Glow / bloom", "glow"], ["All ceiling lights", "lights"], ["Ray-traced tanks", "raytrace"]]:
		var cb := CheckButton.new()
		cb.button_pressed = bool(Sfx.gfx[item[1]])
		var key: String = item[1]
		cb.toggled.connect(func(on): Sfx.set_gfx(key, on))
		row.call(item[0], cb)
	var aa := OptionButton.new()
	for o in ["Off", "MSAA 2x", "MSAA 4x"]:
		aa.add_item(o)
	aa.selected = clampi(int(Sfx.gfx.msaa), 0, 2)
	aa.item_selected.connect(func(i): Sfx.set_gfx("msaa", i))
	var sliders := [["Bubbles & water effects", "effects", 0.2, 1.0]]
	if OS.has_feature("web"):
		v.add_child(_lbl("Anti-aliasing and render resolution are only in the desktop version."))
		aa.queue_free()
	else:
		row.call("Anti-aliasing", aa)
		sliders.push_front(["Render resolution", "scale", 0.5, 1.0])
	for item in sliders:
		var sl := HSlider.new()
		sl.min_value = item[2]
		sl.max_value = item[3]
		sl.step = 0.05
		sl.value = float(Sfx.gfx[item[1]])
		sl.custom_minimum_size.x = 200
		var vl := _lbl("%d%%" % roundi(sl.value * 100))
		vl.custom_minimum_size.x = 60
		var key: String = item[1]
		sl.value_changed.connect(func(val): vl.text = "%d%%" % roundi(val * 100))
		# apply when the slider is let go (rebuilding the tank effects on every tick would stutter)
		sl.drag_ended.connect(func(_c): Sfx.set_gfx(key, sl.value))
		var l := _lbl(item[0])
		l.custom_minimum_size.x = 170
		v.add_child(_hbox([l, sl, vl]))
	var fps := OptionButton.new()
	var caps := [0, 30, 60, 120]
	for c in caps:
		fps.add_item("Unlimited" if c == 0 else "%d FPS" % c)
	fps.selected = maxi(0, caps.find(int(Sfx.gfx.fps)))
	fps.item_selected.connect(func(i): Sfx.set_gfx("fps", caps[i]))
	row.call("Frame rate limit", fps)
	if not OS.has_feature("web"):
		var vs := CheckButton.new()
		vs.button_pressed = bool(Sfx.gfx.vsync)
		vs.toggled.connect(func(on): Sfx.set_gfx("vsync", on))
		row.call("V-Sync", vs)
		var fs := CheckButton.new()
		fs.button_pressed = bool(Sfx.gfx.fullscreen)
		fs.toggled.connect(func(on): Sfx.set_gfx("fullscreen", on))
		row.call("Fullscreen (F11)", fs)
	# field of view: wider shows more of the store, narrower feels closer
	var fv := HSlider.new()
	fv.min_value = 60
	fv.max_value = 95
	fv.step = 1
	fv.value = float(Sfx.gfx.fov)
	fv.custom_minimum_size.x = 200
	var fvl := _lbl("%d°" % int(fv.value))
	fvl.custom_minimum_size.x = 60
	fv.value_changed.connect(func(val):
		fvl.text = "%d°" % int(val)
		Sfx.gfx.fov = val
		if main.player:
			main.player.cam.fov = val)
	fv.drag_ended.connect(func(_c): Sfx.set_gfx("fov", fv.value))
	var fl := _lbl("Field of view")
	fl.custom_minimum_size.x = 170
	v.add_child(_hbox([fl, fv, fvl]))
	v.add_child(_lbl("FPS: %d" % Engine.get_frames_per_second(), 14, Color(0.7, 0.8, 0.9)))
	v.add_child(_btn("Back", func():
		close_panel()
		if not from_menu:
			_open_pause()))
	_open(r[0])
	if not from_menu:
		get_tree().paused = true

# ================================================================= computer
# A desktop with app tiles. Each app opens full-screen inside the monitor with a "Desktop" button to go back.
const APPS := [
	["Shop", "Order supplies, fish and furniture", Color(0.16, 0.5, 0.78)],
	["Prices", "Set what you charge", Color(0.2, 0.6, 0.45)],
	["Upgrades", "Licenses, upgrades and expansions", Color(0.55, 0.38, 0.75)],
	["Staff", "Hire and manage employees", Color(0.78, 0.5, 0.2)],
	["Bills", "Pay the lights and water", Color(0.75, 0.3, 0.3)],
	["Decorate", "Walls, floors and posters", Color(0.7, 0.45, 0.6)],
	["FinFeed", "Reviews and your posts", Color(0.2, 0.62, 0.75)],
	["Achievements", "Your milestones", Color(0.72, 0.62, 0.2)],
	["Store", "Store name and stats", Color(0.4, 0.45, 0.55)],
]
var comp_app := ""
var comp_body: VBoxContainer
var shop_section := "Live Fish"
var shop_search := ""
var shop_list: VBoxContainer
var upg_section := "Licenses"

var comp_screen: Control        # inside the monitor's tube
var comp_bar_left: Label
const TUBE := Vector2(1290, 742)

func open_computer(app := "") -> void:
	var desk := Retro.Desk.new()
	var pc := Retro.Monitor.new()
	desk.add_child(pc)
	var sz := TUBE + Vector2(Retro.Monitor.RIM * 2.0, Retro.Monitor.RIM + Retro.Monitor.CHIN)
	pc.custom_minimum_size = sz
	for k in ["anchor_left", "anchor_right", "anchor_top", "anchor_bottom"]:
		pc.set(k, 0.5)
	pc.offset_left = -sz.x * 0.5
	pc.offset_right = sz.x * 0.5
	pc.offset_top = -sz.y * 0.5
	pc.offset_bottom = sz.y * 0.5
	comp_screen = Control.new()
	comp_screen.position = Vector2.ONE * Retro.Monitor.RIM
	comp_screen.size = TUBE
	comp_screen.clip_contents = true
	pc.add_child(comp_screen)
	var wall := ColorRect.new()
	wall.size = TUBE
	wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wall.material = ShaderMaterial.new()
	wall.material.shader = preload("res://shaders/desktop.gdshader")
	comp_screen.add_child(wall)
	comp_body = VBoxContainer.new()
	comp_body.size = TUBE - Vector2(0, 46)
	comp_body.add_theme_constant_override("separation", 0)
	comp_screen.add_child(comp_body)
	# the strip along the bottom: always there, whatever program is open
	var strip := PanelContainer.new()
	strip.add_theme_stylebox_override("panel", Retro.box(Retro.FACE, true, 3, 4.0))
	strip.position = Vector2(0, TUBE.y - 46)
	strip.size = Vector2(TUBE.x, 46)
	comp_screen.add_child(strip)
	var home := _btn("Desktop", func(): comp_open(""))
	comp_bar_left = _lbl("", 17, Color(0.978, 0.86, 0.756))
	comp_bar_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	comp_cash = _lbl("", 20, Retro.GOLD)
	strip.add_child(_hbox([home, comp_bar_left, comp_cash, _btn("Shut down", close_panel)], 18))
	var glass := ColorRect.new()
	glass.size = TUBE
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.material = ShaderMaterial.new()
	glass.material.shader = preload("res://shaders/tube_glass.gdshader")
	comp_screen.add_child(glass)
	var note := Retro.Note.new()
	note.position = Vector2(sz.x - 20, 150)
	pc.add_child(note)
	comp_app = app
	_open(desk)
	# the tube warms up
	comp_screen.modulate = Color(1.8, 1.5, 1.2, 0.0)
	comp_screen.create_tween().tween_property(comp_screen, "modulate", Color.WHITE, 0.28).set_ease(Tween.EASE_OUT)
	var cb := func(): _refresh_computer()
	Game.state_changed.connect(cb)
	desk.set_meta("on_close", func(): Game.state_changed.disconnect(cb))
	_refresh_computer()

func _comp_status() -> void:
	comp_bar_left.text = "Day %d   %s      Level %d      Reputation %d%%" % [Game.day, Game.fmt_time(Game.minutes), Game.level(), int(Game.reputation)]
	comp_cash.text = Mk.money(Game.money)

var comp_cash: Label
func comp_open(app: String) -> void:
	comp_app = app
	_refresh_computer()

func _tile_style(c: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	return sb

func _bills_due() -> int:
	return Game.unpaid_bills().size()

func _refresh_computer() -> void:
	if comp_body == null or not is_instance_valid(comp_body):
		return
	_comp_status()
	if comp_app == "Staff" and is_instance_valid(staff_page) and staff_page.is_inside_tree() and not staff_page.is_queued_for_deletion():
		return       # keeps itself up to date
	_clear(comp_body)
	if comp_app == "":
		_computer_desktop()
		return
	# every program is one window over the whole screen
	var win := PanelContainer.new()
	win.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var wb := Retro.box(Retro.FACE, true, 3, 4.0)
	wb.content_margin_left = 4
	wb.content_margin_right = 4
	win.add_theme_stylebox_override("panel", wb)
	comp_body.add_child(win)
	var wv := VBoxContainer.new()
	wv.add_theme_constant_override("separation", 0)
	win.add_child(wv)
	wv.add_child(Retro.title_bar(comp_app, func(): comp_open("")))
	var pad := MarginContainer.new()
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var m := 4 if comp_app == "Staff" else 20
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, m)
	wv.add_child(pad)
	var tab := VBoxContainer.new()
	tab.add_theme_constant_override("separation", 10)
	pad.add_child(tab)
	match comp_app:
		"Shop":
			_shop_app(tab)
		"Prices":
			_tab_prices(tab)
		"Upgrades":
			tab.add_child(_segments(["Licenses", "Upgrades", "Expansion"], upg_section, func(nm):
				upg_section = nm
				_refresh_computer()))
			var inner := VBoxContainer.new()
			inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
			tab.add_child(inner)
			if upg_section != "Expansion":
				_tab_upgrades(inner)
			else:
				_tab_expansion(inner)
		"Staff":
			_tab_staff(tab)
		"Bills":
			_tab_bills(tab)
		"Store":
			_tab_store(tab)
		"Decorate":
			_tab_decorate(tab)
		"FinFeed":
			_feed_view(tab, 1200)
		"Achievements":
			_tab_achievements(tab)

## A row of big buttons to pick one of a few things; the one you're on is pushed in.
func _segments(names: Array, on: String, pick: Callable, icons := {}) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for nm in names:
		var b := _btn(nm, func(): pick.call(nm))
		b.custom_minimum_size = Vector2(130, 40)
		if nm == on:
			for st in ["normal", "hover"]:
				b.add_theme_stylebox_override(st, Retro.box(Color(0.8, 0.32, 0.2), false, 3, 4.0))
			b.add_theme_color_override("font_color", Color.WHITE)
		row.add_child(b)
	return row

func _computer_desktop() -> void:
	var pad := MarginContainer.new()
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 130)
	pad.add_theme_constant_override("margin_top", 74)
	comp_body.add_child(pad)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 30)
	pad.add_child(v)
	var nm := Label.new()
	nm.text = Game.store_name
	nm.add_theme_font_override("font", preload("res://assets/lobster.woff2"))
	nm.add_theme_font_size_override("font_size", 50)
	nm.add_theme_color_override("font_color", Color(1.0, 0.93, 0.78))
	nm.add_theme_color_override("font_shadow_color", Color(0.75, 0.12, 0.42))
	nm.add_theme_constant_override("shadow_offset_x", 3)
	nm.add_theme_constant_override("shadow_offset_y", 3)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nm)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 34)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(grid)
	for a in APPS:
		var app: String = a[0]
		var b := Button.new()
		b.custom_minimum_size = Vector2(184, 158)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = a[1]
		b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		var hv := StyleBoxFlat.new()
		hv.bg_color = Color(1, 1, 1, 0.13)
		hv.border_color = Color(1, 1, 1, 0.5)
		hv.set_border_width_all(2)
		b.add_theme_stylebox_override("hover", hv)
		b.add_theme_stylebox_override("pressed", hv)
		b.pressed.connect(func():
			Sfx.play("click", -10.0)
			comp_open(app))
		var tile := Panel.new()
		tile.add_theme_stylebox_override("panel", Retro.box(a[2], true, 4))
		tile.position = Vector2(42, 12)
		tile.size = Vector2(100, 88)
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(tile)
		var ic := Retro.Icon.new(app, 5.0)
		ic.position = Vector2(10, 17)
		tile.add_child(ic)
		var t := _lbl(app, 20, Color.WHITE)
		t.position = Vector2(0, 108)
		t.size = Vector2(184, 30)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
		t.add_theme_constant_override("shadow_offset_x", 2)
		t.add_theme_constant_override("shadow_offset_y", 2)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(t)
		# a red tag only when something is waiting
		var n: int = _bills_due() if app == "Bills" else (cart.size() if app == "Shop" else 0)
		if n > 0:
			var tag := PanelContainer.new()
			var ts := Retro.box(Color(0.86, 0.14, 0.2), true, 2, 0.0)
			tag.add_theme_stylebox_override("panel", ts)
			tag.position = Vector2(118, 0)
			tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tag.add_child(_lbl("%d due" % n if app == "Bills" else "%d in cart" % n, 15, Color.WHITE))
			b.add_child(tag)
		grid.add_child(b)

# ---- Shop app: five departments on the left, their shelves on top, the goods in the middle, the cart on the right
const DEPARTMENTS := {
	"Fish": ["Live Fish", "Saltwater Fish"],
	"Equipment": ["Aquariums", "Filters", "Heaters", "Lighting"],
	"Supplies": ["Food", "Care", "Accessories", "Snacks"],
	"Scenery": ["Plants", "Decor", "Substrate", "Reef"],
	"Furniture": ["Furniture"],
}
var shop_locked := false          # also show what still needs a license

func _shop_sections() -> Array:
	var out := []
	for d in DEPARTMENTS:
		out.append_array(DEPARTMENTS[d])
	for c in Data.CATEGORIES:
		if not c in out:
			out.append(c)
	return out

func _shop_app(tab: Control) -> void:
	var h := HBoxContainer.new()
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", 22)
	tab.add_child(h)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 10)
	h.add_child(side)
	var here := "Fish"
	for d in DEPARTMENTS:
		if shop_section in DEPARTMENTS[d]:
			here = d
	for d in DEPARTMENTS:
		var dn: String = d
		var b := _btn("", func():
			shop_section = DEPARTMENTS[dn][0]
			shop_search = ""
			_refresh_computer())
		b.custom_minimum_size = Vector2(150, 96)
		if dn == here:
			for st in ["normal", "hover"]:
				b.add_theme_stylebox_override(st, Retro.box(Color(0.8, 0.32, 0.2), false, 3, 4.0))
		var ic := Retro.Icon.new(dn, 3.6, Color.WHITE if dn == here else Retro.TEAL)
		ic.position = Vector2(46, 12)
		b.add_child(ic)
		var l := _lbl(dn, 17, Color.WHITE)
		l.position = Vector2(0, 60)
		l.size.x = 150
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
		side.add_child(b)
	# middle: shelves, search and list
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 12)
	h.add_child(mid)
	var search := LineEdit.new()
	search.placeholder_text = "Search..."
	search.text = shop_search
	search.custom_minimum_size = Vector2(170, 40)
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.clear_button_enabled = true
	search.text_changed.connect(func(t):
		shop_search = t
		_fill_shop_list())
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	if DEPARTMENTS[here].size() > 1:
		var seg := _segments(DEPARTMENTS[here], shop_section, func(nm):
			shop_section = nm
			shop_search = ""
			_refresh_computer())
		for b in seg.get_children():
			b.custom_minimum_size.x = 104
		top.add_child(seg)
	top.add_child(search)
	mid.add_child(top)
	var ls := _scroll(300)
	mid.add_child(ls[0])
	shop_list = ls[1]
	shop_list.add_theme_constant_override("separation", 8)
	_fill_shop_list()
	# cart
	var cp := PanelContainer.new()
	cp.custom_minimum_size.x = 330
	cp.add_theme_stylebox_override("panel", Retro.box(Color(0.152, 0.0813, 0.107), false, 3, 12.0))
	h.add_child(cp)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	cp.add_child(right)
	right.add_child(_lbl("Your order", 21, Retro.GOLD))
	var cs := _scroll(200)
	right.add_child(cs[0])
	cart_box = cs[1]
	cart_total = _lbl("", 21)
	right.add_child(cart_total)
	var po := _btn("Place order", _place_order)
	cart_btn = po
	po.custom_minimum_size.y = 52
	for st in [["normal", 0.0], ["hover", 0.15]]:
		po.add_theme_stylebox_override(st[0], Retro.box(Color(0.1, 0.5, 0.42).lightened(st[1]), true, 3, 4.0))
	right.add_child(po)
	_refresh_cart()

func _shop_entries() -> Array:
	# returns [type, id] pairs for the current section, or everything matching the search
	var out := []
	var q := shop_search.strip_edges().to_lower()
	for k in Data.FISH:
		var salt: bool = Data.FISH[k].water == "salt"
		if q != "" or (shop_section == "Live Fish" and not salt) or (shop_section == "Saltwater Fish" and salt):
			out.append(["fish", k])
	for k in Data.FIXTURES:
		if q != "" or shop_section == "Furniture":
			out.append(["fixture", k])
	for k in Data.PRODUCTS:
		if q != "" or Data.PRODUCTS[k].cat == shop_section:
			out.append(["product", k])
	if q != "":
		out = out.filter(func(e): return Data.item_name(e[1]).to_lower().contains(q))
	return out

func _fill_shop_list() -> void:
	if shop_list == null or not is_instance_valid(shop_list):
		return
	_clear(shop_list)
	var entries := _shop_entries()
	if entries.is_empty():
		shop_list.add_child(_lbl("Nothing found.", 16, Color(0.7, 0.75, 0.8)))
	# what you can order comes first; the rest stays folded away until you ask for it
	var need := func(e) -> String:
		return (Data.PRODUCTS if e[0] == "product" else (Data.FISH if e[0] == "fish" else Data.FIXTURES))[e[1]].lic
	var open := entries.filter(func(e): return Game.is_unlocked(need.call(e)))
	var shut := entries.filter(func(e): return not Game.is_unlocked(need.call(e)))
	for e in open + (shut if shop_locked else []):
		var type: String = e[0]
		var id: String = e[1]
		var lic := ""
		var per := ""
		var sells := ""
		var extra := ""
		if type == "product":
			var p: Dictionary = Data.PRODUCTS[id]
			lic = p.lic
			per = "Box of %d" % p.box
			sells = "you sell them for %s each" % Mk.money(p.price)
		elif type == "fish":
			var f: Dictionary = Data.FISH[id]
			lic = f.lic
			per = "Bag of %d" % f.batch
			sells = "you sell them for %s each" % Mk.money(f.price)
			extra = "" if shop_search == "" else ("saltwater" if f.water == "salt" else "freshwater")
		else:
			lic = Data.FIXTURES[id].lic
			per = "For your store"
		var unlocked := Game.is_unlocked(lic)
		var card := PanelContainer.new()
		var sb := Retro.box(Color(0.314, 0.187, 0.233) if unlocked else Color(0.167, 0.124, 0.14), true, 2, 8.0)
		card.add_theme_stylebox_override("panel", sb)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 0)
		var tex := item_icon(id)
		if tex != null:
			var tr := TextureRect.new()
			tr.texture = tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.custom_minimum_size = Vector2(74, 50)
			tr.modulate.a = 1.0 if unlocked else 0.4
			row.add_child(tr)
		row.add_child(info)
		info.add_child(_lbl(Data.item_name(id), 19, Color.WHITE if unlocked else Color(0.618, 0.574, 0.535)))
		var details := per
		if sells != "":
			details += ", " + sells
		if extra != "":
			details += ", " + extra
		if not unlocked:
			details = "Needs the %s" % Data.LICENSES[lic].name
		info.add_child(_lbl(details, 14, Color(0.68, 0.76, 0.85) if unlocked else Color(1.0, 0.6, 0.45)))
		var price := _lbl(Mk.money(Game.unit_order_cost(type, id)), 20, Color(0.6, 1.0, 0.6) if unlocked else Color(0.5, 0.5, 0.55))
		price.custom_minimum_size.x = 90
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(price)
		var add := _btn("Add", func(): _cart_add(type, id), not unlocked)
		add.custom_minimum_size = Vector2(80, 36)
		row.add_child(add)
		shop_list.add_child(card)
	if not shut.is_empty():
		shop_list.add_child(_btn("Hide what needs a license" if shop_locked else "%d more with a license..." % shut.size(), func():
			shop_locked = not shop_locked
			_fill_shop_list()))

func _cart_add(type: String, id: String) -> void:
	for c in cart:
		if c.type == type and c.id == id:
			c.count += 1
			_refresh_cart()
			return
	cart.append({"type": type, "id": id, "count": 1})
	_refresh_cart()

func _refresh_cart() -> void:
	if cart_box == null or not is_instance_valid(cart_box):
		return
	_clear(cart_box)
	for c in cart:
		var cc: Dictionary = c
		var minus := _btn("-", func():
			cc.count -= 1
			if cc.count <= 0:
				cart.erase(cc)
			_refresh_cart())
		var plus := _btn("+", func():
			cc.count += 1
			_refresh_cart())
		for b in [minus, plus]:
			b.custom_minimum_size = Vector2(34, 32)
		var nm := _lbl("%d x %s" % [c.count, Data.item_name(c.id)], 15)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cart_box.add_child(_hbox([_fixed(nm, 180), minus, plus], 5))
	if cart.is_empty():
		cart_box.add_child(_lbl("Nothing yet.", 16, Color(0.721, 0.606, 0.506)))
	var total := Game.order_cost(cart)
	cart_total.text = "Total  %s" % Mk.money(total)
	cart_total.add_theme_color_override("font_color", Color.WHITE if Game.can_afford(total) else Color(1, 0.4, 0.4))
	if is_instance_valid(cart_btn):
		cart_btn.disabled = cart.is_empty() or not Game.can_afford(total)
		cart_btn.text = "Place order" if Game.can_afford(total) else "Not enough money"

var cart_btn: Button

func _place_order() -> void:
	if Game.place_order(cart):
		Game.emit_signal("notify", "Ordered! The truck comes in about %d minutes." % int(Game.delivery_minutes()), Color(0.6, 1, 0.7))
		cart.clear()
		_refresh_computer()

func _tab_prices(tab: Control) -> void:
	# the same departments as in the shop, without what you don't sell on
	var groups := {}
	for d in DEPARTMENTS:
		var own: Array = ["Fish"] if d == "Fish" else DEPARTMENTS[d].filter(func(c): return c in Data.CATEGORIES)
		if not own.is_empty():
			groups[d] = own
	var here: String = groups.keys()[0]
	for d in groups:
		if price_cat in groups[d]:
			here = d
	var pick := func(nm):
		price_cat = nm
		_refresh_computer()
	tab.add_child(_segments(groups.keys(), here, func(nm): pick.call(groups[nm][0])))
	if groups[here].size() > 1:
		tab.add_child(_segments(groups[here], price_cat, pick))
	tab.add_child(_lbl("Customers compare your price to the market price. Up to ~10-40% above market is usually OK.", 15,
		Color(0.75, 0.85, 0.95)))
	var ids := []
	if price_cat == "Fish":
		for k in Data.FISH:
			if Game.is_unlocked(Data.FISH[k].lic):
				ids.append(k)
	else:
		for k in Data.PRODUCTS:
			if Data.PRODUCTS[k].cat == price_cat and Game.is_unlocked(Data.PRODUCTS[k].lic):
				ids.append(k)
	tab.add_child(_hbox([_btn("Set all to market", func():
		for i in ids:
			Game.set_price(i, Data.market_price(i))), _btn("All +10%", func():
		for i in ids:
			Game.set_price(i, Game.get_price(i) * 1.1)), _btn("All -10%", func():
		for i in ids:
			Game.set_price(i, Game.get_price(i) * 0.9))]))
	tab.add_child(_hbox([_fixed(_lbl("Item", 15, Color(0.7, 0.8, 0.9)), 330), _fixed(_lbl("Your cost", 15, Color(0.7, 0.8, 0.9)), 110),
		_fixed(_lbl("Market", 15, Color(0.7, 0.8, 0.9)), 110), _fixed(_lbl("Your price", 15, Color(0.7, 0.8, 0.9)), 160),
		_lbl("Profit", 15, Color(0.7, 0.8, 0.9))]))
	var s := _scroll(300)
	tab.add_child(s[0])
	for id in ids:
		var unit: float = Data.FISH[id].cost if Data.FISH.has(id) else Data.PRODUCTS[id].cost
		var sb := SpinBox.new()
		sb.min_value = 0.01
		sb.max_value = 9999
		sb.step = 0.01
		sb.value = Game.get_price(id)
		sb.prefix = "$"
		sb.custom_minimum_size.x = 150
		var profit := _lbl("", 16)
		var iid: String = id
		var upd := func(val):
			Game.prices[iid] = snappedf(val, 0.01)
			var mk := Data.market_price(iid)
			profit.text = "%s  (%d%% of market)" % [Mk.money(val - unit), int(val / mk * 100.0)]
			profit.add_theme_color_override("font_color", Color(0.5, 1, 0.5) if val <= mk * 1.25 else Color(1, 0.7, 0.3))
		sb.value_changed.connect(upd)
		upd.call(sb.value)
		s[1].add_child(_hbox([_fixed(_lbl(Data.item_name(id)), 330), _fixed(_lbl(Mk.money(unit)), 110),
			_fixed(_lbl(Mk.money(Data.market_price(id))), 110), _fixed(sb, 160), profit]))

func _tab_upgrades(tab: Control) -> void:
	var s := _scroll(300)
	tab.add_child(s[0])
	var v: VBoxContainer = s[1]
	v.add_theme_constant_override("separation", 8)
	var rows := []          # [order, card]
	if upg_section == "Licenses":
		for id in Data.LICENSES:
			var l: Dictionary = Data.LICENSES[id]
			var iid: String = id
			rows.append(_offer(l.name, l.desc, l.level, l.cost, Game.licenses.has(id), "Owned", func(): Game.buy_license(iid)))
	else:
		for id in Data.UPGRADES:
			var u: Dictionary = Data.UPGRADES[id]
			var lvl := Game.upgrade_level(id)
			var iid: String = id
			rows.append(_offer(u.name + ("  (%d/%d)" % [lvl, u.max] if u.max > 1 else ""), u.desc, u.level, Game.upgrade_cost(id), lvl >= u.max, "Maxed",
				func(): Game.buy_upgrade(iid)))
	for group in range(3):       # can have it now, higher level first, already owned
		for q in rows:
			if q[0] == group:
				v.add_child(q[1])

func _offer(nm: String, desc: String, level: int, cost: float, have: bool, have_text: String, buy: Callable) -> Array:
	var low := Game.level() < level
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Retro.box(Color(0.167, 0.124, 0.14) if have or low else Color(0.314, 0.187, 0.233), true, 2, 8.0))
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", -2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_lbl(nm, 19, Color(0.7, 0.607, 0.525) if have or low else Color.WHITE))
	if not have:
		var d := _lbl(desc, 15, Color(0.865, 0.755, 0.659))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(d)
	var right: Control
	if have:
		right = _lbl(have_text, 17, Color(0.5, 0.9, 0.6))
	else:
		right = _btn("Level %d" % level if low else "Buy  " + Mk.money(cost), buy, low or not Game.can_afford(cost))
		right.custom_minimum_size.y = 42
	right.custom_minimum_size.x = 170
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.add_child(_hbox([info, right], 16))
	return [2 if have else (1 if low else 0), card]

func _tab_expansion(tab: Control) -> void:
	tab.add_theme_constant_override("separation", 8)
	for i in range(Data.EXPANSIONS.size()):
		var e: Dictionary = Data.EXPANSIONS[i]
		var q := _offer(e.name, "Eight more metres of shop floor. Rent goes up to %s a day." % Mk.money(Game.rent_for(i + 1)), e.level, e.cost,
			i < Game.expansion, "Built", func(): Game.buy_expansion())
		if i > Game.expansion:           # one after the other
			for b in q[1].find_children("*", "Button", true, false):
				b.disabled = true
				if Game.level() >= e.level:
					b.text = "Later"
		tab.add_child(q[1])
	tab.add_child(_lbl("Your shop floor is %d m long now. Power and wages also cost more in a bigger store." % (16 + 8 * Game.expansion),
		15, Color(0.865, 0.755, 0.659)))

func _tab_staff(tab: Control) -> void:
	staff_page = StaffPage.new()
	tab.add_child(staff_page)
	staff_page.scale = Vector2.ONE * 0.97        # room for the edge of the notepad
	staff_page.pivot_offset.x = StaffPage.W * 0.5

var staff_page: StaffPage

func _tab_bills(tab: Control) -> void:
	tab.add_theme_constant_override("separation", 8)
	var un := Game.unpaid_bills()
	if un.is_empty():
		tab.add_child(_lbl("Everything is paid.", 21, Color(0.5, 1, 0.6)))
	for b in un:
		var bb: Dictionary = b
		var late: bool = Game.day > int(b.due)
		tab.add_child(_bill_card(b.kind, "LATE! It was due on day %d." % int(b.due) if late else "Due by day %d" % int(b.due), Mk.money(b.amount),
			_btn("Pay", func(): Game.pay_bill(bb), not Game.can_afford(b.amount)), late))
	var so_far := []
	for k in Game.accrued:
		so_far.append("%s %s" % [k, Mk.money(Game.accrued[k])])
	tab.add_child(_lbl("Building up for the next bill:  " + "    ".join(so_far), 16, Color(0.927, 0.816, 0.719)))
	var note := _lbl("Bills come every %d days, with %d days to pay. Late ones cost extra, and in the end they cut your power or lock the store." % [Game.BILL_PERIOD, Game.BILL_PERIOD],
		15, Color(0.783, 0.674, 0.579))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tab.add_child(note)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab.add_child(gap)
	# emergency loan, so being broke and locked out is never a dead end
	if Game.loan > 0.0:
		tab.add_child(_bill_card("Bank loan", "20% of each day's takings goes to it.", Mk.money(Game.loan),
			_btn("Pay off", func(): Game.repay_loan(), not Game.can_afford(Game.loan)), false))
	else:
		tab.add_child(_bill_card("Bank loan", "Short of money? You pay back %s from your takings." % Mk.money(Game.loan_amount() * 1.15), Mk.money(Game.loan_amount()),
			_btn("Borrow", func(): Game.take_loan()), false))

func _bill_card(nm: String, info: String, amount: String, b: Button, late: bool) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Retro.box(Color(0.38, 0.1, 0.16) if late else Color(0.314, 0.187, 0.233), true, 2, 8.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(_lbl(nm, 19, Color.WHITE))
	v.add_child(_lbl(info, 15, Color(1, 0.75, 0.65) if late else Color(0.865, 0.755, 0.659)))
	b.custom_minimum_size = Vector2(130, 42)
	card.add_child(_hbox([v, _lbl(amount, 22, Retro.GOLD), b], 24))
	return card

# ================================================================= FinFeed & achievements
## Five little stars, drawn so no special font glyphs are needed.
class StarRow extends Control:
	var value := 5.0
	var star_size := 16.0
	func _init(v: float, sz := 16.0) -> void:
		value = v
		star_size = sz
		custom_minimum_size = Vector2(sz * 5.4, sz)
	func _draw() -> void:
		for i in range(5):
			var c := Vector2(i * star_size * 1.08 + star_size * 0.5, star_size * 0.52)
			var pts := PackedVector2Array()
			for k in range(10):
				var r := star_size * (0.5 if k % 2 == 0 else 0.22)
				var a := -PI * 0.5 + k * PI / 5.0
				pts.append(c + Vector2(cos(a), sin(a)) * r)
			var fill := clampf(value - i, 0.0, 1.0)
			draw_colored_polygon(pts, Color(0.392, 0.357, 0.37) if fill < 0.5 else Color(1.0, 0.8, 0.2))

const PhoneScript := preload("res://scripts/ui/phone.gd")
var feed_min_h := 560.0
## The phone (P). start_app opens straight into an app, e.g. "finfeed" or "messages".
func open_phone(start_app := "") -> void:
	var ph := Control.new()
	ph.set_script(PhoneScript)
	ph.set_meta("phone", true)
	feed_min_h = 270.0
	ph.set_meta("on_close", func(): feed_min_h = 560.0)
	_open(ph)
	ph.setup(self, start_app)
	Sfx.play("click", -8.0, 1.5)

func _on_text(m: Dictionary) -> void:
	if not game_ui.visible:
		return
	var key := Game.key_name("phone")
	_on_notify("Text from %s: %s  (%s)" % [m.from, m.text.left(70) + ("..." if m.text.length() > 70 else ""), key], Color(0.6, 1.0, 0.75))
	Sfx.play("notify", -10.0, 1.25)

func open_finfeed() -> void:
	var r := _make_panel("FinFeed", Vector2(600, 860))
	r[0].set_meta("feed", true)
	_feed_view(r[1], 560)
	_open(r[0])

var feed_tab := "feed"   # "feed" (everything), "profile" (the store's own account), "people", or "@name"
var _show_feed_tab := Callable()

func _feed_view(parent: Control, width: float) -> void:
	var soc = main.social
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var show_tab := func(which: String) -> void:
		feed_tab = which
		_clear(body)
		if which == "profile":
			_profile_view(body, width)
		elif which == "people":
			_people_view(body, width)
		elif which.begins_with("@") and not soc.account_named(which.substr(1)).is_empty():
			_customer_profile(body, width, soc.account_named(which.substr(1)))
		else:
			_feed_list(body, width)
	_show_feed_tab = show_tab
	var narrow := width < 420.0   # on the phone
	var b_feed := _btn("Feed", func(): show_tab.call("feed"))
	var b_me := _btn("Me" if narrow else "My Store", func(): show_tab.call("profile"))
	var b_people := _btn("Fans" if narrow else "Customers", func(): show_tab.call("people"))
	var b_new := _btn("+Pic" if narrow else "New Photo Post", start_photo_mode)
	b_new.add_theme_color_override("font_color", Color(1, 0.9, 0.5))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(b_feed)
	tabs.add_child(b_me)
	tabs.add_child(b_people)
	tabs.add_child(gap)
	tabs.add_child(b_new)
	parent.add_child(tabs)
	parent.add_child(body)
	show_tab.call(feed_tab)

func _feed_list(parent: Control, width: float) -> void:
	var soc = main.social
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	head.add_child(StarRow.new(soc.average_rating(), 18))
	var stats_l := _lbl(("%.1f avg from %d reviews   %d followers" if width >= 420.0 else "%.1f (%d reviews)\n%d followers") % [soc.average_rating(), soc.review_count(), Game.followers],
		16 if width >= 420.0 else 13, Color(0.927, 0.878, 0.835))
	stats_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(stats_l)
	parent.add_child(head)
	var hint := _lbl("Customers post here after visiting. Good reviews bring followers, and followers bring customers.",
		14, Color(0.65, 0.75, 0.85))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = width
	parent.add_child(hint)
	_post_list(parent, width, Game.posts, "No posts yet. Open the store and keep your customers happy!")

func _post_list(parent: Control, width: float, posts: Array, empty_text: String, min_h := 560.0) -> void:
	if min_h == 560.0:
		min_h = feed_min_h
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(width, min_h)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(sc)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	list.custom_minimum_size.x = width - 20
	sc.add_child(list)
	if posts.is_empty():
		var l := _lbl(empty_text, 17, Color(0.875, 0.827, 0.785))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = width - 30
		list.add_child(l)
	var shown := 0
	for post in posts:
		if shown >= 25:
			break
		shown += 1
		list.add_child(_post_card(post, width - 30))

## The store's own profile page: avatar, handle, stats and the photos you've posted.
func _profile_view(parent: Control, width: float) -> void:
	var soc = main.social
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	top.add_child(_avatar(soc.store_handle(), soc.STORE_COLOR, 72 if width >= 420.0 else 52))
	var who := VBoxContainer.new()
	who.add_child(_lbl("@" + soc.store_handle(), 22, Color(0.95, 0.97, 1)))
	var narrow := width < 420.0          # on the phone
	if not narrow:
		who.add_child(_lbl(Game.store_name + "  -  aquarium & fish store", 15, Color(0.7, 0.8, 0.9)))
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 22 if not narrow else 12)
	for st in [[str(Game.followers), "followers"], [str(soc.own_posts().size()), "posts"],
			[str(soc.total_own_likes()), "likes"], ["%.1f" % soc.average_rating(), "rating"]]:
		var col := VBoxContainer.new()
		col.add_child(_lbl(st[0], 20, Color(1, 1, 1)))
		col.add_child(_lbl(st[1], 13, Color(0.65, 0.75, 0.85)))
		stats.add_child(col)
	who.add_child(stats)
	top.add_child(who)
	parent.add_child(top)
	if narrow:
		_post_list(parent, width, soc.own_posts(), "Nothing posted yet. Press +Pic, aim at a nice tank and click.", 250)
		return
	var tip := _lbl("Post photos of your best tanks. Clean, decorated tanks full of fish get the most likes and followers. "
		+ "Posting too often wears people out.", 14, Color(0.65, 0.75, 0.85))
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size.x = width
	parent.add_child(tip)
	_post_list(parent, width, soc.own_posts(), "You haven't posted anything yet. Press \"New Photo Post\", "
		+ "aim at a nice tank and click to take the picture.", 470)

## Everyone who has shopped here, most recent first. Click a name for their page.
func _people_view(parent: Control, width: float) -> void:
	var soc = main.social
	var hint := _lbl("Your customers on FinFeed. Follow the ones you like and they'll drop by more often.", 14, Color(0.65, 0.75, 0.85))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = width
	parent.add_child(hint)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(width, feed_min_h)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(sc)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	list.custom_minimum_size.x = width - 20
	sc.add_child(list)
	if Game.fans.is_empty():
		list.add_child(_lbl("Nobody yet. Open the store!", 17, Color(0.875, 0.827, 0.785)))
	var fans: Array = Game.fans.duplicate()
	fans.sort_custom(func(a, b): return int(a.last_day) > int(b.last_day) or (int(a.last_day) == int(b.last_day) and int(a.visits) > int(b.visits)))
	for a in fans:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(_avatar(a.user, a.color, 40))
		var col := VBoxContainer.new()
		col.add_child(_user_link(a.user))
		col.add_child(_lbl("%d visit%s   %d fish%s" % [int(a.visits), "" if int(a.visits) == 1 else "s", soc.fish_owned(a),
			"   following" if a.followed else ""], 13, Color(0.6, 0.7, 0.8)))
		row.add_child(col)
		list.add_child(row)

## Clickable @name that opens that customer's page.
func _user_link(user: String) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.text = "@" + user
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_color_override("font_color", Color(1, 0.951, 0.907))
	b.add_theme_color_override("font_hover_color", Color(0.5, 0.9, 1))
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.pressed.connect(func(): _show_feed_tab.call("@" + user))
	return b

## A customer's own page: picture, bio, what they've bought here, follow button and their posts.
func _customer_profile(parent: Control, width: float, a: Dictionary) -> void:
	var soc = main.social
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	top.add_child(_avatar(a.user, a.color, 64))
	var who := VBoxContainer.new()
	who.add_child(_lbl("@" + String(a.user), 21, Color(0.95, 0.97, 1)))
	var regular: String = "Regular" if int(a.visits) >= 3 else ("Returning customer" if int(a.visits) == 2 else "New customer")
	who.add_child(_lbl(regular + ("  -  follows you" if a.following else ""), 14, Color(0.5, 0.9, 1)))
	top.add_child(who)
	parent.add_child(top)
	var bio := _lbl(String(a.bio), 15, Color(0.9, 0.92, 0.95))
	bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bio.custom_minimum_size.x = width
	parent.add_child(bio)
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 20)
	var theirs: Array = soc.posts_by(a.user)
	for st in [[int(a.followers), "followers"], [theirs.size(), "posts"], [int(a.visits), "visits"], [soc.fish_owned(a), "fish"]]:
		var col := VBoxContainer.new()
		col.add_child(_lbl(str(st[0]), 19, Color(1, 1, 1)))
		col.add_child(_lbl(st[1], 13, Color(0.65, 0.75, 0.85)))
		stats.add_child(col)
	parent.add_child(stats)
	var fav: String = soc.favorite_fish(a)
	if fav != "":
		parent.add_child(_lbl("Favorite fish: " + Data.FISH[fav].name, 14, Color(0.7, 0.8, 0.9)))
	parent.add_child(_hbox([_btn("Following" if a.followed else "Follow", func():
		soc.toggle_follow(a)
		_show_feed_tab.call("@" + String(a.user)))]))
	_post_list(parent, width, theirs, "No posts right now.", maxf(feed_min_h - 170.0, 200.0))

func _avatar(nm: String, color: String, size := 40) -> Control:
	var av := PanelContainer.new()
	var avs := StyleBoxFlat.new()
	avs.bg_color = Color(color)
	avs.set_corner_radius_all(size / 2)
	av.add_theme_stylebox_override("panel", avs)
	av.custom_minimum_size = Vector2(size, size)
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ini := _lbl(nm.left(1).to_upper(), int(size * 0.5), Color.WHITE)
	ini.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ini.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	av.add_child(ini)
	return av

# ------------------------------------------------------------------ photo mode
var photo_mode := false
var photo_overlay: Control

## Walk around and frame a shot; left click takes the picture, Esc cancels.
func start_photo_mode() -> void:
	close_panel()
	photo_mode = true
	if photo_overlay == null:
		photo_overlay = Control.new()
		photo_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		photo_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(photo_overlay)
		# viewfinder corner brackets
		for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
			for horiz in [true, false]:
				var r := ColorRect.new()
				r.color = Color(1, 1, 1, 0.85)
				r.mouse_filter = Control.MOUSE_FILTER_IGNORE
				r.anchor_left = corner.x
				r.anchor_right = corner.x
				r.anchor_top = corner.y
				r.anchor_bottom = corner.y
				var w := 70.0 if horiz else 5.0
				var h := 5.0 if horiz else 70.0
				var x := 60.0 if corner.x == 0 else -60.0 - w
				var y := 60.0 if corner.y == 0 else -60.0 - h
				r.offset_left = x
				r.offset_right = x + w
				r.offset_top = y
				r.offset_bottom = y + h
				photo_overlay.add_child(r)
		var lab := _lbl("PHOTO MODE   Left click: take picture   Esc: cancel", 20, Color(1, 1, 1))
		lab.anchor_left = 0.5
		lab.anchor_right = 0.5
		lab.anchor_top = 1.0
		lab.anchor_bottom = 1.0
		lab.offset_left = -300
		lab.offset_right = 300
		lab.offset_top = -110
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		photo_overlay.add_child(lab)
	photo_overlay.visible = true
	game_ui.visible = false
	help_panel.visible = false

func _end_photo_mode() -> void:
	photo_mode = false
	if photo_overlay:
		photo_overlay.visible = false
	game_ui.visible = true

func _input(event: InputEvent) -> void:
	if _capture_rebind(event):
		return
	if not photo_mode:
		return
	if event.is_action_pressed("pause"):
		_end_photo_mode()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED   # first click on the web just grabs the mouse
			return
		_snap_photo()
	elif event is InputEventMouseButton or (event is InputEventKey and event.pressed
			and not event.is_action("crouch") and not event.is_action("jump")):
		# walking, looking and crouching work; interacting with the store doesn't while framing a shot
		get_viewport().set_input_as_handled()

func _snap_photo() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var score: float = main.social.photo_score(cam)
	photo_overlay.visible = false
	var id := Game.next_uid()
	var path: String = await main.social.snap_player_view(id)
	Sfx.play("click", -2.0, 1.6)
	_end_photo_mode()
	open_post_composer(path, score)

## Preview the picture, write a caption and post it from the store's account.
func open_post_composer(path: String, score: float) -> void:
	var r := _make_panel("New FinFeed Post", Vector2(600, 700))
	var v: VBoxContainer = r[1]
	var tex: Texture2D = main.social.photo_texture(path)
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(560, 315)
		v.add_child(tr)
	else:
		v.add_child(_lbl("(The picture couldn't be taken here, but you can still post.)", 15, Color(1, 0.8, 0.6)))
	var verdict := "Stunning shot! This will do great." if score >= 7.0 else (
		"Nice photo." if score >= 4.0 else ("It's okay. Get closer to a nice, clean tank for more likes." if score >= 1.5
		else "There's no tank in this shot. Followers want to see your fish!"))
	var sr := StarRow.new(score / 2.0, 18)
	v.add_child(_hbox([_lbl("Photo rating:", 16, Color(0.8, 0.85, 0.9)), sr, _lbl(verdict, 15, Color(0.9, 0.9, 0.7))]))
	v.add_child(_lbl("Caption", 16, Color(0.7, 0.9, 1)))
	var cap := LineEdit.new()
	cap.placeholder_text = "Say something about this photo..."
	cap.max_length = 140
	cap.custom_minimum_size.x = 560
	v.add_child(cap)
	v.add_child(_btn("Suggest a caption", func(): cap.text = main.social.CAPTIONS.pick_random()))
	var post_btn := _btn("Post", func():
		main.social.publish_own(path, cap.text, score)
		feed_tab = "profile"
		close_panel()
		open_finfeed())
	post_btn.add_theme_color_override("font_color", Color(0.6, 1, 0.7))
	v.add_child(_hbox([post_btn, _btn("Retake", func():
		_discard_photo(path)
		start_photo_mode()), _btn("Discard", func():
		_discard_photo(path)
		close_panel())]))
	_open(r[0])

func _discard_photo(path: String) -> void:
	if path != "" and FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	main.social.photo_cache.erase(path)

func _post_card(post: Dictionary, width: float) -> Control:
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.16, 0.24)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(12)
	card.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	var av := PanelContainer.new()
	var avs := StyleBoxFlat.new()
	avs.bg_color = Color(String(post.color))
	avs.set_corner_radius_all(20)
	av.add_theme_stylebox_override("panel", avs)
	av.custom_minimum_size = Vector2(40, 40)
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ini := _lbl(String(post.user).left(1).to_upper(), 20, Color.WHITE)
	ini.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ini.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	av.add_child(ini)
	top.add_child(av)
	var who := VBoxContainer.new()
	if post.get("own", false):
		who.add_child(_lbl("@" + String(post.user), 17, Color(1, 0.951, 0.907)))
	else:
		main.social.account_of_post(post)
		who.add_child(_user_link(String(post.user)))
	who.add_child(_lbl("Day %d, %s" % [int(post.day), Game.fmt_time(float(post.min))], 13, Color(0.6, 0.7, 0.8)))
	top.add_child(who)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	var own: bool = post.get("own", false)
	if own:
		top.add_child(_lbl("YOUR STORE", 13, Color(0.5, 0.9, 1)))
	elif post.get("home", false):
		top.add_child(_lbl("AT HOME", 13, Color(0.6, 0.9, 0.6)))
	else:
		top.add_child(StarRow.new(float(post.stars), 18))
	v.add_child(top)
	var tex: Texture2D = main.social.photo_texture(String(post.photo))
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var pw := width - 24.0
		tr.custom_minimum_size = Vector2(pw, pw * 9.0 / 16.0)
		tr.set_meta("photo", true)
		v.add_child(tr)
	var txt := _lbl(String(post.text), 16, Color(0.9, 0.92, 0.95))
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt.custom_minimum_size.x = width - 30
	v.add_child(txt)
	var like := Button.new()
	like.focus_mode = Control.FOCUS_NONE
	var upd := func():
		like.text = ("Liked  %d" if post.liked else "Like  %d") % int(post.likes)
		like.add_theme_color_override("font_color", Color(1, 0.45, 0.6) if post.liked else Color(0.927, 0.878, 0.835))
	upd.call()
	like.pressed.connect(func():
		main.social.toggle_like(post)
		upd.call())
	if post.get("own", false):
		like.disabled = true
		like.text = "%d likes" % int(post.likes)
	v.add_child(_hbox([like]))
	return card

func _tab_achievements(tab: Control) -> void:
	var got := Game.achievements.size()
	tab.add_child(_lbl("Achievements: %d / %d unlocked" % [got, Data.ACHIEVEMENTS.size()], 20, Color(0.6, 0.9, 1)))
	var sc := _scroll(300)
	tab.add_child(sc[0])
	var v: VBoxContainer = sc[1]
	for a in Data.ACHIEVEMENTS:
		var done := Game.achievements.has(a.id)
		var cur := minf(float(Game.stats.get(a.stat, 0.0)), float(a.goal))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var nm := _lbl(("[DONE] " if done else "") + a.name, 18, Color(0.5, 1, 0.6) if done else Color(1, 1, 1))
		nm.custom_minimum_size.x = 300
		row.add_child(nm)
		var d := _lbl(a.desc, 15, Color(0.8, 0.85, 0.9))
		d.custom_minimum_size.x = 420
		row.add_child(d)
		var pb := ProgressBar.new()
		pb.max_value = float(a.goal)
		pb.value = cur
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(180, 18)
		row.add_child(pb)
		row.add_child(_lbl("%d / %d" % [int(cur), int(a.goal)], 14, Color(0.75, 0.8, 0.85)))
		row.add_child(_lbl("+%s" % Mk.money(a.reward), 14, Color(1, 0.9, 0.5)))
		v.add_child(row)

var _toast: PanelContainer
func _on_achievement(a: Dictionary) -> void:
	Sfx.play("achievement", -2.0)
	if _toast != null and is_instance_valid(_toast):
		_toast.queue_free()
	_toast = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.1, 0.02, 0.95)
	sb.border_color = Color(1, 0.8, 0.25)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(14)
	_toast.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	_toast.add_child(v)
	v.add_child(_lbl("ACHIEVEMENT UNLOCKED", 15, Color(1, 0.8, 0.3)))
	v.add_child(_lbl(a.name, 24, Color(1, 1, 1)))
	v.add_child(_lbl("%s   +%s" % [a.desc, Mk.money(a.reward)], 15, Color(0.9, 0.9, 0.8)))
	_toast.position = Vector2(560, 110)
	_toast.custom_minimum_size.x = 480
	root.add_child(_toast)
	var t := _toast
	var tw := t.create_tween()
	t.modulate.a = 0.0
	tw.tween_property(t, "modulate:a", 1.0, 0.25)
	tw.tween_interval(4.0)
	tw.tween_property(t, "modulate:a", 0.0, 0.6)
	tw.tween_callback(t.queue_free)

func _on_new_post(post: Dictionary) -> void:
	Sfx.play("post", -6.0)
	var stars := int(post.stars)
	Game.emit_signal("notify", "New FinFeed review: %d star%s from @%s - check FinFeed on your phone." % [stars,
		"" if stars == 1 else "s", post.user], Color(1, 0.85, 0.4) if stars >= 4 else Color(1, 0.6, 0.5))

## Paint, trim, floor and murals are applied at once; everything else is placed by hand.
func _tab_decorate(tab: Control) -> void:
	tab.add_child(_lbl("Style score %d / 10.  A nicely decorated store gets better reviews." %
		Game.decor_score(), 17, Color(0.7, 0.9, 1)))
	tab.add_child(_segments(["Paint & floor", "Things to place"], decor_page, func(nm):
		decor_page = nm
		_refresh_computer()))
	var sc := _scroll(300)
	tab.add_child(sc[0])
	var v: VBoxContainer = sc[1]
	v.add_theme_constant_override("separation", 8)
	if decor_page != "Paint & floor":
		_decor_things(v)
		return
	for sec in [["Wall paint", "wall", Data.WALL_PAINTS], ["Trim & stripes", "trim", Data.TRIMS], ["Floor", "floor", Data.FLOORS],
			["Wall mural", "mural", Data.MURALS]]:
		v.add_child(_lbl(sec[0], 20, Color(0.6, 0.9, 1)))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 10)
		flow.add_theme_constant_override("v_separation", 8)
		var kind: String = sec[1]
		var cat: Dictionary = sec[2]
		for id in cat:
			var it: Dictionary = cat[id]
			var col: Color = it.color if it.has("color") else it.a.lerp(it.b, 0.5)
			var swatch := ColorRect.new()
			swatch.color = col
			swatch.custom_minimum_size = Vector2(26, 26)
			swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var current: bool = Game.decor.get(kind, "none") == id
			var price := "owned" if Game.decor_owns(kind, id) else Mk.money(float(it.cost))
			var b := _btn("%s%s  (%s)" % ["> " if current else "", it.name, price], func():
				if Game.set_decor(kind, id):
					Sfx.play("kaching", -8.0)
				_refresh_computer(), current)
			flow.add_child(_hbox([swatch, b], 4))
		v.add_child(flow)

var decor_page := "Paint & floor"
func _decor_things(v: VBoxContainer) -> void:
	v.add_child(_lbl("Pick something, then choose its spot in the store. You buy a design once and can place it as often as you like. Press %s on a placed one to move it." % Game.key_name("move"),
		15, Color(0.75, 0.8, 0.85)))
	v.get_child(-1).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for sec in [["Rugs", "rug"], ["Potted plants", "plant"], ["Benches", "bench"], ["Neon store name", "sign"], ["Neon pictures", "neon"], ["Posters", "poster"]]:
		v.add_child(_lbl(sec[0], 17, Color(0.85, 0.92, 1)))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 10)
		flow.add_theme_constant_override("v_separation", 8)
		var kind: String = sec[1]
		for id in Data.DECOR_KINDS[kind]:
			var it: Dictionary = Data.DECOR_KINDS[kind][id]
			var pic: Control
			if kind == "poster":
				var prev := TextureRect.new()
				prev.texture = PosterArt.texture(id)
				prev.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				prev.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
				prev.custom_minimum_size = Vector2(36, 50)
				pic = prev
			else:
				var sw := ColorRect.new()
				sw.color = it.color
				sw.custom_minimum_size = Vector2(26, 26)
				pic = sw
			pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var n := 0
			for q in Game.decor.items:
				if q.kind == kind and q.id == id:
					n += 1
			var price := "owned" if Game.decor_owns(kind, id) else Mk.money(float(it.cost))
			var b := _btn("%s  (%s%s)" % [it.name, price, ", %d placed" % n if n > 0 else ""], func(): _place_decor(kind, id))
			flow.add_child(_hbox([pic, b], 4))
		v.add_child(flow)

func _place_decor(kind: String, id: String) -> void:
	if Game.decor.items.size() >= Data.MAX_DECOR_ITEMS:
		Game.emit_signal("notify", "That's plenty of decoration - put something away first.", Color(1, 0.8, 0.4))
		return
	var had := Game.decor_owns(kind, id)
	if not Game.buy_decor(kind, id):
		return
	if not had:
		Sfx.play("kaching", -8.0)
	close_panel()
	main.placer.start({"kind": kind, "id": id, "x": 0.0, "y": 1.9 if StoreDecor.on_wall(kind) else 0.0, "z": 0.0, "yaw": 0.0})

func _tab_store(tab: Control) -> void:
	var name_edit := LineEdit.new()
	name_edit.text = Game.store_name
	name_edit.custom_minimum_size.x = 380
	tab.add_child(_hbox([_lbl("Store name:"), name_edit, _btn("Rename", func():
		Game.store_name = name_edit.text.strip_edges().left(32)
		Game.emit_signal("notify", "Store renamed!", Color(0.6, 1, 0.7))
		Game.emit_signal("state_changed"))]))
	var acts := [_btn("Turn the sign to CLOSED" if Game.store_open else "Turn the sign to OPEN", func():
		Game.set_open(not Game.store_open)
		_refresh_computer())]
	if Game.minutes >= Game.NIGHT_MIN and not Game.closing:
		acts.append(_btn("Close up for the night", func():
			Game.close_for_night()
			_refresh_computer()))
	acts.append(_btn("Save game", func(): main.save_now()))
	tab.add_child(_hbox(acts))
	var t: Dictionary = Game.today
	var g := GridContainer.new()
	g.columns = 6
	g.add_theme_constant_override("h_separation", 12)
	for q in [[Mk.money(t.revenue), "sales today"], [str(t.customers), "customers"], [str(t.items_sold), "items sold"], [str(t.fish_sold), "fish sold"],
			[str(t.fish_died), "fish lost"], [str(Game.pending_orders.size()), "deliveries due"]]:
		var card := PanelContainer.new()
		card.custom_minimum_size.x = 190
		card.add_theme_stylebox_override("panel", Retro.box(Color(0.152, 0.0813, 0.107), false, 3, 8.0))
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", -4)
		for w in [_lbl(q[0], 27, Retro.GOLD), _lbl(q[1], 15, Color(0.865, 0.755, 0.659))]:
			w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cv.add_child(w)
		card.add_child(cv)
		g.add_child(card)
	tab.add_child(g)
	tab.add_child(_lbl("Lifetime sales: %s" % Mk.money(float(Game.stats.get("revenue", 0.0))), 16, Color(0.865, 0.755, 0.659)))
	var sc := _scroll(200)
	tab.add_child(sc[0])
	for tk in main.tanks:
		var nd: Array = tk.needs()
		sc[1].add_child(_lbl("%s: %d fish%s" % [tk.spec.name, tk.living_fish().size(), ("  -  " + ", ".join(nd).to_lower()) if not nd.is_empty() else "  -  all good"], 17,
			Color(1, 0.68, 0.5) if not nd.is_empty() else Color(0.8, 0.95, 0.85)))

# ================================================================= tank panel
func open_tank(t) -> void:
	var r := _make_panel(t.spec.name, Vector2(960, 600))
	var v: VBoxContainer = r[1]
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	tank_info = RichTextLabel.new()
	tank_info.bbcode_enabled = true
	tank_info.custom_minimum_size = Vector2(540, 470)
	tank_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(tank_info)
	tank_buttons = VBoxContainer.new()
	tank_buttons.custom_minimum_size.x = 332
	tank_buttons.add_theme_constant_override("separation", 9)
	h.add_child(tank_buttons)
	_open(r[0])
	tank_ref = t
	_refresh_tank(true)

func _bar(v: float, good_high := true) -> String:
	var n := int(clampf(v, 0, 100) / 5.0)
	var col := "#8fdc6e"
	var bad := v if not good_high else 100.0 - v
	if bad > 60:
		col = "#f55"
	elif bad > 35:
		col = "#fc5"
	return "[color=%s]%s[/color][color=#4d2c33]%s[/color]  %d%%" % [col, "█".repeat(n), "█".repeat(20 - n), int(v)]

func _refresh_tank(rebuild_buttons := false) -> void:
	var t = tank_ref
	if t == null or not is_instance_valid(t):
		return
	var td: Dictionary = t.td
	var s := ""
	s += "[b]Water quality[/b]  %s\n" % _bar(t.quality())
	s += "[b]Algae[/b]          %s\n" % _bar(td.algae, false)
	s += "[b]Dirt[/b]           %s\n" % _bar(td.dirt, false)
	s += "[b]Hunger[/b]         %s\n" % _bar(t.avg_hunger(), false)
	if td.medicated > 0:
		s += "[color=#7cf]Medicated, %d hours left[/color]\n" % int(td.medicated)
	if not td.heater:
		s += "[color=#fa6]No heater[/color]\n"
	if t.is_salt() and t.coral_count() > 0 and not int(td.light) in Data.REEF_LIGHTS:
		s += "[color=#f77]Corals will bleach without a reef light[/color]\n"
	s += "\n"
	if tank_more:
		s += "Stocking: %.1f / %d   Water: %s\n" % [t.bioload(), t.spec.cap, "Saltwater" if t.is_salt() else "Freshwater"]
		if td.get("thermo", false):
			s += "Water temperature: %.1f °C%s\n" % [t.water_temp, "  (heating)" if td.heater and t.heater_heating and not Game.power_out else ""]
		s += "Filter tier %d  |  Light: %s  |  Heater: %s  |  Air pump: %s  |  CO2: %s\n" % [td.filter,
			Data.LIGHT_TIERS[clampi(int(td.light), 0, Data.LIGHT_TIERS.size() - 1)].name, "yes" if td.heater else "NO", "yes" if td.air else "no", "yes" if td.co2 else "no"]
		s += "Substrate: %s%s%s\n\n" % [Data.item_name(td.substrate),
			"   [color=#7cf]Medicated (%dh left)[/color]" % int(td.medicated) if td.medicated > 0 else "",
			"   [color=#7f7]Fertilized[/color]" if td.fert > 0 else ""]
		if t.is_salt():
			s = s.trim_suffix("\n")
			s += "Protein skimmer: %s  |  Wavemaker: %s  |  Reef light: %s\n" % ["yes" if td.get("skimmer", false) else "no",
				"yes" if td.get("wave", false) else "no",
				"[color=#7f7]yes[/color]" if int(td.light) in Data.REEF_LIGHTS else "[color=#f77]NO - corals will bleach[/color]"]
			if t.coral_count() > 0:
				var worst := 0.0
				for p in td.plants:
					if Data.PLANTS[p.id].kind == "coral":
						worst = maxf(worst, float(p.get("bleach", 0.0)))
				s += "Corals: %d  |  Health: %s%s%s\n" % [t.coral_count(),
					"[color=#7f7]colorful[/color]" if worst < 25.0 else ("[color=#fd7]fading[/color]" if worst < 60.0 else "[color=#f77]BLEACHING[/color]"),
					"   [color=#7cf]Supplemented[/color]" if td.get("supp", 0.0) > 0.0 else "",
					"   [color=#fc7]Coral-fed[/color]" if td.get("coral_fed", 0.0) > 0.0 else ""]
			s += "\n"
	s += "[b][color=#ffc64d]Fish[/color][/b]\n"
	var groups := {}
	for f in td.fish:
		if not groups.has(f.sp):
			groups[f.sp] = {"n": 0, "hp": 0.0, "sick": 0, "dead": 0}
		if Game.is_fry(f) and not f.dead:
			continue   # babies are listed on the breeding line
		var g: Dictionary = groups[f.sp]
		if f.dead:
			g.dead += 1
		else:
			g.n += 1
			g.hp += f.health
			if f.sick:
				g.sick += 1
	if groups.is_empty():
		s += "  (no fish - carry a fish box here and press E)\n"
	for sp in groups:
		var g: Dictionary = groups[sp]
		var hp: float = g.hp / maxf(g.n, 1)
		s += "  %s x%d   health %d%%" % [Data.FISH[sp].name, g.n, int(hp)]
		if g.sick > 0:
			s += "  [color=#f96]%d sick[/color]" % g.sick
		if g.dead > 0:
			s += "  [color=#f55]%d DEAD[/color]" % g.dead
		s += "   (%s each)\n" % Mk.money(Game.get_price(sp))
		var bt: String = t.breeding_text(sp)
		if bt != "":
			s += "      [color=#ffc8e0]Breeding: %s[/color]\n" % bt
	s += "\n[b][color=#ffc64d]Plants[/color][/b] %d of %d   [b][color=#ffc64d]Decorations[/color][/b] %d of %d\n" % [td.plants.size(),
		t.max_items(), td.decor.size(), t.max_decor()]
	if not tank_more:
		tank_info.text = s
		_tank_buttons(t, td, rebuild_buttons)
		return
	var kinds := {}
	for p in td.plants:
		var k := [p.id, p.get("keep", false)]
		if not kinds.has(k):
			kinds[k] = []
		kinds[k].append(float(p.growth))
	for k in kinds:
		var grown := 0.0
		for g in kinds[k]:
			grown += g * 100.0 / kinds[k].size()
		s += "  %s%s (%d%% grown)%s\n" % [Data.PLANTS[k[0]].name, " x%d" % kinds[k].size() if kinds[k].size() > 1 else "", int(grown),
			"  - display, not for sale" if k[1] else ("  - for sale" if grown >= 60.0 else "")]
	for d in td.decor:
		s += "  %s%s\n" % [Data.DECOR[d.id].name, "  - fish can hide inside" if Data.DECOR[d.id].hide else ""]
	tank_info.text = s
	_tank_buttons(t, td, rebuild_buttons)

var tank_more := false          # the panel's extra details and rarely used buttons

func _tank_buttons(t, td: Dictionary, rebuild: bool) -> void:
	if not rebuild and tank_buttons.get_child_count() > 0:
		return
	_clear(tank_buttons)
	# the three big jobs: do them yourself, or the quick way
	for q in [["Feed", main.start_feeding, t.feed], ["Scrub the glass", main.start_scrub, t.scrub], ["Clean the gravel", main.start_siphon, t.water_change]]:
		var go: Callable = q[1]
		var fast: Callable = q[2]
		var a := _btn(q[0], func(): go.call(t))
		a.custom_minimum_size = Vector2(230, 58)
		a.add_theme_font_size_override("font_size", 27)
		var b := _btn("Quick", func():
			fast.call()
			_after_tank())
		b.name = {"Feed": "Quick feed", "Scrub the glass": "Quick scrub", "Clean the gravel": "Quick water change"}[q[0]]
		b.custom_minimum_size = Vector2(96, 58)
		b.tooltip_text = "Done at once, a bit less thorough" if q[0] != "Clean the gravel" else "Just change the water"
		tank_buttons.add_child(_hbox([a, b], 6))
	var dead := 0
	for f in td.fish:
		dead += int(f.dead)
	if dead > 0:
		var nb := _btn("Net out %d dead fish" % dead, func():
			var n: int = t.remove_dead()
			Game.emit_signal("notify", "Removed %d dead fish." % n, Color(0.8, 0.8, 0.8))
			_after_tank())
		nb.add_theme_color_override("font_color", Color(1, 0.6, 0.5))
		tank_buttons.add_child(nb)
	var med: int = Game.backstock.get("medicine", 0)
	tank_buttons.add_child(_btn("Medicine  (%d left)" % med, func():
		if Game.backstock.get("medicine", 0) <= 0:
			Game.emit_signal("notify", "No Fish Medicine in storage! Order some and put it on the storage rack.",
				Color(1, 0.6, 0.4))
			return
		Game.backstock["medicine"] = int(Game.backstock["medicine"]) - 1
		if Game.backstock["medicine"] <= 0:
			Game.backstock.erase("medicine")
		t.treat()
		main.refresh_storage_vis()
		Game.emit_signal("notify", "Medicine added. Sick fish will recover over the next hours.", Color(0.6, 1, 0.7))
		_after_tank()))
	if int(td.light) > 0:
		tank_buttons.add_child(_btn("Light %s" % ("on" if td.get("lamp_off", false) else "off"), func():
			t.set_lamp(td.get("lamp_off", false))
			_refresh_tank(true)))
	if tank_more:
		if not td.plants.is_empty():
			tank_buttons.add_child(_btn("Sell these plants" if t.plants_kept() else "Keep the plants (not for sale)", func():
				t.keep_plants(not t.plants_kept())
				_after_tank()))
		tank_buttons.add_child(_btn("Take out the last thing added", func():
			var nm: String = t.remove_last_item()
			if nm != "":
				Game.emit_signal("notify", "Moved %s to storage." % nm, Color(0.7, 0.9, 1))
				main.refresh_storage_vis()
			_after_tank()))
		var tip := _lbl("Bring boxes of filters, lights, heaters, gravel, plants or decor here to add them.", 15, Color(0.875, 0.758, 0.656))
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip.custom_minimum_size.x = 320
		tank_buttons.add_child(tip)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tank_buttons.add_child(gap)
	tank_buttons.add_child(_btn("Less" if tank_more else "More...", func():
		tank_more = not tank_more
		_refresh_tank(true)))

func _after_tank() -> void:
	_refresh_tank(true)

# ================================================================= storage
## A shopper asks something: three answers, one of them right.
func open_advice() -> void:
	var jobs = main.jobs
	if jobs.asker == null or jobs.question.is_empty():
		return
	var q: Dictionary = jobs.question
	var r := _make_panel("A customer asks...", Vector2(760, 380))
	r[0].set_meta("advice", true)
	var v: VBoxContainer = r[1]
	v.add_theme_constant_override("separation", 12)
	var t := _lbl("\"%s\"" % q.text, 23, Color(1, 0.95, 0.8))
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 720
	v.add_child(t)
	var picks := []
	for i in range(q.options.size()):
		var o: Dictionary = q.options[i]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(720, 62)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 20)
		b.text = "   %d.  %s" % [i + 1, Data.item_name(o.id)]
		b.icon = item_icon(o.id)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 74 if o.kind == "fish" else 46)
		b.pressed.connect(_give_advice.bind(i, v, picks))
		picks.append(b)
		v.add_child(b)
	_open(r[0])
	r[0].set_meta("picks", picks)

func _give_advice(i: int, v: VBoxContainer, picks: Array) -> void:
	if picks[i].disabled:
		return
	var q: Dictionary = main.jobs.question
	var name_right := ""
	for k in range(picks.size()):
		picks[k].disabled = true
		var good: bool = q.options[k].right
		if good:
			name_right = Data.item_name(q.options[k].id)
		if good or k == i:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.1, 0.42, 0.24) if good else Color(0.5, 0.2, 0.18)
			sb.set_corner_radius_all(6)
			sb.set_content_margin_all(8)
			picks[k].add_theme_stylebox_override("disabled", sb)
			picks[k].add_theme_color_override("font_disabled_color", Color.WHITE)
	var ok: bool = main.jobs.answer(i)
	var why := _lbl(("Good advice! " if ok else "It should have been the %s. " % name_right) + q.why, 18, Color(0.7, 1, 0.75) if ok else Color(1, 0.8, 0.65))
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	why.custom_minimum_size.x = 720
	v.add_child(why)
	var b := _btn("Back to work  [%s]" % Game.key_name("interact"), close_panel)
	b.custom_minimum_size.y = 42
	v.add_child(b)

## Picture of an item for buttons: the printed label, a portrait of the fish, or null.
func item_icon(id: String) -> Texture2D:
	if Data.FISH.has(id):
		return FishArt.portrait(id)
	if not id in ItemArt.TILES:
		return null
	var at := AtlasTexture.new()
	at.atlas = ItemArt.LABELS
	var uv := ItemArt.tile(id)
	at.region = Rect2(uv.position * ItemArt.LABELS.get_size(), uv.size * ItemArt.LABELS.get_size())
	return at

func open_storage() -> void:
	var r := _make_panel("Storage Rack", Vector2(760, 620))
	var v: VBoxContainer = r[1]
	v.add_child(_lbl("Take a box of stored items to stock shelves or use on tanks.", 15, Color(0.75, 0.85, 0.95)))
	var s := _scroll(480)
	v.add_child(s[0])
	var keys := Game.backstock.keys()
	keys.sort()
	if keys.is_empty():
		s[1].add_child(_lbl("Storage is empty.", 17, Color(0.7, 0.7, 0.7)))
	for k in keys:
		var n: int = Game.backstock[k]
		if n <= 0 or not Data.PRODUCTS.has(k):
			continue
		var kk: String = k
		s[1].add_child(_hbox([_fixed(_lbl("%s x%d" % [Data.PRODUCTS[k].name, n]), 420), _btn("Take a box", func():
			var have: int = Game.backstock.get(kk, 0)
			var take := mini(have, int(Data.PRODUCTS[kk].box))
			if take <= 0:
				return
			Game.backstock[kk] = have - take
			if Game.backstock[kk] <= 0:
				Game.backstock.erase(kk)
			close_panel()
			var b = main.spawn_box({"type": "product", "id": kk, "count": take}, main.player.global_position + Vector3(0, 1, 0))
			main.player.pick_up(b)
			main.refresh_storage_vis())]))
	_open(r[0])

# ================================================================= night report
func open_report() -> void:
	report_open = true
	var fin: Dictionary = Game.end_day_finances()
	var t: Dictionary = Game.today
	var r := _make_panel("End of Day %d Report" % Game.day, Vector2(760, 680))
	var v: VBoxContainer = r[1]
	# remove close button: report must be acknowledged
	r[0].get_meta("close").queue_free()
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.custom_minimum_size = Vector2(700, 500)
	rt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var s := "[font_size=27]The store is closed for the night.[/font_size]\n\n"
	s += "[b][color=#ffc64d]Sales[/color][/b]\n"
	s += "  Revenue:            [color=#7f7]%s[/color]\n" % Mk.money(t.revenue)
	s += "  Customers served:   %d\n  Items sold:         %d\n  Fish sold:          %d\n\n" % [t.customers, t.items_sold, t.fish_sold]
	s += "[b][color=#ffc64d]Expenses today[/color][/b]\n"
	s += "  Stock & furniture orders:  [color=#f97]%s[/color]\n" % Mk.money(t.stock_spent)
	s += "  Upgrades & other:          [color=#f97]%s[/color]\n" % Mk.money(t.other_spent)
	s += "  Staff wages:               [color=#f97]%s[/color]\n" % Mk.money(fin.wages)
	s += "  Bills paid today:          [color=#f97]%s[/color]\n" % Mk.money(t.bills_paid)
	if fin.get("loan", 0.0) > 0.0:
		s += "  Loan repayment:            [color=#f97]%s[/color]  (%s left)\n" % [Mk.money(fin.loan), Mk.money(Game.loan)]
	var net: float = t.revenue - t.stock_spent - t.other_spent - fin.wages - t.bills_paid - float(fin.get("loan", 0.0))
	s += "  [b]Net today: %s[/b]\n\n" % ("[color=#7f7]" + Mk.money(net) + "[/color]" if net >= 0 else "[color=#f66]" + Mk.money(net) + "[/color]")
	s += "[b][color=#ffc64d]Utilities used today[/color][/b] (billed every %d days)\n" % Game.BILL_PERIOD
	s += "  Electricity %s   Water %s   Rent %s\n" % [Mk.money(fin.electric), Mk.money(fin.water), Mk.money(fin.rent)]
	if not fin.new_bills.is_empty():
		s += "\n[color=#fc6][b]New bills arrived![/b][/color]\n"
		for b in fin.new_bills:
			s += "  %s: %s, due by day %d\n" % [b.kind, Mk.money(b.amount), int(b.due)]
	var overdue := 0
	for b in Game.unpaid_bills():
		if Game.day >= int(b.due):
			overdue += 1
	if overdue > 0:
		s += "[color=#f66]%d bill(s) due or overdue! Pay them on the computer.[/color]\n" % overdue
	s += "\n[b][color=#ffc64d]Fish care[/color][/b]\n"
	s += "  Fish deaths today: %s\n" % ("[color=#f66]%d[/color]" % t.fish_died if t.fish_died > 0 else "0")
	var problems := 0
	for tk in main.tanks:
		if not tk.needs().is_empty():
			problems += 1
	s += "  Tanks needing attention: %d\n" % problems
	var rep_d: float = Game.reputation - t.rep_start
	s += "\n[b]Reputation:[/b] %d%% (%s%.1f today)\n" % [int(Game.reputation), "+" if rep_d >= 0 else "", rep_d]
	if not t.complaints.is_empty():
		s += "[b]Customer complaints:[/b]\n"
		for k in t.complaints:
			s += "  %s x%d\n" % [k, t.complaints[k]]
	s += "\n[b]Money:[/b] %s     [b]Level:[/b] %d" % [Mk.money(Game.money), Game.level()]
	rt.text = s
	v.add_child(rt)
	var b := _btn("Go home and sleep  (start Day %d, auto-save)" % (Game.day + 1), func():
		report_open = false
		close_panel()
		main.sleep_and_start_next_day())
	b.custom_minimum_size.y = 46
	v.add_child(b)
	_open(r[0])

# ================================================================= save files you keep yourself
var _js_import_cb   # keeps the browser callback alive while the file picker is open

## Saves the game, then downloads it (browser) or asks where to put it (desktop).
func export_save_file() -> void:
	if main != null and game_ui.visible:
		main.save_now()
	var text := SaveFile.export_text()
	if text == "":
		Game.emit_signal("notify", "There's no save to export yet.", Color(1, 0.6, 0.4))
		return
	var fname := SaveFile.file_name()
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(text.to_utf8_buffer(), fname, "application/json")
		Game.emit_signal("notify", "Save file downloaded: %s" % fname, Color(0.6, 1, 0.7))
		return
	var fd := _file_dialog(FileDialog.FILE_MODE_SAVE_FILE)
	fd.current_file = fname
	fd.file_selected.connect(func(path: String):
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			Game.emit_signal("notify", "Couldn't write that file.", Color(1, 0.5, 0.4))
		else:
			f.store_string(text)
			f.close()
			Game.emit_signal("notify", "Save file written: %s" % path.get_file(), Color(0.6, 1, 0.7))
		fd.queue_free())
	fd.popup_centered_ratio(0.6)

## Picks a save file and installs it, then restarts at the main menu so you can press Continue.
func import_save_file() -> void:
	if OS.has_feature("web"):
		_js_import_cb = JavaScriptBridge.create_callback(func(args):
			_finish_import(String(args[0])))
		JavaScriptBridge.get_interface("window").godotSaveImport = _js_import_cb
		JavaScriptBridge.eval("""(function () {
			var i = document.createElement('input');
			i.type = 'file';
			i.accept = '.json,application/json';
			i.onchange = function () {
				var f = i.files[0];
				if (!f) return;
				var r = new FileReader();
				r.onload = function () { window.godotSaveImport(r.result); };
				r.readAsText(f);
			};
			i.click();
		})();""", true)
		return
	var fd := _file_dialog(FileDialog.FILE_MODE_OPEN_FILE)
	fd.file_selected.connect(func(path: String):
		fd.queue_free()
		_finish_import(FileAccess.get_file_as_string(path)))
	fd.popup_centered_ratio(0.6)

func _finish_import(text: String) -> void:
	var err := SaveFile.import_text(text)
	if err != "":
		Game.emit_signal("notify", err, Color(1, 0.5, 0.4))
		_toast_text(err)
		return
	get_tree().paused = false
	Game.load_game()
	Game.emit_signal("notify", "Save loaded!", Color(0.6, 1, 0.7))
	get_tree().reload_current_scene()   # back to the main menu with the loaded save ready to Continue

func _file_dialog(mode: int) -> FileDialog:
	var fd := FileDialog.new()
	fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.file_mode = mode
	fd.filters = PackedStringArray(["*.json ; Aquarium Shop save"])
	fd.use_native_dialog = true
	fd.process_mode = Node.PROCESS_MODE_ALWAYS
	fd.canceled.connect(fd.queue_free)
	add_child(fd)
	return fd

## A short message that also shows on the main menu (where the HUD notifications are hidden).
func _toast_text(text: String) -> void:
	var l := _lbl(text, 20, Color(1, 0.7, 0.5))
	l.anchor_left = 0.5
	l.anchor_right = 0.5
	l.offset_left = -400
	l.offset_right = 400
	l.offset_top = 40
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(l)
	var tw := l.create_tween()
	tw.tween_interval(3.5)
	tw.tween_callback(l.queue_free)

