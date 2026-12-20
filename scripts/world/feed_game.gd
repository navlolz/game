extends Node3D
## Hands-on feeding. Move the mouse to hold the food tub over the water, hold the left mouse
## button to tip it and shake flakes in (a quick click gives a small pinch). The fish rush to
## the food; whatever they don't eat sinks, rots and dirties the water, so don't overdo it.
## Lives under the tank's water_root.

var tank
var main
var cam: Camera3D
var overlay: Control
var info: RichTextLabel
var tub: Node3D
var target := Vector3.ZERO
var pouring := false
var tilt := 0.0
var anchor := Vector3.ZERO
const MOUTH_H := 0.07             # how high above the water the shaker's lid hangs
const LID := Vector3(0, 0.056, 0)  # the lid holes, in the shaker's own frame
var pour_acc := 0.0
var dropped := 0
var chunky := false
var finished := false
var _alerted_ms := 0
var start_hunger := 0.0

func setup(t, m) -> void:
	tank = t
	main = m
	for f in tank.td.fish:
		if not f.dead and Data.FISH[f.sp].get("shark", false):
			chunky = true
	start_hunger = _avg_hunger()
	tank.set_hood_open(true)
	_build_tub()
	_build_overlay()
	main.hud._open(overlay)
	overlay.set_meta("on_close", finish)
	cam = Camera3D.new()
	cam.fov = 55
	cam.near = 0.02
	tank.add_child(cam)
	var c: Vector3 = tank.water_root.position + Vector3(0, tank.water_h * 0.55, 0)
	var from: Vector3 = c + Vector3(0, tank.H * 0.9 + 0.25, tank.D * 0.5 + maxf(tank.W, 0.7) * 0.55)
	cam.transform = Transform3D(Basis.looking_at(c - from, Vector3.UP), from)
	cam.make_current()
	target = Vector3(0, tank.water_h, 0)
	anchor = target + Vector3(0, MOUTH_H, 0)
	tub.position = anchor + Vector3(0, 0.05, 0)
	_update_overlay()

func _avg_hunger() -> float:
	var s := 0.0
	var n := 0
	for f in tank.td.fish:
		if not f.dead:
			s += float(f.hunger)
			n += 1
	return s / maxf(1.0, n)

func _build_tub() -> void:
	tub = Node3D.new()
	add_child(tub)
	var col := Color(0.95, 0.55, 0.15) if not chunky else Color(0.75, 0.25, 0.25)
	Mk.cyl(tub, 0.032, 0.03, 0.085, Mk.mat(col, 0.4), Vector3(0, 0, 0), 16)
	Mk.cyl(tub, 0.0325, 0.0325, 0.03, Mk.mat(Color(0.97, 0.97, 0.95), 0.5), Vector3(0, 0.005, 0), 16)   # label
	Mk.cyl(tub, 0.034, 0.034, 0.012, Mk.mat(Color(0.15, 0.45, 0.85), 0.35), Vector3(0, 0.048, 0), 16)    # lid
	# shaker holes in the lid
	for i in range(6):
		var a := TAU * i / 6.0
		Mk.cyl(tub, 0.003, 0.003, 0.002, Color(0.05, 0.05, 0.05), Vector3(cos(a) * 0.016, 0.0545, sin(a) * 0.016), 6)
	Mk.cyl(tub, 0.003, 0.003, 0.002, Color(0.05, 0.05, 0.05), Vector3(0, 0.0545, 0), 6)
	for c in tub.get_children():
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _build_overlay() -> void:
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pc := PanelContainer.new()
	pc.position = Vector2(12, 112)
	pc.custom_minimum_size = Vector2(340, 0)
	overlay.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pc.add_child(v)
	var title := Label.new()
	title.text = "Feeding Time"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	v.add_child(title)
	info = RichTextLabel.new()
	info.bbcode_enabled = true
	info.fit_content = true
	info.scroll_active = false
	info.custom_minimum_size = Vector2(320, 0)
	info.add_theme_font_size_override("normal_font_size", 17)
	info.add_theme_font_size_override("bold_font_size", 17)
	v.add_child(info)
	var b := Button.new()
	b.text = "Done [E]"
	b.pressed.connect(func(): main.hud.close_panel())
	v.add_child(b)

func _update_overlay() -> void:
	if info == null:
		return
	var full := 100.0 - _avg_hunger()
	var floating := 0
	for fb in tank.food_bits:
		if is_instance_valid(fb) and fb.get_meta("hand", false):
			floating += 1
	var s := "Move the mouse over the water.\n[b]Hold left mouse[/b] to shake in %s, click for a pinch.\n\n" % ("meaty chunks" if chunky else "flakes")
	s += "Fish fullness: [b]%d%%[/b]\n" % int(full)
	s += "Food in the water: [b]%d[/b]" % floating
	if floating > 25 or (full > 92.0 and floating > 6):
		s += "\n[color=#ffb070]That's plenty - leftovers rot and dirty the water.[/color]"
	info.text = s

