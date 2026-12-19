extends CanvasLayer
## Developer console: press ` (backtick, the key under Esc) to open or close it, type "help" for commands.
## Tank commands act on the tank you're looking at, or the nearest one.

var main
var box: PanelContainer
var log_lbl: RichTextLabel
var input: LineEdit
var history: Array = []
var hist_i := 0

func setup(m) -> void:
	main = m
	layer = 50
	box = PanelContainer.new()
	box.anchor_right = 1.0
	box.offset_bottom = 330
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.04, 0.06, 0.92)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	box.add_theme_stylebox_override("panel", sb)
	add_child(box)
	var v := VBoxContainer.new()
	box.add_child(v)
	log_lbl = RichTextLabel.new()
	log_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_lbl.scroll_following = true
	log_lbl.bbcode_enabled = true
	log_lbl.add_theme_font_size_override("normal_font_size", 15)
	v.add_child(log_lbl)
	input = LineEdit.new()
	input.placeholder_text = "type a command (help) - Enter to run, ` or Esc to close"
	input.text_submitted.connect(_submit)
	v.add_child(input)
	box.visible = false
	_out("[color=#7fd]Dev console.[/color] Type [b]help[/b] for commands.")

func is_open() -> bool:
	return box.visible

func toggle() -> void:
	box.visible = not box.visible
	if box.visible:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if main.player:
			main.player.enabled = false
		input.clear()
		input.call_deferred("grab_focus")
	else:
		input.release_focus()
		if main.hud.current_panel == null and main.player:
			main.player.enabled = true
			if not OS.has_feature("web"):
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if main.hud.main_menu != null:
		return
	if event.keycode == KEY_QUOTELEFT:
		toggle()
		get_viewport().set_input_as_handled()
	elif box.visible and event.keycode == KEY_ESCAPE:
		toggle()
		get_viewport().set_input_as_handled()
	elif box.visible and event.keycode == KEY_UP and history.size() > 0:
		hist_i = maxi(0, hist_i - 1)
		input.text = history[hist_i]
		input.caret_column = input.text.length()
		get_viewport().set_input_as_handled()
	elif box.visible and event.keycode == KEY_DOWN and history.size() > 0:
		hist_i = mini(history.size(), hist_i + 1)
		input.text = history[hist_i] if hist_i < history.size() else ""
		input.caret_column = input.text.length()
		get_viewport().set_input_as_handled()

func _out(t: String) -> void:
	log_lbl.append_text(t + "\n")

func _err(t: String) -> void:
	_out("[color=#f88]" + t + "[/color]")

func _submit(text: String) -> void:
	input.clear()
	text = text.strip_edges()
	if text == "":
		return
	history.append(text)
	hist_i = history.size()
	_out("[color=#9ab]> " + text + "[/color]")
	var parts := text.split(" ", false)
	var cmd := parts[0].to_lower()
	var args := parts.slice(1)
	if not has_method("_c_" + cmd):
		_err("Unknown command '%s'. Type help." % cmd)
		return
	call("_c_" + cmd, args)

# ------------------------------------------------------------------ helpers
func _num(args: Array, i: int, def: float) -> float:
	if args.size() > i and String(args[i]).is_valid_float():
		return float(args[i])
	return def

func _tank():
	var lt = main.player.look_target if main.player else null
	if lt != null and is_instance_valid(lt) and lt in main.tanks:
		return lt
	var best = null
	var bd := INF
	for t in main.tanks:
		var d: float = t.global_position.distance_to(main.player.global_position)
		if d < bd:
			bd = d
			best = t
	if best == null:
		_err("No tanks in the store.")
	return best

func _find_fish(q: String) -> String:
	q = q.to_lower()
	if Data.FISH.has(q):
		return q
	for k in Data.FISH:
		if Data.FISH[k].name.to_lower().replace(" ", "_") == q or Data.FISH[k].name.to_lower() == q.replace("_", " "):
			return k
	for k in Data.FISH:
		if k.contains(q) or Data.FISH[k].name.to_lower().contains(q.replace("_", " ")):
			return k
	return ""

func _refresh(t) -> void:
	t.rebuild_contents()
	Game.emit_signal("state_changed")

# ------------------------------------------------------------------ commands
func _c_help(_a: Array) -> void:
	_out("""[b]Money & progress[/b]
  money N        give (or take, if negative) N dollars
  rep N          set reputation (0-100)
  unlock         unlock every license
  deliver        all ordered deliveries arrive now
[b]Time[/b]
  time H[:MM]    set the clock, e.g. time 17:30
  weather W      sunny, partly, cloudy, foggy, rainy or storm
  lightning      a lightning strike right now (in a storm)
  night          close the store and end the day
  speed N        game speed multiplier (1 = normal, up to 10)
[b]Tanks[/b] (the one you're looking at, or the nearest)
  spawn FISH [N] add fish, e.g. spawn neon tetra 6   (fish [WORD] lists ids)
  dirty N        set dirt to N%      algae N   set algae to N%
  clean          spotless water, no algae, no dead fish
  hungry / feed  make the fish hungry / full
  sick / heal    make the fish sick / cure everyone
  info           what's in the tank
[b]Other[/b]
  customer [N]   spawn customers right now
  clear          clear this log""")

func _c_clear(_a: Array) -> void:
	log_lbl.clear()

func _c_money(a: Array) -> void:
	var n := _num(a, 0, 1000.0)
	Game.money += n
	Game.emit_signal("money_changed", Game.money)
	_out("Cash is now " + Mk.money(Game.money))

