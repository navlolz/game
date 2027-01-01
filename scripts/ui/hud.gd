extends CanvasLayer
## All 2D UI: HUD, computer, tank care, checkout, storage, report, menus.

var main
var root: Control
var theme_res: Theme
var hud_row: HBoxContainer
var top_label: PanelContainer      # chips: money, the clock, the door sign, and a red one for trouble
var sub_label: PanelContainer
var sign_label: PanelContainer
var warn_label: PanelContainer
var prompt_box: VBoxContainer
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
var tank_info: VBoxContainer
var tank_buttons: VBoxContainer
var tank_t := 0.0
var steps_t := 0.0
var steps_box: PanelContainer
var steps_label: VBoxContainer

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
	l.add_theme_font_size_override("font_size", roundi(size * 0.8))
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
	Fun.juice(b)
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

func _make_panel(title: String, size: Vector2, col := Color(0.12, 0.42, 0.46), icon := "") -> Array:
	var pc := PanelContainer.new()
	pc.custom_minimum_size = size
	for k in ["anchor_left", "anchor_top", "anchor_right", "anchor_bottom"]:
		pc.set(k, 0.5)
	pc.offset_left = -size.x * 0.5
	pc.offset_top = -size.y * 0.5
	pc.offset_right = size.x * 0.5
	pc.offset_bottom = size.y * 0.5
	pc.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pc.grow_vertical = Control.GROW_DIRECTION_BOTH
	Fun.glass(pc, Fun.SMOKE.lerp(Color(col.darkened(0.6), 0.6), 0.3), 32.0)
	var v := _page(pc, title, col, icon, close_panel, 18)
	pc.scale = Vector2.ONE * 0.94
	pc.pivot_offset = size * 0.5
	pc.ready.connect(func():
		pc.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).tween_property(pc, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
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
	var tv := VBoxContainer.new()
	tv.anchor_left = 1.0
	tv.anchor_right = 1.0
	tv.offset_left = -640
	tv.offset_right = -14
	tv.offset_top = 10
	tv.add_theme_constant_override("separation", 6)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_ui.add_child(tv)
	hud_row = _hbox([], 8)
	hud_row.alignment = BoxContainer.ALIGNMENT_END
	hud_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(hud_row)
	sub_label = Fun.chip("", Color(1, 1, 1, 0), Color.WHITE, "sun", 16)
	sign_label = Fun.chip("CLOSED", Fun.RED, Color.WHITE, "", 15)
	top_label = Fun.chip("", Color(1, 1, 1, 0), Color.WHITE, "coin", 21)
	for c in [sub_label, sign_label, top_label]:
		hud_row.add_child(c)
	for c in [sub_label, top_label]:
		Fun.glass(c, HUD_GLASS, 20.0, 7.0)
		for side in ["left", "right"]:
			c.get_theme_stylebox("panel").set("content_margin_" + side, 14.0)
	sign_label.add_theme_stylebox_override("panel", _chip_box(Fun.RED))
	warn_label = Fun.chip("", Fun.RED, Color.WHITE, "bolt", 18)
	warn_label.size_flags_horizontal = Control.SIZE_SHRINK_END
	tv.add_child(warn_label)
	crosshair = _lbl("+", 24)
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.position = Vector2(-6, -16)
	crosshair.anchor_left = 0.5
	crosshair.anchor_top = 0.5
	game_ui.add_child(crosshair)
	prompt_box = VBoxContainer.new()
	prompt_box.anchor_right = 1.0
	prompt_box.anchor_top = 0.62
	prompt_box.anchor_bottom = 0.62
	prompt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_ui.add_child(prompt_box)
	notif_box = VBoxContainer.new()
	notif_box.anchor_left = 1.0
	notif_box.anchor_right = 1.0
	notif_box.offset_left = -520
	notif_box.offset_right = -12
	notif_box.offset_top = 88
	notif_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	notif_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_ui.add_child(notif_box)
	var hint := _hbox([], 6)
	var set_hint := func():
		_clear(hint)
		for q in [["help", "Help   "], ["phone", "Phone"]]:
			hint.add_child(Fun.keycap(Game.key_name(q[0]), 14))
			var w := Fun.small(q[1], Color.WHITE, 20)
			w.add_theme_color_override("font_outline_color", Color(0.1, 0.03, 0.09, 0.9))
			w.add_theme_constant_override("outline_size", 6)
			hint.add_child(w)
	set_hint.call()
	Game.keybinds_changed.connect(set_hint)
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_top = -38
	hint.offset_left = 14
	hint.modulate.a = 0.8
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_ui.add_child(hint)
	help_panel = _build_help()
	help_panel.visible = false
	game_ui.add_child(help_panel)
	# first-day checklist under the money panel (hides itself once everything is done)
	steps_box = PanelContainer.new()
	steps_box.position = Vector2(12, 12)
	steps_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	steps_box.modulate.a = 0.95
	steps_box.add_theme_stylebox_override("panel", Fun.card(Fun.PAPER, 10.0))
	steps_label = VBoxContainer.new()
	steps_label.add_theme_constant_override("separation", 3)
	steps_label.custom_minimum_size = Vector2(270, 0)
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
	# staff may put the starter boxes away before you get to them: then that job is done too
	var left := {}
	var boxes: Array = main.box_root.get_children()
	if main.player.held != null and is_instance_valid(main.player.held):
		boxes.append(main.player.held)
	if main.hand_truck != null:
		boxes.append_array(main.hand_truck.find_children("*", "RigidBody3D", true, false))
	for b in boxes:
		if is_instance_valid(b) and not b.is_queued_for_deletion() and "content" in b:
			left[b.content.get("id", "")] = true
	var help: bool = main.world_ready and not Game.employees.is_empty()
	return [
		["Release the guppies into a tank (box in the back room)", guppies or st.get("fish_sold", 0) > 0 or help and not left.has("guppy")],
		["Plant the Java fern in a tank", st.get("plants_planted", 0) > 0 or help and not left.has("plant_java_fern")],
		["Put the skull in a tank", st.get("decor_placed", 0) > 0 or help and not left.has("decor_skull")],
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
	if _step_done_t > 0.0:
		_step_done_t -= 0.5
	var s := "%d|%s|%s" % [done, next, _step_done if _step_done_t > 0.0 else ""]
	if steps_was != s:
		steps_was = s
		_clear(steps_label)
		steps_label.add_child(_hbox([Fun.head("Next up", 17, Color(0.76, 0.2, 0.34)), Fun.Pips.new(done, steps.size(), Fun.GREEN, 12.0)], 12))
		if _step_done_t > 0.0:
			steps_label.add_child(_hbox([Fun.pic("check", 22), Fun.wrap(Fun.small(_step_done, Color(0.2, 0.5, 0.3), 19), 236)], 6))
		steps_label.add_child(Fun.wrap(Fun.small(next, Fun.INK, 21), 266))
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

[b]Tank care:[/b] look at a tank and press {interact}. Feed fish, scrub algae, change water, give medicine, remove dead fish. Dirty tanks make fish sick, and sick fish die without medicine!

[b]Fish company:[/b] schooling fish need 6 or more of their kind. The bars in the shop show who bullies; plants and hiding places calm them. Some parents guard their young: leave them together and more survive.""",
	"Growing": """[b]Grow:[/b] buy more tanks and shelves (Furniture tab), then carry the box to any spot on the floor: the wheel turns the piece, the arrow keys nudge it, [b]{interact}[/b] puts it down. [b]{move}[/b] moves anything you already have, fish and all. Buy upgrades, licenses, store expansions, and hire staff any time from the Staff tab.

[b]Jobs only you can do:[/b] from day 3 people text you [b]special orders[/b] and bring in [b]broken equipment to repair[/b], every day (take it apart, scrub every part, swap what is broken, switch it on). The repairs start sooner if you already have a cashier, an aquarist and a stocker. From day 5 they ask for [b]aquariums built to order[/b]. All of it is on the [color=#9fe]jobs board[/color] on the right-hand wall of the back room. They come in, pick it up and pay at the till.

[b]Hand truck:[/b] the red platform truck in the back room carries [b]8 boxes in one trip[/b]. {interact} takes the handle, {interact} on a box loads it (hold it down to load everything nearby), {drop} lets go. Then take boxes off it right by the shelf, or press {secondary} at the storage rack to store them all.

Unused stock can be put in the [b]storage rack[/b] (back room). Stockers carry delivery boxes to storage and refill shelves from it, and aquarists use medicine from storage. With empty hands, {interact} / {secondary} on a shelf slot takes one / all of its items out.""",
}
var help_page := "Controls"

func _build_help() -> Control:
	var r := _make_panel("How to run your fish store", Vector2(960, 700), Color(0.14, 0.56, 0.58), "bulb")
	var pc: PanelContainer = r[0]
	r[0].get_meta("close").pressed.disconnect(close_panel)
	r[0].get_meta("close").pressed.connect(func():
		help_panel.visible = false
		if current_panel == null:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
	var v: VBoxContainer = r[1]
	var tabs := VBoxContainer.new()
	v.add_child(tabs)
	var sc := _scroll(300)
	v.add_child(sc[0])
	var page: VBoxContainer = sc[1]
	page.add_theme_constant_override("separation", 10)
	v.add_child(_hbox([Fun.keycap("<", 16), Fun.keycap(">", 16), Fun.small("turn the page", Color(1, 1, 1, 0.85))], 6))
	var fill := func():
		var k := {}
		for a in ["interact", "secondary", "drop", "pack", "move", "crouch", "phone", "help"]:
			k[a] = Game.key_name(a)
		_clear(tabs)
		tabs.add_child(_segments(HELP.keys(), help_page, func(nm):
			help_page = nm
			pc.get_meta("fill").call(), Color(0.14, 0.56, 0.58)))
		_clear(page)
		if help_page == "Controls":
			_help_keys(page, k)
			return
		var n := 0
		for part in String(HELP[help_page]).format(k).split("\n\n"):
			var card := PanelContainer.new()
			card.add_theme_stylebox_override("panel", Fun.card(Fun.PAPER, 12.0))
			var txt := Fun.rich(23)
			txt.text = part.replace("[b]", "[color=#c2364f]").replace("[/b]", "[/color]").replace("[color=#9fe]", "[color=#1c6fc0]")
			card.add_child(_hbox([Fun.pic(HELP_ICONS[help_page][n % HELP_ICONS[help_page].size()], 46), txt], 14))
			page.add_child(card)
			n += 1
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
	var a := _lbl("Aquarium Shop", 62)
	a.add_theme_font_override("font", Retro.HEAD)
	a.add_theme_color_override("font_shadow_color", Color(0, 0.05, 0.1, 0.35))
	a.add_theme_constant_override("shadow_offset_y", 3)
	a.add_theme_constant_override("shadow_outline_size", 12)
	v.add_child(a)
	var b := _lbl("Simulator", 30, Color(1, 1, 1, 0.8))
	b.add_theme_font_override("font", Retro.HEAD)
	v.add_child(b)

## A title screen button: a smooth pill, glassy or blue for the main one.
func _plate(text: String, cb: Callable, _tab := Color.WHITE, main_one := false) -> Button:
	var b := _btn(text, cb)
	b.custom_minimum_size.y = 56 if main_one else 46
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", Retro.HEAD)
	b.add_theme_font_size_override("font_size", 21 if main_one else 17)
	Fun.key(b, Fun.BLUE if main_one else Color(0.86, 0.93, 1.0, 0.24))
	for q in ["normal", "hover", "pressed"]:
		(b.get_theme_stylebox(q) as StyleBoxFlat).set_corner_radius_all(28)
	if not main_one:
		(b.get_theme_stylebox("hover") as StyleBoxFlat).bg_color = Color(0.9, 0.96, 1.0, 0.4)
	return b

const PLATE_TABS := [Color(0.24, 0.47, 0.62), Color(0.82, 0.36, 0.13), Color(0.05, 0.72, 0.74), Color(0.93, 0.66, 0.22)]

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
	var t := _lbl("How tough should business be?", 30)
	t.add_theme_font_override("font", Retro.HEAD)
	v.add_child(t)
	if Game.has_save():
		var w := _lbl("This replaces your saved store as soon as the new one is saved.", 16, Color(1, 0.8, 0.5))
		v.add_child(w)
	for i in range(Data.DIFFICULTY.size()):
		var d: Dictionary = Data.DIFFICULTY[i]
		var b := _plate("%s  -  start with %s" % [d.name, Mk.money(d.money)], func(): _start(false, i), [PLATE_TABS[3], PLATE_TABS[0], PLATE_TABS[2]][i], i == 1)
		b.name = "Diff%d" % i
		v.add_child(b)
		var l := _lbl(d.desc, 16, Color(1, 1, 1, 0.8))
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
	load_scr.color = Color(0.035, 0.05, 0.075)
	load_scr.set_anchors_preset(Control.PRESET_FULL_RECT)
	var l := _lbl("Loading your store..." if load_save else "Setting up your new store...", 28)
	l.add_theme_font_override("font", Retro.HEAD)
	l.set_anchors_preset(Control.PRESET_CENTER)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.grow_vertical = Control.GROW_DIRECTION_BOTH
	load_scr.add_child(l)
	var tip := _lbl("The first start with FSR 2.2 can take a minute or so." if Sfx.upscaler() == 2 else "The first start can take a few seconds.", 18, Color(1, 1, 1, 0.68))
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
	var p := PanelContainer.new()
	Fun.glass(p, HUD_GLASS, 18.0, 10.0)
	for side in ["left", "right"]:
		p.get_theme_stylebox("panel").set("content_margin_" + side, 16.0)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_END
	var l := Fun.small(text, Color.WHITE, 20)
	var w := minf(Retro.mono().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 6.0, 420.0)
	Fun.wrap(l, w)
	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(9, 9)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.add_theme_stylebox_override("panel", Fun.flat(col, 5, 0.0))
	p.add_child(_hbox([dot, l], 11))
	p.set_meta("t", 6.0)
	notif_box.add_child(p)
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
	Thumbs.warm()
	var cash := Mk.money(Game.money)
	if top_label.get_meta("label").text != cash:
		top_label.get_meta("label").text = cash
		Fun.pop(top_label)
	var unpaid := Game.unpaid_bills().size()
	var warn := ""
	if Game.power_out:
		warn += "  POWER OUT!"
	if Game.water_off:
		warn += "  WATER OFF!"
	if Game.locked_out:
		warn += "  LOCKED OUT!"
	sub_label.get_meta("label").text = "Day %d   %s" % [Game.day, Game.fmt_time(Game.minutes)]
	var late := Game.minutes > 1080.0
	if late != _was_late:
		_was_late = late
		sub_label.get_child(0).get_child(0).texture = Fun.pix("moon" if late else "sun")
		sub_label.get_child(0).get_child(0).self_modulate = Fun.COL["moon" if late else "sun"]
	if sign_label.get_meta("label").text != status:
		sign_label.get_meta("label").text = status
		sign_label.add_theme_stylebox_override("panel", _chip_box(Fun.GREEN if status == "OPEN" else (Fun.ORANGE if status == "CLOSING" else Fun.RED)))
		Fun.pop(sign_label)
	if unpaid > 0:
		warn = "%d bill%s due%s" % [unpaid, "" if unpaid == 1 else "s", warn]
	warn_label.get_meta("label").text = warn.strip_edges()
	warn_label.visible = warn != ""
	if main.player and current_panel == null:
		_show_prompt(Game.localize_keys(main.player.prompt_text()))
	else:
		_show_prompt("")
	crosshair.visible = current_panel == null
	var comp: bool = current_panel is Retro.Desk
	hud_row.get_parent().visible = not comp
	notif_box.offset_top = 330.0 if main.register != null and main.register.player_busy else 10.0 if comp else (104.0 if warn_label.visible else 60.0)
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
	var r := _make_panel("Paused", Vector2(520, 440), Color(0.12, 0.42, 0.46), "coin")
	var v: VBoxContainer = r[1]
	var go := Fun.with_icon(Fun.key(_btn("Back to the store", close_panel), Fun.BLUE), "door", 30)
	go.custom_minimum_size.y = 58
	v.add_child(go)
	if not OS.has_feature("web"):
		var quit := Fun.with_icon(Fun.key(_btn("Save and quit", save_and_quit), Fun.GREEN), "save", 30)
		quit.custom_minimum_size.y = 58
		v.add_child(quit)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Fun.card())
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 4)
	card.add_child(cv)
	v.add_child(card)
	for row in [["Music", "music", Sfx.music_volume, 0.0, 1.0], ["Sound", "megaphone", Sfx.sfx_volume, 0.0, 1.0], ["Mouse speed", "gear", Sfx.mouse_sens, 0.1, 3.0]]:
		var sl := HSlider.new()
		sl.min_value = row[3]
		sl.max_value = row[4]
		sl.step = 0.05
		sl.value = row[2]
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var kind: String = row[0]
		var num := Fun.small("%d%%" % roundi(sl.value * 100), Fun.INK)
		num.custom_minimum_size.x = 52
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sl.value_changed.connect(func(val):
			num.text = "%d%%" % roundi(val * 100)
			if kind == "Music":
				Sfx.set_volumes(val, Sfx.sfx_volume)
			elif kind == "Sound":
				Sfx.set_volumes(Sfx.music_volume, val)
				Sfx.play("click", -6.0)
			else:
				Sfx.set_mouse_sens(val))
		var l := Fun.head(kind, 18)
		l.custom_minimum_size.x = 120
		cv.add_child(_hbox([Fun.pic(row[1], 32), l, sl, num]))
	var rows := [[_btn("Graphics", _open_graphics), _btn("Controls", _open_keybinds)],
			[_btn("Save game", func(): main.save_now()), _btn("Help", func():
				close_panel()
				help_panel.visible = true)],
			[_btn("Export save", export_save_file), _btn("Import save", import_save_file)]]
	rows.append([_btn("Save and go to the main menu", save_and_quit_to_menu)])
	const Q := Color(1, 1, 1, 0.16)
	var looks := [["photo", Q], ["gear", Q], ["save", Q], ["bulb", Q], ["box", Q], ["box", Q], ["house", Q]]
	var n := 0
	for pair in rows:
		for b in pair:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			Fun.with_icon(Fun.key(b, looks[n][1]), looks[n][0])
			n += 1
		v.add_child(_hbox(pair))
	var tip := Fun.small("Closing the window saves too.", Color(1, 1, 1, 0.75))
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tip)
	_open(r[0])
	get_tree().paused = true

func save_and_quit() -> void:
	main.save_now()
	get_tree().quit()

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
	var r := _make_panel("Controls / Keybinds", Vector2(560, 700), Fun.TEAL, "gear")
	var v: VBoxContainer = r[1]
	v.add_child(_lbl("Click a key, then press the new key (Esc cancels). A key already in use swaps over.", 14, Color(1, 1, 1, 0.68)))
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
		Fun.key(b, Fun.PAPER, Fun.INK)
		b.add_theme_font_override("font", Retro.HEAD)
		list.add_child(_hbox([l, b]))
	var fixed := _lbl("Fixed: Esc = menu, mouse = look / click to interact, ` = dev console", 13, Color(1, 1, 1, 0.68))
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
	var r := _make_panel("Graphics Settings", Vector2(600, 680), Fun.TEAL, "camera")
	var v: VBoxContainer = r[1]
	v.add_child(_lbl("Lower settings run faster on weaker computers.", 15, Color(1, 1, 1, 0.68)))
	var presets: Array = []
	for pn in ["Low", "Medium", "High"]:
		presets.append(_btn(pn, func():
			Sfx.set_gfx_preset(pn)
			close_panel()
			_open_graphics()))
	var pl := _lbl("Quality preset")
	pl.custom_minimum_size.x = 230
	v.add_child(_hbox([pl] + presets))
	var row := func(label: String, ctl: Control) -> void:
		var l := _lbl(label)
		l.custom_minimum_size.x = 230
		v.add_child(_hbox([l, ctl]))
	for item in [["Shadows", "shadows"], ["Glow / bloom", "glow"], ["All ceiling lights", "lights"], ["Ray-traced tanks", "raytrace"], ["Detailed surfaces", "textures"]]:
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
		if Sfx.can_smooth():
			for item in [["Extra smooth edges (SMAA)", "smaa"]]:
				var cb := CheckButton.new()
				cb.button_pressed = bool(Sfx.gfx[item[1]])
				var key: String = item[1]
				cb.toggled.connect(func(on): Sfx.set_gfx(key, on))
				row.call(item[0], cb)
		if Sfx.can_smooth():
			var pick := OptionButton.new()
			for i in range(Sfx.FSR_STEPS.size()):
				pick.add_item(Sfx.FSR_STEPS[i][0])
				pick.set_item_disabled(i, Sfx.FSR_STEPS[i][1] == 2 and not Sfx.can_fsr2())
			pick.item_selected.connect(Sfx.set_fsr)
			row.call("Upscaling (AMD FSR)", pick)
			var says := _lbl("", 14, Color(1, 1, 1, 0.68))
			v.add_child(says)
			var tell := func():
				says.text = Sfx.fsr_note()
				if not pick.get_popup().visible:
					pick.selected = Sfx.fsr_step()
			tell.call()
			Sfx.graphics_changed.connect(tell)
			says.tree_exiting.connect(func(): Sfx.graphics_changed.disconnect(tell))
		if Sfx.can_hdr():
			var cb := CheckButton.new()
			cb.button_pressed = bool(Sfx.gfx.hdr_out)
			var word := _lbl("", 14, Color(1, 1, 1, 0.68))
			word.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row.call("HDR", cb)
			v.add_child(word)
			# plain white next to the brightest the screen can do: if the right half isn't brighter, it isn't HDR
			var strip := HBoxContainer.new()
			strip.add_theme_constant_override("separation", 0)
			var bright: ColorRect
			for t in ["White", "HDR white"]:
				bright = ColorRect.new()
				bright.custom_minimum_size = Vector2(0, 40)
				bright.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				strip.add_child(bright)
				var l := _lbl(t, 14, Color(0.1, 0.12, 0.16))
				l.set_anchors_preset(Control.PRESET_FULL_RECT)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				bright.add_child(l)
			v.add_child(strip)
			var show := func():
				word.text = Sfx.hdr_note()
				strip.visible = Sfx.hdr_on
				var k := minf(Sfx.hdr_room(), 8.0)
				bright.color = Color(k, k, k).linear_to_srgb()
			show.call()
			cb.toggled.connect(func(on):
				Sfx.set_gfx("hdr_out", on)
				show.call())
			var look := Timer.new()            # Windows can switch HDR while this is open
			look.wait_time = 0.5
			look.autostart = true
			look.timeout.connect(show)
			strip.add_child(look)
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
		l.custom_minimum_size.x = 230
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
	fl.custom_minimum_size.x = 230
	v.add_child(_hbox([fl, fv, fvl]))
	v.add_child(_lbl("FPS: %d" % Engine.get_frames_per_second(), 14, Color(1, 1, 1, 0.68)))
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
	["Upgrades", "Licenses, upgrades and expansions", Color(0.24, 0.47, 0.62)],
	["Staff", "Hire and manage employees", Color(0.78, 0.5, 0.2)],
	["Bills", "Pay the lights and water", Color(0.75, 0.3, 0.3)],
	["Decorate", "Walls, floors and posters", Color(0.72, 0.45, 0.28)],
	["FinFeed", "Reviews and your posts", Color(0.2, 0.62, 0.75)],
	["Achievements", "Your milestones", Color(0.72, 0.62, 0.2)],
	["Store", "Store name and stats", Color(0.4, 0.45, 0.55)],
]
var comp_app := ""
var comp_body: VBoxContainer
var shop_section := "Live Fish"
var shop_search := ""
var shop_list: HFlowContainer
var upg_section := "Licenses"

var comp_screen: Control        # inside the monitor's tube
var comp_bar_left: HBoxContainer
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
	comp_wall = DeskTank.new()
	comp_wall.size = TUBE
	comp_screen.add_child(comp_wall)
	comp_screen.add_child(Fun.look_again())
	comp_body = VBoxContainer.new()
	comp_body.position = Vector2(12, 12)
	comp_body.size = TUBE - Vector2(24, 82)
	comp_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	comp_body.add_theme_constant_override("separation", 0)
	comp_screen.add_child(comp_body)
	# the strip along the bottom: always there, whatever program is open
	var strip := PanelContainer.new()
	Fun.glass(strip, Color(0.09, 0.11, 0.15, 0.42), 26.0, 7.0)
	strip.position = Vector2(12, TUBE.y - 62)
	strip.size = Vector2(TUBE.x - 24, 52)
	comp_screen.add_child(strip)
	var home := Fun.with_icon(Fun.key(_btn("Desktop", func(): comp_open("")), Color(1, 1, 1, 0.2), Color.WHITE, 2.0), "house", 20)
	comp_bar_left = HBoxContainer.new()
	comp_bar_left.add_theme_constant_override("separation", 8)
	comp_bar_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	comp_cash = Fun.chip("", Color(1, 1, 1, 0.92), Fun.INK, "coin", 17)
	strip.add_child(_hbox([home, comp_bar_left, comp_cash, Fun.key(_btn("Shut down", close_panel), Color(1, 1, 1, 0.2), Color.WHITE, 2.0)], 14))
	comp_app = app
	comp_bar_was = ""
	_open(desk)
	# the tube warms up
	comp_screen.modulate = Color(1, 1, 1, 0)
	comp_screen.create_tween().tween_property(comp_screen, "modulate", Color.WHITE, 0.28).set_ease(Tween.EASE_OUT)
	var cb := func(): _refresh_computer()
	Game.state_changed.connect(cb)
	desk.set_meta("on_close", func(): Game.state_changed.disconnect(cb))
	_refresh_computer()

func _comp_status() -> void:
	var cash := Mk.money(Game.money)
	if comp_cash.get_meta("label").text != cash:
		comp_cash.get_meta("label").text = cash
		Fun.pop(comp_cash)
	var s := "%d|%s|%d|%d" % [Game.day, Game.fmt_time(Game.minutes), Game.level(), int(Game.reputation)]
	if s == comp_bar_was:
		return
	comp_bar_was = s
	_clear(comp_bar_left)
	var night := Game.minutes > 1080.0 or Game.minutes < 400.0
	comp_bar_left.add_child(Fun.chip("Day %d   %s" % [Game.day, Game.fmt_time(Game.minutes)], Color(1, 1, 1, 0.0), Color.WHITE, "moon" if night else "sun", 15))
	comp_bar_left.add_child(Fun.chip("Level %d" % Game.level(), Color(1, 1, 1, 0.0), Color.WHITE, "star", 15))
	comp_bar_left.add_child(Fun.chip("Reputation %d%%" % int(Game.reputation), Color(1, 1, 1, 0.0), Color.WHITE, "heart", 17))

var comp_cash: PanelContainer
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
	# the same page again after a click: stay where you had scrolled to
	var place := []
	if comp_drawn == comp_app + comp_page():
		for sc in comp_body.find_children("*", "ScrollContainer", true, false):
			place.append(sc.scroll_vertical)
	comp_drawn = comp_app + comp_page()
	_clear(comp_body)
	if comp_app == "":
		_computer_desktop()
		return
	# every program is one window over the whole screen, in its own colour
	var col: Color = Fun.APP[comp_app]
	var win := PanelContainer.new()
	win.size_flags_vertical = Control.SIZE_EXPAND_FILL
	Fun.glass(win, Fun.SMOKE.lerp(Color(col.darkened(0.62), 0.6), 0.35), 24.0)
	comp_body.add_child(win)
	var tab := _page(win, comp_app, col, APP_ICON[comp_app], func(): comp_open(""), 16)
	match comp_app:
		"Shop":
			_shop_app(tab)
		"Prices":
			_tab_prices(tab)
		"Upgrades":
			tab.add_child(_segments(["Licenses", "Upgrades", "Expansion"], upg_section, func(nm):
				upg_section = nm
				_refresh_computer(), col))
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
	if not place.is_empty():
		var now := comp_body.find_children("*", "ScrollContainer", true, false)
		await get_tree().process_frame
		for i in range(mini(place.size(), now.size())):
			if is_instance_valid(now[i]):
				now[i].scroll_vertical = place[i]

## A row of big buttons to pick one of a few things; the one you're on is pushed in.
func _segments(names: Array, on: String, pick: Callable, col := Color(0.12, 0.42, 0.46)) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for nm in names:
		var b := _btn(nm, func(): pick.call(nm))
		if nm == on:
			Fun.key(b, Fun.PAPER, Fun.INK)
		else:
			Fun.key(b, Color(1, 1, 1, 0.14), Color.WHITE)
		if Fun.WORDS.has(nm):
			Fun.with_icon(b, Fun.WORDS[nm], 28)
		b.add_theme_font_override("font", Retro.HEAD)
		b.add_theme_font_size_override("font_size", 18)
		b.custom_minimum_size = Vector2(118, 46)
		row.add_child(b)
	return row

func _computer_desktop() -> void:
	var pad := MarginContainer.new()
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE         # the fish behind want to be fed
	pad.add_theme_constant_override("margin_top", 40)
	comp_body.add_child(pad)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(v)
	var nm := Fun.head(Game.store_name, 42, Color.WHITE)
	nm.add_theme_color_override("font_shadow_color", Color(0, 0.05, 0.12, 0.35))
	nm.add_theme_constant_override("shadow_offset_y", 2)
	nm.add_theme_constant_override("shadow_outline_size", 8)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nm)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", 34)
	grid.add_theme_constant_override("v_separation", 22)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(grid)
	for a in APPS:
		var app: String = a[0]
		var b := _btn("", func(): comp_open(app))
		b.custom_minimum_size = Vector2(150, 158)
		b.tooltip_text = a[1]
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		var tile := Fun.badge(APP_ICON[app], Fun.APP[app], 104)
		tile.position = Vector2(23, 6)
		tile.size = Vector2(104, 104)
		b.add_child(tile)
		var t := Fun.head(app, 16, Color.WHITE)
		t.add_theme_color_override("font_shadow_color", Color(0, 0.05, 0.12, 0.5))
		t.add_theme_constant_override("shadow_offset_y", 1)
		t.add_theme_constant_override("shadow_outline_size", 5)
		t.position = Vector2(-10, 118)
		t.size = Vector2(170, 30)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(t)
		# a red tag only when something is waiting
		var n: int = _bills_due() if app == "Bills" else (cart.size() if app == "Shop" else 0)
		if n > 0:
			var tag := Fun.chip("%d due" % n if app == "Bills" else "%d in cart" % n, Fun.RED, Color.WHITE, "", 16)
			tag.position = Vector2(78, -6)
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
	h.add_theme_constant_override("separation", 16)
	tab.add_child(h)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 9)
	h.add_child(side)
	var here := _department(shop_section)
	for d in DEPARTMENTS:
		var dn: String = d
		var b := _btn("", func():
			shop_section = DEPARTMENTS[dn][0]
			shop_search = ""
			_refresh_computer())
		b.custom_minimum_size = Vector2(126, 104)
		Fun.key(b, Fun.PAPER if dn == here else Color(1, 1, 1, 0.12))
		var ic := Fun.badge(Fun.WORDS[dn], Fun.DEPT[dn], 50)
		ic.position = Vector2(38, 12)
		b.add_child(ic)
		var l := Fun.head(dn, 15, Fun.INK if dn == here else Color.WHITE)
		l.position = Vector2(0, 69)
		l.size.x = 126
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(l)
		side.add_child(b)
	# middle: shelves, search and the goods
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 12)
	h.add_child(mid)
	var search := LineEdit.new()
	search.placeholder_text = "Search..."
	search.text = shop_search
	search.custom_minimum_size = Vector2(130, 44)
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
			_refresh_computer(), Fun.DEPT[here])
		for b in seg.get_children():
			b.custom_minimum_size.x = 100
			b.add_theme_font_size_override("font_size", 17)
		top.add_child(seg)
	top.add_child(search)
	mid.add_child(top)
	var ls := _scroll(300)
	mid.add_child(ls[0])
	ls[1].queue_free()
	ls[0].remove_child(ls[1])
	shop_list = HFlowContainer.new()
	shop_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_list.add_theme_constant_override("h_separation", 12)
	shop_list.add_theme_constant_override("v_separation", 12)
	ls[0].add_child(shop_list)
	_fill_shop_list()
	# the order: a till roll that grows with every click
	var cp := PanelContainer.new()
	cp.custom_minimum_size.x = 306
	cp.add_theme_stylebox_override("panel", Fun.card(Fun.PAPER, 14.0))
	h.add_child(cp)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	cp.add_child(right)
	right.add_child(_hbox([Fun.pic("truck", 36), Fun.head("Your order", 23)], 8))
	low_btn = Fun.with_icon(Fun.key(_btn("", _add_low), Fun.BLUE), "box", 24)
	low_btn.name = "ReorderLow"
	low_btn.custom_minimum_size.y = 46
	low_btn.tooltip_text = "Puts one box of everything that is running out in your order. Take out what you don't want, then place it."
	right.add_child(low_btn)
	var cs := _scroll(200)
	right.add_child(cs[0])
	cart_box = cs[1]
	cart_total = Fun.head("", 25)
	right.add_child(cart_total)
	var po := Fun.key(_btn("Place order", _place_order), Fun.GREEN)
	cart_btn = po
	Fun.with_icon(po, "check", 28)
	po.add_theme_font_override("font", Retro.HEAD)
	po.custom_minimum_size.y = 58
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
		shop_list.add_child(Fun.head("Nothing found.", 20, Color.WHITE))
	# what you can order comes first; the rest stays folded away until you ask for it
	var need := func(e) -> String:
		return (Data.PRODUCTS if e[0] == "product" else (Data.FISH if e[0] == "fish" else Data.FIXTURES))[e[1]].lic
	var open := entries.filter(func(e): return Game.is_unlocked(need.call(e)))
	var shut := entries.filter(func(e): return not Game.is_unlocked(need.call(e)))
	for e in open + (shut if shop_locked else []):
		shop_list.add_child(_shop_card(e[0], e[1], need.call(e)))
	if not shut.is_empty():
		var more := Fun.with_icon(Fun.key(_btn("Hide what needs a license" if shop_locked else "%d more with a license..." % shut.size(), func():
			shop_locked = not shop_locked
			_fill_shop_list()), Color(1, 1, 1, 0.16)), "lock", 20)
		shop_list.add_child(more)

func _cart_add(type: String, id: String) -> void:
	for c in cart:
		if c.type == type and c.id == id:
			c.count += 1
			_refresh_cart()
			return
	cart.append({"type": type, "id": id, "count": 1})
	_refresh_cart()

var low_btn: Button

## What is running out and not in the order yet.
func _low_left() -> Array:
	return main.low_stock().filter(func(l): return not cart.any(func(c): return c.type == l.type and c.id == l.id))

## One click for the everyday order: the emptiest first, as far as the money goes.
func _add_low() -> void:
	var skipped := 0
	for l in _low_left():
		if Game.can_afford(Game.order_cost(cart + [{"type": l.type, "id": l.id, "count": 1}])):
			cart.append({"type": l.type, "id": l.id, "count": 1})
		else:
			skipped += 1
	if skipped > 0:
		Game.emit_signal("notify", "Not enough money for %d more thing%s that %s running low." % [skipped, "" if skipped == 1 else "s", "is" if skipped == 1 else "are"], Color(1, 0.8, 0.45))
	_refresh_cart()

func _refresh_cart() -> void:
	if cart_box == null or not is_instance_valid(cart_box):
		return
	_clear(cart_box)
	for c in cart:
		var cc: Dictionary = c
		var minus := Fun.key(_btn("-", func():
			cc.count -= 1
			if cc.count <= 0:
				cart.erase(cc)
			_refresh_cart()), Fun.RED, Color.WHITE, 1.0)
		var plus := Fun.key(_btn("+", func():
			cc.count += 1
			_refresh_cart()), Fun.GREEN, Color.WHITE, 1.0)
		for b in [minus, plus]:
			b.custom_minimum_size = Vector2(32, 32)
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var nm := Fun.cut(Fun.small(Data.item_name(c.id), Fun.INK, 19))
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var num := Fun.head(str(c.count), 19)
		num.custom_minimum_size.x = 26
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cart_box.add_child(_hbox([Thumbs.rect(c.id, Vector2(44, 34)), nm, minus, num, plus], 5))
	if cart.is_empty():
		var hint := Fun.wrap(Fun.small("Click Add on anything you need. The truck brings it all at once."), 200)
		cart_box.add_child(hint)
	if is_instance_valid(low_btn):
		var n := _low_left().size()
		low_btn.disabled = n == 0
		low_btn.text = "Reorder what's low (%d)" % n if n > 0 else ("Nothing is running low" if main.low_stock().is_empty() else "All in your order")
	var total := Game.order_cost(cart)
	cart_total.text = "Total  %s" % Mk.money(total)
	cart_total.add_theme_color_override("font_color", Fun.INK if Game.can_afford(total) else Fun.RED)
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
	var ids := []
	if price_cat == "Fish":
		for k in Data.FISH:
			if Game.is_unlocked(Data.FISH[k].lic):
				ids.append(k)
	else:
		for k in Data.PRODUCTS:
			if Data.PRODUCTS[k].cat == price_cat and Game.is_unlocked(Data.PRODUCTS[k].lic):
				ids.append(k)
	var top := _hbox([_segments(groups.keys(), here, func(nm): pick.call(groups[nm][0]), Fun.APP.Prices)])
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	for q in [["All -10%", Fun.BLUE, 0.9], ["All fair", Fun.GREEN, 0.0], ["All +10%", Fun.ORANGE, 1.1]]:
		var k: float = q[2]
		top.add_child(Fun.key(_btn(q[0], func():
			for i in ids:
				Game.set_price(i, Game.get_price(i) * k if k > 0.0 else Data.market_price(i))
			_refresh_computer()), q[1]))
	tab.add_child(top)
	if groups[here].size() > 1:
		tab.add_child(_segments(groups[here], price_cat, pick, Fun.APP.Prices))
	var s := _scroll(300)
	tab.add_child(s[0])
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 12)
	s[1].add_child(g)
	for id in ids:
		g.add_child(_price_card(id))

func _tab_upgrades(tab: Control) -> void:
	var s := _scroll(300)
	tab.add_child(s[0])
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 12)
	s[1].add_child(g)
	var rows := []          # [order, card]
	if upg_section == "Licenses":
		for id in Data.LICENSES:
			var l: Dictionary = Data.LICENSES[id]
			if id == "":
				continue
			var iid: String = id
			rows.append(_offer(l.name, l.desc, l.level, l.cost, Game.licenses.has(id), "Owned", func(): Game.buy_license(iid), id))
	else:
		for id in Data.UPGRADES:
			var u: Dictionary = Data.UPGRADES[id]
			var lvl := Game.upgrade_level(id)
			var iid: String = id
			rows.append(_offer(u.name, u.desc, u.level, Game.upgrade_cost(id), lvl >= u.max, "Have it", func(): Game.buy_upgrade(iid), id, lvl, u.max))
	for group in range(3):       # can have it now, higher level first, already owned
		for q in rows:
			if q[0] == group:
				g.add_child(q[1])

func _offer(nm: String, desc: String, level: int, cost: float, have: bool, have_text: String, buy: Callable, id := "", lvl := 0, of := 1) -> Array:
	var low := Game.level() < level
	var card := PanelContainer.new()
	card.custom_minimum_size.x = 606
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", Fun.card(Color(0.84, 0.93, 0.8) if have else (Fun.PAPER2.darkened(0.08) if low else Fun.PAPER)))
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 0)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_child(Fun.head(nm, 20))
	if of > 1:
		info.add_child(Fun.Pips.new(lvl, of, Fun.ORANGE))
	info.add_child(Fun.wrap(Fun.small(desc, Fun.SOFT, 19)))
	var look: Array = OFFER_LOOK.get(id, ["house", Fun.TEAL])
	var bad := Fun.badge(look[0], look[1] if not low else Fun.GREY, 72)
	var right: Control
	if have:
		right = Fun.chip(have_text, Fun.GREEN, Color.WHITE, "check")
	elif low:
		right = Fun.chip("Level %d" % level, Fun.GREY, Color.WHITE, "lock")
	else:
		right = Fun.key(_btn("Buy  " + Mk.money(cost), buy, not Game.can_afford(cost)), Fun.GREEN)
		right.add_theme_font_override("font", Retro.HEAD)
		right.add_theme_font_size_override("font_size", 18)
		right.custom_minimum_size.y = 46
	right.custom_minimum_size.x = 128
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.add_child(_hbox([bad, info, right], 14))
	return [2 if have else (1 if low else 0), card]

func _tab_expansion(tab: Control) -> void:
	tab.add_theme_constant_override("separation", 12)
	var names := []
	for e in Data.EXPANSIONS:
		names.append(String(e.name).get_slice(": ", 1))
	tab.add_child(Fun.FloorPlan.new(Game.expansion, names))
	for i in range(Data.EXPANSIONS.size()):
		var e: Dictionary = Data.EXPANSIONS[i]
		var q := _offer(names[i], "Eight more metres of shop floor. Rent goes up to %s a day." % Mk.money(Game.rent_for(i + 1)), e.level, e.cost,
			i < Game.expansion, "Built", func(): Game.buy_expansion(), "", 0, 1)
		if i > Game.expansion:           # one after the other
			for b in q[1].find_children("*", "Button", true, false):
				b.disabled = true
				b.text = "Later"
		tab.add_child(q[1])
	tab.add_child(Fun.small("Power and wages also cost more in a bigger store.", Color(1, 0.95, 0.9)))

func _tab_staff(tab: Control) -> void:
	staff_page = StaffPage.new()
	tab.add_child(staff_page)

var staff_page: StaffPage

func _tab_bills(tab: Control) -> void:
	tab.add_theme_constant_override("separation", 12)
	var un := Game.unpaid_bills()
	if un.is_empty():
		var ok := PanelContainer.new()
		ok.add_theme_stylebox_override("panel", Fun.card(Color(0.84, 0.95, 0.8)))
		ok.add_child(_hbox([Fun.pic("happy", 54), Fun.head("Everything is paid. Nice!", 25, Color(0.13, 0.42, 0.24))], 16))
		tab.add_child(ok)
	for b in un:
		var bb: Dictionary = b
		var late: bool = Game.day > int(b.due)
		tab.add_child(_bill_card(b.kind, "LATE! It was due on day %d." % int(b.due) if late else "Due by day %d" % int(b.due), Mk.money(b.amount),
			_btn("Pay", func(): Game.pay_bill(bb), not Game.can_afford(b.amount)), late))
	# what is running up, as three meters
	var days := Game.BILL_PERIOD - Game.day % Game.BILL_PERIOD
	tab.add_child(Fun.head("Running up for the next bill   (%s)" % ("tonight" if days == Game.BILL_PERIOD else "in %d day%s" % [days, "" if days == 1 else "s"]), 20, Color.WHITE))
	var top := 1.0
	for k in Game.accrued:
		top = maxf(top, float(Game.accrued[k]) * 1.25)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	for k in Game.accrued:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", Fun.card())
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(Fun.head("%s  %s" % [k, Mk.money(Game.accrued[k])], 19))
		v.add_child(Fun.Gauge.new(float(Game.accrued[k]) / top, BILL_COL[k], 260, 22))
		card.add_child(_hbox([Fun.badge(Fun.WORDS[k], BILL_COL[k], 58), v], 12))
		row.add_child(card)
	tab.add_child(row)
	tab.add_child(Fun.wrap(Fun.small("Bills come every %d days, with %d days to pay. Late ones cost extra, and in the end they cut your power or lock the store." % [Game.BILL_PERIOD, Game.BILL_PERIOD],
		Color(1, 1, 1, 0.75))))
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
	card.add_theme_stylebox_override("panel", Fun.card(Color(1.0, 0.82, 0.78) if late else Fun.PAPER))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Fun.head(nm, 22))
	v.add_child(Fun.small(info, Fun.RED if late else Fun.SOFT))
	Fun.key(b, Fun.GREEN if nm != "Bank loan" else Fun.BLUE)
	b.custom_minimum_size = Vector2(130, 46)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.add_child(_hbox([Fun.badge(Fun.WORDS.get(nm, "bank"), BILL_COL.get(nm, Fun.BLUE), 58), v, Fun.head(amount, 24), b], 18))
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
var feed_min_h := 270.0
## The phone (P). start_app opens straight into an app, e.g. "finfeed" or "messages".
func open_phone(start_app := "") -> void:
	var ph := Control.new()
	ph.set_script(PhoneScript)
	ph.set_meta("phone", true)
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
	var r := _make_panel("FinFeed", Vector2(600, 860), Fun.APP.FinFeed, "camera")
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
	var paint_tabs := [Callable()]
	var show_tab := func(which: String) -> void:
		feed_tab = which
		if paint_tabs[0].is_valid():
			paint_tabs[0].call(which)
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
	if not narrow:
		var looks := [[b_feed, "camera", "feed"], [b_me, "house", "profile"], [b_people, "person", "people"]]
		for q in looks:
			Fun.with_icon(q[0], q[1], 26)
			q[0].add_theme_font_override("font", Retro.HEAD)
			q[0].custom_minimum_size.y = 46
		paint_tabs[0] = func(which: String) -> void:
			for q in looks:
				if which == q[2]:
					Fun.key(q[0], Fun.PAPER, Fun.INK)
				else:
					Fun.key(q[0], Color(1, 1, 1, 0.14))
		Fun.with_icon(Fun.key(b_new, Fun.PINK), "camera", 26)
		b_new.custom_minimum_size.y = 46
	else:
		var small_tabs := [[b_feed, "feed"], [b_me, "profile"], [b_people, "people"]]
		paint_tabs[0] = func(which: String) -> void:
			for q in small_tabs:
				Fun.key(q[0], Color(0.96, 0.96, 0.98) if which == q[1] else Color(0.17, 0.17, 0.19), Fun.INK if which == q[1] else Color.WHITE, 4.0)
		b_new.text = "New"
		Fun.with_icon(Fun.key(b_new, Fun.PINK, Color.WHITE, 4.0), "camera", 18)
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
	if width >= 420.0:
		parent.add_child(_hbox([StarRow.new(soc.average_rating(), 24), Fun.chip("%.1f stars" % soc.average_rating(), Fun.PAPER, Fun.INK, "", 17),
			Fun.chip("%d reviews" % soc.review_count(), Fun.PAPER, Fun.INK, "", 17), Fun.chip("%d followers" % Game.followers, Fun.PAPER, Fun.INK, "heart", 17)], 10))
		_post_list(parent, width, Game.posts, "No posts yet. Customers post here after a visit: good reviews bring followers, and followers bring customers!")
		return
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	head.add_child(StarRow.new(soc.average_rating(), 18))
	var stats_l := _lbl(("%.1f avg from %d reviews   %d followers" if width >= 420.0 else "%.1f (%d reviews)\n%d followers") % [soc.average_rating(), soc.review_count(), Game.followers],
		16 if width >= 420.0 else 13, Color(0.93, 0.94, 0.96))
	stats_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(stats_l)
	parent.add_child(head)
	var hint := _lbl("Customers post here after visiting. Good reviews bring followers, and followers bring customers.",
		14, Color(1, 1, 1, 0.68))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = width
	parent.add_child(hint)
	_post_list(parent, width, Game.posts, "No posts yet. Open the store and keep your customers happy!")

func _post_list(parent: Control, width: float, posts: Array, empty_text: String, min_h := 300.0) -> void:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(width, min_h)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(sc)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	list.custom_minimum_size.x = width - 20
	sc.add_child(list)
	if posts.is_empty() and width >= 420.0:
		var e := PanelContainer.new()
		e.add_theme_stylebox_override("panel", Fun.card(Fun.PAPER, 16.0))
		e.add_child(_hbox([Fun.pic("camera", 60), Fun.wrap(Fun.head(empty_text, 20), minf(width - 160.0, 700.0))], 18))
		list.add_child(e)
	elif posts.is_empty():
		var l := _lbl(empty_text, 17, Color(0.93, 0.94, 0.96))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = width - 30
		list.add_child(l)
	var cols := []
	if width >= 1000.0 and not posts.is_empty():        # on the computer: two columns side by side
		var two := HBoxContainer.new()
		two.add_theme_constant_override("separation", 14)
		list.add_child(two)
		for i in range(2):
			var c := VBoxContainer.new()
			c.add_theme_constant_override("separation", 14)
			two.add_child(c)
			cols.append([c, 0.0])
	var shown := 0
	for post in posts:
		if shown >= 25:
			break
		shown += 1
		if cols.is_empty():
			list.add_child(_post_card(post, width - 30))
			continue
		var into: Array = cols[0] if cols[0][1] <= cols[1][1] else cols[1]       # the shorter one
		into[0].add_child(_post_card(post, width * 0.5 - 24.0))
		into[1] += 1.0 if main.social.photo_texture(String(post.photo)) == null else 3.2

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
		who.add_child(_lbl(Game.store_name + "  -  aquarium & fish store", 15, Color(1, 1, 1, 0.68)))
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 22 if not narrow else 12)
	for st in [[str(Game.followers), "followers"], [str(soc.own_posts().size()), "posts"],
			[str(soc.total_own_likes()), "likes"], ["%.1f" % soc.average_rating(), "rating"]]:
		var col := VBoxContainer.new()
		col.add_child(_lbl(st[0], 20, Color(1, 1, 1)))
		col.add_child(_lbl(st[1], 13, Color(1, 1, 1, 0.68)))
		stats.add_child(col)
	who.add_child(stats)
	top.add_child(who)
	parent.add_child(top)
	if narrow:
		_post_list(parent, width, soc.own_posts(), "Nothing posted yet. Press New, aim at a nice tank and click.", 250)
		return
	var tip := _lbl("Post photos of your best tanks. Clean, decorated tanks full of fish get the most likes and followers. "
		+ "Posting too often wears people out.", 14, Color(1, 1, 1, 0.68))
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size.x = width
	parent.add_child(tip)
	_post_list(parent, width, soc.own_posts(), "You haven't posted anything yet. Press \"New Photo Post\", "
		+ "aim at a nice tank and click to take the picture.", 470)

## Everyone who has shopped here, most recent first. Click a name for their page.
func _people_view(parent: Control, width: float) -> void:
	var soc = main.social
	var hint := _lbl("Your customers on FinFeed. Follow the ones you like and they'll drop by more often.", 14, Color(1, 1, 1, 0.68))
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
		list.add_child(_lbl("Nobody yet. Open the store!", 17, Color(0.93, 0.94, 0.96)))
	var fans: Array = Game.fans.duplicate()
	fans.sort_custom(func(a, b): return int(a.last_day) > int(b.last_day) or (int(a.last_day) == int(b.last_day) and int(a.visits) > int(b.visits)))
	var paper := width >= 420.0
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 12)
	flow.add_theme_constant_override("v_separation", 10)
	list.add_child(flow)
	for a in fans:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(_avatar(a.user, a.color, 40))
		var col := VBoxContainer.new()
		col.add_child(_user_link(a.user, paper))
		col.add_child(_lbl("%d visit%s   %d fish%s" % [int(a.visits), "" if int(a.visits) == 1 else "s", soc.fish_owned(a),
			"   following" if a.followed else ""], 15 if paper else 13, Fun.SOFT if paper else Color(0.6, 0.7, 0.8)))
		row.add_child(col)
		if paper:
			var pc := PanelContainer.new()
			pc.custom_minimum_size.x = 380 if width >= 1000.0 else width - 40.0
			pc.add_theme_stylebox_override("panel", Fun.card(Fun.PAPER, 8.0))
			pc.add_child(row)
			flow.add_child(pc)
		else:
			row.custom_minimum_size.x = width - 30.0
			flow.add_child(row)

## Clickable @name that opens that customer's page.
func _user_link(user: String, dark := false) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.text = "@" + user
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_color_override("font_color", Fun.INK if dark else Color(0.93, 0.94, 0.96))
	b.add_theme_color_override("font_hover_color", Fun.BLUE if dark else Color(0.5, 0.9, 1))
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
		col.add_child(_lbl(st[1], 13, Color(1, 1, 1, 0.68)))
		stats.add_child(col)
	parent.add_child(stats)
	var fav: String = soc.favorite_fish(a)
	if fav != "":
		parent.add_child(_lbl("Favorite fish: " + Data.FISH[fav].name, 14, Color(1, 1, 1, 0.68)))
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
	var r := _make_panel("New FinFeed Post", Vector2(600, 700), Fun.APP.FinFeed, "camera")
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
	Fun.key(post_btn, Fun.GREEN)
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
	var paper := width >= 420.0          # cream cards on the computer, the phone has its own dark look
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.11, 0.12)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(12)
	card.add_theme_stylebox_override("panel", Fun.card(Fun.PAPER, 12.0) if paper else sb)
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
		who.add_child(_lbl("@" + String(post.user), 17, Fun.INK if paper else Color(0.93, 0.94, 0.96)))
	else:
		main.social.account_of_post(post)
		who.add_child(_user_link(String(post.user), paper))
	who.add_child(_lbl("Day %d, %s" % [int(post.day), Game.fmt_time(float(post.min))], 15 if paper else 13, Fun.SOFT if paper else Color(0.6, 0.7, 0.8)))
	top.add_child(who)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	var own: bool = post.get("own", false)
	if own:
		top.add_child(Fun.chip("Your store", Fun.TEAL, Color.WHITE, "", 14) if paper else _lbl("Your store", 13, Color(0.5, 0.9, 1)))
	elif post.get("home", false):
		top.add_child(Fun.chip("At home", Fun.GREEN, Color.WHITE, "", 14) if paper else _lbl("At home", 13, Color(0.6, 0.9, 0.6)))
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
	var txt := _lbl(String(post.text), 20 if paper else 16, Fun.INK if paper else Color(0.9, 0.92, 0.95))
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt.custom_minimum_size.x = width - 30
	v.add_child(txt)
	var like := Button.new()
	like.focus_mode = Control.FOCUS_NONE
	var upd := func():
		like.text = ("Liked  %d" if post.liked else "Like  %d") % int(post.likes)
		if paper:
			Fun.with_icon(Fun.key(like, Fun.PINK if post.liked else Fun.PAPER2.darkened(0.05), Color.WHITE if post.liked else Fun.INK, 2.0), "heart", 22)
		else:
			Fun.with_icon(Fun.key(like, Fun.PINK if post.liked else Color(1, 1, 1, 0.14), Color.WHITE, 3.0), "heart", 16)
	upd.call()
	like.pressed.connect(func():
		main.social.toggle_like(post)
		upd.call())
	v.add_child(_hbox([like]))
	return card

func _tab_achievements(tab: Control) -> void:
	var got := Game.achievements.size()
	var all := Data.ACHIEVEMENTS.size()
	var g := Fun.Gauge.new(float(got) / all, Fun.YELLOW, 420, 26, 21)
	tab.add_child(_hbox([Fun.pic("trophy", 44), Fun.head("%d of %d trophies" % [got, all], 25, Color.WHITE), g], 16))
	var sc := _scroll(300)
	tab.add_child(sc[0])
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 12)
	sc[1].add_child(grid)
	for pass_ in range(2):          # the ones to go for first
		for a in Data.ACHIEVEMENTS:
			var done := Game.achievements.has(a.id)
			if done != (pass_ == 1):
				continue
			var cur := minf(float(Game.stats.get(a.stat, 0.0)), float(a.goal))
			var card := PanelContainer.new()
			card.custom_minimum_size.x = 606
			card.add_theme_stylebox_override("panel", Fun.card(Color(1.0, 0.9, 0.62) if done else Fun.PAPER))
			var v := VBoxContainer.new()
			v.add_theme_constant_override("separation", 1)
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v.add_child(Fun.head(a.name, 20))
			v.add_child(Fun.cut(Fun.small(a.desc, Fun.SOFT, 19)))
			if not done:
				v.add_child(_hbox([Fun.Gauge.new(cur / float(a.goal), Fun.ORANGE, 210, 18), Fun.small("%d / %d" % [int(cur), int(a.goal)], Fun.INK, 19)]))
			var pic := Fun.badge("trophy", Color(0.93, 0.6, 0.16) if done else Color(0.7, 0.62, 0.62), 64)
			if not done:
				pic.get_child(0).modulate = Color(0.55, 0.5, 0.55, 0.75)
			card.add_child(_hbox([pic, v, Fun.chip("Done", Fun.GREEN, Color.WHITE, "check") if done else Fun.chip("+" + Mk.money(a.reward), Fun.PAPER2, Fun.INK, "coin", 15)], 14))
			grid.add_child(card)

var _toast: PanelContainer
func _on_achievement(a: Dictionary) -> void:
	Sfx.play("achievement", -2.0)
	if _toast != null and is_instance_valid(_toast):
		_toast.queue_free()
	_toast = PanelContainer.new()
	Fun.glass(_toast, Color(0.08, 0.1, 0.14, 0.5), 28.0, 15.0)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Fun.head(a.name, 19, Color.WHITE))
	v.add_child(Fun.small(a.desc, Color(1, 1, 1, 0.8), 18))
	_toast.add_child(_hbox([Fun.badge("trophy", Fun.APP.Achievements, 48), v, Fun.head("+" + Mk.money(a.reward), 18, Color(0.45, 0.95, 0.55))], 14))
	_toast.custom_minimum_size.x = 440
	_toast.anchor_left = 0.5
	_toast.anchor_right = 0.5
	_toast.offset_left = -220
	_toast.offset_right = 220
	_toast.offset_top = 60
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
	var style := _hbox([_segments(["Paint & floor", "Things to place"], decor_page, func(nm):
		decor_page = nm
		_refresh_computer(), Fun.APP.Decorate)])
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	style.add_child(gap)
	style.add_child(Fun.head("Style", 21, Color.WHITE))
	style.add_child(Fun.Gauge.new(Game.decor_score() / 10.0, Fun.YELLOW, 220, 26, 10))
	style.add_child(Fun.small("%d / 10" % Game.decor_score(), Color.WHITE))
	style.tooltip_text = "A nicely decorated store gets better reviews."
	tab.add_child(style)
	var sc := _scroll(300)
	tab.add_child(sc[0])
	var v: VBoxContainer = sc[1]
	v.add_theme_constant_override("separation", 10)
	if decor_page != "Paint & floor":
		_decor_things(v)
		return
	for sec in [["Wall paint", "wall", Data.WALL_PAINTS], ["Trim & stripes", "trim", Data.TRIMS], ["Floor", "floor", Data.FLOORS],
			["Wall mural", "mural", Data.MURALS]]:
		v.add_child(Fun.head(sec[0], 22, Color.WHITE))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 12)
		flow.add_theme_constant_override("v_separation", 12)
		var kind: String = sec[1]
		var cat: Dictionary = sec[2]
		for id in cat:
			var it: Dictionary = cat[id]
			var a: Color = it.color if it.has("color") else it.a
			var b: Color = it.b if it.has("b") else a
			var look := kind
			if kind == "floor":
				look = "confetti" if id == "carpet" else ("planks" if id == "timber" or "wood" in id or "plank" in id or "oak" in id else "floor")
			elif kind == "mural":
				a = Data.WALL_PAINTS[Game.decor.wall].color if id != "panel" else a
				look = "planks" if id == "panel" else ("wall" if id == "none" else "mural")
				b = it.color if id != "panel" else it.color.lightened(0.15)
			var current: bool = Game.decor.get(kind, "none") == id
			var price := "" if current else ("yours" if Game.decor_owns(kind, id) else Mk.money(float(it.cost)))
			flow.add_child(_swatch_tile(Fun.Swatch.new(a, b, look, Vector2(148, 66)), it.name, price, current, func():
				if Game.set_decor(kind, id):
					Sfx.play("kaching", -8.0)
				_refresh_computer()))
		v.add_child(flow)

var decor_page := "Paint & floor"
func _decor_things(v: VBoxContainer) -> void:
	v.add_child(Fun.wrap(Fun.small("Pick something, then choose its spot in the store. You buy a design once and can place it as often as you like. Press %s on a placed one to move it." % Game.key_name("move"),
		Color(1, 1, 1, 0.75))))
	for sec in [["Posters", "poster"], ["Neon pictures", "neon"], ["Neon store name", "sign"], ["Rugs", "rug"], ["Potted plants", "plant"], ["Benches", "bench"]]:
		v.add_child(Fun.head(sec[0], 22, Color.WHITE))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 12)
		flow.add_theme_constant_override("v_separation", 12)
		var kind: String = sec[1]
		for id in Data.DECOR_KINDS[kind]:
			var it: Dictionary = Data.DECOR_KINDS[kind][id]
			var pic: Control
			match kind:
				"poster": pic = Fun.tex_rect(PosterArt.texture(id), Vector2(148, 120))
				"plant": pic = Fun.pic("fern" if hash(id) % 2 == 0 else "plant", 78, it.color)
				"sign", "neon": pic = Fun.Swatch.new(it.color, it.color, "neon", Vector2(148, 78))
				_: pic = Fun.Swatch.new(it.color, it.color, kind, Vector2(148, 78))
			var n := 0
			for q in Game.decor.items:
				if q.kind == kind and q.id == id:
					n += 1
			var price := "yours" if Game.decor_owns(kind, id) else Mk.money(float(it.cost))
			flow.add_child(_swatch_tile(pic, it.name, "%d placed" % n if n > 0 else price, false, func(): _place_decor(kind, id)))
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
	name_edit.custom_minimum_size = Vector2(330, 46)
	var row := _hbox([Fun.pic("house", 42), name_edit, Fun.key(_btn("Rename", func():
		Game.store_name = name_edit.text.strip_edges().left(32)
		Game.emit_signal("notify", "Store renamed!", Color(0.6, 1, 0.7))
		Game.emit_signal("state_changed")), Fun.WALNUT)])
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	row.add_child(Fun.with_icon(Fun.key(_btn("Turn the sign to CLOSED" if Game.store_open else "Turn the sign to OPEN", func():
		Game.set_open(not Game.store_open)
		_refresh_computer()), Fun.RED if Game.store_open else Fun.GREEN), "door"))
	if Game.minutes >= Game.NIGHT_MIN and not Game.closing:
		row.add_child(Fun.with_icon(Fun.key(_btn("Close up for the night", func():
			Game.close_for_night()
			_refresh_computer()), Fun.WALNUT), "moon"))
	row.add_child(Fun.with_icon(Fun.key(_btn("Save game", func(): main.save_now()), Fun.BLUE), "save"))
	tab.add_child(row)
	var t: Dictionary = Game.today
	tab.add_child(Fun.head("Today", 22, Color.WHITE))
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 10)
	for q in [["coin", Mk.money(t.revenue), "sales", Fun.ORANGE], ["person", str(t.customers), "customers", Fun.TEAL], ["bag", str(t.items_sold), "items sold", Fun.PINK],
			["fish", str(t.fish_sold), "fish sold", Fun.BLUE], ["skull", str(t.fish_died), "fish lost", Fun.GREY if t.fish_died == 0 else Fun.RED],
			["truck", str(Game.pending_orders.size()), "deliveries due", Fun.WALNUT]]:
		g.add_child(Fun.tile(q[0], q[1], q[2], q[3], 400))
	tab.add_child(g)
	tab.add_child(Fun.head("Your aquariums      sold since you opened: %s" % Mk.money(float(Game.stats.get("revenue", 0.0))), 22, Color.WHITE))
	var sc := _scroll(200)
	tab.add_child(sc[0])
	var tg := GridContainer.new()
	tg.columns = 3
	tg.add_theme_constant_override("h_separation", 12)
	tg.add_theme_constant_override("v_separation", 10)
	sc[1].add_child(tg)
	for tk in main.tanks:
		var nd: Array = tk.needs()
		var card := PanelContainer.new()
		card.custom_minimum_size.x = 400
		card.add_theme_stylebox_override("panel", Fun.card(Fun.PAPER if nd.is_empty() else Color(1.0, 0.86, 0.76)))
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 0)
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cv.add_child(Fun.cut(Fun.head(tk.spec.name, 18)))
		cv.add_child(Fun.small("%d fish   %s" % [tk.living_fish().size(), "all good" if nd.is_empty() else ", ".join(nd).to_lower()], Fun.SOFT if nd.is_empty() else Fun.RED, 19))
		card.add_child(_hbox([Fun.pic("tank", 48), cv, Fun.pic("happy" if nd.is_empty() else "unsure", 38)], 12))
		tg.add_child(card)

# ================================================================= tank panel
func open_tank(t) -> void:
	var r := _make_panel(t.spec.name, Vector2(1060, 610), Fun.APP.FinFeed, "tank")
	var v: VBoxContainer = r[1]
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 10)
	h.add_child(left)
	# four gauges at the top, always moving with the tank
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Fun.card())
	left.add_child(card)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 22)
	g.add_theme_constant_override("v_separation", 8)
	card.add_child(g)
	tank_gauges = {}
	for q in [["Water", "drop"], ["Algae", "leaf"], ["Dirt", "dirt"], ["Fed", "food"]]:
		var ga := Fun.Gauge.new(0.0, Fun.GREEN, 170, 24, 12)
		var nm := Fun.head(q[0], 18)
		nm.custom_minimum_size.x = 58
		var word := Fun.small("", Fun.SOFT, 19)
		word.custom_minimum_size.x = 48
		g.add_child(_hbox([Fun.pic(q[1], 34), nm, ga, word], 8))
		tank_gauges[q[0]] = [ga, word]
	var sc := _scroll(200)
	left.add_child(sc[0])
	tank_info = sc[1]
	tank_info.add_theme_constant_override("separation", 10)
	tank_buttons = VBoxContainer.new()
	tank_buttons.custom_minimum_size.x = 330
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
	var mood := func(good: float) -> Color:
		return Fun.GREEN if good > 0.6 else (Fun.YELLOW if good > 0.35 else Fun.RED)
	for q in [["Water", t.quality(), true], ["Algae", td.algae, false], ["Dirt", td.dirt, false], ["Fed", 100.0 - t.avg_hunger(), true]]:
		var x := clampf(float(q[1]) / 100.0, 0.0, 1.0)
		tank_gauges[q[0]][0].put(x, mood.call(x if q[2] else 1.0 - x))
		tank_gauges[q[0]][1].text = "%d%%" % int(q[1])
	# the rest is only drawn again when something about it changes
	var groups := {}
	for f in td.fish:
		if not groups.has(f.sp):
			groups[f.sp] = {"n": 0, "hp": 0.0, "sick": 0, "dead": 0, "bullied": 0, "by": ""}
		if Game.is_fry(f) and not f.dead:
			continue   # babies are listed on the breeding line
		var g: Dictionary = groups[f.sp]
		if f.dead:
			g.dead += 1
		else:
			g.n += 1
			g.hp += f.health
			g.sick += int(f.sick)
			if FishTemper.suffers(f):
				g.bullied += 1
				g.by = f.bully
	var notes := []          # [icon, text, colour]
	if td.medicated > 0:
		notes.append(["medicine", "Medicated, %d h left" % int(td.medicated), Fun.BLUE])
	if not td.heater:
		notes.append(["cold", "No heater", Fun.RED])
	if t.is_salt() and t.coral_count() > 0 and not int(td.light) in Data.REEF_LIGHTS:
		notes.append(["bulb", "Corals will bleach without a reef light", Fun.RED])
	if td.fert > 0:
		notes.append(["plant", "Fertilized", Fun.GREEN])
	var sig := [notes, tank_more, td.plants.size(), td.decor.size(), td.filter, td.light, td.air, td.co2, td.heater, td.get("skimmer", false), td.get("wave", false), int(t.water_temp * 2.0) if tank_more else 0, snappedf(t.bioload(), 0.1)]
	for sp in groups:
		var g: Dictionary = groups[sp]
		sig.append([sp, g.n, g.sick, g.dead, g.bullied, g.by, int(g.hp / maxf(g.n, 1) / 10.0), t.breeding_text(sp)])
	if rebuild_buttons or str(sig) != tank_sig:
		tank_sig = str(sig)
		_fill_tank_info(t, td, groups, notes)
	_tank_buttons(t, td, rebuild_buttons)

var tank_more := false          # the panel's extra details and rarely used buttons

func _tank_buttons(t, td: Dictionary, rebuild: bool) -> void:
	if not rebuild and tank_buttons.get_child_count() > 0:
		return
	_clear(tank_buttons)
	# the three big jobs: do them yourself, or the quick way
	for q in [["Feed", main.start_feeding, t.feed, "food", Fun.ORANGE], ["Scrub the glass", main.start_scrub, t.scrub, "sponge", Fun.GREEN], ["Clean the gravel", main.start_siphon, t.water_change, "siphon", Fun.BLUE]]:
		var go: Callable = q[1]
		var fast: Callable = q[2]
		var a := Fun.with_icon(Fun.key(_btn(q[0], func(): go.call(t)), q[4]), q[3], 44)
		a.alignment = HORIZONTAL_ALIGNMENT_LEFT
		a.custom_minimum_size = Vector2(240, 68)
		a.add_theme_font_override("font", Retro.HEAD)
		a.add_theme_font_size_override("font_size", 20)
		var b := Fun.key(_btn("Quick", func():
			fast.call()
			_after_tank()), q[4].darkened(0.12))
		b.name = {"Feed": "Quick feed", "Scrub the glass": "Quick scrub", "Clean the gravel": "Quick water change"}[q[0]]
		b.custom_minimum_size = Vector2(82, 68)
		b.add_theme_font_override("font", Retro.HEAD)
		b.add_theme_font_size_override("font_size", 19)
		b.tooltip_text = "Quick: done at once, a bit less thorough" if q[0] != "Clean the gravel" else "Quick: just change the water"
		tank_buttons.add_child(_hbox([a, b], 6))
	var dead := 0
	for f in td.fish:
		dead += int(f.dead)
	if dead > 0:
		tank_buttons.add_child(Fun.with_icon(Fun.key(_btn("Net out %d dead fish" % dead, func():
			var n: int = t.remove_dead()
			Game.emit_signal("notify", "Removed %d dead fish." % n, Color(0.8, 0.8, 0.8))
			_after_tank()), Fun.RED), "net", 34))
	var med: int = Game.backstock.get("medicine", 0)
	var dose := Fun.with_icon(Fun.key(_btn("Medicine  (%d left)" % med, func(): main.start_medicine(t)), Fun.PINK), "medicine", 34)
	dose.alignment = HORIZONTAL_ALIGNMENT_LEFT
	dose.custom_minimum_size = Vector2(240, 52)
	var fast_dose := Fun.key(_btn("Quick", func():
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
		_after_tank()), Fun.PINK.darkened(0.12))
	fast_dose.name = "Quick medicine"
	fast_dose.custom_minimum_size = Vector2(82, 52)
	fast_dose.add_theme_font_override("font", Retro.HEAD)
	fast_dose.add_theme_font_size_override("font_size", 19)
	fast_dose.tooltip_text = "Quick: done at once, a bit less thorough"
	tank_buttons.add_child(_hbox([dose, fast_dose], 6))
	if int(td.light) > 0:
		tank_buttons.add_child(Fun.with_icon(Fun.key(_btn("Light %s" % ("on" if td.get("lamp_off", false) else "off"), func():
			t.set_lamp(td.get("lamp_off", false))
			_refresh_tank(true)), Color(1, 1, 1, 0.16)), "bulb", 26))
	if tank_more:
		if not td.plants.is_empty():
			tank_buttons.add_child(Fun.with_icon(Fun.key(_btn("Sell these plants" if t.plants_kept() else "Keep the plants (not for sale)", func():
				t.keep_plants(not t.plants_kept())
				_after_tank()), Color(1, 1, 1, 0.16)), "plant", 26))
		tank_buttons.add_child(Fun.with_icon(Fun.key(_btn("Take out the last thing added", func():
			var nm: String = t.remove_last_item()
			if nm != "":
				Game.emit_signal("notify", "Moved %s to storage." % nm, Color(0.7, 0.9, 1))
				main.refresh_storage_vis()
			_after_tank()), Color(1, 1, 1, 0.16)), "box", 26))
		tank_buttons.add_child(Fun.wrap(Fun.small("Bring boxes of filters, lights, heaters, gravel, plants or decor here to add them.", Color(1, 0.96, 0.9)), 320))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tank_buttons.add_child(gap)
	tank_buttons.add_child(Fun.key(_btn("Less" if tank_more else "More...", func():
		tank_more = not tank_more
		_refresh_tank(true)), Color(1, 1, 1, 0.1)))

func _after_tank() -> void:
	_refresh_tank(true)

# ================================================================= storage
func open_storage() -> void:
	var r := _make_panel("Storage Rack", Vector2(1000, 590), Color(0.72, 0.42, 0.22), "box")
	var v: VBoxContainer = r[1]
	var keys := Game.backstock.keys().filter(func(k): return int(Game.backstock[k]) > 0 and Data.PRODUCTS.has(k))
	keys.sort()
	if keys.is_empty():
		var e := PanelContainer.new()
		e.add_theme_stylebox_override("panel", Fun.card(Fun.PAPER, 22.0))
		e.add_child(_hbox([Fun.pic("box", 64), Fun.wrap(Fun.head("Storage is empty. Carry boxes here to keep them for later: stockers fill the shelves from this rack.", 20), 600)], 18))
		v.add_child(e)
	var s := _scroll(480)
	v.add_child(s[0])
	var g := HFlowContainer.new()
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	s[1].add_child(g)
	for k in keys:
		var n: int = Game.backstock[k]
		var kk: String = k
		var card := PanelContainer.new()
		card.custom_minimum_size.x = 226
		card.add_theme_stylebox_override("panel", Fun.card(Fun.PAPER, 8.0))
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		card.add_child(cv)
		cv.add_child(_photo(k, _dept_col(k), 100, Fun.chip("x%d" % n, Color(1, 1, 1, 0.92), Fun.INK, "", 15)))
		cv.add_child(Fun.cut(Fun.head("%s x%d" % [Data.PRODUCTS[k].name, n], 16), 206))
		cv.add_child(Fun.key(_btn("Take a box", func():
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
			main.refresh_storage_vis()), Fun.GREEN))
		g.add_child(card)
	_open(r[0])

# ================================================================= night report
func open_report() -> void:
	report_open = true
	var fin: Dictionary = Game.end_day_finances()
	var t: Dictionary = Game.today
	var r := _make_panel("End of Day %d" % Game.day, Vector2(1040, 640), Color(0.13, 0.32, 0.48), "moon")
	var v: VBoxContainer = r[1]
	# remove close button: report must be acknowledged
	r[0].get_meta("close").queue_free()
	var loan := float(fin.get("loan", 0.0))
	var net: float = t.revenue - t.stock_spent - t.other_spent - fin.wages - t.bills_paid - loan
	# the one number everybody looks for
	var big := PanelContainer.new()
	big.add_theme_stylebox_override("panel", Fun.card(Color(0.83, 0.95, 0.8) if net >= 0.0 else Color(1.0, 0.85, 0.8), 14.0))
	var num := Fun.head(Mk.money(net), 46, Color(0.12, 0.45, 0.25) if net >= 0.0 else Color(0.75, 0.16, 0.2))
	var word := VBoxContainer.new()
	word.add_theme_constant_override("separation", -2)
	word.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	word.alignment = BoxContainer.ALIGNMENT_CENTER
	word.add_child(Fun.head("You made money today!" if net > 0.0 else "A quiet day" if net == 0.0 else "You spent more than you made", 23))
	word.add_child(Fun.small("The store is closed for the night. You have %s." % Mk.money(Game.money)))
	big.add_child(_hbox([Fun.pic("happy" if net >= 0.0 else "ok", 62), word, num], 18))
	v.add_child(big)
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 10)
	var rep_d: float = Game.reputation - t.rep_start
	for q in [["person", str(t.customers), "customers", Fun.TEAL], ["bag", str(t.items_sold), "items sold", Fun.PINK], ["fish", str(t.fish_sold), "fish sold", Fun.BLUE],
			["heart", "%d%%" % int(Game.reputation), "reputation %s%.1f" % ["+" if rep_d >= 0 else "", rep_d], Fun.RED], ["star", str(Game.level()), "level", Fun.ORANGE]]:
		tiles.add_child(Fun.tile(q[0], q[1], q[2], q[3]))
	v.add_child(tiles)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	# where the money went, as bars
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", Fun.card())
	h.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 5)
	card.add_child(cv)
	var rows := [["coin", "Sales", t.revenue, Fun.GREEN], ["truck", "Orders", t.stock_spent, Fun.ORANGE], ["star", "Upgrades", t.other_spent, Fun.WALNUT],
		["person", "Wages", fin.wages, Fun.TEAL], ["bolt", "Bills paid", t.bills_paid, Fun.RED]]
	if loan > 0.0:
		rows.append(["bank", "Loan", loan, Fun.BLUE])
	var top := 1.0
	for q in rows:
		top = maxf(top, float(q[2]))
	for q in rows:
		var l := Fun.head(q[1], 17)
		l.custom_minimum_size.x = 92
		var m := Fun.small(Mk.money(q[2]), Fun.INK)
		m.custom_minimum_size.x = 86
		m.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cv.add_child(_hbox([Fun.pic(q[0], 28), l, Fun.Gauge.new(float(q[2]) / top, q[3], 200, 20, 16), m], 8))
	cv.add_child(Fun.small("Used today: power %s, water %s, rent %s" % [Mk.money(fin.electric), Mk.money(fin.water), Mk.money(fin.rent)], Fun.SOFT, 18))
	# what needs you tomorrow
	var c2 := PanelContainer.new()
	c2.custom_minimum_size.x = 400
	c2.add_theme_stylebox_override("panel", Fun.card())
	h.add_child(c2)
	var sc := _scroll(100)
	c2.add_child(sc[0])
	var n2: VBoxContainer = sc[1]
	n2.add_theme_constant_override("separation", 7)
	n2.add_child(Fun.head("For tomorrow", 20))
	var line := func(icon: String, text: String, col: Color) -> void:
		n2.add_child(_hbox([Fun.pic(icon, 28), Fun.wrap(Fun.small(text, col, 20), 300)], 8))
	for b in fin.new_bills:
		line.call(Fun.WORDS.get(b.kind, "bolt"), "New bill: %s %s, due day %d" % [b.kind, Mk.money(b.amount), int(b.due)], Fun.INK)
	var overdue := 0
	for b in Game.unpaid_bills():
		overdue += int(Game.day >= int(b.due))
	if overdue > 0:
		line.call("angry", "%d bill%s due! Pay on the computer." % [overdue, "" if overdue == 1 else "s"], Fun.RED)
	if t.fish_died > 0:
		line.call("skull", "%d fish died today" % t.fish_died, Fun.RED)
	var problems := 0
	for tk in main.tanks:
		problems += int(not tk.needs().is_empty())
	if problems > 0:
		line.call("tank", "%d tank%s attention" % [problems, " needs" if problems == 1 else "s need"], Fun.INK)
	for k in t.complaints:
		line.call("unsure", "%s x%d" % [k, t.complaints[k]], Fun.INK)
	if loan > 0.0:
		line.call("bank", "Loan: %s left to pay" % Mk.money(Game.loan), Fun.INK)
	if n2.get_child_count() == 1:
		line.call("happy", "Nothing! Happy fish, happy people.", Color(0.13, 0.42, 0.24))
	var b := Fun.with_icon(Fun.key(_btn("Go home and sleep  (start Day %d, auto-save)" % (Game.day + 1), func():
		report_open = false
		close_panel()
		main.sleep_and_start_next_day()), Fun.GREEN), "moon", 32)
	b.custom_minimum_size.y = 56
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

# ================================================================= the pieces the pages are made of
var comp_wall: DeskTank
var comp_bar_was := ""
var comp_drawn := ""
var steps_was := ""
var tank_gauges := {}
var tank_sig := ""

const APP_ICON := {"Shop": "bag", "Prices": "coin", "Upgrades": "star", "Staff": "person", "Bills": "bolt", "Decorate": "roller",
	"FinFeed": "camera", "Achievements": "trophy", "Store": "house"}
const BILL_COL := {"Electricity": Color(0.92, 0.58, 0.14), "Water": Color(0.2, 0.5, 0.82), "Rent": Color(0.62, 0.42, 0.24), "Bank loan": Color(0.12, 0.6, 0.54)}
const OFFER_LOOK := {
	"lic_planted": ["fern", Color(0.24, 0.58, 0.34)], "lic_equipment": ["gear", Color(0.24, 0.47, 0.62)], "lic_cichlid": ["fish", Color(0.2, 0.5, 0.82)],
	"lic_reef": ["coral", Color(0.12, 0.52, 0.66)], "lic_exotic": ["star", Color(0.86, 0.38, 0.6)], "lic_shark": ["skull", Color(0.3, 0.42, 0.56)],
	"auto_feeders": ["food", Color(0.92, 0.52, 0.2)], "better_filtration": ["sponge", Color(0.12, 0.6, 0.54)], "uv_sterilizers": ["bulb", Color(0.2, 0.5, 0.82)],
	"advertising": ["megaphone", Color(0.86, 0.3, 0.32)], "store_music": ["music", Color(0.88, 0.38, 0.6)], "express_delivery": ["truck", Color(0.2, 0.5, 0.82)],
	"efficient_leds": ["bolt", Color(0.92, 0.6, 0.16)], "water_recycling": ["drop", Color(0.12, 0.6, 0.74)], "comfy_queue": ["person", Color(0.7, 0.42, 0.26)]}
const HELP_ICONS := {"First day": ["truck", "shelf", "fish", "door", "moon"], "Tanks": ["skull", "gear", "sponge"], "Growing": ["house", "person", "box", "shelf"]}

func comp_page() -> String:
	return {"Shop": shop_section, "Prices": price_cat, "Upgrades": upg_section, "Decorate": decor_page}.get(comp_app, "")

## Title bar and coloured page inside a frame; gives back the column to fill.
func _page(frame: PanelContainer, title: String, col: Color, icon: String, close: Callable, margin: int) -> VBoxContainer:
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 0)
	frame.add_child(all)
	var bar := Retro.title_bar(title, close, col, icon)
	all.add_child(bar)
	frame.set_meta("close", bar.get_meta("close"))
	var body := PanelContainer.new()
	body.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	all.add_child(body)
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, margin)
	body.add_child(pad)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 11)
	pad.add_child(v)
	return v

func _department(sec: String) -> String:
	for d in DEPARTMENTS:
		if sec in DEPARTMENTS[d]:
			return d
	return "Fish"

func _dept_col(id: String) -> Color:
	if Data.FISH.has(id):
		return Fun.DEPT.Fish
	if Data.FIXTURES.has(id):
		return Fun.DEPT.Furniture
	return Fun.DEPT[_department(Data.PRODUCTS[id].cat)]

## The product on its coloured backdrop, with a sticker in the corner.
func _photo(id: String, col: Color, h: float, sticker: Control = null) -> Control:
	var p := PanelContainer.new()
	p.clip_contents = true
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", Fun.flat(Color(0.9, 0.93, 0.965), 13, 2.0))
	p.custom_minimum_size.y = h
	var t := Thumbs.rect(id, Vector2(60, h - 6.0))
	p.add_child(t)
	if sticker != null:
		var c := Control.new()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(c)
		c.add_child(sticker)
		sticker.anchor_left = 1.0
		sticker.anchor_right = 1.0
		sticker.offset_right = -4
		sticker.offset_top = 4
		sticker.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	return p

func _shop_card(type: String, id: String, lic: String) -> Control:
	var unlocked := Game.is_unlocked(lic)
	var per := "for your store"
	var sells := 0.0
	if type == "product":
		per = "box of %d" % Data.PRODUCTS[id].box
		sells = Data.PRODUCTS[id].price
	elif type == "fish":
		per = "bag of %d" % Data.FISH[id].batch
		sells = Data.FISH[id].price
	var col := _dept_col(id)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = 238
	card.add_theme_stylebox_override("panel", Fun.card(Fun.PAPER if unlocked else Color(0.86, 0.87, 0.9, 0.85), 8.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	card.add_child(v)
	var cost := Fun.chip(Mk.money(Game.unit_order_cost(type, id)), Color(1, 1, 1, 0.92), Fun.INK, "", 16)
	var ph := _photo(id, col if unlocked else Fun.GREY, 104, cost)
	v.add_child(ph)
	v.add_child(Fun.cut(Fun.head(Data.item_name(id), 16), 210))
	if not unlocked:
		ph.modulate = Color(0.75, 0.72, 0.78)
		v.add_child(_hbox([Fun.pic("lock", 26), Fun.cut(Fun.small(String(Data.LICENSES[lic].name), Fun.RED, 18), 176)], 4))
		return card
	var info := Fun.small(per + ("" if sells <= 0.0 else "\nsells at %s" % Mk.money(sells)), Fun.SOFT, 18)
	info.add_theme_constant_override("line_spacing", 0)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var add := Fun.key(_btn("Add", func():
		_cart_add(type, id)
		if is_instance_valid(ph):
			Fun.pop(ph)), Fun.GREEN)
	add.custom_minimum_size = Vector2(70, 42)
	if type == "fish":
		v.add_child(_temper_row(id))
	v.add_child(_hbox([info, add], 4))
	return card

## How a kind gets on with others: four bars and a word; point at it for who it goes for.
func _temper_row(sp: String) -> Control:
	var lv := FishTemper.level(sp)
	var col: Color = [Fun.GREEN, Fun.GREEN, Fun.YELLOW, Fun.ORANGE, Fun.RED][lv]
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 3)
	h.mouse_filter = Control.MOUSE_FILTER_STOP
	h.tooltip_text = FishTemper.OF[sp].say if lv > 0 else "No study shows this one bullying others"
	for i in range(4):
		var b := Panel.new()
		b.custom_minimum_size = Vector2(16, 7)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_theme_stylebox_override("panel", Fun.flat(col if i < lv else Color(0.1, 0.15, 0.25, 0.13), 4, 0.0))
		h.add_child(b)
	var w := Fun.cut(Fun.small(FishTemper.WORDS[lv], Fun.SOFT, 15), 140)
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(w)
	return h

## One price: picture, a slider from cheap to dear, and the face your customers would pull.
func _price_card(id: String) -> Control:
	var unit: float = Data.FISH[id].cost if Data.FISH.has(id) else Data.PRODUCTS[id].cost
	var mk := Data.market_price(id)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = 606
	card.add_theme_stylebox_override("panel", Fun.card(Fun.PAPER, 9.0))
	var ph := _photo(id, _dept_col(id), 84)
	ph.custom_minimum_size.x = 112
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := SpinBox.new()
	sb.min_value = 0.01
	sb.max_value = 9999
	sb.step = 0.01
	sb.value = Game.get_price(id)
	sb.prefix = "$"
	sb.custom_minimum_size.x = 128
	var nm := Fun.cut(Fun.head(Data.item_name(id), 18), 150)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(_hbox([nm, sb], 8))
	var sl := HSlider.new()
	sl.min_value = 50
	sl.max_value = 180
	sl.step = 1
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var track := StyleBoxTexture.new()       # green, yellow, red: how it feels to the customers
	var g := Gradient.new()
	g.colors = PackedColorArray([Fun.BLUE, Fun.GREEN, Fun.GREEN, Fun.YELLOW, Fun.RED])
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.42, 0.6, 0.8])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 128
	gt.height = 2
	track.texture = gt
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	sl.add_theme_stylebox_override("slider", track)
	for q in ["grabber_area", "grabber_area_highlight"]:
		sl.add_theme_stylebox_override(q, StyleBoxEmpty.new())
	var face := Fun.pic("happy", 58)
	var gain := Fun.small("", Fun.INK, 19)
	gain.custom_minimum_size.x = 128
	gain.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(_hbox([sl, gain], 10))
	var show := func(val: float) -> void:
		var rel := val / mk
		var mood := "happy" if rel <= 1.08 else ("ok" if rel <= 1.25 else ("unsure" if rel <= 1.42 else "angry"))
		face.texture = Fun.pix(mood)
		face.self_modulate = Fun.COL[mood]
		face.tooltip_text = "%d%% of the usual price" % roundi(rel * 100.0)
		gain.text = "you earn %s" % Mk.money(val - unit) if val >= unit else "you lose %s" % Mk.money(unit - val)
		gain.add_theme_color_override("font_color", Color(0.12, 0.45, 0.25) if val >= unit else Fun.RED)
		sl.set_value_no_signal(rel * 100.0)
	sb.value_changed.connect(func(val):
		Game.prices[id] = snappedf(val, 0.01)
		show.call(val))
	sl.value_changed.connect(func(p): sb.value = maxf(0.01, snappedf(mk * p / 100.0, 0.01)))
	show.call(sb.value)
	card.add_child(_hbox([ph, v, face], 12))
	return card

## A sample you can click: picture, name, and what it costs.
func _swatch_tile(pic: Control, nm: String, price: String, current: bool, cb: Callable) -> Button:
	var b := _btn("", cb, current)
	var ph: float = pic.custom_minimum_size.y
	b.custom_minimum_size = Vector2(166, ph + 66)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Fun.key(b, Fun.PAPER, Fun.INK)
	if current:
		b.add_theme_stylebox_override("disabled", Fun.flat(Color(0.76, 0.92, 0.7), 9, 6.0, 5))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(pic)
	var l := Fun.cut(Fun.small(nm, Fun.INK, 18), 150)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	var c: Control
	if current:
		c = Fun.chip("In use", Fun.GREEN, Color.WHITE, "", 14)
	else:
		c = Fun.chip(price, Fun.PAPER2, Fun.INK, "", 14)
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(c)
	return b

## Who lives in the tank, and what is in it.
func _fill_tank_info(t, td: Dictionary, groups: Dictionary, notes: Array) -> void:
	_clear(tank_info)
	if not notes.is_empty():
		var nf := HFlowContainer.new()
		nf.add_theme_constant_override("h_separation", 8)
		nf.add_theme_constant_override("v_separation", 6)
		for q in notes:
			nf.add_child(Fun.chip(q[1], q[2], Color.WHITE, q[0], 16))
		tank_info.add_child(nf)
	if groups.is_empty():
		var e := PanelContainer.new()
		e.add_theme_stylebox_override("panel", Fun.card())
		e.add_child(_hbox([Fun.pic("fish", 54), Fun.wrap(Fun.small("No fish yet. Carry a box of fish here and press %s." % Game.key_name("interact"), Fun.INK, 21), 340)], 14))
		tank_info.add_child(e)
	for sp in groups:
		var g: Dictionary = groups[sp]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", Fun.card(Fun.PAPER if g.sick + g.dead == 0 else Color(1.0, 0.87, 0.8), 7.0))
		var ph := _photo(sp, Fun.DEPT.Fish, 58)
		ph.custom_minimum_size.x = 90
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 1)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nm := Fun.cut(Fun.head("%s x%d" % [Data.FISH[sp].name, g.n], 18), 100)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(_hbox([nm, Fun.chip(Mk.money(Game.get_price(sp)), Fun.PAPER2, Fun.INK, "", 13)], 6))
		var hp: float = g.hp / maxf(g.n, 1)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		for i in range(5):
			var heart := Fun.pic("heart", 22)
			if hp < i * 20.0 + 8.0:
				heart.modulate = Color(0.35, 0.25, 0.3, 0.4)
			row.add_child(heart)
		if g.sick > 0:
			row.add_child(Fun.chip("%d sick" % g.sick, Fun.ORANGE, Color.WHITE, "medicine", 14))
		if g.dead > 0:
			row.add_child(Fun.chip("%d dead" % g.dead, Fun.RED, Color.WHITE, "skull", 14))
		if g.get("bullied", 0) > 0:
			row.add_child(Fun.chip("%d bullied" % g.bullied, Fun.ORANGE, Color.WHITE, "", 14))
		v.add_child(row)
		if FishTemper.level(sp) > 0:
			v.add_child(_temper_row(sp))
		if g.n > 0 and Shoal.lonely(t, sp):
			v.add_child(Fun.small("Nervous alone: keep %d or more" % Shoal.ENOUGH, Fun.SOFT, 16))
		if g.get("bullied", 0) > 0:
			v.add_child(Fun.wrap(Fun.small("By %s: %s." % [Data.FISH[g.by].name, FishTemper.advice(t, g.by)], Fun.RED, 16), 220))
		var bt: String = t.breeding_text(sp)
		if bt != "":
			v.add_child(Fun.wrap(Fun.small("Breeding: " + bt, Color(0.75, 0.2, 0.45), 18), 200))
		card.add_child(_hbox([ph, v], 12))
		tank_info.add_child(card)
	var room := HFlowContainer.new()
	room.add_theme_constant_override("h_separation", 8)
	room.add_theme_constant_override("v_separation", 6)
	room.add_child(Fun.chip("Plants %d of %d" % [td.plants.size(), t.max_items()], Fun.PAPER, Fun.INK, "plant", 16))
	room.add_child(Fun.chip("Decorations %d of %d" % [td.decor.size(), t.max_decor()], Fun.PAPER, Fun.INK, "castle", 16))
	room.add_child(Fun.chip("Space %.1f of %d" % [t.bioload(), t.spec.cap], Fun.PAPER, Fun.INK, "fish", 16))
	tank_info.add_child(room)
	if not tank_more:
		return
	# the gear: lit up when it's there
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Fun.card())
	tank_info.add_child(card)
	var gf := HFlowContainer.new()
	gf.add_theme_constant_override("h_separation", 8)
	gf.add_theme_constant_override("v_separation", 8)
	card.add_child(gf)
	var gear := [["coral" if t.is_salt() else "drop", "Saltwater" if t.is_salt() else "Freshwater", true], ["sponge", "Filter tier %d" % td.filter, int(td.filter) > 0],
		["bulb", Data.LIGHT_TIERS[clampi(int(td.light), 0, Data.LIGHT_TIERS.size() - 1)].name, int(td.light) > 0],
		["heater", "Heater" + (", %.1f°C" % t.water_temp if td.get("thermo", false) else ""), bool(td.heater)], ["siphon", "Air pump", bool(td.air)], ["gravel", Data.item_name(td.substrate), true]]
	if t.is_salt():
		gear += [["sponge", "Protein skimmer", bool(td.get("skimmer", false))], ["drop", "Wavemaker", bool(td.get("wave", false))]]
	else:
		gear.append(["leaf", "CO2", bool(td.co2)])
	for q in gear:
		var c := Fun.chip(q[1], Fun.TEAL if q[2] else Color(0.86, 0.87, 0.9), Color.WHITE if q[2] else Fun.SOFT, q[0], 15)
		if not q[2]:
			c.tooltip_text = "Not installed"
		gf.add_child(c)
	if t.is_salt() and t.coral_count() > 0:
		var worst := 0.0
		for p in td.plants:
			if Data.PLANTS[p.id].kind == "coral":
				worst = maxf(worst, float(p.get("bleach", 0.0)))
		gf.add_child(Fun.chip("Corals: " + ("colorful" if worst < 25.0 else ("fading" if worst < 60.0 else "BLEACHING")), Fun.GREEN if worst < 25.0 else (Fun.ORANGE if worst < 60.0 else Fun.RED), Color.WHITE, "coral", 15))
		if td.get("supp", 0.0) > 0.0:
			gf.add_child(Fun.chip("Supplemented", Fun.BLUE, Color.WHITE, "drop", 15))
		if td.get("coral_fed", 0.0) > 0.0:
			gf.add_child(Fun.chip("Coral-fed", Fun.ORANGE, Color.WHITE, "food", 15))
	var kinds := {}
	for p in td.plants:
		var k := [p.id, p.get("keep", false)]
		if not kinds.has(k):
			kinds[k] = []
		kinds[k].append(float(p.growth))
	var things := HFlowContainer.new()
	things.add_theme_constant_override("h_separation", 8)
	things.add_theme_constant_override("v_separation", 6)
	for k in kinds:
		var grown := 0.0
		for g in kinds[k]:
			grown += g * 100.0 / kinds[k].size()
		things.add_child(_thing(k[0], "%s%s" % [Data.PLANTS[k[0]].name, " x%d" % kinds[k].size() if kinds[k].size() > 1 else ""],
			"%d%% grown%s" % [int(grown), ", not for sale" if k[1] else (", for sale" if grown >= 60.0 else "")]))
	for d in td.decor:
		things.add_child(_thing(d.id, Data.DECOR[d.id].name, "fish hide inside" if Data.DECOR[d.id].hide else "decoration"))
	tank_info.add_child(things)

func _thing(id: String, nm: String, sub: String) -> Control:
	var card := PanelContainer.new()
	card.custom_minimum_size.x = 300
	card.add_theme_stylebox_override("panel", Fun.card(Fun.PAPER, 5.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Fun.cut(Fun.head(nm, 16), 120))
	v.add_child(Fun.small(sub, Fun.SOFT, 17))
	card.add_child(_hbox([Thumbs.rect(id, Vector2(62, 46)), v], 8))
	return card

## The keys, drawn as keys.
func _help_keys(page: VBoxContainer, k: Dictionary) -> void:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 10)
	page.add_child(g)
	for q in [[["W", "A", "S", "D"], "Walk"], [["Shift"], "Run"], [[k.interact, "Click"], "Use, pick up, talk"], [[k.secondary, "Right click"], "The other way to use it"],
			[[k.drop], "Put down what you carry"], [[k.move], "Move a shelf, tank or decoration"], [["Wheel", "Arrows"], "Turn and nudge it"], [[k.pack], "Pack up a shelf or empty tank"],
			[[k.phone], "Phone"], [[k.help], "This help"], [[k.crouch], "Crouch"], [["Space"], "Jump"], [["Esc"], "Menu"]]:
		var card := PanelContainer.new()
		card.custom_minimum_size.x = 448
		card.add_theme_stylebox_override("panel", Fun.card(Fun.PAPER, 9.0))
		var row := _hbox([], 5)
		for c in q[0]:
			row.add_child(Fun.keycap(c, 18))
		var l := Fun.small("  " + q[1], Fun.INK, 21)
		row.add_child(l)
		card.add_child(row)
		g.add_child(card)

## "Take a box  [E]" with the key drawn as a key.
var _prompt_was := "-"
func _show_prompt(text: String) -> void:
	if text == _prompt_was:
		return
	_prompt_was = text
	_clear(prompt_box)
	prompt_box.visible = text != ""
	if text == "":
		return
	for line in text.split("\n"):
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 7)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		prompt_box.add_child(row)
		var rest := line
		while rest != "":
			var a := rest.find("[")
			var b := rest.find("]", a)
			if a < 0 or b < 0:
				_prompt_word(row, rest)
				break
			_prompt_word(row, rest.left(a))
			row.add_child(Fun.keycap(rest.substr(a + 1, b - a - 1), 19))
			rest = rest.substr(b + 1)

func _prompt_word(row: HBoxContainer, w: String) -> void:
	if w.strip_edges() == "":
		return
	var l := Fun.small(w.strip_edges(), Color.WHITE, 25)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.03, 0.09, 0.95))
	l.add_theme_constant_override("outline_size", 8)
	row.add_child(l)

var _was_late := false
const HUD_GLASS := Color(0.08, 0.1, 0.14, 0.42)
func _chip_box(col: Color) -> StyleBoxFlat:
	var s := Fun.flat(Color(col, 0.92), 20, 7.0)
	s.content_margin_left = 14
	s.content_margin_right = 14
	return s
