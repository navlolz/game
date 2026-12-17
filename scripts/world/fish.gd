extends Node3D
## A single fish inside a tank. Lives in the tank's water-local space
## (origin = bottom center of the water volume, -Z = forward).

const FISH_SHADER := preload("res://shaders/fish.gdshader")

var tank            # tank.gd node
var data: Dictionary
var sp: Dictionary
var L := 0.06       # visual length
var body_root: Node3D
var tail_pivot: Node3D
var body_mat: ShaderMaterial
var vel := Vector3.ZERO
var target := Vector3.ZERO
var state := "wander"
var timer := 0.0
var t := 0.0
var speed := 0.1
var wag := 0.0
var focus = null          # plant / food node being interacted with
var hide_point := Vector3.ZERO
var crawler := false
var floating := false
var phase := 0.0
var food_alert := -1.0     # seconds until this fish notices freshly dropped food
var look_dir := Vector3.ZERO   # when set, the fish faces this way instead of its travel direction
var bite_pt := Vector3.ZERO    # spot on a leaf being nibbled
var bite_out := Vector3.ZERO   # outward direction from the stem at that spot
var peck_phase := ""
var peck_t := 0.0
var pecks_left := 0
var bites := 0             # food bits eaten since the last feeding (a full fish stops chasing)

func setup(p_tank, p_data: Dictionary) -> void:
	tank = p_tank
	data = p_data
	sp = Data.FISH[data.sp]
	L = clampf(sp.len * 1.7, 0.045, 0.5)
	crawler = sp.shape in ["shrimp", "snail"]
	speed = clampf(0.05 + L * 0.9, 0.06, 0.28)
	if crawler:
		speed = 0.025 if sp.shape == "snail" else 0.05
	phase = randf() * TAU
	_build()
	position = tank.random_point(sp.zone, L)
	target = position
	_pick_action()
	update_look()

