class_name Staff
## Who applies for a job: two skills from 1 to 5 (3 = average), a trait or two, and the pay that goes with it.
## An employee without any of this (older saves) is simply average.

const SKILLS := {
	"cashier": ["Checkout", "Customer care"],
	"aquarist": ["Tank cleaning", "Fish care"],
	"stocker": ["Restocking", "Carrying"],
}
const SPEED_WORDS := ["", "Very slow", "Slow", "Average", "Fast", "Very fast"]
const CARE_WORDS := ["", "Poor", "Weak", "Average", "Good", "Excellent"]
## good: what the green or red mark says; pay: how it changes what they ask for
const TRAITS := {
	"quick_hands": {"name": "Quick hands", "desc": "Rings up items 25% faster", "good": true, "for": ["cashier"], "pay": 0.06},
	"people_person": {"name": "People person", "desc": "The line stays patient longer", "good": true, "for": ["cashier"], "pay": 0.05},
	"chatterbox": {"name": "Chatterbox", "desc": "Stops to talk now and then", "good": false, "for": ["cashier"], "pay": -0.05},
	"whisperer": {"name": "Fish whisperer", "desc": "Half the sick fish recover at once", "good": true, "for": ["aquarist"], "pay": 0.06},
	"green_thumb": {"name": "Green thumb", "desc": "Plants grow a little with every visit", "good": true, "for": ["aquarist"], "pay": 0.05},
	"splashy": {"name": "Splashy", "desc": "Water changes use twice the water", "good": false, "for": ["aquarist"], "pay": -0.05},
	"strong_back": {"name": "Strong back", "desc": "Carries two delivery boxes at once", "good": true, "for": ["stocker"], "pay": 0.06},
	"butterfingers": {"name": "Butterfingers", "desc": "Drops a box now and then", "good": false, "for": ["stocker"], "pay": -0.05},
	"runner": {"name": "Runner", "desc": "Walks 15% faster", "good": true, "for": ["aquarist", "stocker"], "pay": 0.04},
	"slowpoke": {"name": "Slowpoke", "desc": "Walks 15% slower", "good": false, "for": ["aquarist", "stocker"], "pay": -0.05},
	"loyal": {"name": "Loyal", "desc": "Gets better without asking for a raise", "good": true, "for": ["cashier", "aquarist", "stocker"], "pay": 0.03},
	"learner": {"name": "Fast learner", "desc": "Gets better every 3 days, not every 5", "good": true, "for": ["cashier", "aquarist", "stocker"], "pay": 0.03},
	"bargain": {"name": "Happy to help", "desc": "Works for 12% less", "good": true, "for": ["cashier", "aquarist", "stocker"], "pay": -0.12},
	"daydreamer": {"name": "Daydreamer", "desc": "Drifts off for a moment sometimes", "good": false, "for": ["cashier", "aquarist", "stocker"], "pay": -0.05},
}
const RAISE := 0.08          # what one more skill point adds to their pay
const AD_COST := 25.0

static func skill(e: Dictionary, i: int) -> int:
	var s: Array = e.get("skills", [])
	return clampi(int(s[i]), 1, 5) if i < s.size() else 3

static func has(e: Dictionary, trait_id: String) -> bool:
	return trait_id in e.get("traits", [])

## How fast somebody with this much skill works; an average one works at 1.0.
static func pace(level: int) -> float:
	return [1.0, 0.6, 0.8, 1.0, 1.2, 1.45][level]

static func walk(e: Dictionary) -> float:
	var v := 1.9
	if e.type == "stocker":
		v *= [1.0, 0.8, 0.9, 1.0, 1.1, 1.22][skill(e, 1)]
	return v * (1.15 if has(e, "runner") else 1.0) * (0.85 if has(e, "slowpoke") else 1.0)

## How quickly shoppers in the line lose patience with this cashier (1.0 = as without one).
static func line_nerves(e: Dictionary) -> float:
	return [1.0, 1.3, 1.15, 1.0, 0.85, 0.7][skill(e, 1)] * (0.75 if has(e, "people_person") else 1.0)

static func words(type: String, i: int, level: int) -> String:
	return SPEED_WORDS[level] if i == 0 or type == "stocker" else CARE_WORDS[level]

static func person(type: String, taken: Array, picked := false) -> Dictionary:
	var e := {"type": type, "look": randi() % 1000000, "skills": [], "traits": [], "days": 0}
	var names: Array = Data.STAFF_NAMES.filter(func(n): return not n in taken)
	e.name = (names if not names.is_empty() else Data.STAFF_NAMES).pick_random()
	for i in range(2):
		var a := _roll()
		e.skills.append(maxi(a, _roll()) if picked and i == 0 else a)      # an ad finds people who fit better
	var good := TRAITS.keys().filter(func(t): return type in TRAITS[t]["for"] and TRAITS[t].good)
	var bad := TRAITS.keys().filter(func(t): return type in TRAITS[t]["for"] and not TRAITS[t].good)
	if randf() < 0.75:
		e.traits.append(good.pick_random())
	if randf() < 0.5:
		var b: String = bad.pick_random()
		if not (b == "slowpoke" and "runner" in e.traits):
			e.traits.append(b)
	var pay: float = 0.55 + 0.075 * (e.skills[0] + e.skills[1])
	for t in e.traits:
		pay += TRAITS[t].pay
	e.pay = snappedf(pay * randf_range(0.95, 1.05), 0.01)
	return e

static func _roll() -> int:
	var r := randf()
	for q in [[0.12, 1], [0.38, 2], [0.7, 3], [0.9, 4]]:
		if r < q[0]:
			return q[1]
	return 5

## A night's work done: every few days there is something new they can do.
static func learn(e: Dictionary) -> void:
	e.days = int(e.get("days", 0)) + 1
	if e.has("offer") or int(e.days) < (3 if has(e, "learner") else 5):
		return
	var i := 0 if skill(e, 0) <= skill(e, 1) else 1
	if skill(e, i) >= 5:
		return
	e.days = 0
	if has(e, "loyal"):
		better(e, i)
		Game.emit_signal("notify", "%s got better at %s (now: %s)." % [e.name, SKILLS[e.type][i].to_lower(), words(e.type, i, skill(e, i)).to_lower()], Color(0.6, 1, 0.7))
	else:
		e.offer = i
		Game.emit_signal("notify", "%s is ready to do more, for a raise: see Staff on the computer." % e.name, Color(1, 0.86, 0.5))

static func better(e: Dictionary, i: int) -> void:
	e.skills = [skill(e, 0), skill(e, 1)]
	e.skills[i] = mini(5, e.skills[i] + 1)
