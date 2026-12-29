class_name BroodCare
extends RefCounted
## Parents that look after their young. Only the kinds that really do it, for as long and in the way they do it;
## everybody else leaves eggs and fry to themselves (and may well eat them). How long is given as a share of growing up.
## [S] = studies, [R] = reference works and breeders' accounts of this species, [K] = known from the family.
##
##  kribensis      [S] both parents, sharing the work: she stays with the young and leads them, he drives off intruders
##                 (Scherer et al. 2018). [R] Stray fry are taken into the mouth and spat back into the swarm. 4-6 weeks.
##  ram            [R] both parents equally; eggs, then fry lying still for days, then the swarm.
##  angelfish      [S] both guard eggs and larvae until these can look after themselves (Cacho et al. 1999, 2007).
##  discus         [S] both; the fry feed on the slime of their parents' flanks. After about three weeks the parents
##                 stay away from them (Buckley et al. 2010).
##  betta          [S] the father alone: carries fallen eggs and larvae back into the bubble nest, up to 3 days (Bronstein 1982).
##  dwarf_gourami, pearl_gourami  [R] the same; over when the fry swim free.
##  clownfish, black_clown        [S] eggs only, mostly the father (DeAngelis et al. 2017); the larvae drift off to sea. In courtship.gd.
##  yellow_lab     [R] the mother carries the eggs in her mouth for weeks and doesn't eat. [K] No lasting care once they are out.
##  cherry_shrimp  [S] the eggs are fanned under her tail (Tropea & Lopez Greco 2015); the young are on their own.
##  guppy, molly, platy, swordtail, zebra_danio, cherry_barb, cory, mystery_snail: none.
const OF := {
	"kribensis": {"who": "both", "until": 0.5, "still": 0.1, "fetch": true, "lead": "f"},
	"ram": {"who": "both", "until": 0.4, "still": 0.08, "fetch": false, "lead": ""},
	"angelfish": {"who": "both", "until": 0.45, "still": 0.08, "fetch": false, "lead": "f"},
	"discus": {"who": "both", "until": 0.3, "still": 0.05, "fetch": false, "lead": "", "graze": true},
	"betta": {"who": "m", "until": 0.07, "still": 0.07, "fetch": true, "lead": "m"},
	"dwarf_gourami": {"who": "m", "until": 0.07, "still": 0.07, "fetch": true, "lead": "m"},
	"pearl_gourami": {"who": "m", "until": 0.07, "still": 0.07, "fetch": true, "lead": "m"},
}
## Mothers that carry the eggs in their mouth: they don't eat meanwhile.
const MOUTH := ["yellow_lab"]
## Guarded fry are eaten this much less.
const SAFER := 0.2

var tank
var groups := {}         # brood id -> what is going on right now
var _tick := 0.0

func _init(t) -> void:
	tank = t

static func grow_hours(sp: String) -> float:
	return float(Data.BREED.get(sp, {}).get("grow", 48.0))

## Still young enough to be looked after?
static func young(f: Dictionary) -> bool:
	return f.has("kin") and f.has("age") and not f.dead and OF.has(f.sp) and float(f.age) < OF[f.sp].until * grow_hours(f.sp)

## Hatched, but not swimming yet.
static func still(f: Dictionary) -> bool:
	return young(f) and f.has("nx") and float(f.age) < OF[f.sp].still * grow_hours(f.sp)

## Eggs of a kind whose parents guard them, with no such parent left in the tank.
static func abandoned(t, sp: String) -> bool:
	var care: String = Courtship.STYLE.get(sp, {}).get("care", "")
	return care != "" and not t.td.fish.any(func(p): return p.sp == sp and not p.dead and not p.sick and not Game.is_fry(p) and (care == "both" or Game.fish_sex(p) == care))

static func can_care(f: Dictionary, sp: String) -> bool:
	return f.sp == sp and not f.dead and not f.sick and not Game.is_fry(f) and (OF[sp].who == "both" or Game.fish_sex(f) == OF[sp].who)

## Is this fry being watched over? (what the breeding asks; works for tanks nobody is looking at)
func guarded(f: Dictionary) -> bool:
	return young(f) and tank.td.fish.any(func(p): return can_care(p, f.sp))

func busy(sp: String) -> bool:
	return OF.has(sp) and tank.td.fish.any(func(f): return f.sp == sp and guarded(f))

## "both parents" / "the father" / "" : who is minding the young of this kind.
func who(sp: String) -> String:
	if not busy(sp):
		return ""
	var sexes := {}
	for p in tank.td.fish:
		if can_care(p, sp):
			sexes[Game.fish_sex(p)] = true
	return "both parents" if sexes.size() == 2 else ("the father" if sexes.has("m") else "the mother")

