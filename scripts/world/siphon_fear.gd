class_name SiphonFear
extends RefCounted
## What the fish make of the gravel siphon, a big thing that comes down into their home.
##  * Most are scared of it. If it comes at them fast or gets too close they bolt: body bent into a C, a burst of speed,
##    then a glide. If it creeps along they just move aside and keep their distance.
##  * One fish of a shoal bolting sets off the ones beside it, and they all end up bunched together at the far end,
##    facing the tube. Shy ones slip into a cave.
##  * Bottom dwellers lie still and hope for the best until it is nearly on top of them. Shrimp flick away backwards.
##  * Corydoras, loaches, mollies and goldfish soon find out that it stirs up food, and swim along behind it.
##  * Big cichlids, damsels and clownfish think the place is theirs: they face it and make a rush at it.
##  * Neither lasts: after a few seconds behind it, or two or three rushes, they have seen enough and go back to their day.
##  * They get used to it: the longer it goes on without hurting them, the closer they let it come.

const FOLLOW := ["cory", "clown_loach", "kuhli_loach", "molly", "fancy_goldfish", "comet"]
const BOLD := ["oscar", "jack_dempsey", "yellow_lab", "yellowtail_damsel", "clownfish", "black_clown"]
const LEAVE := ["go_door", "go_hide", "hiding", "leave_hide", "mate", "dead"]      # out of its way already, or busy with each other

var tank
var bed
var tube_r := 0.022
var at := Vector3.ZERO
var v := Vector3.ZERO
var mind := {}                # fish -> {nerve, react, wait, lunge, trail}
var _spots := {}              # where a shoal is bolting to: species -> [point, seconds left]
var _still := 0.0
var darts := 0                # for the tests
var trails := 0
var rushes := 0

func _init(t, b, r: float, start: Vector3) -> void:
	tank = t
	bed = b
	tube_r = r
	at = start

func _of(f) -> Dictionary:
	if not mind.has(f):
		mind[f] = {"nerve": 1.0, "react": -1.0, "wait": 0.0, "rush": randf_range(1.0, 4.0), "trail": 0.0, "side": randf_range(-0.9, 0.9),
			"keen": randf_range(3.0, 7.0), "temper": randi_range(2, 3), "later": randf_range(0.0, 5.0)}
	return mind[f]

## The tube comes down through the surface.
func arrive() -> void:
	for f in tank.fish_nodes:
		if is_instance_valid(f) and _flat(f.position - at) < 0.3 + 0.2 * float(f.sp.shy):
			_of(f).react = randf_range(0.05, 0.35)

func step(delta: float, p: Vector3) -> void:
	if delta <= 0.0:
		return
	v = v.lerp((p - at) / delta, 1.0 - exp(-delta * 12.0))
	at = p
	_still = _still + delta if Vector2(v.x, v.z).length() < 0.03 else 0.0
	for k in _spots.keys():
		_spots[k][1] -= delta
		if _spots[k][1] <= 0.0:
			_spots.erase(k)
	for f in tank.fish_nodes:
		if is_instance_valid(f) and not f.is_queued_for_deletion() and not f.data.dead:
			_one(f, delta)

