extends Node
## Global game state, economy, time of day, bills and saving.

signal money_changed(value)
signal time_changed(minutes)
signal notify(text, color)
signal store_open_changed(open)
signal day_closed          # store closed and empty -> show report
signal new_day(day)
signal state_changed       # generic refresh for UIs

const SAVE_PATH := "user://aquarium_shop_save.json"
const START_MIN := 7 * 60
const OPEN_MIN := 8 * 60
const CLOSE_MIN := 20 * 60    # usual closing time: a reminder, you close up yourself at the sign
const NIGHT_MIN := 17 * 60    # from 5 PM, turning the sign to CLOSED ends the day
const LATE_MIN := 23 * 60 + 59   # at midnight the store closes no matter what
const BILL_PERIOD := 3

var sec_per_game_min := 0.92  # 13 game hours ~ 12 real minutes; main.customer_rate() keeps the number of shoppers a day as it was

var store_name := "Coral Cove Aquatics"
var decor: Dictionary = Data.DECOR_START.duplicate(true)   # items: what's been placed where
var decor_owned := []    # "wall:ocean", "poster:koi" ... bought once, free to switch back to
var money := 300.0
var day := 1
var minutes := float(START_MIN)
var store_open := false
var closing := false          # past closing time, waiting for customers to leave
var reputation := 50.0
var xp := 0.0                 # lifetime revenue
var expansion := 0
var upgrades := {}
var licenses := {}
var prices := {}
var backstock := {}
var fixtures := []            # [{uid, type, slot, tank:{} | shelf:{}}]
var hand_truck := {}          # where the hand truck is parked
var boxes := []               # only used for save/load
var employees := []           # [{type, name, look, skills, traits, pay, days}] (see Staff)
var applicants := []          # people who would like to work here, same fields
var jobs := []                # orders on the jobs board (see world/jobs.gd)
var bills := []               # [{kind, amount, issued, due, paid}]
var accrued := {"Electricity": 0.0, "Water": 0.0, "Rent": 0.0}
var pending_orders := []      # [{items:[{type,id,count}], arrive_day, arrive_min}]
var today := {}
var uid_counter := 1
var running := false          # true while a game is loaded and the world exists
var power_out := false
var store_lights := true      # the switch on the wall
var water_off := false
var locked_out := false
var loan := 0.0               # owed to the bank (emergency loan), repaid a bit each night
var stats := {}               # lifetime counters for achievements
var achievements := {}        # id -> day unlocked
var followers := 0            # FinFeed followers
var posts := []               # FinFeed posts, newest first
var fans := []                # customers' FinFeed accounts (see social.gd)
signal achievement_unlocked(a: Dictionary)
signal new_post(p: Dictionary)
signal decor_changed       # paint, floor or posters changed: rebuild the store's look
signal message_received(m: Dictionary)

# ------------------------------------------------------------------ phone: texts, weather, deals
var messages := []            # newest first: {from, text, day, min, read, kind}
var weather := "sunny"        # today's weather
var forecast := []            # the next 3 days
var deal := {}                # today's supplier deal: {cat, pct, day}  ("Fish" or a product category)
## rain 0..1 = how hard it rains, fog 0..1 = haze, storm 0..1 = how dark and heavy the clouds look,
## bolt = lightning and thunder.
const WEATHER := {
	"sunny": {"name": "Sunny", "temp": 27, "mult": 1.12, "cover": 0.18, "rain": 0.0, "fog": 0.0, "storm": 0.0,
		"note": "Sunny days bring extra shoppers."},
	"partly": {"name": "Partly Cloudy", "temp": 24, "mult": 1.06, "cover": 0.45, "rain": 0.0, "fog": 0.0, "storm": 0.0,
		"note": "Nice weather. A good day for business."},
	"cloudy": {"name": "Cloudy", "temp": 22, "mult": 1.0, "cover": 0.72, "rain": 0.0, "fog": 0.05, "storm": 0.25,
		"note": "A normal day."},
	"foggy": {"name": "Foggy", "temp": 16, "mult": 0.9, "cover": 0.85, "rain": 0.0, "fog": 1.0, "storm": 0.35,
		"note": "Thick fog this morning. A little quieter than usual."},
	"rainy": {"name": "Rain", "temp": 18, "mult": 0.78, "cover": 0.97, "rain": 0.65, "fog": 0.35, "storm": 0.8,
		"note": "Rain keeps some shoppers at home."},
	"storm": {"name": "Thunderstorm", "temp": 19, "mult": 0.6, "cover": 1.0, "rain": 1.0, "fog": 0.5, "storm": 1.0, "bolt": true,
		"note": "Heavy rain, thunder and lightning. Only the bravest fish fans come out."},
}
const MOBILE_FEE := 0.10

func _roll_weather() -> String:
	var r := randf()
	if r < 0.3: return "sunny"
	if r < 0.5: return "partly"
	if r < 0.67: return "cloudy"
	if r < 0.75: return "foggy"
	if r < 0.92: return "rainy"
	return "storm"

func weather_mult() -> float:
	return float(WEATHER.get(weather, WEATHER.sunny).mult)

func wx() -> Dictionary:
	return WEATHER.get(weather, WEATHER.sunny)

## How hard it is raining right now (0..1). Rain comes and goes in waves through the day; on rainy
## days there are dry spells, storms only ease off a little. Fog burns off towards midday.
var rain_force := -1.0     # tests / screenshots: fixed rain strength

func rain_now() -> float:
	if rain_force >= 0.0:
		return rain_force * float(wx().get("rain", 0.0))
	var r := float(wx().get("rain", 0.0))
	if r <= 0.0:
		return 0.0
	var t := minutes / 60.0 + day * 7.3
	var wave := 0.5 + 0.3 * sin(t * 0.9) + 0.2 * sin(t * 2.3 + 1.7)
	if weather == "storm":
		return r * clampf(0.55 + 0.6 * wave, 0.4, 1.0)
	return r * clampf(wave * 1.6 - 0.25, 0.0, 1.0)