func _build() -> void:
	body_root = Node3D.new()
	add_child(body_root)
	body_mat = ShaderMaterial.new()
	body_mat.shader = FISH_SHADER
	body_mat.set_shader_parameter("c1", sp.c1)
	body_mat.set_shader_parameter("c2", sp.c2)
	body_mat.set_shader_parameter("c3", sp.c3)
	body_mat.set_shader_parameter("pattern", sp.pattern)
	body_mat.set_shader_parameter("seed", randf() * 10.0)
	var fin_col: Color = sp.c1.lerp(sp.c2, 0.4)
	fin_col.a = 0.85
	match sp.shape:
		"shrimp":
			_build_shrimp()
			return
		"snail":
			_build_snail()
			return
	var dims := {
		"slim": Vector2(0.32, 0.18), "round": Vector2(0.5, 0.22), "guppy": Vector2(0.3, 0.16),
		"sword": Vector2(0.3, 0.17), "betta": Vector2(0.36, 0.2), "cory": Vector2(0.4, 0.26),
		"pleco": Vector2(0.24, 0.36), "angel": Vector2(0.72, 0.12), "disc": Vector2(0.95, 0.16),
		"gourami": Vector2(0.52, 0.18), "loach": Vector2(0.3, 0.2), "eel": Vector2(0.15, 0.12),
		"fancy": Vector2(0.72, 0.55), "oscar": Vector2(0.55, 0.26), "tang": Vector2(0.8, 0.13),
		"shark": Vector2(0.16, 0.19),
	}
	var dm: Vector2 = dims.get(sp.shape, Vector2(0.35, 0.2))
	var h := dm.x * L
	var w := dm.y * L
	var body := Mk.sphere(body_root, 0.5, body_mat, Vector3.ZERO, Vector3(w, h, L), 14)
	body.name = "Body"
	# eyes
	var er := maxf(L * 0.055, 0.0035)
	for s in [-1, 1]:
		Mk.sphere(body_root, er, Color(0.02, 0.02, 0.02), Vector3(s * w * 0.42, h * 0.12, -L * 0.33), Vector3.ONE, 6)
	if sp.shape == "shark":
		_build_shark(h, w, fin_col)
		return
	# tail
	tail_pivot = Node3D.new()
	tail_pivot.position = Vector3(0, 0, L * 0.45)
	body_root.add_child(tail_pivot)
	var ts := L * 0.32
	var tail_col: Color = fin_col
	match sp.shape:
		"guppy":
			ts = L * 0.55
			tail_col = sp.c3
			tail_col.a = 0.9
		"betta":
			ts = L * 0.7
			tail_col = sp.c2.lerp(sp.c1, 0.3)
			tail_col.a = 0.85
		"fancy":
			ts = L * 0.6
			tail_col = Color(sp.c1.r, sp.c1.g, sp.c1.b, 0.7)
		"eel", "loach":
			ts = L * 0.18
		"pleco", "cory":
			ts = L * 0.25
	Mk.fan(tail_pivot, [Vector3.ZERO, Vector3(0, ts * 0.9, ts * 1.1), Vector3(0, ts * 0.15, ts * 0.75),
		Vector3(0, -ts * 0.15, ts * 0.75), Vector3(0, -ts * 0.9, ts * 1.1)], tail_col)
	if sp.shape == "sword":
		Mk.fan(tail_pivot, [Vector3(0, -ts * 0.5, ts * 0.5), Vector3(0, -ts * 0.9, ts * 1.1),
			Vector3(0, -ts * 0.75, ts * 2.4)], Color(0.1, 0.1, 0.1))
	# dorsal fin
	var dh := h * 0.35
	if sp.shape in ["angel", "betta"]:
		dh = h * 0.9
	elif sp.shape == "tang":
		dh = h * 0.25
	Mk.fan(body_root, [Vector3(0, h * 0.4, -L * 0.15), Vector3(0, h * 0.45 + dh, L * 0.12),
		Vector3(0, h * 0.35, L * 0.3)], fin_col)
	# anal / bottom fin for tall shapes
	if sp.shape in ["angel", "betta", "disc", "tang", "gourami"]:
		var ah := h * (0.9 if sp.shape in ["angel", "betta"] else 0.3)
		Mk.fan(body_root, [Vector3(0, -h * 0.35, -L * 0.05), Vector3(0, -h * 0.45 - ah, L * 0.2),
			Vector3(0, -h * 0.3, L * 0.32)], fin_col)
	if sp.shape == "gourami":  # feeler fins
		for s in [-1, 1]:
			Mk.fan(body_root, [Vector3(s * w * 0.3, -h * 0.3, -L * 0.2), Vector3(s * w * 0.35, -h * 0.9, L * 0.1),
				Vector3(s * w * 0.3, -h * 0.85, L * 0.12)], sp.c2)
	if sp.shape in ["pleco", "cory"]:  # whiskers / flat belly
		Mk.box(body_root, Vector3(w * 0.8, h * 0.08, L * 0.6), sp.c2, Vector3(0, -h * 0.45, 0))
	# pectoral fins
	for s in [-1, 1]:
		Mk.fan(body_root, [Vector3(s * w * 0.45, -h * 0.1, -L * 0.15), Vector3(s * w * 0.9, -h * 0.25, -L * 0.02),
			Vector3(s * w * 0.6, -h * 0.3, L * 0.05)], fin_col)