func _one(f, delta: float) -> void:
	var off := Vector3(f.position.x - at.x, 0, f.position.z - at.z)
	var d := off.length()
	var away: Vector3 = off / d if d > 0.001 else Vector3.RIGHT
	# the tube is solid: nothing swims through it
	var room: float = tube_r + f.L * 0.17 * f.scale.x
	if d < room and not f.state in ["hiding", "go_hide"]:
		var q: Vector3 = f.position + away * minf(room - d, delta * 0.7)
		f.position = q if f.crawler else tank.clamp_point(q, f.L * 0.3)
	if f.sp.shape in ["jelly", "snail"] or f.data.sick or f.state in LEAVE:
		return
	var m := _of(f)
	m.wait = maxf(0.0, m.wait - delta)
	m.nerve = maxf(0.4, m.nerve - delta * (0.09 if f.data.sp in FOLLOW else 0.018))
	if m.react >= 0.0:           # it has seen it; a moment later it is off
		m.react -= delta
		if m.react < 0.0:
			_bolt(f, m, away)
		return
	var coming := maxf(0.0, Vector2(v.x, v.z).dot(Vector2(away.x, away.z)))
	var late: bool = f.sp.zone == "bottom" and not f.data.sp in FOLLOW
	var reach: float = (0.10 + minf(f.L, 0.3) + 0.12 * float(f.sp.shy)) * lerpf(0.35, 1.0, m.nerve) * (1.0 + minf(coming * 1.6, 1.0))
	if late:
		reach *= 0.55
	reach = minf(reach, tank.W * 0.3) + tube_r
	m.later -= delta
	if f.data.sp in FOLLOW and m.nerve < 0.75 and coming < 0.3:
		if _trail(f, m, delta):
			return
		reach = tube_r + f.L * 0.4 + 0.012          # not worried any more, only out of its way
	elif f.data.sp in BOLD and m.temper > 0 and not Game.is_fry(f.data):
		if d < reach * 1.5 + f.L and coming < 0.5:
			_stand_up(f, m, delta, away, d)
			return
	if d > reach or m.wait > 0.0:
		return
	var close: bool = d < tube_r + (reach - tube_r) * 0.4
	if m.nerve > 0.5 and (coming > 0.22 or close):
		m.react = randf_range(0.03, 0.14)         # fish answer within a tenth of a second or so
		if f.sp.school and not f.crawler:
			tank.shoal(f.data.sp).scare()          # afterwards they stay close together for a while
		if f.sp.school:
			for g in tank.fish_nodes:
				if g != f and is_instance_valid(g) and g.data.sp == f.data.sp and not g.data.dead and not g.data.sick and not g.state in LEAVE and g.position.distance_to(f.position) < 0.16 + f.L * 2.0:
					var o := _of(g)
					if o.react < 0.0 and o.wait <= 0.0:
						o.react = randf_range(0.08, 0.26)
	else:                         # no hurry: it only moves aside
		_go(f, _spot(f), 1.5, randf_range(1.2, 2.2))
		m.wait = randf_range(0.5, 0.9)

func _go(f, to: Vector3, pace: float, secs: float) -> void:
	f.be_wary(to, pace, secs, at)

## Gone in a flash.
func _bolt(f, m: Dictionary, away: Vector3) -> void:
	m.wait = randf_range(0.45, 0.8)
	m.nerve = maxf(0.4, m.nerve - 0.07)
	darts += 1
	if f.crawler:                 # a flick of the tail: backwards, up and down again
		_go(f, tank.clamp_point(f.position + away * randf_range(0.05, 0.1), f.L), 7.0, 0.5)
		return
	# one that lives in holes, with a cave on the far side
	if randf() < f.nature("cave") * 1.6:
		var hp = tank.get_hide_point(f.L)
		if hp != null and _flat(hp.door - at) > maxf(0.12, _flat(f.position - at)) and _clear_way(f.position, hp.door):
			f.bolt_home(hp)
			return
	if bed and f.position.y < tank.floor_y() + f.L * 0.5:          # up from the bottom in a puff of dirt
		bed.push(Vector3(f.position.x, tank.floor_y(), f.position.z), f.L * 0.25 + 0.004, 0.02, Vector3.ZERO, 0.5)
	_go(f, _spot(f), 3.6, randf_range(1.6, 3.4))

func _flat(q: Vector3) -> float:
	return Vector2(q.x, q.z).length()

## Doesn't lead past the tube?
func _clear_way(a: Vector3, b: Vector3) -> bool:
	var p := Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
	return p.distance_to(Vector2(at.x, at.z)) > minf(_flat(a - at) * 0.75, 0.1)