func fog_now() -> float:
	var f := float(wx().get("fog", 0.0))
	if weather == "foggy":
		var h := minutes / 60.0
		f *= clampf(1.15 - maxf(h - 9.0, 0.0) * 0.12, 0.35, 1.0)   # thick early, thinner later
	return maxf(f, rain_now() * 0.45)

## Adds a text to the phone's Messages app (newest first, last 60 kept).
func text_msg(from: String, text: String, kind := "") -> void:
	var m := {"from": from, "text": text, "day": day, "min": minutes, "read": false, "kind": kind}
	messages.push_front(m)
	if messages.size() > 60:
		messages.resize(60)
	message_received.emit(m)

func unread_count() -> int:
	var n := 0
	for m in messages:
		if not m.read:
			n += 1
	return n

func deal_for(type: String, id: String) -> float:
	if deal.is_empty() or int(deal.get("day", -1)) != day:
		return 0.0
	if type == "fish":
		return float(deal.pct) if deal.cat == "Fish" else 0.0
	if type == "product" and Data.PRODUCTS.has(id) and Data.PRODUCTS[id].cat == deal.cat:
		return float(deal.pct)
	return 0.0

## Morning routine for the phone: weather moves along the forecast and the supplier may text a deal.
func _phone_new_day() -> void:
	if forecast.is_empty():
		forecast = [_roll_weather(), _roll_weather(), _roll_weather()]
	weather = forecast.pop_front()
	forecast.append(_roll_weather())
	deal = {}
	if randf() < 0.7:
		var cats := ["Fish", "Food", "Filters", "Lighting", "Decor", "Plants", "Care", "Substrate"]
		var c: String = cats[randi() % cats.size()]
		var pct: float = [0.15, 0.2, 0.25, 0.3][randi() % 4]
		deal = {"cat": c, "pct": pct, "day": day}
		text_msg("AquaSupply Co.", "Today only: %d%% off all %s orders! Order from the store computer or the Orders app." % [
			int(pct * 100), "live fish" if c == "Fish" else c.to_lower()], "deal")
	match weather:
		"rainy": text_msg("Weather", "Rain today. Expect fewer customers - a good day to clean tanks.", "weather")
		"storm": text_msg("Weather", "Thunderstorm warning! Heavy rain and lightning all day.", "weather")
		"foggy": text_msg("Weather", "Dense fog this morning. Drive safe!", "weather")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_setup_input()
	reset_today()

func _setup_input() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"sprint": [KEY_SHIFT], "interact": [KEY_E], "secondary": [KEY_F], "drop": [KEY_Q],
		"pack": [KEY_R], "move": [KEY_V], "pause": [KEY_ESCAPE], "help": [KEY_H], "jump": [KEY_SPACE],
		"crouch": [KEY_C], "crouch_hold": [KEY_CTRL], "phone": [KEY_P],
	}
	for a in keys:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		for k in keys[a]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			if not InputMap.action_has_event(a, ev):
				InputMap.action_add_event(a, ev)
	_load_keybinds()
	if not InputMap.has_action("click"):
		InputMap.add_action("click")
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("click", mb)
		var mb2 := InputEventMouseButton.new()
		mb2.button_index = MOUSE_BUTTON_RIGHT
		InputMap.add_action("rclick")
		InputMap.action_add_event("rclick", mb2)

# ------------------------------------------------------------------ rebindable controls
const KEYBINDS_PATH := "user://keybinds.cfg"
## Actions the player can rebind, in the order the Controls screen lists them.
const REBINDABLE := [
	["move_forward", "Move forward"], ["move_back", "Move back"], ["move_left", "Move left"],
	["move_right", "Move right"], ["sprint", "Sprint"], ["jump", "Jump"], ["crouch", "Crouch (toggle)"],
	["crouch_hold", "Crouch (hold)"], ["interact", "Interact / use"], ["secondary", "Secondary action"],
	["drop", "Drop item"], ["pack", "Pack up"], ["move", "Move furniture"], ["phone", "FinFeed phone"], ["help", "Help"],
]
signal keybinds_changed

## The key currently bound to an action (the first keyboard event), as a short name like "E".
func key_name(action: String) -> String:
	var k := bound_key(action)
	if k == KEY_NONE:
		return "-"
	return OS.get_keycode_string(k)

func bound_key(action: String) -> Key:
	if not InputMap.has_action(action):
		return KEY_NONE
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			return ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode
	return KEY_NONE

## Binds key to action. If another rebindable action used that key, the two swap keys.
func rebind(action: String, key: Key) -> void:
	var old := bound_key(action)
	for pair in REBINDABLE:
		var other: String = pair[0]
		if other != action and bound_key(other) == key:
			_set_key(other, old)
	_set_key(action, key)
	_save_keybinds()
	keybinds_changed.emit()

func _set_key(action: String, key: Key) -> void:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			InputMap.action_erase_event(action, ev)
	if key != KEY_NONE:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		InputMap.action_add_event(action, ev)

func reset_keybinds() -> void:
	for pair in REBINDABLE:
		for ev in InputMap.action_get_events(pair[0]):
			if ev is InputEventKey:
				InputMap.action_erase_event(pair[0], ev)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(KEYBINDS_PATH))
	_setup_input()
	keybinds_changed.emit()

func _save_keybinds() -> void:
	var cf := ConfigFile.new()
	for pair in REBINDABLE:
		cf.set_value("keys", pair[0], int(bound_key(pair[0])))
	cf.save(KEYBINDS_PATH)

