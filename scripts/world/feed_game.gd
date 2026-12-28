extends Node3D
## Hands-on feeding. Move the mouse to hold the food tub over the water, hold the left mouse
## button to tip it and shake flakes in (a quick click gives a small pinch). The fish rush to
## the food; whatever they don't eat sinks, rots and dirties the water, so don't overdo it.
## WASD moves the view, the wheel zooms right down to the flakes, the right mouse button turns it.
## Lives under the tank's water_root.

var tank
var main
var cam: Camera3D
var overlay: Control
var info: RichTextLabel
var full_bar: ProgressBar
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
	cam.fov = 50
	cam.near = 0.01
	tank.add_child(cam)
	_reset_view()
	_now = [view_at, view_dist * 1.25, view_yaw, view_tilt + 0.12]          # eases in over the tank
	_move_view(0.0)
	cam.make_current()
	target = Vector3(0, tank.water_h, 0)
	anchor = target + Vector3(0, MOUTH_H, 0)
	tub.position = anchor + Vector3(0, 0.05, 0)
	tank.feed_spot = target
	tank.feeding_time(true)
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
	# the same tub that stands on the shelves, with its lid flipped open
	var g := ItemArt.pen()
	g.at = Transform3D(Basis.IDENTITY, Vector3(0, -0.0425, 0))
	var id := "bloodworms" if chunky else "flakes"
	ItemArt.tub(g, id, Vector3(0.068, 0.1, 0.068), Color(ItemArt.LOOK[id][1]), Color(ItemArt.LOOK[id][2]), true)
	g.commit(tub, ItemArt.material())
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
	full_bar = ProgressBar.new()
	full_bar.show_percentage = false
	full_bar.custom_minimum_size = Vector2(320, 18)
	full_bar.value = 100.0 - start_hunger
	v.add_child(full_bar)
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
	full_bar.value = lerpf(full_bar.value, full, 0.06)
	full_bar.modulate = Color(1.0, 0.75, 0.4).lerp(Color(0.45, 1.0, 0.6), clampf(full / 85.0, 0.0, 1.0))
	var s := "[b]Hold left mouse[/b] to shake in %s, click for a pinch.\n[b]%s%s%s%s[/b] move, [b]wheel[/b] zoom, [b]right mouse[/b] turn, [b]R[/b] reset\n\n" % [
		"meaty chunks" if chunky else "flakes", Game.key_name("move_forward"), Game.key_name("move_left"), Game.key_name("move_back"), Game.key_name("move_right")]
	s += "In the water: [b]%d[/b]     Fish full: [b]%d%%[/b]" % [floating, int(full)]
	if floating > 25 or (full > 92.0 and floating > 6):
		s += "\n[color=#ffb070]That's plenty - leftovers rot and dirty the water.[/color]"
	if info.text != s:
		info.text = s

# ------------------------------------------------------------------ the view
const PANEL_W := 384.0        # screen taken by the panel on the left
const NEAREST := 0.13
var view_at := Vector3.ZERO   # the spot on the water you look at
var view_dist := 1.5
var view_yaw := 0.0
var view_tilt := 0.0
var _now := [Vector3.ZERO, 1.5, 0.0, 0.0]        # where the camera has got to
var _turning := false
var _mouse := Vector2(-1, -1)

func _panel_share() -> float:
	return clampf(PANEL_W / maxf(get_viewport().get_visible_rect().size.x, 1.0), 0.0, 0.5)

func _half_width() -> float:
	var vs := get_viewport().get_visible_rect().size
	return tan(deg_to_rad(cam.fov * 0.5)) * vs.x / maxf(vs.y, 1.0)

func _farthest() -> float:
	return maxf(tank.W * 0.56 / (1.0 - _panel_share()) / _half_width() + tank.D * 0.35, 0.8)

func _reset_view() -> void:
	view_at = Vector3.ZERO
	view_dist = _farthest()
	view_yaw = 0.0
	view_tilt = 0.0

func _zoom(k: float) -> void:
	var was := view_dist
	view_dist = clampf(view_dist * k, NEAREST, _farthest())
	if k < 1.0:                       # towards what you point at
		view_at = view_at.lerp(Vector3(target.x, 0, target.z), 1.0 - view_dist / was)
	_keep_view()

func _keep_view() -> void:
	view_at.x = clampf(view_at.x, -tank.W * 0.5 + 0.05, tank.W * 0.5 - 0.05)
	view_at.z = clampf(view_at.z, -tank.D * 0.5 + 0.04, tank.D * 0.5 - 0.04)

func _move_view(delta: float) -> void:
	if not cam.is_inside_tree():
		return
	var go := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if go != Vector2.ZERO:
		view_at += Vector3(go.x, 0, go.y).rotated(Vector3.UP, view_yaw) * (0.12 + view_dist * 0.6) * delta
		_keep_view()
	var k := 1.0 - exp(-delta * 9.0)
	_now = [(_now[0] as Vector3).lerp(view_at, k), lerpf(_now[1], view_dist, k), lerpf(_now[2], view_yaw, k), lerpf(_now[3], view_tilt, k)]
	var at: Vector3 = _now[0]
	var dist: float = _now[1]
	var yaw: float = _now[2]
	# from afar over the rim, close by lower across the water, where the ripples and the floating flakes show best
	var near := 1.0 - clampf((dist - NEAREST) / maxf(_farthest() - NEAREST, 0.01), 0.0, 1.0)
	var pitch := clampf(lerpf(0.72, 0.52, near * near) + float(_now[3]), 0.16, 1.35)
	var back := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var c: Vector3 = tank.water_root.position + Vector3(at.x, tank.water_h - 0.12 * tank.H * (1.0 - near), at.z)
	var eye := c + back * dist
	# never through the lid standing open at the back
	eye.z = maxf(eye.z, -tank.D * 0.5 + 0.1)
	cam.transform = Transform3D(Basis.looking_at(c - eye, Vector3.UP), eye)
	cam.h_offset = -_panel_share() * dist * _half_width()       # centred in what the panel leaves free
	if _mouse.x >= 0.0:
		_aim(_mouse)                  # the tub stays under the mouse while the view moves