func _unhandled_input(event: InputEvent) -> void:
	if finished:
		return
	if event is InputEventMouseMotion:
		_aim(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_aim(event.position)
		pouring = event.pressed
		if event.pressed:
			_sprinkle(3)    # every click drops at least a small pinch
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		main.hud.close_panel()
		get_viewport().set_input_as_handled()

func _aim(mp: Vector2) -> void:
	if cam == null:
		return
	var o := cam.project_ray_origin(mp)
	var d := cam.project_ray_normal(mp)
	# the shaker's mouth hangs MOUTH_H above the water right under the cursor, and the flakes drop
	# straight down from there, so aim at that height (not the water) to keep it under the mouse
	var plane_y: float = tank.water_root.global_position.y + tank.water_h + MOUTH_H
	if absf(d.y) < 0.001:
		return
	var t := (plane_y - o.y) / d.y
	if t <= 0.0:
		return
	var lp: Vector3 = tank.water_root.to_local(o + d * t)
	lp.x = clampf(lp.x, -tank.W * 0.5 + 0.04, tank.W * 0.5 - 0.04)
	lp.z = clampf(lp.z, -tank.D * 0.5 + 0.04, tank.D * 0.5 - 0.04)
	lp.y = tank.water_h
	target = lp

var _airborne := []     # [node, velocity] flakes falling from the shaker to the water

## Shakes n flakes out of the lid holes; they tumble through the air and land on the water.
func _sprinkle(n: int) -> void:
	var up: Vector3 = tub.global_basis.y.normalized()
	for i in range(n):
		var a := randf() * TAU
		var hole := Vector3(cos(a) * 0.016, LID.y, sin(a) * 0.016) if randf() < 0.85 else LID
		var b := MeshInstance3D.new()
		if chunky:
			b.mesh = SphereMesh.new()
			b.mesh.radius = 0.008
			b.mesh.height = 0.009
			b.mesh.radial_segments = 6
			b.mesh.rings = 3
			b.material_override = Mk.mat(Color(0.85, 0.6, 0.6), 0.6)
		else:
			b.mesh = tank._flake_meshes()[randi() % tank.FLAKE_VARIANTS]
			b.material_override = tank._flake_mats()[randi() % tank.FLAKE_COLORS.size()]
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(b)
		b.global_position = tub.to_global(hole)
		b.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		var v := up * randf_range(0.02, 0.06) + Vector3(randf_range(-0.02, 0.02), 0, randf_range(-0.02, 0.02))   # drop, not fling
		_airborne.append([b, v, Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))])
		dropped += 1
	if Time.get_ticks_msec() - _alerted_ms > 1500:
		_alerted_ms = Time.get_ticks_msec()
		Sfx.play_3d("feed", tank.global_position, -12.0, randf_range(0.95, 1.1))
		for fn in tank.fish_nodes:
			if is_instance_valid(fn) and fn.has_method("on_food"):
				fn.on_food()

func _process(delta: float) -> void:
	if finished:
		return
	tilt = move_toward(tilt, 1.0 if pouring else 0.0, delta * 5.0)
	# tip the shaker towards the water and give it a little shake while pouring
	tub.rotation = Vector3(0, 0, -tilt * 2.1 + (sin(Time.get_ticks_msec() * 0.04) * 0.12 * tilt))
	# keep the lid (where the flakes come out) on the cursor: upright it hovers just above that spot,
	# tipped over the lid itself sits there
	anchor = anchor.lerp(target + Vector3(0, MOUTH_H, 0), clampf(delta * 14.0, 0.0, 1.0))
	tub.position = anchor - tub.basis * (LID * tilt) + Vector3(0, 0.05 * (1.0 - tilt), 0)
	_fly(delta)
	if pouring and tilt > 0.7:
		pour_acc += delta * (8.0 if chunky else 14.0)
		var n := int(pour_acc)
		if n > 0:
			pour_acc -= n
			_sprinkle(n)
	_update_overlay()

## Flakes are light: they flutter down with lots of air drag, chunks drop faster.
func _fly(delta: float) -> void:
	var surf: float = tank.water_root.global_position.y + tank.water_h
	for i in range(_airborne.size() - 1, -1, -1):
		var e: Array = _airborne[i]
		var b: MeshInstance3D = e[0]
		var v: Vector3 = e[1]
		v.y -= 9.8 * delta
		var drag := 2.5 if chunky else 7.0
		v *= exp(-drag * delta)
		v.x += sin(Time.get_ticks_msec() * 0.01 + i) * delta * (0.0 if chunky else 0.15)   # flutter
		e[1] = v
		b.global_position += v * delta
		b.rotation += e[2] * delta
		if b.global_position.y <= surf:
			var at: Vector3 = tank.water_root.to_local(b.global_position)
			at.x = clampf(at.x, -tank.W * 0.45, tank.W * 0.45)
			at.z = clampf(at.z, -tank.D * 0.4, tank.D * 0.4)
			at.y = tank.water_h - 0.004
			tank.drop_flake(at, chunky, true)
			b.queue_free()
			_airborne.remove_at(i)

func finish() -> void:
	if finished:
		return
	finished = true
	for e in _airborne:          # anything still in the air lands now
		if is_instance_valid(e[0]):
			var at: Vector3 = tank.water_root.to_local(e[0].global_position)
			at.x = clampf(at.x, -tank.W * 0.45, tank.W * 0.45)
			at.z = clampf(at.z, -tank.D * 0.4, tank.D * 0.4)
			at.y = tank.water_h - 0.004
			tank.drop_flake(at, chunky, true)
	_airborne.clear()
	tank.set_hood_open(false)
	if dropped > 0:
		tank.td.fed += 1.0
		tank.refresh_visuals()
		var floating := 0
		for fb in tank.food_bits:
			if is_instance_valid(fb) and fb.get_meta("hand", false):
				floating += 1
		var full := 100.0 - _avg_hunger()
		if full >= 85.0 and floating <= 8:
			Sfx.play("achievement", -8.0)
			Game.reputation = minf(100.0, Game.reputation + 0.3)
			Game.emit_signal("notify", "Perfect feed! Everyone's full and nothing's wasted.", Color(1, 0.9, 0.5))
		elif floating > 25:
			Game.emit_signal("notify", "That's a lot of leftover food - it will rot and dirty the water.", Color(1, 0.7, 0.4))
	if main.player and main.player.cam:
		main.player.cam.make_current()
	queue_free()