func _load_keybinds() -> void:
	var cf := ConfigFile.new()
	if cf.load(KEYBINDS_PATH) != OK:
		return
	for pair in REBINDABLE:
		if cf.has_section_key("keys", pair[0]):
			_set_key(pair[0], int(cf.get_value("keys", pair[0])) as Key)

## Rewrites "[E]"-style key hints in prompt text to the player's own bindings.
func localize_keys(t: String) -> String:
	if t.find("[") < 0:
		return t
	# two passes through placeholders so swapped keys never get replaced twice
	var pairs := [["[E]", "interact"], ["[F]", "secondary"], ["[Q]", "drop"], ["[R]", "pack"], ["[V]", "move"], ["[C]", "crouch"], ["[P]", "phone"], ["[H]", "help"]]
	for i in range(pairs.size()):
		t = t.replace(pairs[i][0], "[\u0001%d]" % i)
	for i in range(pairs.size()):
		t = t.replace("[\u0001%d]" % i, "[" + key_name(pairs[i][1]) + "]")
	return t

func reset_today() -> void:
	today = {"revenue": 0.0, "customers": 0, "items_sold": 0, "fish_sold": 0, "fish_died": 0,
		"stock_spent": 0.0, "wages": 0.0, "other_spent": 0.0, "complaints": {}, "water_changes": 0,
		"rep_start": reputation, "bills_paid": 0.0}

# ------------------------------------------------------------------ difficulty
var difficulty := 1

func diff(key: String) -> float:
	return float(Data.DIFFICULTY[difficulty][key])

## Suppliers charge a growing store more.
func supplier_markup() -> float:
	return 1.0 + minf(diff("creep") * (level() - 1), diff("cap"))

func rent_for(exp_n: int) -> float:
	return roundf(Data.RENT[exp_n] * diff("upkeep"))

# ------------------------------------------------------------------ new game
func new_game(how_hard := 1) -> void:
	difficulty = clampi(how_hard, 0, 2)
	store_name = "Coral Cove Aquatics"
	decor = Data.DECOR_START.duplicate(true)
	decor_owned = []
	for it in decor.items:
		if not decor_owns(it.kind, it.id):
			decor_owned.append(it.kind + ":" + it.id)
	money = diff("money")
	day = 1
	minutes = float(START_MIN)
	store_open = false
	closing = false
	reputation = 50.0
	xp = 0.0
	expansion = 0
	upgrades = {}
	licenses = {}
	prices = {}
	backstock = {"flakes": 6, "medicine": 2}
	employees = []
	new_applicants()
	jobs = []
	bills = []
	accrued = {"Electricity": 0.0, "Water": 0.0, "Rent": 0.0}
	pending_orders = []
	uid_counter = 1
	stats = {}
	achievements = {}
	followers = 12
	posts = []
	fans = []
	messages = []
	weather = "sunny"
	forecast = [_roll_weather(), _roll_weather(), _roll_weather()]
	deal = {}
	text_msg("Mom", "Good luck on opening day, sweetie! So proud of you. Send me pictures of the fish!", "family")
	text_msg("AquaSupply Co.", "Welcome! Orders from the computer in the back room arrive by truck within the hour.", "deal")
	power_out = false
	store_lights = true
	water_off = false
	locked_out = false
	loan = 0.0
	fixtures = []
	hand_truck = {}
	boxes = [
		{"type": "product", "id": "plant_java_fern", "count": 6, "pos": [3.0, 0.3, -8.5]},
		{"type": "product", "id": "decor_skull", "count": 2, "pos": [4.2, 0.3, -8.5]},
		{"type": "fish", "id": "guppy", "count": 8, "pos": [5.4, 0.3, -8.5]},
	]
	fixtures.append({"uid": next_uid(), "type": "tank_125", "slot": "back_0_1", "tank": showpiece_tank()})
	var shelf := new_shelf_data("shelf_small")
	shelf.slots[0] = {"pid": "flakes", "count": 8}
	fixtures.append({"uid": next_uid(), "type": "shelf_small", "slot": "back_1_0", "shelf": shelf})
	fixtures.append(snack_machine())
	reset_today()
	running = true
	emit_signal("state_changed")
	emit_signal("money_changed", money)

func next_uid() -> int:
	uid_counter += 1
	return uid_counter

## The showpiece everyone sees first: a big planted aquarium on the back wall, with plenty of room for more fish
func showpiece_tank() -> Dictionary:
	var tank := new_tank_data("tank_125")
	tank.light = 2
	for i in range(18):
		tank.fish.append(new_fish("neon_tetra"))
	for i in range(4):
		tank.fish.append(new_fish("cory"))
	for q in [["vallisneria", -0.93, -0.17, 0.95], ["vallisneria", -0.8, -0.2, 0.85], ["vallisneria", -0.68, -0.18, 0.7], ["amazon_sword", -0.52, -0.09, 0.95],
			["vallisneria", 0.87, -0.12, 0.85], ["amazon_sword", 0.45, -0.12, 0.8], ["ludwigia", 0.62, -0.19, 0.95], ["ludwigia", 0.72, -0.15, 0.8],
			["rotala", 0.82, -0.18, 0.9], ["rotala", -0.34, -0.2, 0.8], ["anubias", 0.26, 0.05, 0.85], ["anubias", -0.28, 0.02, 0.7],
			["hairgrass", -0.6, 0.12, 0.85], ["hairgrass", -0.45, 0.17, 0.7], ["hairgrass", 0.55, 0.13, 0.85], ["hairgrass", 0.7, 0.17, 0.7]]:
		if Data.PLANTS.has(q[0]):
			tank.plants.append({"id": q[0], "x": q[1], "z": q[2], "growth": q[3], "keep": true})
	tank.decor.append({"id": "driftwood", "x": 0.0, "z": -0.05, "rot": 0.4})
	return tank