## Shark: pointed snout, gill slits, tall first dorsal, small second dorsal, wide flat pectorals
## and a tail with a long upper lobe. Blacktips get black fin tips.
func _build_shark(h: float, w: float, fin_col: Color) -> void:
	fin_col.a = 1.0
	var fc: Color = sp.c1.darkened(0.1)
	var tipc: Color = sp.c3 if data.sp == "blacktip_shark" else fc
	# tapered tail stock and snout
	Mk.sphere(body_root, 0.5, body_mat, Vector3(0, h * 0.02, L * 0.42), Vector3(w * 0.5, h * 0.5, L * 0.45), 10)
	Mk.sphere(body_root, 0.5, body_mat, Vector3(0, -h * 0.05, -L * 0.42), Vector3(w * 0.7, h * 0.55, L * 0.25), 10)
	for k in range(3):   # gill slits
		for s in [-1, 1]:
			Mk.box(body_root, Vector3(0.001, h * 0.4, L * 0.006), Color(0.15, 0.15, 0.15), Vector3(s * w * 0.49, 0, -L * 0.2 + k * L * 0.03))
	# first dorsal (tall, swept back) + second dorsal
	Mk.fan(body_root, [Vector3(0, h * 0.45, -L * 0.12), Vector3(0, h * 1.25, L * 0.08), Vector3(0, h * 0.45, L * 0.1)], fc)
	if tipc != fc:
		Mk.fan(body_root, [Vector3(0, h * 1.0, L * 0.0), Vector3(0, h * 1.25, L * 0.08), Vector3(0, h * 0.98, L * 0.06)], tipc)
	Mk.fan(body_root, [Vector3(0, h * 0.3, L * 0.3), Vector3(0, h * 0.6, L * 0.4), Vector3(0, h * 0.25, L * 0.42)], fc)
	# wide pectoral fins held out flat like wings
	for s in [-1, 1]:
		Mk.fan(body_root, [Vector3(s * w * 0.4, -h * 0.3, -L * 0.22), Vector3(s * w * 2.4, -h * 0.75, L * 0.0),
			Vector3(s * w * 0.45, -h * 0.35, -L * 0.04)], fc)
		if tipc != fc:
			Mk.fan(body_root, [Vector3(s * w * 2.0, -h * 0.68, -L * 0.03), Vector3(s * w * 2.4, -h * 0.75, L * 0.0),
				Vector3(s * w * 2.0, -h * 0.7, L * 0.0)], tipc)
		# pelvic fins
		Mk.fan(body_root, [Vector3(s * w * 0.3, -h * 0.4, L * 0.18), Vector3(s * w * 0.9, -h * 0.6, L * 0.28),
			Vector3(s * w * 0.3, -h * 0.35, L * 0.28)], fc)
	# heterocercal tail: long upper lobe
	tail_pivot = Node3D.new()
	tail_pivot.position = Vector3(0, h * 0.05, L * 0.62)
	body_root.add_child(tail_pivot)
	var ts := L * 0.35
	Mk.fan(tail_pivot, [Vector3.ZERO, Vector3(0, ts * 0.75, ts * 0.95), Vector3(0, ts * 0.6, ts * 1.05),
		Vector3(0, ts * 0.05, ts * 0.35), Vector3(0, -ts * 0.4, ts * 0.45), Vector3(0, -ts * 0.1, ts * 0.05)], fc)
	if tipc != fc:
		Mk.fan(tail_pivot, [Vector3(0, ts * 0.6, ts * 0.85), Vector3(0, ts * 0.75, ts * 0.95), Vector3(0, ts * 0.6, ts * 1.05)], tipc)

func _build_shrimp() -> void:
	for i in range(5):
		var z := -L * 0.35 + i * L * 0.17
		var r := L * (0.16 - i * 0.018)
		Mk.sphere(body_root, r, body_mat, Vector3(0, L * 0.12 - absf(i - 1.5) * L * 0.02, z), Vector3(0.9, 1.0, 1.1), 8)
	tail_pivot = Node3D.new()
	tail_pivot.position = Vector3(0, L * 0.08, L * 0.45)
	body_root.add_child(tail_pivot)
	var c: Color = sp.c1
	c.a = 0.9
	Mk.fan(tail_pivot, [Vector3.ZERO, Vector3(-L * 0.12, 0, L * 0.15), Vector3(L * 0.12, 0, L * 0.15)], c)
	for s in [-1, 1]:  # antennae + legs
		Mk.fan(body_root, [Vector3(s * L * 0.03, L * 0.15, -L * 0.45), Vector3(s * L * 0.25, L * 0.35, -L * 1.0),
			Vector3(s * L * 0.26, L * 0.36, -L * 0.98)], c)
		for k in range(3):
			Mk.fan(body_root, [Vector3(s * L * 0.05, L * 0.05, -L * 0.2 + k * L * 0.12),
				Vector3(s * L * 0.15, -L * 0.04, -L * 0.18 + k * L * 0.12), Vector3(s * L * 0.15, -L * 0.04, -L * 0.15 + k * L * 0.12)], c)