# ------------------------------------------------------------------ what you see
func reset() -> void:
	groups.clear()

func process(delta: float) -> void:
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.5
		_gather()
	for id in groups:
		_lead_on(groups[id], delta)

## Who belongs to which brood, and who minds it.
func _gather() -> void:
	var now := {}
	for x in tank.fish_nodes:
		if is_instance_valid(x) and young(x.data):
			var id := int(x.data.kin)
			if not now.has(id):
				now[id] = []
			now[id].append(x)
	for id in groups.keys():
		if not now.has(id):
			groups.erase(id)
	var taken := {}
	for id in now:
		var fry: Array = now[id]
		var d: Dictionary = fry[0].data
		if not groups.has(id):
			var at := Vector3(d.get("nx", fry[0].position.x), d.get("ny", fry[0].position.y), d.get("nz", fry[0].position.z))
			groups[id] = {"sp": d.sp, "home": at, "out": Vector3(d.get("ox", 0.0), d.get("oy", 1.0), d.get("oz", 0.0)), "mid": at, "goal": at,
				"pause": 0.0, "lead": null, "guard": null, "foe": null, "rest": 2.0, "stray": null, "cargo": null, "fetch_in": randf_range(4.0, 9.0), "scare": 0.0, "graze": 0.0}
		var g: Dictionary = groups[id]
		g.fry = fry
		g.still = still(d)
		for role in ["lead", "guard"]:
			var x = g[role]
			if x != null and (not is_instance_valid(x) or not can_care(x.data, d.sp)):
				g[role] = null
			elif x != null:
				taken[x] = true
		var free: Array = tank.fish_nodes.filter(func(x): return is_instance_valid(x) and not taken.has(x) and can_care(x.data, d.sp))
		var want: String = OF[d.sp].lead
		for role in ["lead", "guard"]:
			if g[role] != null or free.is_empty() or role == "guard" and OF[d.sp].who != "both":
				continue
			var other = g["guard" if role == "lead" else "lead"]
			var pick = null
			for x in free:          # one of each
				var sex: String = Game.fish_sex(x.data)
				if other != null and Game.fish_sex(other.data) == sex:
					continue
				if pick == null or other == null and sex == want and Game.fish_sex(pick.data) != want \
						or (sex == Game.fish_sex(pick.data) and x.position.distance_to(g.mid) < pick.position.distance_to(g.mid)):
					pick = x
			if pick != null:
				g[role] = pick
				taken[pick] = true
				free.erase(pick)
		for x in fry + [g.lead, g.guard]:          # called together
			if g.lead != null and x != null and x.state in Courtship.CALM and not x.state in ["guard", "brood"]:
				x.timer = 0.0

func _group_of(x) -> Dictionary:
	if x.data.has("kin") and Game.is_fry(x.data):
		return groups.get(int(x.data.kin), {}) if young(x.data) else {}
	if not OF.has(x.data.sp):
		return {}
	for id in groups:
		if groups[id].lead == x or groups[id].guard == x:
			return groups[id]
	return {}

func wants(x) -> bool:
	var g := _group_of(x)
	return not g.is_empty() and (g.lead != null or Game.is_fry(x.data))