func new_tank_data(type: String) -> Dictionary:
	var salt: bool = Data.FIXTURES[type].water == "salt"
	return {"fish": [], "plants": [], "decor": [], "substrate": "aragonite" if salt else "gravel_natural",
		"dirt": 5.0, "algae": 0.0, "filter": 1, "light": (3 if Data.FIXTURES[type].get("jelly", false) else 4) if salt else 1, "heater": true, "air": false,
		"co2": false, "fert": 0.0, "medicated": 0.0, "fed": 0.0}

## The vending machine every store comes with, in the front corner by the checkout.
func snack_machine() -> Dictionary:
	var sh := new_shelf_data("vending")
	for q in [[0, "snack_chips"], [4, "snack_gummies"], [6, "snack_choco"], [8, "snack_cola"]]:
		sh.slots[q[0]] = {"pid": q[1], "count": 5}
	return {"uid": next_uid(), "type": "vending", "slot": "snack_corner", "shelf": sh}

func new_shelf_data(type: String) -> Dictionary:
	var n: int = Data.FIXTURES[type].levels * Data.FIXTURES[type].cols
	var slots := []
	for i in range(n):
		slots.append({"pid": "", "count": 0})
	return {"slots": slots}

func new_fish(sp: String) -> Dictionary:
	return {"sp": sp, "health": 100.0, "hunger": 10.0, "sick": false, "dead": false,
		"uid": next_uid(), "dead_time": 0.0, "sex": "f" if randf() < 0.5 else "m"}

## Fish saved before breeding existed have no sex: derive a stable one from their id.
static func fish_sex(f: Dictionary) -> String:
	if f.has("sex"):
		return f.sex
	return "f" if int(f.get("uid", 0)) % 2 == 0 else "m"

static func is_fry(f: Dictionary) -> bool:
	return f.has("age")

# ------------------------------------------------------------------ economy
func get_price(id: String) -> float:
	if prices.has(id):
		return prices[id]
	return Data.market_price(id)

func set_price(id: String, v: float) -> void:
	prices[id] = snappedf(maxf(v, 0.01), 0.01)
	emit_signal("state_changed")

func can_afford(v: float) -> bool:
	return money >= v - 0.001

func spend(v: float, category := "other_spent") -> bool:
	if not can_afford(v):
		emit_signal("notify", "Not enough money!", Color(1, 0.4, 0.4))
		return false
	money -= v
	if today.has(category):
		today[category] += v
	emit_signal("money_changed", money)
	return true

# ------------------------------------------------------------------ achievements
## Adds to a lifetime counter and unlocks any achievement it completes.
func track(stat: String, amount := 1.0) -> void:
	stats[stat] = float(stats.get(stat, 0.0)) + amount
	_check_achievements(stat)

## For "highest ever" values (tanks owned, followers, reputation).
func track_max(stat: String, value: float) -> void:
	if value > float(stats.get(stat, 0.0)):
		stats[stat] = value
		_check_achievements(stat)

func _check_achievements(stat: String) -> void:
	for a in Data.ACHIEVEMENTS:
		if a.stat == stat and not achievements.has(a.id) and float(stats.get(stat, 0.0)) >= float(a.goal):
			achievements[a.id] = day
			money += float(a.reward)
			emit_signal("money_changed", money)
			emit_signal("achievement_unlocked", a)

func earn(v: float) -> void:
	track("revenue", v)
	money += v
	xp += v
	today.revenue += v
	emit_signal("money_changed", money)

const LEVEL_XP := 900.0        # sales needed for level 2; level n+1 needs n * n times this

func level() -> int:
	return 1 + int(sqrt(xp / LEVEL_XP))

func next_level_xp() -> float:
	var l := level()
	return LEVEL_XP * l * l

## Good word spreads slowly, and the better known the store is, the harder it is to impress people more.
## Bad experiences always count in full.
func change_rep(d: float) -> void:
	if d > 0.0:
		d *= 0.33 * clampf((100.0 - reputation) / 50.0, 0.15, 2.0)
	else:
		d *= diff("harm")
	reputation = clampf(reputation + d, 0.0, 100.0)
	track_max("reputation", reputation)

func complain(reason: String) -> void:
	today.complaints[reason] = today.complaints.get(reason, 0) + 1

func is_unlocked(lic: String) -> bool:
	return lic == "" or licenses.has(lic)

func upgrade_level(id: String) -> int:
	return int(upgrades.get(id, 0))

func upgrade_cost(id: String) -> float:
	var base: float = Data.UPGRADES[id].cost
	return base * pow(2.2, upgrade_level(id))

func buy_upgrade(id: String) -> bool:
	var u: Dictionary = Data.UPGRADES[id]
	if upgrade_level(id) >= u.max or level() < u.level:
		return false
	if not spend(upgrade_cost(id)):
		return false
	upgrades[id] = upgrade_level(id) + 1
	emit_signal("notify", "Upgrade purchased: " + u.name, Color(0.5, 1, 0.6))
	emit_signal("state_changed")
	return true

func buy_license(id: String) -> bool:
	var l: Dictionary = Data.LICENSES[id]
	if licenses.has(id) or level() < l.level:
		return false
	if not spend(l.cost):
		return false
	licenses[id] = true
	emit_signal("notify", "License acquired: " + l.name, Color(0.5, 1, 0.6))
	emit_signal("state_changed")
	return true

func buy_expansion() -> bool:
	if expansion >= Data.EXPANSIONS.size():
		return false
	var e: Dictionary = Data.EXPANSIONS[expansion]
	if level() < e.level:
		return false
	if not spend(e.cost):
		return false
	expansion += 1
	emit_signal("notify", e.name + " complete!", Color(0.5, 1, 0.6))
	track("expansions")
	emit_signal("state_changed")
	return true

func staff_count(type: String) -> int:
	var n := 0
	for e in employees:
		if e.type == type:
			n += 1
	return n