func _build_snail() -> void:
	Mk.sphere(body_root, 0.5, body_mat, Vector3(0, L * 0.45, L * 0.05), Vector3(L * 0.8, L * 0.9, L * 0.9), 12)
	Mk.sphere(body_root, 0.5, sp.c2, Vector3(0, L * 0.1, -L * 0.15), Vector3(L * 0.45, L * 0.25, L * 1.1), 10)
	for s in [-1, 1]:
		Mk.cyl(body_root, L * 0.02, L * 0.03, L * 0.35, sp.c2, Vector3(s * L * 0.1, L * 0.25, -L * 0.6), 5).rotation.x = -0.6
	tail_pivot = Node3D.new()
	body_root.add_child(tail_pivot)

# ------------------------------------------------------------------ behaviour
func _pick_action() -> void:
	focus = null
	timer = randf_range(2.0, 5.0)
	if data.dead:
		state = "dead"
		return
	if data.sick:
		state = "sick"
		target = tank.random_point("bottom", L)
		timer = randf_range(3.0, 6.0)
		return
	if _go_for_food():
		return
	if Game.is_fry(data) and not crawler:
		# babies stay low and tucked into plants and caves
		var r0 := randf()
		var hp0 = tank.get_hide_point(L) if r0 < 0.3 else null
		if hp0 != null:
			state = "go_hide"
			hide_point = hp0
			target = hp0
			timer = 8.0
			return
		var pl0 = tank.get_random_plant() if r0 < 0.8 else null
		if pl0 != null:
			focus = pl0
			state = "go_plant"
			target = tank.plant_touch_point(pl0, L, crawler)
			timer = 8.0
			return
		state = "wander"
		target = tank.random_point("bottom", L)
		return
	# clownfish host in an anemone: they spend most of their time nestled in its tentacles
	if data.sp in ["clownfish", "black_clown"] and randf() < 0.75:
		var an = tank.get_anemone()
		if an != null:
			focus = an
			state = "host"
			target = an.position + Vector3(0, an.get_meta("h", 0.1) * 0.6, 0)
			timer = randf_range(6.0, 12.0)
			return
	var r := randf()
	var shy: float = sp.shy
	var play: float = sp.playful
	if r < shy * 0.35:
		var hp = tank.get_hide_point(L)
		if hp != null:
			state = "go_hide"
			hide_point = hp
			target = hp
			timer = 10.0
			return
	# playful swimmers love the filter current: they hold position in it, let it carry them, swim back
	if not crawler and tank.flow_power > 0.0 and randf() < play * 0.3 + 0.05:
		state = "current"
		timer = randf_range(5.0, 10.0)
		return
	r = randf()
	if r < play * 0.45:
		var pl = tank.get_random_plant()
		if pl != null:
			focus = pl
			state = "go_plant"
			target = tank.plant_touch_point(pl, L, crawler)
			timer = 10.0
			return
	state = "wander"
	if sp.school and not crawler:
		var leader = tank.school_leader(data.sp, self)
		if leader != null and leader != self:
			target = tank.clamp_point(leader.target + Vector3(randf_range(-1, 1), randf_range(-0.4, 0.4),
				randf_range(-1, 1)) * L * 2.5, L)
			return
	target = tank.random_point(sp.zone if not crawler else "bottom", L)
	if shy > 0.5 and tank.flow_at(target).length() > tank.flow_power * 0.35:
		target = tank.random_point(sp.zone if not crawler else "bottom", L)

## Food just hit the water: dart over after a short reaction time.
func on_food() -> void:
	bites = 0
	if not data.dead:
		food_alert = randf_range(0.15, 1.2) * (2.0 if data.sick else 1.0)

