class_name FishTemper
extends RefCounted
## Who bullies whom. Only kinds with evidence are listed: [S] a study of the species (or close relatives where it says
## so), [R] a reference work. Everything else leaves the others alone, whatever fish keepers say about it.
##   lv   1 squabbles .. 4 fights
##   at   own   its own kind        males  male against male       kin   any of the same family
##        home  whoever comes near the cave it lives in            any   its own kind and others not much bigger
const OF := {
	"betta": {"lv": 4, "at": "males", "say": "Males fight other male bettas"},                           # [S] Oldfield & Murphy 2024
	"powder_blue_tang": {"lv": 4, "at": "kin", "say": "Chases other tangs"},                              # [S] Robertson, Polunin & Leighton 1979
	"tiger_barb": {"lv": 3, "at": "any", "group": 8, "say": "Goes after tank mates; better in 8 or more"}, # [S] Saxby 2010, Sloman 2011
	"oscar": {"lv": 3, "at": "own", "say": "Fights its own kind for rank"},                              # [S] Beeching 1997
	"jack_dempsey": {"lv": 3, "at": "home", "say": "Guards its cave"},                                    # [R]
	"angelfish": {"lv": 2, "at": "own", "say": "Pushes its own kind around"},                            # [S] Gomez-Laplaza & Morgan 1993
	"yellow_lab": {"lv": 2, "at": "own", "say": "Males pester their own kind"},                          # [S] of its relatives in Lake Malawi
	"dwarf_gourami": {"lv": 2, "at": "males", "say": "Males claim a patch"},                             # [S] Hayakawa & Kobayashi 2012
	"swordtail": {"lv": 2, "at": "males", "say": "Males fight for rank"},                                # [S] Dugatkin & Druen 2004
	"clownfish": {"lv": 2, "at": "kin", "say": "The biggest rules other clownfish"},                      # [S] OIST 2024, Iwata & Manbo 2013
	"black_clown": {"lv": 2, "at": "kin", "say": "The biggest rules other clownfish"},                    # [S] as the clownfish
	"zebra_danio": {"lv": 1, "at": "own", "say": "Chases for rank, mostly harmless"},                    # [S] zebrafish rank studies
}
const FAMILY := [["powder_blue_tang", "blue_tang", "yellow_tang"], ["clownfish", "black_clown"]]
const WORDS := ["No bullying on record", "Squabbles", "Pushy", "Aggressive", "Fighter"]

static func level(sp: String) -> int:
	return OF[sp].lv if OF.has(sp) else 0

static func _kin(a: String, b: String) -> bool:
	for fam in FAMILY:
		if a in fam and b in fam:
			return true
	return a == b

## Does this kind go for that one?
static func hates(a: String, a_sex: String, b: String, b_sex: String) -> bool:
	if not OF.has(a):
		return false
	match String(OF[a].at):
		"own":
			return a == b
		"males":
			return a == b and a_sex == "m" and b_sex == "m"
		"kin":
			return _kin(a, b)
	return Data.FISH[b].len < Data.FISH[a].len * 1.8           # "any", "home"

## How much of its temper is left here, 0..1: hiding places and plants keep fish out of each other's sight [S],
## and some kinds settle down in a proper group [S].
static func heat(tank, sp: String, own: int) -> float:
	if not OF.has(sp):
		return 0.0
	var o: Dictionary = OF[sp]
	if o.at == "home" and tank.td.decor.is_empty():
		return 0.0
	if sp in FAMILY[1] and _count(tank, FAMILY[1]) < 3:         # two of them are a couple
		return 0.0
	var cover: float = clampf((tank.td.plants.size() + 2.0 * tank.td.decor.size()) / 12.0, 0.0, 1.0)
	return (1.0 - 0.6 * cover) * (0.3 if own >= int(o.get("group", 9999)) else 1.0)

static func _count(tank, kinds: Array) -> int:
	var n := 0
	for f in tank.td.fish:
		if not f.dead and f.sp in kinds:
			n += 1
	return n

static func _able(f: Dictionary) -> bool:
	return not f.dead and not f.sick and not Game.is_fry(f)

## Once in a while (tank simulation): how hard every fish has it, 0..1, kept in its "bullied"; "bully" is by whom.
static func settle(tank, alive: Array, hours: float) -> void:
	var groups := {}
	var some := false
	for f in alive:
		if not _able(f):
			continue
		some = some or OF.has(f.sp)
		var k: String = f.sp + "/" + Game.fish_sex(f)
		if not groups.has(k):
			groups[k] = {"sp": f.sp, "sex": Game.fish_sex(f), "n": 0, "p": 0.0, "by": "", "most": 0.0}
		groups[k].n += 1
	if some:
		for a in groups.values():
			if not OF.has(a.sp):
				continue
			var h := heat(tank, a.sp, _count(tank, [a.sp]))
			var prey := []
			var many := 0
			for b in groups.values():
				if hates(a.sp, a.sex, b.sp, b.sex) and not Data.FISH[b.sp].get("shape", "") in ["jelly", "shrimp", "snail", "ray"]:
					prey.append(b)
					many += b.n
			for b in prey:
				var foes: int = a.n - (1 if b == a else 0)
				var p: float = foes * OF[a.sp].lv * 0.2 * h / maxf(many - (1 if a in prey else 0), 1.0)
				b.p += p
				if p > b.most:
					b.most = p
					b.by = a.sp
	for f in alive:
		var g = groups.get(f.sp + "/" + Game.fish_sex(f))
		var want: float = minf(1.0, g.p) if g != null and _able(f) else 0.0
		if want <= 0.0 and not f.has("bullied"):
			continue
		f.bullied = move_toward(float(f.get("bullied", 0.0)), want, 0.35 * hours)
		if want > 0.0:
			f.bully = g.by
		if f.bullied <= 0.0 and want <= 0.0:
			f.erase("bullied")
			f.erase("bully")

const HARD := 0.3             # from here on it shows: keeps out of the way, last at the food, wastes away a little

static func suffers(f: Dictionary) -> bool:
	return float(f.get("bullied", 0.0)) >= HARD

## What to do about it, in a few words.
static func advice(tank, by: String) -> String:
	var o: Dictionary = OF[by]
	if o.has("group") and _count(tank, [by]) < int(o.group):
		return "keep %d or more, or add plants and hiding places" % int(o.group)
	if tank.td.plants.size() + 2 * tank.td.decor.size() < 12:
		return "add plants and hiding places, or move some out"
	return "move some to another tank"

## The one it goes for now: near, and the smaller the likelier.
static func victim(me):
	var own := _count(me.tank, [me.data.sp])
	if randf() > heat(me.tank, me.data.sp, own):
		return null
	var best = null
	var best_d := INF
	for f in me.tank.fish_nodes:
		if not is_instance_valid(f) or f == me or f.crawler or not _able(f.data) or f.state in ["go_hide", "hiding", "go_door", "leave_hide", "bury"]:
			continue
		if not hates(me.data.sp, Game.fish_sex(me.data), f.data.sp, Game.fish_sex(f.data)) or f.L > me.L * 1.8:
			continue
		if f.data.sp == me.data.sp and f.L > me.L * 1.15:        # nobody picks on a bigger one of its own
			continue
		var d: float = me.position.distance_to(f.position) * (0.6 + 0.4 * f.L / me.L) + randf() * 0.1
		if OF[me.data.sp].at == "home" and d > 0.45:
			continue
		if d < best_d:
			best_d = d
			best = f
	return best