## The swarm goes where the leading parent goes: a little way along the bottom or the leaves, a stop, and on.
func _lead_on(g: Dictionary, delta: float) -> void:
	g.rest = maxf(0.0, g.rest - delta)
	g.scare = maxf(0.0, g.scare - delta)
	g.graze += delta
	for k in ["foe", "stray", "cargo", "lead", "guard"]:
		if g[k] != null and not is_instance_valid(g[k]):
			g[k] = null
	if g.still:
		g.mid = g.home
	elif g.lead != null:
		g.mid = g.lead.position
		g.pause -= delta
		if g.pause <= 0.0 or g.lead.position.distance_to(g.goal) < g.lead.L * 0.4 and g.pause < 3.0:
			g.pause = randf_range(6.0, 11.0)
			var L: float = g.lead.L
			var p: Vector3 = tank.random_point("bottom" if g.lead.sp.zone == "bottom" or g.sp in ["kribensis", "ram"] else "mid", L)
			g.goal = tank.clamp_point(g.mid + (p - g.mid).limit_length(maxf(L * 4.0, 0.18)), L)
	# somebody too near?
	if g.lead == null:
		return
	var reach := maxf(g.lead.L * 2.6, 0.11)
	if g.foe != null and (g.foe.position.distance_to(g.mid) > reach * 1.5 or g.foe.data.dead):
		g.foe = null
	if g.foe == null and g.rest <= 0.0:
		var best := reach
		for v in tank.fish_nodes:
			if not is_instance_valid(v) or v.data.dead or v.data.sick or v == g.lead or v == g.guard or Game.is_fry(v.data) or v.crawler or v.L > g.lead.L * 2.2 \
					or v.state in ["mate", "guard", "hiding", "go_hide", "go_door", "leave_hide", "flee"]:
				continue
			var d: float = v.position.distance_to(g.mid)
			if d < best:
				best = d
				g.foe = v
		if g.foe != null:
			g.scare = 3.0
	# one gets lost now and then
	g.fetch_in -= delta
	if OF[g.sp].fetch and g.stray == null and g.cargo == null and g.fetch_in <= 0.0 and g.fry.size() > 0:
		g.fetch_in = randf_range(9.0, 18.0)
		var x = g.fry.pick_random()
		if is_instance_valid(x) and x.state == "brood":
			g.stray = x
			g.stray_to = tank.clamp_point(g.mid + (Vector3(randf_range(-0.02, 0.02), -g.lead.L * 1.5, 0.0) if g.sp != "kribensis" else Vector3(randf_range(-1, 1), 0.2, randf_range(-1, 1)).normalized() * g.lead.L * 1.7), 0.01)

## Moves one fish that is minding or being minded. Returns [speed, exact movement], or [] when there's nothing left to do.
func step(x, delta: float, spd: float) -> Array:
	var g := _group_of(x)
	if g.is_empty() or g.lead == null:
		return []
	return _fry(x, g, delta, spd) if Game.is_fry(x.data) else _parent(x, g, delta, spd)

func _fry(x, g: Dictionary, delta: float, spd: float) -> Array:
	var size: float = x.L * x.grow_scale
	if g.cargo == x:                 # in the parent's mouth
		var by = g.get("by")
		if by != null and is_instance_valid(by) and by.state == "guard":
			x.position = by._mouth()
			x.target = x.position
			x.visible = false
			return [0.0, true]
		_let_go(g)
	x.visible = true
	var seat := Vector3(sin(x.phase * 7.0), sin(x.phase * 13.0 + 1.0), cos(x.phase * 11.0))
	if g.stray == x:
		x.target = g.stray_to
		return [0.02 if g.still else spd * 0.35, true]
	if g.still:                      # not swimming yet: a wriggling bunch where the eggs were, or hanging under the bubbles
		var side: Vector3 = Vector3.RIGHT if absf(g.out.y) > 0.7 else g.out.cross(Vector3.UP).normalized()
		var up: Vector3 = side.cross(g.out).normalized()
		x.target = g.home + (side * seat.x + up * seat.z) * (0.012 + size * 0.8) + g.out * (size * 0.6 + 0.003 * absf(seat.y))
		if g.out.y < -0.7:
			x.look_dir = (side * seat.x + Vector3.UP * 1.2).normalized()
		else:
			x.look_dir = side * signf(seat.x) + up * 0.4
		x.quiver = 0.7 if fmod(x.t + x.phase, 2.6) < 1.1 else 0.0
		return [maxf(0.05, x.position.distance_to(x.target) * 0.8), true]
	var p = g.lead
	var other = g.guard
	if OF[g.sp].get("graze", false):          # discus: off to a flank for a bite of slime, and changing over between the parents
		if other != null and fmod(g.graze, 40.0) > 20.0:
			p = other
		if fmod(x.t * 0.35 + x.phase, 3.0) < 2.0:
			var out: Vector3 = p.transform.basis.x.normalized() * (1.0 if seat.x > 0.0 else -1.0)
			var along: Vector3 = -p.transform.basis.z.normalized()
			var nip := absf(sin(x.t * 3.0 + x.phase))
			x.target = p.position + along * seat.z * p.L * 0.28 + Vector3(0, seat.y * p._bh * 0.28, 0) + out * (p._bw * 0.5 + size * (0.55 + 0.3 * nip))
			x.look_dir = -out
			if x.position.distance_to(x.target) < size * 2.0:
				x.mate_o = 0.3 + 0.5 * nip
			return [maxf(spd, p.vel.length() * 1.3 + 0.03), x.position.distance_to(x.target) < p.L * 0.4]
	# the swarm: under and behind the parent, tighter when something comes near
	var wide: float = p.L * (0.42 if g.scare > 0.0 else 0.75) + size
	var bob := Vector3(sin(x.t * 1.1 + x.phase), sin(x.t * 1.4 + x.phase * 2.0) * 0.5, cos(x.t * 0.9 + x.phase * 3.0)) * size * 0.8
	x.target = tank.clamp_point(p.position + p.transform.basis.z.normalized() * p.L * 0.25 + Vector3(seat.x, seat.y * 0.35 - 0.35, seat.z * 0.8) * wide + bob, size * 0.8)
	var gap: float = x.position.distance_to(x.target)
	# (a fish slows down on the last body lengths; a fry following its parent can't afford to)
	return [spd * clampf(gap / (p.L * 0.5), 0.35, 2.6) / clampf(gap / (x.L * 1.5), 0.25, 1.0), false]