## Pick a food bit to chase. Surface and midwater fish go for falling flakes, bottom dwellers
## (corys, plecos, loaches, shrimp, snails) clean up what has landed on the gravel.
func _go_for_food() -> bool:
	if tank.food_bits.is_empty():
		return false
	var bottom: bool = crawler or sp.zone == "bottom"
	var full_at := 2 if Game.is_fry(data) else (8 if bottom else 3)
	var keen := 0.25 if data.sick else (0.95 if float(data.hunger) > 8.0 else 0.6)
	if bites >= full_at:
		return false
	if randf() > keen:
		return false
	var best = null
	var best_d := INF
	for b in tank.food_bits:
		if not is_instance_valid(b):
			continue
		var landed: bool = b.get_meta("landed", false)
		if bottom and not landed and (crawler or float(data.hunger) < 60.0):
			continue   # bottom dwellers wait for food to reach the gravel
		var d: float = position.distance_to(b.position) + randf() * 0.05
		if bottom != landed:
			d += 0.25 if bottom else 0.12   # prefer their own layer, but anyone will take an easy bite
		if d < best_d:
			best_d = d
			best = b
	if best == null:
		return false
	focus = best
	state = "eat"
	timer = 6.0
	return true

func _process(delta: float) -> void:
	t += delta
	if food_alert > 0.0:
		food_alert -= delta
		if food_alert <= 0.0 and not data.dead and state != "eat":
			_pick_action()
	if body_mat:
		body_mat.set_shader_parameter("sick", 1.0 if data.sick and not data.dead else 0.0)
		body_mat.set_shader_parameter("dead", 1.0 if data.dead else 0.0)
	if data.dead:
		_process_dead(delta)
		return
	timer -= delta
	_update_growth()
	var spd := speed * (0.35 if data.sick else 1.0) * clampf(data.health / 60.0, 0.4, 1.0)
	if Game.is_fry(data):
		spd *= 0.75
	var flow: Vector3 = tank.flow_at(position)
	var riding := false
	var direct := false
	look_dir = Vector3.ZERO
	match state:
		"current":
			# hold just downstream of the outflow, nose into the current
			var hold: Vector3 = tank.clamp_point(tank.flow_src + tank.flow_dir * (0.05 + L) +
				Vector3(sin(phase) * 0.04, cos(phase * 1.7) * 0.02, 0), L)
			riding = fmod(t + phase, 3.2) < 1.1      # every few seconds, relax and get swept along
			target = position if riding else hold
			spd *= 1.4
			if timer <= 0.0:
				_pick_action()
		"wander", "sick":
			if position.distance_to(target) < L * 0.5 or timer <= 0.0:
				_pick_action()
		"eat":
			if focus == null or not is_instance_valid(focus):
				_pick_action()
			else:
				target = tank.clamp_point(focus.position, L)
				spd *= 1.8
				if position.distance_to(target) < L * 0.6 + 0.012:
					tank.eat_food(focus, self)
					bites += 1
					_pick_action()   # usually straight on to the next bite while food lasts
				elif timer <= 0.0:
					_pick_action()
		"go_hide":
			spd *= 0.8
			if position.distance_to(hide_point) < L * 0.4:
				state = "hiding"
				timer = randf_range(4.0, 10.0)
			elif timer <= 0.0:
				_pick_action()
		"hiding":
			target = hide_point + Vector3(sin(t * 0.7) * L * 0.2, 0, 0)
			spd *= 0.2
			if timer <= 0.0:
				_pick_action()
		"go_plant":
			if focus == null or not is_instance_valid(focus):
				_pick_action()
			elif position.distance_to(target) < L * 0.5:
				state = "peck" if randf() < 0.6 else "play"
				timer = randf_range(3.0, 6.0)
				if state == "peck" and not crawler:
					pecks_left = randi_range(2, 5)
					_new_bite_spot()
			elif timer <= 0.0:
				_pick_action()
		"peck":
			if focus == null or not is_instance_valid(focus):
				_pick_action()
			elif crawler:
				# shrimp and snails graze at the base of the plant
				target = position
				if fmod(t + phase, 1.2) < delta:
					tank.wiggle_plant(focus)
				if timer <= 0.0:
					_pick_action()
			else:
				_do_peck(delta)
				spd = _peck_speed
				direct = peck_phase != "line"   # line up smoothly, then precise dart-bite-back moves
		"host":
			if focus == null or not is_instance_valid(focus):
				_pick_action()
			else:
				# snuggle and wriggle through the tentacles, never straying far
				var c: Vector3 = focus.position
				var hh: float = focus.get_meta("h", 0.1)
				var ang := t * 2.3 + phase
				var rad := 0.025 + 0.015 * sin(t * 0.9 + phase)
				target = tank.clamp_point(Vector3(c.x + cos(ang) * rad, c.y + hh * (0.45 + 0.25 * sin(t * 1.3 + phase)),
					c.z + sin(ang) * rad), L)
				if fmod(t, 1.1) < 0.03:
					tank.wiggle_plant(focus)
				if timer <= 0.0:
					_pick_action()
		"play":
			if focus == null or not is_instance_valid(focus):
				_pick_action()
			else:
				var c: Vector3 = focus.position
				var ang := t * 1.6 + phase
				var rad := maxf(0.06, L * 1.2)
				target = tank.clamp_point(Vector3(c.x + cos(ang) * rad, clampf(position.y, c.y + 0.03, c.y + focus.get_meta("h", 0.2)),
					c.z + sin(ang) * rad), L)
				if fmod(t, 0.8) < 0.03:
					tank.wiggle_plant(focus)
				if timer <= 0.0:
					_pick_action()
	if crawler:
		target.y = tank.floor_y() + L * 0.05
	var to := target - position
	var desired := Vector3.ZERO
	if to.length() > 0.001:
		desired = to.normalized() * spd * clampf(to.length() / (L * 1.5), 0.25, 1.0)
	if direct:
		# precise moves (lining up a bite): no drifting, stop right on the target
		if to.length() <= spd * delta:
			vel = to / maxf(delta, 0.0001)
		else:
			vel = to.normalized() * spd
	else:
		vel = vel.lerp(desired, clampf(delta * 2.5, 0, 1))
	position += vel * delta
	# the current pushes the fish: small and weak swimmers more, bottom crawlers hardly at all
	if state not in ["hiding", "go_hide"] and not direct:
		var drift := clampf(0.05 / L, 0.3, 1.0)
		if crawler:
			drift = 0.08
		if data.sick:
			drift *= 1.6
		if riding:
			drift *= 2.2
		position += flow * drift * delta
	if state != "hiding" and state != "go_hide":
		position = tank.clamp_point(position, L * 0.5)
	if crawler:
		position.y = tank.floor_y() + L * 0.02
	update_look(delta)
	var swim := clampf(vel.length() / maxf(speed, 0.01), 0.15, 1.6)
	if tail_pivot:
		tail_pivot.rotation.y = sin(t * (6.0 + swim * 9.0) + phase) * (0.25 + 0.25 * swim)
	body_root.position.y = sin(t * 2.0 + phase) * L * 0.03
	var tilt := 0.0
	if data.sick:
		tilt = 0.5 + sin(t * 1.3) * 0.2
	body_root.rotation.z = lerpf(body_root.rotation.z, tilt, delta * 2.0)

