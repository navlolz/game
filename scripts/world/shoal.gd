class_name Shoal
extends RefCounted
## Fish that live in groups, and only those (Data.FISH "school"). Two ways of being together, as in the studies:
##   shoal   settled: loosely together, every fish busy with its own things and heading its own way. A fish minds one or
##           two neighbours: closer than two body lengths it brakes, farther off it is drawn to them (Herbert-Read 2011;
##           rummy-nose tetras, Bristol 2017)
##   school  new in the tank, startled or moving on: close together, all facing the same way. As they settle in they
##           school less and less, and big groups less than small ones (zebrafish, Miller & Gerlai 2012)
## Nobody is the boss: whoever is in front sets the way until another one is. Fish without company are nervous:
## neon tetras, minnows and tiger barbs do best in larger groups (Saxby 2010).
const ENOUGH := 6
## Those seen swimming as one, all turned the same way. The others only keep company. [S] study, [R] reference, [K] keepers
const ONE_WAY := {
	"neon_tetra": 1.0, "cardinal_tetra": 1.0,       # [S] Saxby 2010 (neon); the cardinal is its close relative
	"zebra_danio": 1.0,                             # [S]
	"harlequin": 1.0,                               # [R]
	"rainbow": 0.8,                                 # [S] prefers the company of its like
	"green_chromis": 0.8,                           # [S] Nadler 2016: calmer and cheaper to live in a shoal
	"cory": 0.4,                                    # [S] bronze corys move together, nudging each other
}
var tank
var sp := ""
var len := 0.05
var schooling := false
var left := 0.0                 # seconds until it changes over
var excited := 1.0              # 1 new here or just frightened .. 0 at home
var at := Vector3.ZERO          # the middle of the school as it travels
var way := Vector3.RIGHT
var goal := Vector3.ZERO
var n := 0
var _step := -1
var _members := []

func _init(t, kind: String) -> void:
	tank = t
	sp = kind
	left = randf_range(6.0, 14.0)
	schooling = true

static func lonely(t, kind: String) -> bool:
	if not Data.FISH[kind].school or Data.FISH[kind].shape == "shrimp":
		return false
	var k := 0
	for f in t.td.fish:
		if f.sp == kind and not f.dead:
			k += 1
	return k > 0 and k < ENOUGH

func scare() -> void:
	excited = 1.0
	if n >= 3 and ONE_WAY.has(sp) and not schooling:
		_members = _members.filter(func(f): return is_instance_valid(f))
		if not _members.is_empty():
			_begin()

func _begin() -> void:
	schooling = true
	left = randf_range(8.0, 16.0) * (0.6 + excited)
	at = Vector3.ZERO
	var ahead := Vector3.ZERO
	for f in _members:
		at += f.position
		ahead += f.vel
	at /= maxf(_members.size(), 1.0)
	ahead.y = 0.0
	way = ahead.normalized() if ahead.length() > 0.01 else Vector3(1.0 if at.x < 0.0 else -1.0, 0, 0)
	_new_goal()

func _new_goal() -> void:
	var zone: String = Data.FISH[sp].zone
	goal = tank.random_point(zone, len)
	goal.x = absf(goal.x) * (1.0 if at.x < 0.0 else -1.0)          # up and down the length of the tank
	if absf(goal.x) < tank.W * 0.2:
		goal.x = tank.W * 0.3 * (1.0 if at.x < 0.0 else -1.0)
	goal = tank.clamp_point(goal, len * 3.0)

## Once per frame, by whichever fish asks first.
func step(delta: float) -> void:
	if _step == Engine.get_process_frames():
		return
	_step = Engine.get_process_frames()
	_members.clear()
	for f in tank.fish_nodes:
		if is_instance_valid(f) and f.data.sp == sp and not f.data.dead and not f.data.sick and not Game.is_fry(f.data):
			_members.append(f)
	n = _members.size()
	if n == 0:
		return
	len = _members[0].L
	excited = maxf(0.0, excited - delta / 90.0)
	left -= delta
	if n < 3 or not ONE_WAY.has(sp):
		schooling = false
		return
	if at == Vector3.ZERO:
		_begin()
	if left <= 0.0:
		if schooling:
			schooling = false
			left = randf_range(14.0, 34.0) * (1.0 - 0.6 * excited) * (1.0 + 0.04 * n)
		elif randf() < ONE_WAY[sp]:
			_begin()
		else:
			left = 12.0
	if schooling:
		var to := goal - at
		if to.length() < len * 4.0 + 0.03:
			_new_goal()
			to = goal - at
		way = way.slerp(to.normalized(), minf(1.0, delta * 1.3)).normalized() if way.dot(to.normalized()) > -0.98 else way.rotated(Vector3.UP, delta * 2.0)
		way.y = clampf(way.y, -0.3, 0.3)
		at += way.normalized() * _members[0].speed * _members[0].pace * (0.85 + 0.35 * excited) * delta
		at = tank.clamp_point(at, len * 2.0)

## This one's place in the school: a longish, flattish cloud, each about a body length from the next.
func place(f) -> Vector3:
	var i: int = maxi(_members.find(f), 0)
	var a := i * 2.39996
	var r := pow((i + 0.5) / maxf(n, 1.0), 0.5)
	var wide := len * 0.85 * pow(maxf(n, 1.0), 0.42) * (1.25 - 0.3 * excited)
	var flat := Vector3(way.x, 0, way.z).normalized()
	var side := flat.cross(Vector3.UP)
	var bob := Vector3(sin(f.t * 0.7 + f.phase), sin(f.t * 0.9 + f.phase * 2.0) * 0.6, cos(f.t * 0.6 + f.phase * 3.0)) * len * 0.22
	return at + flat * cos(a) * r * wide * 1.5 + side * sin(a) * r * wide * 0.8 + Vector3(0, sin(i * 4.1) * wide * 0.5, 0) + bob

## Loose company: somewhere near the one or two it minds. INF: nobody about.
func company(f) -> Vector3:
	var near = null
	var second = null
	var d0 := INF
	var d1 := INF
	for o in _members:
		if not is_instance_valid(o) or o == f or o.state in ["go_hide", "hiding", "go_door", "leave_hide"]:
			continue
		var d: float = f.position.distance_squared_to(o.position)
		if d < d0:
			second = near
			d1 = d0
			near = o
			d0 = d
		elif d < d1:
			second = o
			d1 = d
	if near == null:
		return Vector3.INF
	var who = second if second != null and randf() < 0.4 else near
	var a := randf() * TAU
	var out := Vector3(cos(a), randf_range(-0.5, 0.5), sin(a)) * len * randf_range(1.8, 4.5)
	return tank.clamp_point(who.position + who.vel * 0.6 + out, len)

## 0..1: how much it brakes for the one right in front of it.
func brake(f) -> float:
	var b := 0.0
	var ahead: Vector3 = f.vel.normalized()
	for o in _members:
		if not is_instance_valid(o) or o == f:      # sold a moment ago
			continue
		var to: Vector3 = o.position - f.position
		var d := to.length()
		if d < len * 2.0 and d > 0.0001 and to.dot(ahead) > 0.3 * d:
			b = maxf(b, 1.0 - d / (len * 2.0))
	return b