func hire(type: String) -> bool:
	var s: Dictionary = Data.STAFF[type]
	if xp < s.unlock or staff_count(type) >= s.max:
		return false
	var nm: String = Data.STAFF_NAMES[randi() % Data.STAFF_NAMES.size()]
	employees.append({"type": type, "name": nm})
	emit_signal("notify", "Hired %s the %s" % [nm, s.name], Color(0.5, 1, 0.6))
	track("staff_hired")
	emit_signal("state_changed")
	return true

## Every morning somebody new asks for work: one for each kind of job, or three for the job in your ad.
func new_applicants(role := "") -> void:
	var taken := employees.map(func(e): return e.name)
	applicants = []
	for type in Data.STAFF:
		var a := Staff.person(role if role != "" else type, taken, role != "")
		taken.append(a.name)
		applicants.append(a)

func post_ad(role: String) -> bool:
	if not spend(Staff.AD_COST, "other_spent"):
		return false
	new_applicants(role)
	emit_signal("state_changed")
	return true

func hire_applicant(index: int) -> bool:
	if index < 0 or index >= applicants.size():
		return false
	var a: Dictionary = applicants[index]
	if staff_count(a.type) >= int(Data.STAFF[a.type].max):
		return false
	applicants.remove_at(index)
	employees.append(a)
	emit_signal("notify", "Hired %s the %s" % [a.name, Data.STAFF[a.type].name], Color(0.5, 1, 0.6))
	track("staff_hired")
	emit_signal("state_changed")
	return true

## Someone who has learned something asks for a raise: yes makes them better, no leaves things as they are.
func answer_raise(index: int, yes: bool) -> void:
	if index < 0 or index >= employees.size() or not employees[index].has("offer"):
		return
	var e: Dictionary = employees[index]
	if yes:
		Staff.better(e, int(e.offer))
		e.pay = float(e.get("pay", 1.0)) + Staff.RAISE
	e.erase("offer")
	e.days = 0
	emit_signal("state_changed")

func fire(index: int) -> void:
	if index >= 0 and index < employees.size():
		var e: Dictionary = employees[index]
		employees.remove_at(index)
		emit_signal("notify", "%s has left the store." % e.name, Color(1, 0.8, 0.4))
		emit_signal("state_changed")

# ------------------------------------------------------------------ orders
func delivery_minutes() -> float:
	return 4.0 if upgrade_level("express_delivery") > 0 else 11.0

func order_cost(items: Array) -> float:
	var total := 0.0
	for it in items:
		total += unit_order_cost(it.type, it.id) * it.count
	return total

func unit_order_cost(type: String, id: String) -> float:
	var off := (1.0 - deal_for(type, id)) * supplier_markup()
	match type:
		"product":
			return Data.PRODUCTS[id].cost * Data.PRODUCTS[id].box * off
		"fish":
			return Data.FISH[id].cost * Data.FISH[id].batch * off
		"fixture":
			return Data.FIXTURES[id].cost
	return 0.0

## fee: extra fraction on top (ordering from the phone costs a little more).
func place_order(items: Array, fee := 0.0) -> bool:
	if items.is_empty():
		return false
	var cost := snappedf(order_cost(items) * (1.0 + fee), 0.01)
	if not spend(cost, "stock_spent"):
		return false
	var arrive := minutes + delivery_minutes()
	var order := {"items": items.duplicate(true), "arrive_day": day, "arrive_min": arrive}
	# trucks run as long as the store can be open; only after closing up does it wait for the morning
	var tomorrow := closing or arrive >= LATE_MIN
	if tomorrow:
		order.arrive_day = day + 1
		order.arrive_min = START_MIN + 10
	pending_orders.append(order)
	track("orders")
	emit_signal("notify", "Order placed ($%.2f). Truck arriving %s%s." % [cost, "TOMORROW at " if tomorrow else "around ", fmt_time(order.arrive_min)],
		Color(0.6, 0.85, 1))
	return true

# ------------------------------------------------------------------ time
func fmt_time(m: float) -> String:
	var h := int(m) / 60
	var mm := int(m) % 60
	var ap := "AM" if h < 12 else "PM"
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, mm, ap]

func set_open(v: bool) -> void:
	if v and closing:
		emit_signal("notify", "You've closed up for the night. Come back tomorrow!", Color(1, 0.7, 0.4))
		return
	if v and locked_out:
		emit_signal("notify", "The landlord locked the store! Pay your rent at the computer.", Color(1, 0.4, 0.4))
		return
	if not v and store_open and minutes >= NIGHT_MIN:
		close_for_night()
		return
	store_open = v
	emit_signal("store_open_changed", v)
	if not v:
		emit_signal("notify", "Store closed for now - flip the sign to reopen. After 5 PM, closing the sign ends the day.",
			Color(0.9, 0.85, 0.6))

## Ends the business day: no new customers, the report comes once the last shoppers leave.
func close_for_night() -> void:
	if closing:
		return
	closing = true
	store_open = false
	emit_signal("store_open_changed", false)
	emit_signal("notify", "Closed for the night. Finish up with the last customers!", Color(1, 0.8, 0.4))

func advance(delta: float) -> void:
	if not running or closing:
		return
	if minutes >= LATE_MIN:
		emit_signal("notify", "It's midnight - time to go home!", Color(1, 0.8, 0.4))
		close_for_night()
		return
	var before := int(minutes)
	minutes += delta / sec_per_game_min
	if int(minutes) != before:
		emit_signal("time_changed", minutes)
		if int(minutes) == OPEN_MIN and not store_open:
			emit_signal("notify", "It's 8:00 AM - open the store at the front door sign!", Color(0.7, 1, 0.7))
		if int(minutes) == CLOSE_MIN:
			emit_signal("notify", "It's 8:00 PM - turn the front door sign to CLOSED when you're ready to end the day.",
				Color(1, 0.85, 0.5))