## Fry start tiny and grow; pregnant females get a rounder belly.
func _update_growth() -> void:
	if Game.is_fry(data):
		var grow_h: float = Data.BREED.get(data.sp, {}).get("grow", 48.0)
		scale = Vector3.ONE * lerpf(0.28, 0.85, clampf(float(data.age) / grow_h, 0.0, 1.0))
	elif scale.x < 0.999:
		scale = Vector3.ONE
	var belly := 1.0
	if data.has("gravid"):
		var tot: float = data.get("gest_total", 20.0)
		belly = 1.0 + 0.4 * clampf(1.0 - float(data.gravid) / tot, 0.0, 1.0)
	body_root.scale.x = belly

var _peck_speed := 0.0

func _mouth_off() -> float:
	return L * 0.5 * scale.x

func _new_bite_spot() -> void:
	# pick a spot whose hover point isn't blocked by the glass, so the mouth can really reach the leaf
	for i in range(8):
		var r: Array = tank.plant_bite_point(focus, position)
		bite_pt = r[0]
		bite_out = r[1]
		# small plants: bite where a swimming fish can get its mouth (fish can't hug the gravel)
		var touch: Vector3 = bite_pt + bite_out * _mouth_off()
		var lift: float = tank.clamp_point(touch, L * 0.5).y - touch.y
		if lift > 0.0:
			bite_pt.y = minf(bite_pt.y + lift, focus.position.y + float(focus.get_meta("h", 0.1)) + 0.005)
			touch = bite_pt + bite_out * _mouth_off()
		var st: Vector3 = touch + bite_out * (L * 0.45 + 0.012)
		if tank.clamp_point(st, L * 0.5).distance_to(st) < 0.002 and tank.clamp_point(touch, L * 0.5).distance_to(touch) < 0.002:
			break
	peck_phase = "line"
	peck_t = 2.5