func _c_rep(a: Array) -> void:
	Game.reputation = clampf(_num(a, 0, 100.0), 0.0, 100.0)
	Game.emit_signal("state_changed")
	_out("Reputation %d%%" % int(Game.reputation))

func _c_unlock(_a: Array) -> void:
	for k in Data.LICENSES:
		Game.licenses[k] = true
	Game.emit_signal("state_changed")
	_out("All licenses unlocked.")

func _c_deliver(_a: Array) -> void:
	for o in Game.pending_orders:
		o.arrive_day = Game.day
		o.arrive_min = Game.minutes
	_out("%d order(s) on their way now." % Game.pending_orders.size())

func _c_weather(a: Array) -> void:
	if a.is_empty() or not Game.WEATHER.has(String(a[0])):
		_out("Weather is %s. Try: %s" % [Game.weather, ", ".join(Game.WEATHER.keys())])
		return
	Game.weather = String(a[0])
	Game.rain_force = -1.0
	_out("Weather set to " + Game.wx().name)

func _c_lightning(_a: Array) -> void:
	var m = get_tree().current_scene
	if m and m.get("weather_fx") != null:
		m.weather_fx.strike()
		_out("Flash!")

func _c_time(a: Array) -> void:
	if a.is_empty():
		_out("It's " + Game.fmt_time(Game.minutes))
		return
	var p := String(a[0]).split(":")
	var h := clampi(int(p[0]), 0, 23)
	var m := clampi(int(p[1]) if p.size() > 1 else 0, 0, 59)
	Game.minutes = float(h * 60 + m)
	Game.emit_signal("time_changed", Game.minutes)
	_out("Clock set to " + Game.fmt_time(Game.minutes))

func _c_night(_a: Array) -> void:
	if Game.minutes < Game.NIGHT_MIN:
		Game.minutes = float(Game.NIGHT_MIN)
	Game.close_for_night()
	_out("Store closing - the report shows once the last customer leaves.")

func _c_speed(a: Array) -> void:
	Engine.time_scale = clampf(_num(a, 0, 1.0), 0.1, 10.0)
	_out("Game speed x%.1f" % Engine.time_scale)

func _c_fish(a: Array) -> void:
	var q := String(a[0]).to_lower() if a.size() > 0 else ""
	var names := []
	for k in Data.FISH:
		if q == "" or k.contains(q) or Data.FISH[k].name.to_lower().contains(q):
			names.append("%s (%s)" % [k, Data.FISH[k].water])
	_out(", ".join(names))

func _c_spawn(a: Array) -> void:
	if a.is_empty():
		_err("Usage: spawn FISH [N]")
		return
	# "spawn neon tetra 6": a number at the end is the count, the rest is the fish name
	var n := 1
	var words := a.duplicate()
	if words.size() > 1 and String(words[-1]).is_valid_int():
		n = int(words.pop_back())
	var q := "_".join(words)
	var sp := _find_fish(q)
	if sp == "":
		_err("No fish called '%s'. Try: fish %s" % [q.replace("_", " "), words[0]])
		return
	var t = _tank()
	if t == null:
		return
	var added := 0
	for k in range(clampi(n, 1, 50)):
		if not t.add_fish(sp):
			break
		added += 1
	_out("Added %d %s to %s." % [added, Data.FISH[sp].name, t.spec.name])

func _c_dirty(a: Array) -> void:
	var t = _tank()
	if t:
		t.td.dirt = clampf(_num(a, 0, 80.0), 0.0, 100.0)
		_refresh(t)
		_out("Dirt %d%%" % int(t.td.dirt))

func _c_algae(a: Array) -> void:
	var t = _tank()
	if t:
		t.td.algae = clampf(_num(a, 0, 60.0), 0.0, 100.0)
		_refresh(t)
		_out("Algae %d%%" % int(t.td.algae))

func _c_clean(_a: Array) -> void:
	var t = _tank()
	if t:
		t.td.dirt = 0.0
		t.td.algae = 0.0
		t.td.fish = t.td.fish.filter(func(f): return not f.dead)
		_refresh(t)
		_out("Tank is spotless.")

func _c_hungry(_a: Array) -> void:
	var t = _tank()
	if t:
		for f in t.td.fish:
			f.hunger = 90.0
		_out("The fish are starving.")

func _c_feed(_a: Array) -> void:
	var t = _tank()
	if t:
		for f in t.td.fish:
			f.hunger = 0.0
		_out("The fish are full.")

func _c_sick(_a: Array) -> void:
	var t = _tank()
	if t:
		for f in t.td.fish:
			if not f.dead:
				f.sick = true
		_refresh(t)
		_out("Everyone in the tank is sick.")

func _c_heal(_a: Array) -> void:
	var t = _tank()
	if t:
		for f in t.td.fish:
			f.sick = false
			f.health = 100.0
		_refresh(t)
		_out("Everyone is healthy.")

func _c_info(_a: Array) -> void:
	var t = _tank()
	if t:
		_out("%s: %d fish %s, fry %s, dirt %d%%, algae %d%%, quality %d%%, load %.0f/%s" % [t.spec.name,
			t.living_fish().size(), t.species_counts(), t.fry_counts(), int(t.td.dirt), int(t.td.algae),
			int(t.quality()), t.bioload(), str(t.spec.cap)])

func _c_customer(a: Array) -> void:
	var n := clampi(int(_num(a, 0, 1.0)), 1, 20)
	for k in range(n):
		main._spawn_customer()
	_out("%d customer(s) on the way." % n)