func _unhandled_input(event: InputEvent) -> void:
	if finished:
		return
	if event is InputEventMouseMotion:
		if _turning:
			view_yaw = clampf(view_yaw - event.relative.x * 0.005, -1.1, 1.1)
			view_tilt = clampf(view_tilt + event.relative.y * 0.004, -0.55, 0.75)
		else:
			_mouse = event.position
			_aim(event.position)
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if event.pressed:
			var turns: float = event.factor if event.factor > 0.0 else 1.0
			_zoom(pow(0.86 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 0.86, turns))
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_turning = event.pressed
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		_reset_view()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_mouse = event.position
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
		b.scale = Vector3.ONE * (randf_range(0.8, 1.15) if randf() < 0.7 else randf_range(0.4, 0.75))       # flakes and crumbs
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(b)
		b.global_position = tub.to_global(hole)
		b.quaternion = Quaternion(Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5).normalized(), randf() * TAU)
		var v := up * randf_range(0.02, 0.06) + Vector3(randfn(0.0, 0.1), 0, randfn(0.0, 0.1))   # a loose scatter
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
	tank.feed_spot = tank.feed_spot.lerp(target, minf(1.0, delta * 3.0))
	_move_view(delta)
	tilt = move_toward(tilt, 1.0 if pouring else 0.0, delta * 5.0)
	# tip the shaker towards the water and give it a little shake while pouring
	# (your hand: it leans into the way it moves, and shakes in little knocks)
	shake_t += delta
	var move := (target + Vector3(0, MOUTH_H, 0) - anchor)
	sway = sway.lerp(Vector2(move.x, move.z).limit_length(0.12) * 3.2, minf(1.0, delta * 9.0))
	var knock := sin(shake_t * 27.0) * absf(sin(shake_t * 27.0))
	tub.rotation = Vector3(sway.y, 0, -tilt * 2.1 - sway.x + knock * 0.13 * tilt)
	# keep the lid (where the flakes come out) on the cursor: upright it hovers just above that spot,
	# tipped over the lid itself sits there
	anchor = anchor.lerp(target + Vector3(0, MOUTH_H, 0), 1.0 - exp(-delta * 13.0))
	tub.position = anchor - tub.basis * (LID * tilt) + Vector3(0, 0.05 * (1.0 - tilt) + knock * 0.0035 * tilt, 0)
	_fly(delta)
	if pouring and tilt > 0.7:
		pour_acc += delta * (8.0 if chunky else 14.0)
		var n := int(pour_acc)
		if n > 0:
			pour_acc -= n
			_sprinkle(n)
	_update_overlay()

var shake_t := 0.0
var sway := Vector2.ZERO
var _plip_ms := 0

## It meets the water: the skin gives, a ring runs out, and it floats just as it came down.
func _touch_down(b: MeshInstance3D, at: Vector3, v: Vector3) -> void:
	var f: MeshInstance3D = tank.drop_flake(at, chunky, true)
	if not chunky:
		f.mesh = b.mesh
		f.material_override = b.material_override
		f.scale = b.scale
		f.set_meta("sink", float(f.get_meta("sink")) * (0.6 + 0.4 * b.scale.x))
	f.rotation.y = b.rotation.y
	b.queue_free()
	FlakeFloat.start(f, chunky, v.y)
	(f.get_meta("surf") as Dictionary).v = Vector2(v.x, v.z)
	if Time.get_ticks_msec() - _plip_ms > 45:
		_plip_ms = Time.get_ticks_msec()
		var near := clampf(1.0 - (view_dist - NEAREST) / 1.2, 0.0, 1.0)
		Sfx.play("plip", lerpf(-32.0, -17.0, near), randf_range(0.8, 1.35) * (0.6 if chunky else 1.0))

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
		if not chunky:      # flat things slip sideways through the air
			var tip: Vector3 = b.basis.y
			v += Vector3(tip.x, 0, tip.z) * tip.y * 5.0 * delta
		e[1] = v
		b.global_position += v * delta
		var w: Vector3 = e[2]
		b.quaternion = Quaternion(w.normalized(), w.length() * delta) * b.quaternion
		if b.global_position.y <= surf:
			var at: Vector3 = tank.water_root.to_local(b.global_position)
			at.x = clampf(at.x, -tank.W * 0.45, tank.W * 0.45)
			at.z = clampf(at.z, -tank.D * 0.4, tank.D * 0.4)
			at.y = tank.water_h - 0.001
			_touch_down(b, at, v)
			_airborne.remove_at(i)

func finish() -> void:
	if finished:
		return
	finished = true
	tank.feeding_time(false)
	for e in _airborne:          # anything still in the air lands now
		if is_instance_valid(e[0]):
			var at: Vector3 = tank.water_root.to_local(e[0].global_position)
			at.x = clampf(at.x, -tank.W * 0.45, tank.W * 0.45)
			at.z = clampf(at.z, -tank.D * 0.4, tank.D * 0.4)
			at.y = tank.water_h - 0.001
			_touch_down(e[0], at, Vector3.ZERO)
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