## Nibbling: line up facing the leaf, lunge so the mouth touches it, bite (the leaf shakes),
## back off a little, and go again, sometimes moving to another spot on the plant.
func _do_peck(delta: float) -> void:
	peck_t -= delta
	look_dir = -bite_out
	var touch := bite_pt + bite_out * _mouth_off()                 # fish centre when its mouth is on the leaf
	var station := touch + bite_out * (L * 0.45 + 0.012)           # hovering just back from it
	match peck_phase:
		"line":
			target = station
			_peck_speed = maxf(speed * 0.7, 0.04)
			var facing := -transform.basis.z
			if (position.distance_to(station) < L * 0.15 and facing.dot(-bite_out) > 0.93) or peck_t <= 0.0:
				peck_phase = "lunge"
				peck_t = 1.2
		"lunge":
			target = touch
			_peck_speed = maxf(speed * 1.3, 0.12)
			if position.distance_to(touch) < 0.003 or peck_t <= 0.0:
				peck_phase = "bite"
				peck_t = randf_range(0.2, 0.4)
				tank.wiggle_plant(focus)
		"bite":
			target = touch
			_peck_speed = maxf(speed, 0.08)
			# a little tug on the leaf while biting
			look_dir = -bite_out + Vector3(0, sin(peck_t * 40.0) * 0.08, 0)
			if peck_t <= 0.0:
				peck_phase = "back"
				peck_t = randf_range(0.35, 0.7)
		"back":
			target = station
			_peck_speed = maxf(speed * 0.5, 0.03)
			if peck_t <= 0.0:
				pecks_left -= 1
				if pecks_left <= 0:
					_pick_action()
				elif randf() < 0.35:
					_new_bite_spot()
				else:
					peck_phase = "line"
					peck_t = 1.0

func update_look(delta := 1.0) -> void:
	var d := vel
	if look_dir != Vector3.ZERO:
		d = look_dir
	elif state == "current" and tank.flow_power > 0.0:
		d = -tank.flow_dir + vel * 2.0      # face upstream while playing in the current
	if d.length() < 0.004:
		return
	d.y *= 0.5
	if crawler:
		d.y = 0
	if d.length() < 0.001:
		return
	var b := Basis.looking_at(d.normalized(), Vector3.UP)
	var turn := 9.0 if look_dir != Vector3.ZERO else 5.0
	var q := Quaternion(transform.basis.orthonormalized()).slerp(Quaternion(b), clampf(delta * turn, 0, 1))
	transform.basis = Basis(q)

func _process_dead(delta: float) -> void:
	if crawler:
		body_root.rotation.z = lerpf(body_root.rotation.z, PI * 0.5, delta)
		return
	var top: float = tank.water_h - L * 0.3
	position.y = move_toward(position.y, top, delta * 0.03)
	# floating bodies get pushed around by the filter current
	position = tank.clamp_point(position + tank.flow_at(position) * 0.8 * delta, L * 0.5)
	position.y = minf(position.y, top)
	body_root.rotation.z = lerpf(body_root.rotation.z, PI, delta * 0.8)
	if tail_pivot:
		tail_pivot.rotation.y = 0.0
