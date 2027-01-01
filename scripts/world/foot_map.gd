class_name FootMap
extends RefCounted
## Where people can walk. A fine map of the floor (12.5 cm) that knows for every spot how far the nearest thing is.
## Routes keep an arm's length from furniture where there is room, squeeze through where there isn't, go round boxes,
## the hand truck and people who stand still, and take their corners in a curve instead of on the spot.

const CELL := 0.125
const BODY := 0.25             # closer than this to anything: nobody fits
const BERTH := 0.62            # further away than this: as good as any other spot
const LEFT := -17.0
const BACK := -11.0
const FRONT := 13.0

var w := 0
var h := 0
var dist := PackedFloat32Array()        # metres to the nearest thing
var grid: AStarGrid2D
var extra := {}                         # cell -> what it costs on top just now (boxes, people); INF = not at all

## `things` = [[Transform3D of the box, half size], ...]
func build(things: Array, right: float) -> void:
	w = int(ceilf((right + 9.0 - LEFT) / CELL))
	h = int(ceilf((FRONT - BACK) / CELL))
	dist.resize(w * h)
	dist.fill(BERTH)
	for t in things:
		var x: Transform3D = t[0]
		var half: Vector3 = t[1]
		var inv := x.affine_inverse()
		var reach := Vector2(absf(x.basis.x.x) * half.x + absf(x.basis.z.x) * half.z, absf(x.basis.x.z) * half.x + absf(x.basis.z.z) * half.z) + Vector2.ONE * BERTH
		var a := cell(x.origin - Vector3(reach.x, 0, reach.y)).clamp(Vector2i.ZERO, Vector2i(w - 1, h - 1))
		var b := cell(x.origin + Vector3(reach.x, 0, reach.y)).clamp(Vector2i.ZERO, Vector2i(w - 1, h - 1))
		for j in range(a.y, b.y + 1):
			for i in range(a.x, b.x + 1):
				var l := inv * Vector3(LEFT + (i + 0.5) * CELL, x.origin.y, BACK + (j + 0.5) * CELL)
				var d := Vector2(maxf(absf(l.x) - half.x, 0.0), maxf(absf(l.z) - half.z, 0.0)).length()
				if d < dist[j * w + i]:
					dist[j * w + i] = d
	grid = AStarGrid2D.new()
	grid.region = Rect2i(0, 0, w, h)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for j in range(h):
		for i in range(w):
			var d := dist[j * w + i]
			if d < BODY:
				grid.set_point_solid(Vector2i(i, j))
			elif d < BERTH:
				grid.set_point_weight_scale(Vector2i(i, j), 1.0 + _near(d))

func cell(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x - LEFT) / CELL), floori((p.z - BACK) / CELL))

func spot(c: Vector2i) -> Vector3:
	return Vector3(LEFT + (c.x + 0.5) * CELL, 0, BACK + (c.y + 0.5) * CELL)

func _near(d: float) -> float:
	var k := (BERTH - d) / (BERTH - BODY)
	return 2.6 * k * k

func inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < w and c.y < h

## How far the nearest thing is (as far as it matters).
func room(p: Vector3) -> float:
	var c := cell(p)
	return dist[c.y * w + c.x] if inside(c) else 0.0

func fits(p: Vector3) -> bool:
	return room(p) >= BODY

func _cost(p: Vector3) -> float:
	var c := cell(p)
	if not inside(c):
		return INF
	var d := dist[c.y * w + c.x]
	if d < BODY:
		return INF
	var e := 1.0 if d >= BERTH else 1.0 + _near(d)
	if not extra.is_empty():
		e += float(extra.get(c, 0.0))
	return e

## The free cell nearest to p.
func _free(p: Vector3, how_far := 14) -> Vector2i:
	var c := cell(p).clamp(Vector2i.ZERO, Vector2i(w - 1, h - 1))
	if not grid.is_point_solid(c):
		return c
	var best := Vector2i(-1, -1)
	var best_d := INF
	for r in range(1, how_far + 1):
		if best_d < (r - 1) * CELL:
			break
		for i in range(-r, r + 1):
			for j in ([-r, r] if absi(i) < r else range(-r, r + 1)):
				var q := c + Vector2i(i, j)
				if inside(q) and not grid.is_point_solid(q):
					var at := spot(q)
					var d := Vector2(at.x - p.x, at.z - p.z).length()
					if d < best_d:
						best_d = d
						best = q
	return best

## The nearest spot to p where somebody can stand (p itself if they can).
func closest(p: Vector3) -> Vector3:
	if fits(p):
		return p
	var c := _free(p, 40)
	if c.x < 0:
		return p
	var q := spot(c)
	q.y = p.y
	return q