## Daily pay: a bigger store is more work, so everybody earns 40% more with each expansion.
func staff_wage(type: String) -> float:
	return roundf(float(Data.STAFF[type].wage) * (1.0 + 0.4 * expansion) * diff("upkeep"))

func employee_wage(e: Dictionary) -> float:
	return roundf(staff_wage(e.type) * float(e.get("pay", 1.0)))

## Called when the night report is dismissed. Computes daily expenses and starts the next day.
func end_day_finances() -> Dictionary:
	var res := {"wages": 0.0, "electric": 0.0, "water": 0.0, "rent": 0.0, "new_bills": []}
	# wages paid immediately
	for e in employees:
		res.wages += employee_wage(e)
		Staff.learn(e)
	if res.wages > 0:
		money -= res.wages
		today.wages += res.wages
	# accrue utilities
	var tanks := 0
	var equip := 0.0
	var water_tanks := 0.0
	for f in fixtures:
		if f.has("tank"):
			tanks += 1
			var t: Dictionary = f.tank
			equip += float(t.light) * 1.2 + float(t.filter) * 0.8 + (1.5 if t.heater else 0.0) + \
				(0.5 if t.air else 0.0) + (0.8 if t.co2 else 0.0)
			water_tanks += Data.FIXTURES[f.type].cap / 20.0
		elif Data.FIXTURES[f.type].kind == "vending":
			equip += 2.5
	var e_mult := 0.7 if upgrade_level("efficient_leds") > 0 else 1.0
	var w_mult := 0.7 if upgrade_level("water_recycling") > 0 else 1.0
	res.electric = (10.0 + 4.0 * tanks + equip + 6.0 * expansion) * (1.0 + 0.25 * expansion) * e_mult * diff("upkeep")
	res.water = (3.0 + 1.5 * water_tanks + 4.0 * today.water_changes) * w_mult * diff("upkeep")
	res.rent = rent_for(expansion)
	accrued.Electricity += res.electric
	accrued.Water += res.water
	accrued.Rent += res.rent
	if day % BILL_PERIOD == 0:
		for k in accrued:
			if accrued[k] > 0.01:
				var b := {"kind": k, "amount": snappedf(accrued[k], 0.01), "issued": day, "due": day + BILL_PERIOD,
					"paid": false, "late": false}
				bills.append(b)
				res.new_bills.append(b)
				accrued[k] = 0.0
	# emergency loan: the bank takes 20% of today's takings (at least $20) until it's repaid
	res["loan"] = 0.0
	if loan > 0.0:
		var pay := minf(loan, maxf(20.0, today.revenue * 0.2))
		pay = minf(pay, maxf(money, 0.0))
		if pay > 0.0:
			loan = snappedf(loan - pay, 0.01)
			money -= pay
			res.loan = pay
			if loan <= 0.0:
				loan = 0.0
				emit_signal("notify", "Emergency loan fully repaid!", Color(0.6, 1, 0.6))
	emit_signal("money_changed", money)
	return res

# ------------------------------------------------------------------ emergency loan
## How much the bank will lend: more once the store has grown.
func loan_amount() -> float:
	return 400.0 + 300.0 * expansion

## One loan at a time. You get loan_amount() now and owe 15% more, repaid from nightly takings.
func take_loan() -> bool:
	if loan > 0.0:
		return false
	var amt := loan_amount()
	money += amt
	loan = snappedf(amt * 1.15, 0.01)
	emit_signal("notify", "The bank lent you %s. You'll repay %s from your takings each night." % [Mk.money(amt), Mk.money(loan)],
		Color(0.6, 0.9, 1))
	emit_signal("money_changed", money)
	emit_signal("state_changed")
	return true

## Pay off the rest of the loan early.
func repay_loan() -> bool:
	if loan <= 0.0 or money < loan:
		return false
	money -= loan
	emit_signal("notify", "Paid off the loan: %s" % Mk.money(loan), Color(0.6, 1, 0.6))
	loan = 0.0
	emit_signal("money_changed", money)
	emit_signal("state_changed")
	return true

func start_next_day() -> void:
	day += 1
	track_max("days", day)
	minutes = float(START_MIN)
	closing = false
	store_open = false
	# overdue bills
	power_out = false
	water_off = false
	locked_out = false
	# old paid bills are dropped after three weeks so the list (and the save file) doesn't grow forever
	bills = bills.filter(func(b): return not b.paid or day - int(b.issued) <= 21)
	for b in bills:
		if b.paid:
			continue
		if day > b.due:
			if not b.late:
				b.late = true
				b.amount = snappedf(b.amount * 1.10, 0.01)
			else:
				b.amount = snappedf(b.amount * 1.05, 0.01)
			var over: int = day - b.due
			if b.kind == "Electricity" and over >= 2:
				power_out = true
			if b.kind == "Water" and over >= 2:
				water_off = true
			if b.kind == "Rent" and over >= 4:
				locked_out = true
	if power_out:
		emit_signal("notify", "POWER CUT! Electricity bill is overdue - filters and lights are off!", Color(1, 0.3, 0.3))
	if water_off:
		emit_signal("notify", "WATER SHUT OFF! Pay the water bill to do water changes.", Color(1, 0.3, 0.3))
	if locked_out:
		emit_signal("notify", "LOCKED OUT! Rent is very late. Pay it at the computer to reopen (short of money? Borrow in the Bills app).", Color(1, 0.3, 0.3))
	reset_today()
	_phone_new_day()
	new_applicants()
	emit_signal("new_day", day)
	emit_signal("state_changed")

func unpaid_bills() -> Array:
	var out := []
	for b in bills:
		if not b.paid:
			out.append(b)
	return out