## Somewhere far from the tube that can be reached without passing it. A shoal goes to one place together.
func _spot(f) -> Vector3:
	var shoal: bool = f.sp.school and not f.crawler
	if shoal and _spots.has(f.data.sp) and _clear_way(f.position, _spots[f.data.sp][0]):
		return _beside(f, _spots[f.data.sp][0])
	var best: Vector3 = f.position
	var top := -INF
	for k in range(12):
		var q: Vector3 = tank.random_point(f.sp.zone if not f.crawler else "bottom", f.L)
		var s: float = minf(_flat(q - at), 0.65) * 1.6 - 0.35 * q.distance_to(f.position) - (0.0 if _clear_way(f.position, q) else 1.5)
		if s > top:
			top = s
			best = q
	if not f.crawler and (f.nature("leaf") > 0.0 or f.nature("weave") > 0.0):             # small fish trust the plants more than open water
		var cover: Vector3 = tank.cover_from(best, at, f.L)
		if cover != Vector3.INF and _flat(cover - at) > 0.2 and _clear_way(f.position, cover):
			best = cover
	if shoal:
		_spots[f.data.sp] = [best, 1.2]
		return _beside(f, best)
	return best

## Its place in the bunch: scared shoals draw close.
func _beside(f, p: Vector3) -> Vector3:
	var a: float = f.phase * 2.4
	return tank.clamp_point(p + Vector3(cos(a), sin(f.phase * 5.0) * 0.6, sin(a)) * f.L * (0.7 + 0.15 * f.phase), f.L)

## Behind the tube, nose to the stirred-up gravel. True while it does.
func _trail(f, m: Dictionary, delta: float) -> bool:
	if m.keen <= 0.0 or m.later > 0.0:            # bored with it, or hasn't noticed yet
		return false
	m.trail -= delta
	if m.trail < -3.0:
		m.trail = randf_range(2.5, 5.0)
	if m.trail <= 0.0 or _still > 2.5 or f.state in ["eat", "chew", "spew"]:
		return false
	m.keen -= delta
	var dir := Vector3(v.x, 0, v.z)
	if dir.length() > 0.05:
		m["dir"] = dir.normalized()
	var back: Vector3 = -(m.get("dir", Vector3.RIGHT) as Vector3)
	var to: Vector3 = at + back.rotated(Vector3.UP, m.side * 1.2) * (tube_r + 0.07 + f.L * (1.0 + 0.6 * absf(m.side)))
	to.y = tank.floor_y() + f.L * (0.12 if f.sp.zone == "bottom" else 0.45)
	to = tank.clamp_point(to, f.L * 0.5)
	if not _clear_way(f.position, to) and _flat(f.position - at) < tube_r + f.L:
		return false
	if m.wait <= 0.0:
		trails += 1
		m.wait = 0.3
	f.be_wary(to, clampf(0.6 + f.position.distance_to(to) * 3.5, 0.6, 1.3), 0.4, at, true)          # no hurry: it ambles along
	return true

## Its own ground: face it, back off only when pushed, and now and then a rush at it.
func _stand_up(f, m: Dictionary, delta: float, away: Vector3, d: float) -> void:
	m.rush -= delta
	var y: float = clampf(tank.floor_y() + f.L * 0.7, tank.floor_y() + 0.02, tank.water_h - 0.03)
	if m.rush <= 0.0:
		m.rush = randf_range(3.0, 5.5)
		m.temper -= 1
		m.wait = 0.35
		rushes += 1
		_go(f, tank.clamp_point(Vector3(at.x, y, at.z) + away * (tube_r + f.L * 0.62), f.L * 0.5), 4.0, 0.35)
	elif m.wait <= 0.0:
		m.wait = 0.25
		var keep: float = tube_r + f.L * 1.5
		_go(f, tank.clamp_point(Vector3(at.x, y, at.z) + away * keep, f.L * 0.5), 1.5 if d < keep else 0.6, 0.6)