## Can one walk straight from a to b? `dear`: and it may cost this much.
func straight(a: Vector3, b: Vector3, dear := INF) -> bool:
	var l := Vector2(b.x - a.x, b.z - a.z).length()
	var n := maxi(1, int(ceilf(l / 0.07)))
	var sum := 0.0
	for i in range(n + 1):
		var c := _cost(a.lerp(b, float(i) / n))
		if c == INF:
			return false
		sum += c
	return sum / (n + 1) * l <= dear

func _price(a: Vector3, b: Vector3) -> float:
	var l := Vector2(b.x - a.x, b.z - a.z).length()
	var n := maxi(1, int(ceilf(l / 0.07)))
	var sum := 0.0
	for i in range(n + 1):
		sum += minf(_cost(a.lerp(b, float(i) / n)), 9.0)
	return sum / (n + 1) * l

## The way from a to b. `about` = things that lie or stand around right now: [[place, radius, cost], ...]
## (INF: nobody can walk there). Empty if there is no way at all.
func way(a: Vector3, b: Vector3, about := []) -> PackedVector3Array:
	var changed := {}
	extra = {}
	for t in about:
		var p: Vector3 = t[0]
		var r: float = t[1]
		var mid := cell(p)
		var n := int(ceilf(r / CELL))
		for j in range(-n, n + 1):
			for i in range(-n, n + 1):
				var c := mid + Vector2i(i, j)
				if not inside(c) or grid.is_point_solid(c):
					continue
				var q := spot(c)
				var d := Vector2(q.x - p.x, q.z - p.z).length()
				if d > r:
					continue
				if not changed.has(c):
					changed[c] = grid.get_point_weight_scale(c)
				if t[2] == INF:
					grid.set_point_solid(c)
					extra[c] = INF
				else:
					var more: float = t[2] * (1.0 - 0.6 * d / r)
					extra[c] = float(extra.get(c, 0.0)) + more
					grid.set_point_weight_scale(c, grid.get_point_weight_scale(c) + more)
	var out := _way(a, b)
	for c in changed:
		grid.set_point_solid(c, false)
		grid.set_point_weight_scale(c, changed[c])
	extra = {}
	return out

func _way(a: Vector3, b: Vector3) -> PackedVector3Array:
	var from := _free(a)
	var to := _free(b)
	var out := PackedVector3Array()
	if from.x < 0 or to.x < 0:
		return out
	var ids := grid.get_id_path(from, to)
	if ids.is_empty():
		return out
	# corners only, and a point every now and then on the long straights
	var pts := PackedVector3Array()
	var since := 0
	for i in range(ids.size()):
		since += 1
		if i == 0 or i == ids.size() - 1 or ids[i] - ids[i - 1] != ids[i + 1] - ids[i] or since >= 8:
			pts.append(spot(ids[i]))
			since = 0
	if fits(b) and extra.get(cell(b), 0.0) != INF:
		pts[-1] = Vector3(b.x, 0, b.z)
	if fits(a) and extra.get(cell(a), 0.0) != INF:
		pts[0] = Vector3(a.x, 0, a.z)
	# pull the string tight: straight across wherever that is no worse than the detour
	var tight := PackedVector3Array([pts[0]])
	var i := 0
	while i < pts.size() - 1:
		var go := i + 1
		var spent := _price(pts[i], pts[i + 1])
		var misses := 0
		for j in range(i + 2, pts.size()):
			spent += _price(pts[j - 1], pts[j])
			if straight(pts[i], pts[j], spent * 1.03 + 0.02):
				go = j
				misses = 0
			else:
				misses += 1
				if misses > 2:
					break
		tight.append(pts[go])
		i = go
	return _round(tight)

## Corners become curves, as wide as there is room for.
func _round(p: PackedVector3Array) -> PackedVector3Array:
	if p.size() < 3:
		return p
	var out := PackedVector3Array([p[0]])
	for i in range(1, p.size() - 1):
		var a := p[i - 1]
		var c := p[i]
		var b := p[i + 1]
		var turn := (c - a).angle_to(b - c)
		var done := false
		if turn > 0.12:
			for cut: float in [0.8, 0.5, 0.3, 0.16]:
				var s := c + (a - c).normalized() * minf(cut, a.distance_to(c) * 0.48)
				var e := c + (b - c).normalized() * minf(cut, b.distance_to(c) * 0.48)
				var curve := PackedVector3Array()
				var fine := true
				for k in range(9):
					var t := k / 8.0
					var q := s.lerp(c, t).lerp(c.lerp(e, t), t)
					if _cost(q) == INF:
						fine = false
						break
					curve.append(q)
				if fine:
					out.append_array(curve)
					done = true
					break
		if not done:
			out.append(c)
	out.append(p[-1])
	return out