func pay_bill(b: Dictionary) -> bool:
	if b.paid:
		return false
	if not spend(b.amount, "bills_paid"):
		return false
	b.paid = true
	track("bills_paid")
	if not b.get("late", false):
		track("bills_on_time")
	# lift penalties immediately
	var still_e := false
	var still_w := false
	var still_r := false
	for o in bills:
		if o.paid or day <= o.due:
			continue
		if o.kind == "Electricity" and day - o.due >= 2:
			still_e = true
		if o.kind == "Water" and day - o.due >= 2:
			still_w = true
		if o.kind == "Rent" and day - o.due >= 4:
			still_r = true
	power_out = still_e
	water_off = still_w
	locked_out = still_r
	emit_signal("notify", "Paid %s bill: $%.2f" % [b.kind, b.amount], Color(0.6, 1, 0.6))
	emit_signal("state_changed")
	return true

# ------------------------------------------------------------------ save / load
func _ser(v):
	if v is Vector3:
		return [v.x, v.y, v.z]
	if v is Color:
		return v.to_html()
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _ser(v[k])
		return d
	if v is Array:
		var a := []
		for x in v:
			a.append(_ser(x))
		return a
	return v

func save_game(world_boxes: Array) -> void:
	boxes = world_boxes
	var d := {
		"version": 3, "difficulty": difficulty, "store_name": store_name, "money": money, "day": day, "reputation": reputation,
		"xp": xp, "expansion": expansion, "upgrades": upgrades, "licenses": licenses, "prices": prices,
		"backstock": backstock, "fixtures": fixtures, "boxes": boxes, "hand_truck": hand_truck, "employees": employees, "applicants": applicants, "bills": bills,
		"accrued": accrued, "pending_orders": pending_orders, "uid_counter": uid_counter,
		"power_out": power_out, "store_lights": store_lights, "water_off": water_off, "locked_out": locked_out, "loan": loan,
		"stats": stats, "achievements": achievements, "followers": followers, "posts": posts, "fans": fans,
		"decor": decor, "decor_owned": decor_owned, "jobs": jobs,
		"messages": messages, "weather": weather, "forecast": forecast, "deal": deal,
		# where in the day you were (an autosave can happen mid-day)
		"minutes": minutes, "today": today,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_ser(d)))
		f.close()

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func load_game() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = parsed
	store_name = d.get("store_name", store_name)
	decor = Data.DECOR_START.duplicate(true)      # older saves get the new free trimmings
	var dd: Dictionary = d.get("decor", {})
	for k in Data.DECOR_KINDS:
		if not k in Data.DECOR_PLACED and Data.DECOR_KINDS[k].has(str(dd.get(k, ""))):
			decor[k] = String(dd[k])
	if not dd.is_empty() and not dd.has("mural"):
		decor.mural = "tide"          # they picked their own colours: keep to the plain border
	if dd.has("items"):
		decor.items = []
		for it in dd.items:
			if it.get("kind", "") in Data.DECOR_PLACED and Data.DECOR_KINDS[it.kind].has(it.get("id", "")):
				if it.kind == "poster" and it.id == "koi" and absf(float(it.get("y", 0.0)) - 2.1) < 0.001 and absf(float(it.get("z", 9.0))) < 0.001:
					it.y = 1.98       # it used to hang over the edge of the neon sign above it
				decor.items.append(it)
	else:
		# older saves had numbered poster spots
		decor.items = decor.items.filter(func(it): return it.kind != "poster")
		var rx := 8.0 + 8.0 * int(d.get("expansion", 0))
		for k in dd.get("posters", {}):
			var i := int(k)
			if i < 0 or i > 9 or not Data.POSTERS.has(dd.posters[k]):
				continue
			var it := {"kind": "poster", "id": String(dd.posters[k]), "y": 2.15}
			if i < 4:
				it.merge({"x": [-6.6, -3.4, 3.2, 6.2][i], "z": -5.988, "yaw": 0.0})
			else:
				var z: float = [-3.6, 0.0, 3.6][(i - 4) % 3]
				if i == 6:
					z = 0.95      # room for the neon sign and the counter
				it.merge({"x": -7.988 if i < 7 else rx - 0.012, "z": z, "yaw": PI * 0.5 if i < 7 else -PI * 0.5})
			decor.items.append(it)
		# still the plain look it came with: gets the new one (the old colours stay free to pick)
		if decor.wall == "white" and decor.trim == "marine" and decor.floor == "gray":
			for k in ["wall", "trim", "floor", "mural"]:
				decor[k] = Data.DECOR_START[k]
	# a store that still looks the way it came gets the neon look (the old one stays free to pick)
	if decor.wall == "cream" and decor.trim == "teal" and decor.floor == "caramel" and decor.mural == "tide" and not dd.has("look"):
		for k in ["wall", "floor", "mural"]:
			decor[k] = Data.DECOR_START[k]
		decor.items = decor.items.filter(func(it): return not (it.kind == "rug" and Vector2(float(it.x) + 3.4, float(it.z) + 3.75).length() < 0.02 or it.kind == "rug" and Vector2(float(it.x) - 0.1, float(it.z) - 3.0).length() < 0.02))
		for it in decor.items:
			if it.kind == "bench" and it.id == "sunset" and Vector2(float(it.x) - 4.9, float(it.z) - 5.62).length() < 0.02:
				it.id = "neon"
		for nw in Data.DECOR_START.items:          # and its neon pictures, where the wall is free
			var free: bool = nw.kind == "neon"
			for it in decor.items:
				if StoreDecor.on_wall(it.kind) and is_equal_approx(float(it.yaw), float(nw.yaw)):
					var along: float = float(it.x) - float(nw.x) if float(nw.yaw) == 0.0 else float(it.z) - float(nw.z)
					free = free and Vector2(along, float(it.y) - float(nw.y)).length() > 1.1
			if free:
				var it2: Dictionary = nw.duplicate()
				if nw.yaw != 0.0:
					it2.x = 8.0 + 8.0 * int(d.get("expansion", 0)) - 0.012
				decor.items.append(it2)
	for it in decor.items:
		if it.kind == "sign" and decor.mural == "arcade":
			it.y = minf(float(it.y), 2.88)       # clear of the neon tubes
	# the purple confetti carpet it used to come with makes way for boards that go with the walls (it stays free to pick)
	if decor.floor == "carpet" and int(dd.get("look", 0)) < 3:
		decor.floor = Data.DECOR_START.floor
	if decor.wall == "grape" and int(dd.get("look", 0)) < 3:
		decor.wall = Data.DECOR_START.wall
	decor.look = 3
	decor_owned = Array(d.get("decor_owned", []))
	money = float(d.money)
	day = int(d.day)
	reputation = float(d.reputation)
	xp = float(d.xp)
	if int(d.get("version", 1)) < 2:
		xp *= LEVEL_XP / 400.0      # levels take more sales now: older saves keep the level they had
	expansion = int(d.expansion)
	upgrades = d.upgrades
	licenses = d.licenses
	prices = d.prices
	backstock = {}
	for k in d.backstock:
		backstock[k] = int(d.backstock[k])
	fixtures = d.fixtures
	for fx in fixtures:
		fx.uid = int(fx.uid)
		if fx.has("tank"):
			fx.tank.filter = int(fx.tank.filter)
			fx.tank.light = int(fx.tank.light)
			for fi in fx.tank.fish:
				fi.uid = int(fi.uid)
		if fx.has("shelf"):
			for s in fx.shelf.slots:
				s.count = int(s.count)
	boxes = d.boxes
	hand_truck = d.get("hand_truck", {})
	for b in boxes:
		b.count = int(b.count)
	employees = d.employees
	applicants = d.get("applicants", [])
	if applicants.is_empty():
		new_applicants()
	jobs = []
	for j in d.get("jobs", []):
		if j.kind == "special" and Data.item_name(j.id) == j.id:
			continue          # something that is no longer sold
		for k in ["uid", "due", "qty"]:
			if j.has(k):
				j[k] = int(j[k])
		jobs.append(j)
	bills = d.bills
	accrued = d.accrued
	pending_orders = d.pending_orders
	for o in pending_orders:
		o.arrive_day = int(o.arrive_day)
		for it in o.items:
			it.count = int(it.count)
	uid_counter = int(d.uid_counter)
	if int(d.get("version", 1)) < 3:
		fixtures.append(snack_machine())        # older saves get the snack machine too
	power_out = bool(d.get("power_out", false))
	store_lights = bool(d.get("store_lights", true))
	water_off = bool(d.get("water_off", false))
	locked_out = bool(d.get("locked_out", false))
	loan = float(d.get("loan", 0.0))
	difficulty = clampi(int(d.get("difficulty", 1)), 0, 2)
	stats = d.get("stats", {})
	achievements = d.get("achievements", {})
	followers = int(d.get("followers", 12))
	fans = Array(d.get("fans", []))
	posts = d.get("posts", [])
	for p in posts:
		p.likes = int(p.likes)
		p.stars = int(p.stars)
	messages = Array(d.get("messages", []))
	for m in messages:
		m.day = int(m.day)
	weather = String(d.get("weather", "sunny"))
	if not WEATHER.has(weather):
		weather = "sunny"
	forecast = Array(d.get("forecast", []))
	if forecast.size() < 3:
		forecast = [_roll_weather(), _roll_weather(), _roll_weather()]
	deal = d.get("deal", {})
	if deal.has("day"):
		deal.day = int(deal.day)
	# back to the time of the save (the sign starts closed: flip it to reopen)
	minutes = clampf(float(d.get("minutes", START_MIN)), float(START_MIN), float(LATE_MIN - 1))
	store_open = false
	closing = false
	reset_today()
	var td = d.get("today", {})
	if td is Dictionary:
		for k in td:
			if today.has(k):
				today[k] = td[k]
	running = true
	emit_signal("money_changed", money)
	emit_signal("state_changed")
	return true