func _let_go(g: Dictionary) -> void:
	if g.cargo != null and is_instance_valid(g.cargo):
		g.cargo.visible = true
	g.cargo = null
	g.by = null

func _parent(x, g: Dictionary, _delta: float, spd: float) -> Array:
	var L: float = x.L
	var alone: bool = g.guard == null
	var keeps_off: bool = x == g.guard or alone
	# 1) what it has in its mouth goes back
	if g.cargo != null and g.get("by") == x:
		var to: Vector3 = g.home + g.out * 0.012 if g.still else (g.lead.position if g.lead != x else g.goal)
		x.timer = 3.0
		x.mate_o = 0.12
		x.target = x.position + to - x._mouth()
		x.look_dir = to - x.position
		if x._mouth().distance_to(to) < (0.015 if g.still else L * 0.7) or g.get("carry_t", 0.0) > 6.0:
			x.mate_o = 0.9
			_let_go(g)
			g.stray = null
		g.carry_t = g.get("carry_t", 0.0) + _delta
		return [spd * 1.5, x._mouth().distance_to(to) < L * 0.6]
	# 2) a visitor gets chased off
	if g.foe != null and keeps_off:
		var v = g.foe
		x.timer = maxf(x.timer, 1.0)
		x.target = v.position
		x.mate_o = 0.5
		if x.position.distance_to(v.position) < (L + v.L * v.grow_scale) * 0.55:
			v.shy_away(x.position)
			g.foe = null
			g.rest = randf_range(1.2, 2.5)
		return [spd * 2.5, false]
	# 3) somebody strayed
	if g.stray != null and g.cargo == null and (x == g.lead or alone):
		var s = g.stray
		x.timer = maxf(x.timer, 2.0)
		x.look_dir = s.position - x.position
		x.target = x.position + s.position - x._mouth()
		var far: float = x._mouth().distance_to(s.position)
		x.mate_o = 0.9 if far < L * 0.5 else 0.2
		g.chase_t = g.get("chase_t", 0.0) + _delta
		if far < 0.006 + L * 0.06:
			g.cargo = s
			g.by = x
			g.carry_t = 0.0
			g.chase_t = 0.0
		elif g.chase_t > 7.0:          # can't get at it: it will come back by itself
			g.stray = null
			g.chase_t = 0.0
		return [maxf(spd * 1.5, 0.05), far < L * 0.5]
	# 4) otherwise: by the brood
	if g.still:
		var under: bool = g.out.y < -0.7
		var s := 1.0 if x == g.lead else -1.0
		var al: Vector3 = Vector3.RIGHT if absf(g.out.y) > 0.7 else g.out.cross(Vector3.UP).normalized()
		if x == g.lead:                 # in front of them, fanning
			x.target = g.home + (g.out + al * 0.55 * s).normalized() * L * (0.95 if under else 0.8) + Vector3(0, sin(x.t * 1.8) * L * 0.03, 0)
			x.look_dir = g.home - x.position
			if x.position.distance_to(x.target) < L * 0.4:
				x.quiver = 0.2
			return [maxf(spd * 0.9, 0.03), x.position.distance_to(x.target) < L * 0.4]
		x.target = tank.clamp_point(g.home + g.out * L * 0.9 + al * (sin(x.t * 0.35) * L * 2.0 - L * 0.4), L)
		return [spd * 0.6, false]
	if x == g.lead:
		x.target = g.goal
		return [spd * 0.42, false]
	# the other one keeps the edge of the swarm, wandering round it
	var a: float = x.t * 0.32 + x.phase
	if OF[g.sp].get("graze", false):
		a = 0.6 * sin(x.t * 0.2)        # discus stay side by side, so the young can change over
	x.target = tank.clamp_point(g.mid + Vector3(cos(a) * 1.7, 0.25 + 0.2 * sin(a * 1.7), sin(a) * 1.1) * L, L)
	return [spd * clampf(x.position.distance_to(x.target) / L, 0.3, 1.6), false]