# ------------------------------------------------------------------ store decoration
func decor_owns(kind: String, id: String) -> bool:
	var cat: Dictionary = Data.DECOR_KINDS[kind]
	return int(cat[id].cost) == 0 or decor_owned.has(kind + ":" + id)

## Buy a design (once; after that it's yours). Returns false if you can't afford it.
func buy_decor(kind: String, id: String) -> bool:
	if not decor_owns(kind, id):
		if not spend(float(Data.DECOR_KINDS[kind][id].cost), "other_spent"):
			return false
		decor_owned.append(kind + ":" + id)
	return true

## Buy (if needed) and apply a paint, trim, floor or mural.
func set_decor(kind: String, id: String) -> bool:
	if not buy_decor(kind, id):
		return false
	decor[kind] = id
	track_max("decor_score", decor_score())
	emit_signal("decor_changed")
	return true

## 0..10: how nicely the store is decorated (custom paint, trim, floor and posters).
func decor_score() -> int:
	var sc := 0
	if int(Data.WALL_PAINTS[decor.wall].cost) > 0:
		sc += 2
	if not decor.trim in ["marine", "teal"]:
		sc += 1
	if int(Data.FLOORS[decor.floor].cost) > 0:
		sc += 2
	if Data.MURALS.get(decor.get("mural", "none"), Data.MURALS.none).cost > 0:
		sc += 1
	# what the store came with doesn't count; different things you picked yourself do
	var mine := {}
	for it in decor.items:
		if not Data.DECOR_START.items.any(func(q): return q.kind == it.kind and q.id == it.id):
			mine[it.kind + it.id] = true
	sc += mini(mine.size(), 5)
	return mini(sc, 10)

