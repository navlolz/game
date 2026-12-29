extends Node
## Static game catalog: products, fish, plants, decorations, fixtures, upgrades, staff.

# ---------------------------------------------------------------- licenses
# A license unlocks new items in the computer shop. "" = always available.
var LICENSES := {
	"lic_planted": {"name": "Planted Tank License", "cost": 400, "level": 2,
		"desc": "Sell advanced live plants, aqua soil, CO2 kits and fertilizer."},
	"lic_equipment": {"name": "Pro Equipment License", "cost": 600, "level": 2,
		"desc": "Canister filters, full-spectrum LEDs, big aquarium kits, 75 gal display tanks."},
	"lic_cichlid": {"name": "Cichlid License", "cost": 900, "level": 3,
		"desc": "Oscars, Jack Dempseys, Rams, Kribensis, Yellow Labs and cichlid food."},
	"lic_reef": {"name": "Saltwater Reef License", "cost": 1500, "level": 3,
		"desc": "Saltwater and reef tanks, marine fish and invertebrates, corals, reef lights, skimmers, wavemakers and salt mix."},
	"lic_exotic": {"name": "Exotic Fish License", "cost": 5000, "level": 7,
		"desc": "Discus, Silver Arowana, Mandarin Dragonets and 125 gal display tanks."},
	"lic_shark": {"name": "Shark Permit", "cost": 4000, "level": 6,
		"desc": "The giant 300 gallon Shark Tank, bamboo, epaulette, coral cat and blacktip reef sharks, cownose rays, plus shark food."},
}

# ---------------------------------------------------------------- products
# id: name, category, wholesale cost per unit, market price, units per box, size (s/m/l/xl), shape, color, extra
var PRODUCTS := {}
var CATEGORIES := ["Food", "Filters", "Heaters", "Lighting", "Substrate", "Care", "Accessories",
	"Aquariums", "Decor", "Plants", "Reef", "Snacks"]

# ---------------------------------------------------------------- fish
var FISH := {}

# ---------------------------------------------------------------- plants (live, go in tanks or sold potted)
var PLANTS := {}

# ---------------------------------------------------------------- decorations
var DECOR := {}

# ---------------------------------------------------------------- fixtures (furniture)
var FIXTURES := {
	"tank_20": {"name": "20 Gallon Display Tank", "kind": "tank", "cost": 120, "w": 0.8, "d": 0.38, "h": 0.42,
		"cap": 10, "water": "fresh", "lic": ""},
	"tank_40": {"name": "40 Gallon Display Tank", "kind": "tank", "cost": 260, "w": 1.2, "d": 0.45, "h": 0.5,
		"cap": 20, "water": "fresh", "lic": ""},
	"tank_75": {"name": "75 Gallon Display Tank", "kind": "tank", "cost": 480, "w": 1.6, "d": 0.5, "h": 0.56,
		"cap": 34, "water": "fresh", "lic": "lic_equipment"},
	"tank_125": {"name": "125 Gallon Display Tank", "kind": "tank", "cost": 950, "w": 2.1, "d": 0.56, "h": 0.62,
		"cap": 56, "water": "fresh", "lic": "lic_exotic"},
	"nano_reef_20": {"name": "20 Gallon Nano Reef", "kind": "tank", "cost": 380, "w": 0.8, "d": 0.4, "h": 0.45,
		"cap": 8, "water": "salt", "lic": "lic_reef"},
	"salt_40": {"name": "40 Gallon Saltwater Tank", "kind": "tank", "cost": 650, "w": 1.2, "d": 0.45, "h": 0.5,
		"cap": 16, "water": "salt", "lic": "lic_reef"},
	"reef_90": {"name": "90 Gallon Reef Tank", "kind": "tank", "cost": 1400, "w": 1.7, "d": 0.56, "h": 0.6,
		"cap": 30, "water": "salt", "lic": "lic_reef"},
	"jelly_30": {"name": "30 Gallon Jellyfish Tank (Kreisel)", "kind": "tank", "cost": 900, "w": 0.9, "d": 0.45, "h": 0.55,
		"cap": 12, "water": "salt", "lic": "lic_reef", "jelly": true},
	"shark_300": {"name": "300 Gallon Shark Tank", "kind": "tank", "cost": 4800, "w": 2.8, "d": 0.75, "h": 0.95,
		"cap": 90, "water": "salt", "lic": "lic_shark", "shark": true},
	"reef_150": {"name": "150 Gallon Reef Display", "kind": "tank", "cost": 2600, "w": 2.1, "d": 0.62, "h": 0.66,
		"cap": 52, "water": "salt", "lic": "lic_reef"},
	"shelf_small": {"name": "Small Shelf (6 slots)", "kind": "shelf", "cost": 150, "w": 1.3, "levels": 3, "cols": 2, "lic": ""},
	"vending": {"name": "Snack Vending Machine (12 rows)", "kind": "vending", "cost": 420, "w": 1.0, "levels": 4, "cols": 3, "lic": ""},
	"shelf_large": {"name": "Large Shelf (12 slots)", "kind": "shelf", "cost": 340, "w": 2.1, "levels": 4, "cols": 3, "lic": ""},
}

# ---------------------------------------------------------------- upgrades
var UPGRADES := {
	"auto_feeders": {"name": "Auto Feeders", "cost": 600, "level": 2, "max": 1,
		"desc": "Every display tank is fed automatically at 9:00 and 17:00."},
	"better_filtration": {"name": "Central Filtration", "cost": 800, "level": 2, "max": 1,
		"desc": "All tanks get dirty 25% slower."},
	"uv_sterilizers": {"name": "UV Sterilizers", "cost": 1200, "level": 3, "max": 1,
		"desc": "Disease chance -50% and algae growth -30% in every tank."},
	"advertising": {"name": "Advertising Campaign", "cost": 500, "level": 1, "max": 3,
		"desc": "More customers visit every day. Each level costs more."},
	"store_music": {"name": "Store Music", "cost": 300, "level": 1, "max": 1,
		"desc": "Relaxed customers: +10% price tolerance and more patience in line."},
	"express_delivery": {"name": "Express Delivery", "cost": 700, "level": 2, "max": 1,
		"desc": "Delivery trucks arrive 3x faster."},
	"efficient_leds": {"name": "Energy Efficient Lighting", "cost": 900, "level": 3, "max": 1,
		"desc": "Electricity bills -30%."},
	"water_recycling": {"name": "Water Recycling System", "cost": 900, "level": 3, "max": 1,
		"desc": "Water bills -30%."},
	"comfy_queue": {"name": "Queue Lounge", "cost": 450, "level": 2, "max": 1,
		"desc": "Benches and a fish TV at the register. Customers wait twice as long."},
}

var EXPANSIONS := [
	{"name": "Expansion 1: East Wing", "cost": 1800, "level": 2},
	{"name": "Expansion 2: Grand Hall", "cost": 5000, "level": 4},
	{"name": "Expansion 3: Aquatic Superstore", "cost": 10000, "level": 6},
]

## Rent per day by number of expansions.
const RENT := [45.0, 170.0, 360.0, 650.0]
## Picked at New Game. upkeep: rent, power, water and wages; creep: how much suppliers put their prices up per
## store level (and the most it can add up to); fussy: how much less over the usual price people accept;
## harm: how hard bad experiences hit your reputation.
const DIFFICULTY := [
	{"name": "Relaxed", "desc": "Low bills, steady supplier prices, forgiving customers.", "money": 400.0, "upkeep": 0.75, "creep": 0.0, "cap": 0.0, "fussy": -0.05, "harm": 0.6},
	{"name": "Normal", "desc": "Bills and supplier prices grow along with your store.", "money": 300.0, "upkeep": 1.0, "creep": 0.02, "cap": 0.2, "fussy": 0.0, "harm": 1.0},
	{"name": "Hard", "desc": "Less cash, steep bills, picky customers. Every fish counts.", "money": 220.0, "upkeep": 1.4, "creep": 0.035, "cap": 0.28, "fussy": 0.08, "harm": 1.35},
]
var STAFF := {
	"cashier": {"name": "Cashier", "wage": 60, "unlock": 0, "max": 1,
		"desc": "Runs the register and checks out customers for you."},
	"aquarist": {"name": "Aquarist", "wage": 85, "unlock": 0, "max": 2,
		"desc": "Feeds fish, scrubs algae, changes water, removes dead fish, gives medicine (uses Fish Medicine from storage) and puts fish from fish boxes into tanks."},
	"stocker": {"name": "Stocker", "wage": 70, "unlock": 0, "max": 2,
		"desc": "Restocks labelled shelf slots from the storage rack."},
}

var STAFF_NAMES := ["Maya", "Leo", "Priya", "Sam", "Ines", "Kai", "Noah", "Zoe", "Omar", "Ruth", "Theo", "Lina",
	"Jules", "Ravi", "Ada", "Finn", "Nadia", "Hugo", "Mei", "Tariq", "Bea", "Diego", "Yuki", "Elena", "Marcus", "Asha",
	"Otis", "Freya", "Jamal", "Rosa", "Emil", "Tess", "Kofi", "Greta", "Luca", "Imani"]

var SUBSTRATE_COLORS := {
	"gravel_natural": Color("a88b62"), "gravel_black": Color("222222"), "gravel_white": Color("ece6d6"),
	"gravel_pink": Color("e98bb5"), "gravel_blue": Color("3f74d8"), "aqua_soil": Color("3b2a1d"),
	"aragonite": Color("ddd4c2"), "live_sand": Color("d3c7ac"), "crushed_coral": Color("d9cbb6"),
}

var LIGHT_TIERS := [
	{"name": "No light", "color": Color(0.6, 0.65, 0.7), "energy": 0.0, "growth": 0.4},
	{"name": "Basic LED", "color": Color(0.95, 0.97, 1.0), "energy": 0.6, "growth": 1.0},
	{"name": "Full Spectrum", "color": Color(1.0, 0.97, 0.9), "energy": 0.9, "growth": 1.6},
	{"name": "RGB Color", "color": Color(0.85, 0.5, 1.0), "energy": 0.8, "growth": 1.2},
	{"name": "Reef Panel", "color": Color(0.45, 0.6, 1.0), "energy": 1.0, "growth": 1.5},
	{"name": "Actinic Blue Strip", "color": Color(0.3, 0.38, 1.0), "energy": 0.75, "growth": 1.1},
	{"name": "Pro Reef LED", "color": Color(0.62, 0.74, 1.0), "energy": 1.35, "growth": 2.2},
]
## Light tiers that corals can live under (anything else and they slowly bleach).
const REEF_LIGHTS := [4, 5, 6]

func _init() -> void:
	_build_products()
	_build_fish()

func _p(id: String, nm: String, cat: String, cost: float, price: float, box: int, size: String, shape: String,
		col: String, extra := {}) -> void:
	# boxes hold twice the listed amount (fewer, bigger deliveries)
	var d := {"id": id, "name": nm, "cat": cat, "cost": cost, "price": price, "box": box * 2, "size": size,
		"shape": shape, "color": Color(col), "lic": ""}
	for k in extra:
		d[k] = extra[k]
	PRODUCTS[id] = d

func _build_products() -> void:
	# Food
	_p("flakes", "Tropical Flakes", "Food", 2.5, 5.99, 12, "s", "bottle", "f28c28")
	_p("pellets", "Sinking Pellets", "Food", 3.0, 6.99, 12, "s", "bottle", "8a5a2b")
	_p("bloodworms", "Freeze-Dried Bloodworms", "Food", 3.5, 7.99, 12, "s", "bottle", "b3202a")
	_p("shark_food", "Frozen Squid & Shrimp (Shark Food)", "Food", 6.0, 13.99, 8, "s", "bag", "d8a0a0", {"lic": "lic_shark"})
	_p("algae_wafers", "Algae Wafers", "Food", 3.0, 6.49, 12, "s", "bag", "4c8c3a")
	_p("goldfish_food", "Goldfish Flakes", "Food", 2.0, 4.99, 12, "s", "bottle", "f2d22e")
	_p("betta_food", "Betta Pellets", "Food", 2.0, 4.49, 12, "s", "bottle", "e05aa0")
	_p("cichlid_pellets", "Cichlid Pellets", "Food", 4.0, 8.99, 12, "s", "bottle", "6a3fb0", {"lic": "lic_cichlid"})
	_p("marine_food", "Marine Pellets", "Food", 4.5, 9.99, 12, "s", "bottle", "2a62c9", {"lic": "lic_reef"})
	_p("frozen_brine", "Frozen Brine Shrimp", "Food", 3.0, 7.49, 12, "s", "bag", "d99a8a")
	# Filters
	_p("filter_sponge", "Sponge Filter", "Filters", 5.0, 11.99, 8, "m", "box", "dbe3ea", {"install": "filter", "tier": 1})
	_p("filter_hob", "Hang-On-Back Filter", "Filters", 18.0, 39.99, 6, "m", "box", "1f6fb2", {"install": "filter", "tier": 2})
	_p("filter_canister", "Canister Filter", "Filters", 55.0, 119.99, 3, "l", "box", "1c2b3a",
		{"install": "filter", "tier": 3, "lic": "lic_equipment"})
	_p("filter_media", "Filter Media Pack", "Filters", 4.0, 9.99, 10, "s", "bag", "eeeeee")
	# Heaters
	_p("heater_50", "50W Aquarium Heater", "Heaters", 9.0, 19.99, 8, "s", "box", "c0392b", {"install": "heater"})
	_p("heater_150", "150W Aquarium Heater", "Heaters", 16.0, 32.99, 6, "m", "box", "922b21", {"install": "heater"})
	_p("thermometer", "Digital Thermometer", "Heaters", 3.0, 7.99, 12, "s", "box", "7fb3d5")
	_p("thermometer_glass", "Glass Suction-Cup Thermometer", "Heaters", 2.0, 4.99, 12, "s", "box", "d6eaf8", {"install": "thermo"})
	# Lighting
	_p("led_basic", "Basic LED Light", "Lighting", 15.0, 29.99, 6, "m", "box", "f5f5f5", {"install": "light", "tier": 1})
	_p("led_full", "Full Spectrum LED", "Lighting", 40.0, 79.99, 4, "l", "box", "f7dc6f",
		{"install": "light", "tier": 2, "lic": "lic_equipment"})
	_p("led_rgb", "RGB Color LED", "Lighting", 30.0, 59.99, 4, "m", "box", "a569bd", {"install": "light", "tier": 3})
	_p("led_reef", "Reef LED Panel", "Lighting", 90.0, 189.99, 3, "l", "box", "2e4fd1",
		{"install": "light", "tier": 4, "lic": "lic_reef"})
	_p("led_actinic", "Actinic Blue LED Strip", "Lighting", 35.0, 74.99, 4, "m", "box", "3a3aff",
		{"install": "light", "tier": 5, "lic": "lic_reef"})
	_p("led_reef_pro", "Pro Reef LED (Programmable)", "Lighting", 180.0, 379.99, 2, "l", "box", "101830",
		{"install": "light", "tier": 6, "lic": "lic_reef"})
	# Substrate
	_p("gravel_natural", "Natural Gravel", "Substrate", 6.0, 12.99, 6, "m", "bag", "a88b62", {"install": "substrate"})
	_p("gravel_black", "Black Sand", "Substrate", 7.0, 14.99, 6, "m", "bag", "333333", {"install": "substrate"})
	_p("gravel_white", "White Sand", "Substrate", 7.0, 14.99, 6, "m", "bag", "ece6d6", {"install": "substrate"})
	_p("gravel_pink", "Pink Gravel", "Substrate", 5.0, 10.99, 6, "m", "bag", "e98bb5", {"install": "substrate"})
	_p("gravel_blue", "Blue Gravel", "Substrate", 5.0, 10.99, 6, "m", "bag", "3f74d8", {"install": "substrate"})
	_p("aqua_soil", "Plant Aqua Soil", "Substrate", 12.0, 24.99, 6, "m", "bag", "3b2a1d",
		{"install": "substrate", "lic": "lic_planted"})
	_p("aragonite", "Aragonite Reef Sand", "Substrate", 10.0, 22.99, 6, "m", "bag", "f3ecdf",
		{"install": "substrate", "lic": "lic_reef", "salt": true})
	_p("live_sand", "Live Ocean Sand", "Substrate", 14.0, 29.99, 6, "m", "bag", "e8dcc2",
		{"install": "substrate", "lic": "lic_reef", "salt": true})
	_p("crushed_coral", "Crushed Coral", "Substrate", 9.0, 19.99, 6, "m", "bag", "f7efe6",
		{"install": "substrate", "lic": "lic_reef", "salt": true})
	# Care
	_p("conditioner", "Water Conditioner", "Care", 3.0, 8.99, 12, "s", "bottle", "5dade2", {"install": "conditioner"})
	_p("medicine", "Fish Medicine (Ich Cure)", "Care", 5.0, 12.99, 10, "s", "bottle", "e74c3c", {"install": "medicine"})
	_p("bacteria", "Bacteria Starter", "Care", 5.0, 11.99, 10, "s", "bottle", "58d68d", {"install": "bacteria"})
	_p("test_kit", "Water Test Kit", "Care", 12.0, 29.99, 6, "m", "box", "f4d03f")
	_p("plant_fert", "Liquid Plant Fertilizer", "Care", 4.0, 9.99, 12, "s", "bottle", "27ae60",
		{"install": "fertilizer", "lic": "lic_planted"})
	_p("salt_mix", "Reef Salt Mix", "Care", 15.0, 34.99, 4, "l", "bag", "d6eaf8", {"lic": "lic_reef"})
	# Saltwater & reef gear
	_p("skimmer", "Protein Skimmer", "Reef", 60.0, 129.99, 3, "l", "box", "1d2a38", {"install": "skimmer", "lic": "lic_reef"})
	_p("wavemaker", "Wavemaker Powerhead", "Reef", 30.0, 64.99, 4, "m", "box", "263238", {"install": "wave", "lic": "lic_reef"})
	_p("coral_food", "Coral Food (Reef Roids)", "Reef", 6.0, 14.99, 10, "s", "bottle", "f0a35e", {"install": "coral_food", "lic": "lic_reef"})
	_p("reef_supplement", "Calcium & Alkalinity Supplement", "Reef", 7.0, 16.99, 10, "s", "bottle", "7ec8e3", {"install": "supplement", "lic": "lic_reef"})
	_p("refractometer", "Salinity Refractometer", "Reef", 15.0, 34.99, 6, "s", "box", "455a64", {"lic": "lic_reef"})
	_p("reef_test_kit", "Reef Master Test Kit", "Reef", 18.0, 42.99, 6, "m", "box", "00897b", {"lic": "lic_reef"})
	_p("ro_water", "RO/DI Water (5 gal)", "Reef", 2.0, 6.99, 6, "l", "bottle", "e1f5fe", {"lic": "lic_reef"})
	_p("coral_glue", "Coral Frag Glue", "Reef", 3.0, 8.99, 12, "s", "box", "cfd8dc", {"lic": "lic_reef"})
	_p("frag_rack", "Magnetic Frag Rack", "Reef", 6.0, 15.99, 8, "s", "box", "37474f", {"lic": "lic_reef"})
	# Accessories
	_p("net", "Fish Net", "Accessories", 1.0, 3.99, 12, "s", "box", "117a65")
	_p("air_pump", "Air Pump", "Accessories", 8.0, 17.99, 8, "m", "box", "5d6d7e", {"install": "air"})
	_p("air_stone", "Air Stone", "Accessories", 1.0, 2.99, 12, "s", "box", "aab7b8")
	_p("repair_kit", "Pump & Heater Repair Kit", "Accessories", 6.0, 14.99, 6, "s", "box", "e07b1a")
	_p("algae_scraper", "Algae Scraper", "Accessories", 3.0, 7.99, 12, "s", "box", "48c9b0")
	_p("gravel_vac", "Gravel Vacuum", "Accessories", 7.0, 16.99, 8, "m", "box", "85c1e9")
	_p("co2_kit", "CO2 Kit", "Accessories", 35.0, 79.99, 4, "m", "box", "566573", {"install": "co2", "lic": "lic_planted"})
	# Snacks: only for the vending machine
	for sn in [["chips", "Wave Riders Chips", 0.7, 1.75, "f7b81c"], ["nacho", "Volcano Nachos", 0.7, 1.75, "e8281c"], ["pretzel", "Anchor Twists Pretzels", 0.6, 1.5, "1c469a"],
			["crackers", "Reef Crackers", 0.65, 1.5, "f26a0c"], ["gummies", "Gummy Guppies", 0.6, 1.75, "1cb8a0"], ["cookies", "Cookie Cove Cookies", 0.75, 2.0, "5a2aa0"],
			["choco", "Choco Reef Bar", 0.55, 1.5, "5a2a14"], ["peanut", "Sand Dollar Bar", 0.55, 1.5, "f7b82c"], ["cola", "Coral Cola", 0.45, 1.5, "c81420"],
			["orange", "Clown Pop Orange Soda", 0.45, 1.5, "ff8a1c"], ["lemon", "Lagoon Lime Soda", 0.45, 1.5, "3ab03a"], ["water", "Deep Blue Water", 0.35, 1.25, "5ab8f0"]]:
		_p("snack_" + sn[0], sn[1], "Snacks", sn[2], sn[3], 12, "v", "snack", sn[4])
	# Aquariums for sale
	_p("betta_bowl", "Betta Bowl", "Aquariums", 5.0, 14.99, 6, "m", "tank", "d6f1ff")
	_p("kit_10", "10 Gallon Aquarium Kit", "Aquariums", 25.0, 59.99, 3, "l", "tank", "c7ecff")
	_p("kit_29", "29 Gallon Aquarium Kit", "Aquariums", 60.0, 129.99, 2, "xl", "tank", "b8e4ff")
	_p("kit_75", "75 Gallon Aquarium", "Aquariums", 150.0, 299.99, 1, "xl", "tank", "a9dcff", {"lic": "lic_equipment"})
	_p("kit_nano_reef", "Nano Reef Aquarium Kit", "Aquariums", 90.0, 199.99, 2, "l", "tank", "9fc6ff", {"lic": "lic_reef"})
	_p("kit_reef_40", "40 Gallon Reef-Ready Tank", "Aquariums", 180.0, 379.99, 1, "xl", "tank", "8fb8ff", {"lic": "lic_reef"})

	# Live plants
	var plants := [
		# id, name, kind, color, height(m), cost, price, lic
		["java_fern", "Java Fern", "fern", "2e7d32", 0.18, 3.0, 7.99, ""],
		["anubias", "Anubias Nana", "broad", "1b5e20", 0.12, 3.5, 8.99, ""],
		["amazon_sword", "Amazon Sword", "sword", "43a047", 0.28, 4.0, 9.99, ""],
		["vallisneria", "Vallisneria", "grass", "7cb342", 0.38, 2.5, 6.49, ""],
		["java_moss", "Java Moss", "moss", "33691e", 0.05, 2.0, 5.99, ""],
		["crypt", "Cryptocoryne Wendtii", "broad", "6d4c41", 0.15, 3.0, 7.49, ""],
		["water_wisteria", "Water Wisteria", "stem", "66bb6a", 0.3, 2.5, 6.99, ""],
		["hornwort", "Hornwort", "stem", "558b2f", 0.35, 1.5, 4.99, ""],
		["moss_ball", "Marimo Moss Ball", "ball", "2e7d32", 0.05, 2.0, 6.99, ""],
		["ludwigia", "Red Ludwigia", "stem", "c0392b", 0.3, 3.5, 8.49, "lic_planted"],
		["rotala", "Rotala Rotundifolia", "stem", "e67e22", 0.32, 3.5, 8.49, "lic_planted"],
		["hairgrass", "Dwarf Hairgrass", "grass", "9ccc65", 0.08, 4.0, 9.99, "lic_planted"],
		["sea_grass", "Turtle Grass (Marine)", "grass", "8bc34a", 0.25, 6.0, 14.99, "lic_reef"],
		["coral_mushroom", "Mushroom Coral", "coral", "ff6f61", 0.06, 15.0, 34.99, "lic_reef"],
		["coral_torch", "Torch Coral", "coral", "39e6a0", 0.12, 25.0, 54.99, "lic_reef"],
		["coral_zoa", "Zoanthid Colony", "coral", "ff9a1a", 0.04, 12.0, 29.99, "lic_reef"],
		["coral_gsp", "Green Star Polyps", "coral", "5dff5a", 0.04, 10.0, 24.99, "lic_reef"],
		["coral_hammer", "Hammer Coral", "coral", "7affc8", 0.11, 28.0, 64.99, "lic_reef"],
		["coral_frogspawn", "Frogspawn Coral", "coral", "c6ff7a", 0.1, 26.0, 59.99, "lic_reef"],
		["coral_duncan", "Duncan Coral", "coral", "5affd0", 0.07, 18.0, 39.99, "lic_reef"],
		["coral_acro", "Acropora (Blue Tips)", "coral", "4ab0ff", 0.16, 40.0, 89.99, "lic_reef"],
		["coral_monti", "Montipora Plate", "coral", "e2741a", 0.08, 22.0, 49.99, "lic_reef"],
		["coral_brain", "Brain Coral", "coral", "d04aa0", 0.08, 35.0, 79.99, "lic_reef"],
		["coral_leather", "Toadstool Leather", "coral", "e8d8a0", 0.13, 20.0, 44.99, "lic_reef"],
		["coral_kenya", "Kenya Tree Coral", "coral", "c9a878", 0.15, 14.0, 32.99, "lic_reef"],
		["anemone_bta", "Bubble Tip Anemone", "coral", "ff5a7a", 0.12, 30.0, 69.99, "lic_reef"],
		["coral_rainbow_bta", "Rainbow Bubble Tip Anemone", "coral", "ff7ad8", 0.12, 60.0, 129.99, "lic_exotic"],
		["chaeto", "Chaetomorpha Macroalgae", "moss", "7ed957", 0.05, 4.0, 11.99, "lic_reef"],
	]
	for p in plants:
		PLANTS[p[0]] = {"id": p[0], "name": p[1], "kind": p[2], "color": Color(p[3]), "height": p[4],
			"salt": p[2] == "coral" or p[0] == "sea_grass" or p[0] == "chaeto"}
		_p("plant_" + p[0], p[1], "Plants", p[5], p[6], 6, "m", "pot", p[3], {"plant": p[0], "lic": p[7]})

	var decor := [
		# id, name, kind, hide, color, size, cost, price, lic
		["skull", "Giant Skull", "skull", true, "f2efe8", 0.16, 8.0, 19.99, ""],
		["castle", "Medieval Castle", "castle", true, "9e9e9e", 0.2, 10.0, 24.99, ""],
		["shipwreck", "Sunken Shipwreck", "ship", true, "6d4c41", 0.22, 12.0, 27.99, ""],
		["chest", "Treasure Chest", "chest", false, "8d6e63", 0.1, 5.0, 12.99, ""],
		["driftwood", "Driftwood Branch", "driftwood", false, "5d4037", 0.25, 7.0, 16.99, ""],
		["rock_cave", "Rock Cave", "cave", true, "78909c", 0.18, 9.0, 21.99, ""],
		["coconut", "Coconut Hut", "hut", true, "795548", 0.1, 3.0, 7.99, ""],
		["diver", "Deep Sea Diver", "diver", false, "fbc02d", 0.14, 4.0, 9.99, ""],
		["volcano", "Bubbling Volcano", "volcano", false, "4e342e", 0.16, 9.0, 21.99, ""],
		["log", "Hollow Log", "log", true, "6d4c41", 0.2, 6.0, 14.99, ""],
		["ruins", "Greek Ruins", "ruins", false, "e0d6c2", 0.2, 9.0, 22.99, ""],
		["lava_rock", "Lava Rock Pile", "rocks", false, "3e2723", 0.14, 4.0, 10.99, ""],
		["live_rock", "Live Rock Arch", "cave", true, "c9a27e", 0.2, 20.0, 44.99, "lic_reef"],
		["reef_pillar", "Purple Reef Rock Pillar", "cave", true, "9c5aa8", 0.22, 22.0, 49.99, "lic_reef"],
		["reef_rubble", "Coral Rubble Pile", "rocks", false, "efe4d6", 0.14, 8.0, 18.99, "lic_reef"],
	]
	for d in decor:
		DECOR[d[0]] = {"id": d[0], "name": d[1], "kind": d[2], "hide": d[3], "color": Color(d[4]), "size": d[5]}
		_p("decor_" + d[0], d[1], "Decor", d[6], d[7], 4, "m", "decor", d[4], {"decor": d[0], "lic": d[8]})

func _f(id: String, nm: String, cost: float, price: float, size: float, shape: String, c1: String, c2: String,
		c3: String, pattern: int, length: float, extra := {}) -> void:
	var d := {"id": id, "name": nm, "cost": cost, "price": price, "size": size, "shape": shape,
		"c1": Color(c1), "c2": Color(c2), "c3": Color(c3), "pattern": pattern, "len": length,
		"water": "fresh", "school": false, "batch": 2, "shy": 0.3, "playful": 0.4, "zone": "mid",
		"hardy": 0.5, "lic": "", "algae": 0.0}
	for k in extra:
		d[k] = extra[k]
	# fish bags hold twice as many (big fish still come in small numbers)
	if float(d.size) < 4.0:
		d.batch = int(d.batch) * 2
	FISH[id] = d

## Achievements: unlocked when Game.stats[stat] reaches goal. reward = cash bonus.
var ACHIEVEMENTS := [
	{"id": "first_sale", "name": "Open for Business", "desc": "Check out your first customer.", "stat": "customers", "goal": 1, "reward": 5},
	{"id": "cust_50", "name": "Regulars", "desc": "Serve 50 customers.", "stat": "customers", "goal": 50, "reward": 20},
	{"id": "cust_250", "name": "Local Favorite", "desc": "Serve 250 customers.", "stat": "customers", "goal": 250, "reward": 75},
	{"id": "fish_25", "name": "Fish Monger", "desc": "Sell 25 fish.", "stat": "fish_sold", "goal": 25, "reward": 15},
	{"id": "fish_250", "name": "School's In", "desc": "Sell 250 fish.", "stat": "fish_sold", "goal": 250, "reward": 75},
	{"id": "items_100", "name": "Stocked Up", "desc": "Sell 100 supplies.", "stat": "items_sold", "goal": 100, "reward": 30},
	{"id": "jobs_10", "name": "Made to Order", "desc": "Finish 10 jobs from the jobs board.", "stat": "jobs_done", "goal": 10, "reward": 75},
	{"id": "rev_1k", "name": "Four Figures", "desc": "Earn $1,000 in total sales.", "stat": "revenue", "goal": 1000, "reward": 20},
	{"id": "rev_10k", "name": "Big Fish", "desc": "Earn $10,000 in total sales.", "stat": "revenue", "goal": 10000, "reward": 125},
	{"id": "change_10", "name": "Exact Change", "desc": "Give perfect cash change 10 times.", "stat": "perfect_change", "goal": 10, "reward": 10},
	{"id": "change_100", "name": "Human Calculator", "desc": "Give perfect cash change 100 times.", "stat": "perfect_change", "goal": 100, "reward": 60},
	{"id": "fry_1", "name": "It's a Baby!", "desc": "Have fry born in one of your tanks.", "stat": "fry_born", "goal": 1, "reward": 10},
	{"id": "fry_100", "name": "Fish Nursery", "desc": "Have 100 fry born.", "stat": "fry_born", "goal": 100, "reward": 60},
	{"id": "grown_25", "name": "Home Grown", "desc": "Raise 25 fry into adults.", "stat": "fry_grown", "goal": 25, "reward": 40},
	{"id": "tanks_3", "name": "Fish Room", "desc": "Own 3 aquariums.", "stat": "tanks_owned", "goal": 3, "reward": 15},
	{"id": "tanks_8", "name": "Wall of Water", "desc": "Own 8 aquariums.", "stat": "tanks_owned", "goal": 8, "reward": 75},
	{"id": "clean_25", "name": "Squeaky Clean", "desc": "Scrub algae or change water 25 times.", "stat": "cleanings", "goal": 25, "reward": 15},
	{"id": "plants_20", "name": "Green Thumb", "desc": "Plant 20 live plants.", "stat": "plants_planted", "goal": 20, "reward": 20},
	{"id": "decor_10", "name": "Aquascaper", "desc": "Place 10 tank decorations.", "stat": "decor_placed", "goal": 10, "reward": 15},
	{"id": "staff_1", "name": "The Boss", "desc": "Hire your first employee.", "stat": "staff_hired", "goal": 1, "reward": 10},
	{"id": "expand_1", "name": "Growing Business", "desc": "Expand the store.", "stat": "expansions", "goal": 1, "reward": 40},
	{"id": "days_7", "name": "One Week In", "desc": "Run the store for 7 days.", "stat": "days", "goal": 7, "reward": 20},
	{"id": "days_30", "name": "Veteran Shopkeeper", "desc": "Run the store for 30 days.", "stat": "days", "goal": 30, "reward": 100},
	{"id": "bills_10", "name": "Responsible Adult", "desc": "Pay 10 bills on time.", "stat": "bills_on_time", "goal": 10, "reward": 30},
	{"id": "five_star_10", "name": "Five Stars", "desc": "Get 10 five-star reviews on FinFeed.", "stat": "five_star", "goal": 10, "reward": 30},
	{"id": "followers_100", "name": "Influencer", "desc": "Reach 100 FinFeed followers.", "stat": "followers", "goal": 100, "reward": 40},
	{"id": "followers_1000", "name": "Going Viral", "desc": "Reach 1,000 FinFeed followers.", "stat": "followers", "goal": 1000, "reward": 150},
	{"id": "decor_8", "name": "Interior Designer", "desc": "Reach a store style score of 8 (paint, floor, posters).", "stat": "decor_score", "goal": 8, "reward": 30},
	{"id": "own_posts_1", "name": "Say Cheese", "desc": "Post your first photo on FinFeed.", "stat": "own_posts", "goal": 1, "reward": 5},
	{"id": "own_posts_15", "name": "Content Creator", "desc": "Post 15 photos on FinFeed.", "stat": "own_posts", "goal": 15, "reward": 50},
	{"id": "likes_20", "name": "Community Manager", "desc": "Like 20 posts on FinFeed.", "stat": "likes_given", "goal": 20, "reward": 10},
	{"id": "rep_90", "name": "Best in Town", "desc": "Reach 90% reputation.", "stat": "reputation", "goal": 90, "reward": 60},
	{"id": "reef", "name": "Reef Keeper", "desc": "Sell a saltwater fish.", "stat": "salt_sold", "goal": 1, "reward": 30},
]

## Species that breed in the store. All times are in game hours.
## kind: live = gives birth to free-swimming fry, eggs = lays a clutch that hatches.
## gest: pregnancy / egg time, brood: [min, max] babies, rate: chance per hour per pair,
## grow: hours until fry are adults (and sellable), q: minimum water quality,
## needs: "" or "plants" / "cave" (the tank must have those for the fish to spawn).
var BREED := {
	"guppy": {"kind": "live", "gest": 20.0, "brood": [3, 7], "rate": 0.02, "grow": 40.0, "q": 50.0, "needs": ""},
	"molly": {"kind": "live", "gest": 24.0, "brood": [3, 6], "rate": 0.016, "grow": 44.0, "q": 55.0, "needs": ""},
	"platy": {"kind": "live", "gest": 20.0, "brood": [3, 7], "rate": 0.02, "grow": 40.0, "q": 50.0, "needs": ""},
	"swordtail": {"kind": "live", "gest": 24.0, "brood": [3, 6], "rate": 0.015, "grow": 48.0, "q": 55.0, "needs": ""},
	"cherry_shrimp": {"kind": "live", "gest": 24.0, "brood": [4, 9], "rate": 0.015, "grow": 36.0, "q": 60.0, "needs": "plants"},
	"mystery_snail": {"kind": "eggs", "gest": 30.0, "brood": [3, 8], "rate": 0.01, "grow": 48.0, "q": 50.0, "needs": "", "spot": "glass_top"},
	"zebra_danio": {"kind": "eggs", "gest": 8.0, "brood": [5, 10], "rate": 0.01, "grow": 48.0, "q": 60.0, "needs": "", "spot": "floor"},
	"cherry_barb": {"kind": "eggs", "gest": 8.0, "brood": [4, 8], "rate": 0.01, "grow": 48.0, "q": 60.0, "needs": "plants", "spot": "plant"},
	"cory": {"kind": "eggs", "gest": 12.0, "brood": [4, 8], "rate": 0.008, "grow": 60.0, "q": 65.0, "needs": "", "spot": "glass"},
	"kribensis": {"kind": "eggs", "gest": 12.0, "brood": [6, 12], "rate": 0.007, "grow": 72.0, "q": 65.0, "needs": "cave", "spot": "cave"},
	"ram": {"kind": "eggs", "gest": 12.0, "brood": [4, 8], "rate": 0.005, "grow": 72.0, "q": 80.0, "needs": "plants", "spot": "floor"},
	"angelfish": {"kind": "eggs", "gest": 14.0, "brood": [5, 10], "rate": 0.005, "grow": 80.0, "q": 75.0, "needs": "plants", "spot": "plant"},
	"yellow_lab": {"kind": "live", "gest": 30.0, "brood": [3, 6], "rate": 0.006, "grow": 72.0, "q": 65.0, "needs": "cave"},
	"betta": {"kind": "eggs", "gest": 10.0, "brood": [3, 6], "rate": 0.005, "grow": 72.0, "q": 70.0, "needs": "", "spot": "nest"},
	"dwarf_gourami": {"kind": "eggs", "gest": 10.0, "brood": [3, 6], "rate": 0.005, "grow": 72.0, "q": 70.0, "needs": "plants", "spot": "nest"},
	"pearl_gourami": {"kind": "eggs", "gest": 10.0, "brood": [3, 6], "rate": 0.005, "grow": 72.0, "q": 70.0, "needs": "plants", "spot": "nest"},
	"discus": {"kind": "eggs", "gest": 16.0, "brood": [1, 3], "rate": 0.005, "grow": 110.0, "q": 85.0, "needs": "plants", "spot": "plant"},
	"black_clown": {"kind": "eggs", "gest": 16.0, "brood": [2, 4], "rate": 0.005, "grow": 90.0, "q": 80.0, "needs": "cave", "spot": "cave"},
	"clownfish": {"kind": "eggs", "gest": 16.0, "brood": [4, 8], "rate": 0.005, "grow": 72.0, "q": 75.0, "needs": "cave", "spot": "cave"},
}

# Patterns: 0 solid, 1 vertical bands, 2 neon stripe, 3 spots, 4 two-tone (belly c2),
# 5 rear half c2, 6 horizontal stripes, 7 clown bands, 8 marbled
func _build_fish() -> void:
	_f("neon_tetra", "Neon Tetra", 1.0, 3.99, 1, "slim", "8b97a8", "19c3ff", "ff2a2a", 2, 0.035,
		{"school": true, "batch": 6, "shy": 0.4, "hardy": 0.4})
	_f("cardinal_tetra", "Cardinal Tetra", 1.5, 4.99, 1, "slim", "7a8594", "1fd0ff", "ff1a1a", 2, 0.04,
		{"school": true, "batch": 6, "shy": 0.4, "hardy": 0.35})
	_f("guppy", "Fancy Guppy", 1.2, 4.49, 1, "guppy", "c9d3dd", "ff5ab4", "4da3ff", 5, 0.04,
		{"school": true, "batch": 4, "playful": 0.7, "zone": "top"})
	_f("molly", "Black Molly", 1.5, 4.99, 1.5, "slim", "1d1d1d", "2b2b2b", "444444", 0, 0.06,
		{"batch": 3, "hardy": 0.7, "algae": 0.05})
	_f("platy", "Sunset Platy", 1.2, 3.99, 1.2, "round", "ff7a1a", "ffd24a", "000000", 4, 0.05,
		{"batch": 4, "hardy": 0.7})
	_f("swordtail", "Red Swordtail", 1.8, 5.49, 1.5, "sword", "e8321e", "ff9a3c", "111111", 0, 0.07,
		{"batch": 3, "hardy": 0.6})
	_f("betta", "Betta Splendens", 4.0, 9.99, 2, "betta", "2a1fd6", "c4142c", "6a2cff", 8, 0.065,
		{"batch": 1, "playful": 0.8, "shy": 0.5, "zone": "top"})
	_f("zebra_danio", "Zebra Danio", 0.8, 2.99, 1, "slim", "d9e3ef", "1f3a8c", "000000", 6, 0.045,
		{"school": true, "batch": 6, "hardy": 0.9, "zone": "top"})
	_f("cherry_barb", "Cherry Barb", 1.2, 3.49, 1, "slim", "d42a2a", "f05a3a", "000000", 4, 0.045,
		{"school": true, "batch": 5, "hardy": 0.75})
	_f("tiger_barb", "Tiger Barb", 1.5, 3.99, 1.2, "round", "f4b02e", "151515", "e5251f", 1, 0.05,
		{"school": true, "batch": 5, "hardy": 0.8, "playful": 0.6})
	_f("harlequin", "Harlequin Rasbora", 1.3, 3.99, 1, "slim", "ff9d6b", "1b1b1b", "000000", 5, 0.04,
		{"school": true, "batch": 6})
	_f("cory", "Bronze Corydoras", 2.0, 5.99, 1.5, "cory", "a2866b", "6b5a49", "000000", 3, 0.05,
		{"school": true, "batch": 4, "zone": "bottom", "hardy": 0.7, "shy": 0.5})
	_f("pleco", "Bristlenose Pleco", 4.0, 12.99, 3, "pleco", "4a3b2a", "e2d4b0", "000000", 3, 0.1,
		{"batch": 1, "zone": "bottom", "algae": 0.25, "shy": 0.8, "hardy": 0.9})
	_f("otocinclus", "Otocinclus", 2.0, 5.49, 1, "cory", "b7a37f", "2b2b2b", "000000", 6, 0.035,
		{"batch": 3, "zone": "bottom", "algae": 0.1, "shy": 0.6, "hardy": 0.35})
	_f("angelfish", "Angelfish", 5.0, 14.99, 3, "angel", "e8e6dc", "1c1c1c", "000000", 1, 0.11,
		{"batch": 2, "playful": 0.6, "shy": 0.3})
	_f("dwarf_gourami", "Dwarf Gourami", 4.0, 9.99, 2, "gourami", "3b7bff", "ff4a2a", "000000", 1, 0.07,
		{"batch": 2, "playful": 0.6})
	_f("pearl_gourami", "Pearl Gourami", 4.5, 10.99, 2.5, "gourami", "c9b9a3", "ffffff", "e5642c", 3, 0.09,
		{"batch": 2})
	_f("rainbow", "Boesemani Rainbowfish", 6.0, 14.99, 2.5, "round", "3a5bd8", "ff8f1f", "000000", 5, 0.09,
		{"school": true, "batch": 4, "hardy": 0.7})
	_f("clown_loach", "Clown Loach", 5.0, 12.99, 3, "loach", "ff9e1a", "1b1b1b", "e5251f", 1, 0.1,
		{"school": true, "batch": 3, "zone": "bottom", "shy": 0.7})
	_f("kuhli_loach", "Kuhli Loach", 2.0, 5.99, 1, "eel", "f2a54a", "2b1a10", "000000", 1, 0.08,
		{"batch": 3, "zone": "bottom", "shy": 0.9})
	_f("fancy_goldfish", "Fancy Goldfish", 3.0, 9.99, 4, "fancy", "ff8a1f", "ffffff", "000000", 8, 0.09,
		{"batch": 2, "hardy": 0.8, "playful": 0.5})
	_f("comet", "Comet Goldfish", 0.5, 1.99, 3, "slim", "ff7f1a", "ffb24a", "000000", 0, 0.08,
		{"batch": 4, "hardy": 0.95})
	_f("cherry_shrimp", "Cherry Shrimp", 0.8, 2.99, 0.3, "shrimp", "e8261a", "ff6b5a", "000000", 0, 0.025,
		{"school": true, "batch": 10, "zone": "bottom", "algae": 0.03, "playful": 0.9, "shy": 0.4})
	_f("amano_shrimp", "Amano Shrimp", 1.5, 3.99, 0.5, "shrimp", "c9c0a8", "6b5a49", "000000", 3, 0.04,
		{"batch": 5, "zone": "bottom", "algae": 0.08, "playful": 0.9})
	_f("mystery_snail", "Mystery Snail", 1.0, 3.49, 0.5, "snail", "f4c430", "6b4a2a", "000000", 0, 0.04,
		{"batch": 3, "zone": "bottom", "algae": 0.08, "playful": 0.3, "shy": 0.0, "hardy": 0.9})
	# cichlids
	_f("ram", "Electric Blue Ram", 6.0, 14.99, 1.5, "round", "2a7cff", "ffd23a", "ff4a2a", 4, 0.055,
		{"batch": 2, "lic": "lic_cichlid", "hardy": 0.3})
	_f("kribensis", "Kribensis", 5.0, 12.99, 2, "slim", "c8a878", "ff5a8a", "111111", 4, 0.08,
		{"batch": 2, "lic": "lic_cichlid", "shy": 0.7, "zone": "bottom"})
	_f("yellow_lab", "Yellow Lab Cichlid", 5.0, 12.99, 3, "slim", "ffe21a", "111111", "000000", 0, 0.09,
		{"batch": 3, "lic": "lic_cichlid", "hardy": 0.8})
	_f("jack_dempsey", "Jack Dempsey", 10.0, 24.99, 5, "round", "2a2f3a", "36e0c8", "000000", 3, 0.14,
		{"batch": 1, "lic": "lic_cichlid", "hardy": 0.85})
	_f("oscar", "Tiger Oscar", 12.0, 29.99, 7, "oscar", "2b2b2b", "ff6a1a", "000000", 8, 0.18,
		{"batch": 1, "lic": "lic_cichlid", "hardy": 0.85, "playful": 0.7})
	# exotic
	_f("discus", "Discus", 25.0, 59.99, 4, "disc", "ff5a2a", "3ad7ff", "000000", 6, 0.13,
		{"batch": 2, "lic": "lic_exotic", "hardy": 0.25, "shy": 0.5})
	_f("arowana", "Silver Arowana", 60.0, 149.99, 12, "eel", "d8dde3", "ffffff", "000000", 0, 0.35,
		{"batch": 1, "lic": "lic_exotic", "zone": "top", "hardy": 0.6, "shy": 0.0})
	# saltwater
	_f("clownfish", "Ocellaris Clownfish", 10.0, 24.99, 1.5, "round", "ff6a00", "ffffff", "111111", 7, 0.06,
		{"water": "salt", "batch": 2, "lic": "lic_reef", "playful": 0.9, "hardy": 0.7})
	_f("blue_tang", "Blue Tang", 25.0, 59.99, 4, "tang", "1f3fff", "ffe11a", "111111", 5, 0.13,
		{"water": "salt", "batch": 1, "lic": "lic_reef", "shy": 0.5})
	_f("yellow_tang", "Yellow Tang", 30.0, 69.99, 4, "tang", "ffe11a", "fff27a", "000000", 0, 0.12,
		{"water": "salt", "batch": 1, "lic": "lic_reef", "algae": 0.15})
	_f("royal_gramma", "Royal Gramma", 12.0, 29.99, 1.5, "slim", "9b2cff", "ffd21a", "000000", 5, 0.06,
		{"water": "salt", "batch": 1, "lic": "lic_reef", "shy": 0.8})
	_f("firefish", "Firefish Goby", 10.0, 24.99, 1, "slim", "ffffff", "ff3a1a", "000000", 5, 0.06,
		{"water": "salt", "batch": 2, "lic": "lic_reef", "shy": 0.9})
	_f("cleaner_shrimp", "Cleaner Shrimp", 10.0, 24.99, 0.5, "shrimp", "ff2a2a", "ffffff", "000000", 6, 0.05,
		{"water": "salt", "batch": 2, "lic": "lic_reef", "zone": "bottom", "algae": 0.05})
	_f("black_clown", "Black Ice Clownfish", 18.0, 39.99, 1.5, "round", "141414", "ffffff", "141414", 7, 0.06,
		{"water": "salt", "batch": 2, "lic": "lic_reef", "playful": 0.9, "hardy": 0.7})
	_f("green_chromis", "Green Chromis", 5.0, 12.99, 1, "slim", "3fd6a0", "8ff7ff", "000000", 4, 0.05,
		{"water": "salt", "school": true, "batch": 3, "lic": "lic_reef", "hardy": 0.8, "zone": "top"})
	_f("yellowtail_damsel", "Yellowtail Blue Damsel", 4.0, 9.99, 1, "round", "1f4fff", "ffe11a", "000000", 5, 0.05,
		{"water": "salt", "batch": 3, "lic": "lic_reef", "hardy": 0.95, "playful": 0.6})
	_f("banggai", "Banggai Cardinalfish", 12.0, 29.99, 1.5, "round", "e4e4e4", "141414", "000000", 1, 0.06,
		{"water": "salt", "batch": 2, "lic": "lic_reef", "shy": 0.6})
	_f("sixline", "Six Line Wrasse", 14.0, 32.99, 1, "slim", "ff7a1a", "4a3aff", "000000", 6, 0.05,
		{"water": "salt", "batch": 1, "lic": "lic_reef", "playful": 0.8})
	_f("coral_beauty", "Coral Beauty Angelfish", 20.0, 49.99, 2, "round", "3a2aff", "ff7a1a", "000000", 8, 0.07,
		{"water": "salt", "batch": 1, "lic": "lic_reef", "shy": 0.5})
	_f("flame_angel", "Flame Angelfish", 35.0, 79.99, 2, "round", "ff2a1a", "1a1a1a", "000000", 1, 0.07,
		{"water": "salt", "batch": 1, "lic": "lic_reef", "shy": 0.5, "hardy": 0.5})
	_f("lawnmower_blenny", "Lawnmower Blenny", 10.0, 24.99, 1.5, "slim", "8a7a5a", "d8c89a", "000000", 3, 0.07,
		{"water": "salt", "batch": 1, "lic": "lic_reef", "zone": "bottom", "algae": 0.15, "hardy": 0.8})
	_f("watchman_goby", "Yellow Watchman Goby", 12.0, 27.99, 1, "slim", "ffd21a", "3a9fff", "000000", 3, 0.06,
		{"water": "salt", "batch": 1, "lic": "lic_reef", "zone": "bottom", "shy": 0.7})
	_f("foxface", "Foxface Rabbitfish", 28.0, 64.99, 3, "tang", "ffd21a", "f2f2f2", "141414", 5, 0.12,
		{"water": "salt", "batch": 1, "lic": "lic_reef", "algae": 0.12})
	_f("peppermint_shrimp", "Peppermint Shrimp", 6.0, 14.99, 0.4, "shrimp", "ff5a5a", "ffffff", "000000", 6, 0.04,
		{"water": "salt", "batch": 2, "lic": "lic_reef", "zone": "bottom", "algae": 0.03, "playful": 0.8})
	_f("hermit_crab", "Scarlet Hermit Crab", 3.0, 7.99, 0.3, "snail", "d8261a", "f2e2c8", "000000", 0, 0.035,
		{"water": "salt", "batch": 3, "lic": "lic_reef", "zone": "bottom", "algae": 0.06, "hardy": 0.9})
	_f("turbo_snail", "Turbo Snail", 2.0, 5.99, 0.3, "snail", "6b5a3a", "c9b98a", "000000", 0, 0.04,
		{"water": "salt", "batch": 3, "lic": "lic_reef", "zone": "bottom", "algae": 0.1, "hardy": 0.9})
	_f("powder_blue_tang", "Powder Blue Tang", 45.0, 99.99, 4, "tang", "7fc8ff", "141414", "ffe11a", 5, 0.13,
		{"water": "salt", "batch": 1, "lic": "lic_exotic", "hardy": 0.3, "algae": 0.12})
	_f("lionfish", "Volitans Lionfish", 40.0, 89.99, 5, "betta", "a0281a", "ffffff", "000000", 6, 0.15,
		{"water": "salt", "batch": 1, "lic": "lic_exotic", "hardy": 0.8, "shy": 0.2})
	# sharks: only live in the Shark Tank
	_f("coral_catshark", "Coral Catshark", 180.0, 399.99, 10, "shark", "8a7a6a", "3a2e24", "d8cbb8", 7, 0.2,
		{"water": "salt", "batch": 1, "lic": "lic_shark", "zone": "bottom", "shy": 0.5, "hardy": 0.8, "shark": true})
	_f("bamboo_shark", "Brownbanded Bamboo Shark", 220.0, 499.99, 12, "shark", "b8a080", "5a4630", "efe4d0", 7, 0.24,
		{"water": "salt", "batch": 1, "lic": "lic_shark", "zone": "bottom", "shy": 0.3, "hardy": 0.9, "shark": true})
	_f("epaulette_shark", "Epaulette Shark", 260.0, 579.99, 12, "shark", "c8b090", "2a2018", "f2e8d8", 3, 0.24,
		{"water": "salt", "batch": 1, "lic": "lic_shark", "zone": "bottom", "shy": 0.3, "hardy": 0.85, "shark": true})
	_f("blacktip_shark", "Blacktip Reef Shark", 520.0, 1199.99, 24, "shark", "8a96a0", "e8ecef", "111111", 4, 0.32,
		{"water": "salt", "batch": 1, "lic": "lic_shark", "zone": "mid", "shy": 0.1, "hardy": 0.6, "shark": true, "active": true})
	# stingrays: glide along the sand; they need a big tank
	_f("blue_spotted_ray", "Blue Spotted Stingray", 120.0, 279.99, 8, "ray", "c9a06a", "2a7bff", "f2e8d8", 3, 0.22,
		{"water": "salt", "batch": 1, "lic": "lic_reef", "zone": "bottom", "shy": 0.4, "hardy": 0.5, "min_w": 1.6})
	_f("yellow_ray", "Yellow Stingray", 90.0, 199.99, 7, "ray", "c8b04a", "6a5a2a", "f2e8d8", 8, 0.2,
		{"water": "salt", "batch": 1, "lic": "lic_reef", "zone": "bottom", "shy": 0.3, "hardy": 0.8, "min_w": 1.6})
	_f("cownose_ray", "Cownose Ray", 300.0, 699.99, 16, "ray", "8a7a60", "efe6d6", "f2e8d8", 4, 0.3,
		{"water": "salt", "batch": 1, "lic": "lic_shark", "zone": "mid", "shy": 0.2, "hardy": 0.7, "shark": true})
	# jellyfish: drift and pulse; they only live in a Jellyfish (kreisel) Tank
	_f("moon_jelly", "Moon Jellyfish", 25.0, 59.99, 1.5, "jelly", "dfe8ff", "ff9ad8", "ffffff", 0, 0.08,
		{"water": "salt", "batch": 2, "lic": "lic_reef", "hardy": 0.6, "jelly": true})
	_f("blue_blubber", "Blue Blubber Jellyfish", 35.0, 79.99, 2, "jelly", "7fb0ff", "2a5aff", "ffffff", 0, 0.1,
		{"water": "salt", "batch": 1, "lic": "lic_reef", "hardy": 0.6, "jelly": true})
	_f("spotted_lagoon_jelly", "Spotted Lagoon Jellyfish", 40.0, 89.99, 2, "jelly", "c8b07a", "fff6d8", "ffffff", 3, 0.1,
		{"water": "salt", "batch": 1, "lic": "lic_reef", "hardy": 0.6, "jelly": true})
	_f("pacific_nettle", "Pacific Sea Nettle", 60.0, 129.99, 2, "jelly", "ff9a3a", "a03a1a", "ffffff", 0, 0.11,
		{"water": "salt", "batch": 1, "lic": "lic_exotic", "hardy": 0.4, "jelly": true})
	_f("mandarin", "Mandarin Dragonet", 18.0, 44.99, 1.5, "round", "ff7a1a", "1fa0ff", "000000", 8, 0.06,
		{"water": "salt", "batch": 1, "lic": "lic_exotic", "zone": "bottom", "shy": 0.6, "hardy": 0.3})

# ------------------------------------------------------------------ helpers
func item_name(id: String) -> String:
	if PRODUCTS.has(id):
		return PRODUCTS[id].name
	if FISH.has(id):
		return FISH[id].name
	if FIXTURES.has(id):
		return FIXTURES[id].name
	return id

func market_price(id: String) -> float:
	if PRODUCTS.has(id):
		return PRODUCTS[id].price
	if FISH.has(id):
		return FISH[id].price
	return 0.0

func slot_capacity(pid: String) -> int:
	if not PRODUCTS.has(pid):
		return 0
	match PRODUCTS[pid].size:
		"s": return 12
		"v": return 8
		"m": return 6
		"l": return 3
		_: return 1

## Placement slots for furniture. Store interior spans x in [-8, 8 + 8*expansion], z in [-6, 6].
func get_slots(expansion: int) -> Array:
	var out := []
	var sections := 2 + expansion
	for s in range(sections):
		var x0 := -8.0 + 8.0 * s
		for i in range(2):
			var x := x0 + 2.5 + 3.0 * i
			out.append({"id": "back_%d_%d" % [s, i], "pos": Vector3(x, 0, -5.35), "rot": 0.0})
			out.append({"id": "isl_%d_%d_f" % [s, i], "pos": Vector3(x, 0, 0.45), "rot": 0.0})
			out.append({"id": "isl_%d_%d_b" % [s, i], "pos": Vector3(x, 0, -0.75), "rot": PI})
			if s > 0:
				out.append({"id": "front_%d_%d" % [s, i], "pos": Vector3(x, 0, 5.35), "rot": PI})
	return out

## The corner between the front window and the checkout: made for the snack machine, nothing else goes there.
const SNACK_CORNER := {"id": "snack_corner", "pos": Vector3(-7.53, 0, 5.1), "rot": PI * 0.5}

func slot_by_id(expansion: int, id: String) -> Dictionary:
	if id == "snack_corner":
		return SNACK_CORNER
	for s in get_slots(expansion):
		if s.id == id:
			return s
	return {}

# ------------------------------------------------------------------ store decoration
const WALL_PAINTS := {
	"chestnut": {"name": "Chestnut Brown", "color": Color(0.27, 0.165, 0.095), "cost": 0},
	"grape": {"name": "Midnight Grape", "color": Color(0.2, 0.06, 0.34), "cost": 0},
	"cream": {"name": "Vintage Cream", "color": Color(0.93, 0.86, 0.72), "cost": 0},
	"white": {"name": "Clean White", "color": Color(0.86, 0.9, 0.92), "cost": 0},
	"ocean": {"name": "Ocean Blue", "color": Color(0.45, 0.65, 0.82), "cost": 150},
	"seafoam": {"name": "Seafoam", "color": Color(0.62, 0.84, 0.76), "cost": 150},
	"sand": {"name": "Beach Sand", "color": Color(0.9, 0.82, 0.66), "cost": 120},
	"navy": {"name": "Deep Navy", "color": Color(0.14, 0.2, 0.32), "cost": 200},
	"coral": {"name": "Coral Pink", "color": Color(0.93, 0.62, 0.58), "cost": 150},
	"charcoal": {"name": "Charcoal", "color": Color(0.24, 0.25, 0.27), "cost": 180},
	"lagoon": {"name": "Lagoon Teal", "color": Color(0.18, 0.5, 0.52), "cost": 180},
	"kelp": {"name": "Kelp Green", "color": Color(0.36, 0.48, 0.3), "cost": 160},
}
const TRIMS := {
	"teal": {"name": "Retro Teal", "color": Color(0.06, 0.34, 0.36), "cost": 0},
	"marine": {"name": "Marine Blue", "color": Color(0.1, 0.42, 0.62), "cost": 0},
	"sunset": {"name": "Sunset Orange", "color": Color(0.9, 0.45, 0.15), "cost": 80},
	"kelp": {"name": "Kelp Green", "color": Color(0.2, 0.45, 0.25), "cost": 80},
	"gold": {"name": "Gold", "color": Color(0.85, 0.68, 0.25), "cost": 120},
	"black": {"name": "Black", "color": Color(0.08, 0.08, 0.09), "cost": 80},
	"reef": {"name": "Reef Purple", "color": Color(0.45, 0.25, 0.6), "cost": 100},
	"white": {"name": "White", "color": Color(0.95, 0.95, 0.95), "cost": 60},
}
## mode 0 = checkerboard tiles, 1 = wood planks, 2 = single-colour tiles with grout
const FLOORS := {
	"timber": {"name": "Real Oak Boards", "a": Color(0.72, 0.52, 0.31), "b": Color(0.58, 0.39, 0.22), "mode": 10, "tile": 0.14, "cost": 0},
	"carpet": {"name": "Confetti Fish Carpet", "a": Color(0.115, 0.105, 0.22), "b": Color(0.3, 0.2, 0.4), "mode": 9, "tile": 1.0, "cost": 0},
	"caramel": {"name": "Caramel Checker", "a": Color(0.86, 0.79, 0.66), "b": Color(0.63, 0.49, 0.31), "mode": 0, "tile": 0.8, "cost": 0},
	"gray": {"name": "Gray Checker", "a": Color(0.78, 0.78, 0.76), "b": Color(0.55, 0.62, 0.66), "mode": 0, "tile": 1.0, "cost": 0},
	"white": {"name": "White Tile", "a": Color(0.9, 0.9, 0.88), "b": Color(0.86, 0.86, 0.84), "mode": 2, "tile": 0.6, "cost": 250},
	"blue": {"name": "Blue Checker", "a": Color(0.85, 0.88, 0.9), "b": Color(0.25, 0.45, 0.65), "mode": 0, "tile": 0.8, "cost": 300},
	"bw": {"name": "Black & White", "a": Color(0.92, 0.92, 0.9), "b": Color(0.1, 0.1, 0.11), "mode": 0, "tile": 0.6, "cost": 350},
	"oak": {"name": "Oak Planks", "a": Color(0.62, 0.44, 0.26), "b": Color(0.5, 0.34, 0.2), "mode": 1, "tile": 0.22, "cost": 400},
	"walnut": {"name": "Dark Walnut", "a": Color(0.36, 0.24, 0.15), "b": Color(0.28, 0.18, 0.11), "mode": 1, "tile": 0.2, "cost": 450},
	"stone": {"name": "Sandstone", "a": Color(0.8, 0.72, 0.58), "b": Color(0.72, 0.64, 0.5), "mode": 2, "tile": 0.9, "cost": 300},
	"slate": {"name": "Slate", "a": Color(0.3, 0.32, 0.35), "b": Color(0.26, 0.28, 0.3), "mode": 2, "tile": 0.7, "cost": 380},
}
const MURALS := {
	"arcade": {"name": "Retro Neon", "mode": 6, "color": Color(0.3, 0.12, 0.6), "cost": 0},
	"none": {"name": "Plain walls", "mode": 0, "color": Color(0.86, 0.9, 0.92), "cost": 0},
	"tide": {"name": "Tide Line", "mode": 5, "color": Color(0.06, 0.34, 0.36), "cost": 0},
	"retro": {"name": "Retro Stripes", "mode": 1, "color": Color(0.88, 0.36, 0.13), "cost": 0},
	"waves": {"name": "Ocean Waves", "mode": 2, "color": Color(0.3, 0.55, 0.75), "cost": 120},
	"panel": {"name": "Wood Panelling", "mode": 4, "color": Color(0.42, 0.25, 0.12), "cost": 160},
	"reef": {"name": "Kelp Reef", "mode": 3, "color": Color(0.1, 0.3, 0.42), "cost": 220},
}
const RUGS := {
	"neon": {"name": "Neon Bands", "half": Vector2(1.75, 1.2), "mode": 1, "color": Color(0.8, 0.12, 0.45), "a": Color(0.05, 0.55, 0.57), "b": Color(0.8, 0.12, 0.45),
		"c": Color(0.3, 0.1, 0.55), "d": Color(0.1, 0.05, 0.2), "cost": 0},
	"retro": {"name": "Sunset Bands", "half": Vector2(1.75, 1.2), "mode": 1, "color": Color(0.88, 0.36, 0.13), "a": Color(0.93, 0.62, 0.16), "b": Color(0.82, 0.32, 0.12),
		"c": Color(0.36, 0.12, 0.1), "d": Color(0.93, 0.86, 0.7), "cost": 0},
	"runner": {"name": "Wave Runner", "half": Vector2(2.6, 0.7), "mode": 2, "color": Color(0.06, 0.34, 0.36), "a": Color(0.05, 0.3, 0.33),
		"b": Color(0.12, 0.46, 0.47), "c": Color(0.93, 0.62, 0.16), "d": Color(0.93, 0.86, 0.7), "cost": 0},
	"tide": {"name": "Rolling Tide", "half": Vector2(2.4, 0.75), "mode": 2, "color": Color(0.15, 0.45, 0.6), "a": Color(0.13, 0.42, 0.58), "b": Color(0.35, 0.68, 0.74),
		"c": Color(0.06, 0.18, 0.3), "d": Color(0.92, 0.95, 0.93), "cost": 70},
	"shag": {"name": "Checker Shag", "half": Vector2(1.2, 1.2), "mode": 3, "color": Color(0.55, 0.3, 0.5), "a": Color(0.5, 0.24, 0.46), "b": Color(0.5, 0.24, 0.46),
		"c": Color(0.2, 0.08, 0.2), "d": Color(0.92, 0.84, 0.86), "cost": 80},
	"coral": {"name": "Coral Bloom", "half": Vector2(1.75, 1.25), "mode": 4, "color": Color(0.9, 0.5, 0.45), "a": Color(0.9, 0.48, 0.42), "b": Color(0.12, 0.4, 0.44),
		"c": Color(0.09, 0.25, 0.32), "d": Color(0.95, 0.9, 0.8), "cost": 110},
}
const GREENERY := {
	"fern": {"name": "Boston Ferns", "color": Color(0.27, 0.5, 0.18), "pot": Color(0.72, 0.36, 0.2), "cost": 0},
	"snake": {"name": "Snake Plants", "color": Color(0.36, 0.45, 0.2), "pot": Color(0.9, 0.88, 0.82), "cost": 60},
	"palm": {"name": "Parlour Palms", "color": Color(0.2, 0.48, 0.17), "pot": Color(0.13, 0.4, 0.45), "cost": 120},
}
const WALL_SIGNS := {
	"aqua": {"name": "Aqua Neon", "color": Color(0.1, 0.75, 0.95), "cost": 0},
	"pink": {"name": "Hot Pink Neon", "color": Color(1.0, 0.2, 0.55), "cost": 50},
	"amber": {"name": "Amber Neon", "color": Color(1.0, 0.55, 0.1), "cost": 50},
	"green": {"name": "Lime Neon", "color": Color(0.35, 0.95, 0.25), "cost": 50},
}
## Neon pictures for the walls.
const NEONS := {
	"fish_pink": {"name": "Pink Fish", "art": "fish", "color": Color(1.0, 0.16, 0.6), "color2": Color(1.0, 0.75, 0.15), "cost": 0},
	"fish_blue": {"name": "Blue Fish", "art": "fish", "color": Color(0.42, 0.45, 1.0), "color2": Color(1.0, 0.35, 0.65), "cost": 0},
	"weed": {"name": "Seaweed", "art": "weed", "color": Color(0.2, 1.0, 0.45), "color2": Color(0.1, 0.85, 0.75), "cost": 0},
	"fish_orange": {"name": "Orange Fish", "art": "fish", "color": Color(1.0, 0.42, 0.08), "color2": Color(1.0, 0.85, 0.3), "cost": 60},
	"star": {"name": "Starfish", "art": "star", "color": Color(1.0, 0.5, 0.1), "color2": Color(1.0, 0.85, 0.4), "cost": 50},
	"bubbles": {"name": "Bubbles", "art": "bubbles", "color": Color(0.1, 0.75, 1.0), "color2": Color(0.7, 0.95, 1.0), "cost": 45},
	"jelly": {"name": "Jellyfish", "art": "jelly", "color": Color(0.75, 0.25, 1.0), "color2": Color(1.0, 0.4, 0.8), "cost": 80},
}
const BENCHES := {
	"neon": {"name": "Retro Bench", "color": Color(0.66, 0.27, 0.1), "seats": [Color(0.66, 0.27, 0.1), Color(0.8, 0.56, 0.22), Color(0.05, 0.4, 0.42)], "cost": 0},
	"sunset": {"name": "Sunset Bench", "color": Color(0.86, 0.38, 0.14), "seats": [Color(0.86, 0.38, 0.14), Color(0.92, 0.66, 0.2), Color(0.14, 0.42, 0.46)], "cost": 0},
	"teal": {"name": "Teal Bench", "color": Color(0.14, 0.42, 0.46), "seats": [Color(0.14, 0.42, 0.46), Color(0.2, 0.52, 0.54), Color(0.14, 0.42, 0.46)], "cost": 90},
	"short": {"name": "Small Plum Bench", "color": Color(0.45, 0.18, 0.34), "seats": [Color(0.45, 0.18, 0.34), Color(0.55, 0.26, 0.42)], "cost": 60},
}
## Every kind of decoration, and what a new store looks like (all of that is free).
var DECOR_KINDS := {"wall": WALL_PAINTS, "trim": TRIMS, "floor": FLOORS, "mural": MURALS, "rug": RUGS, "plant": GREENERY,
	"bench": BENCHES, "sign": WALL_SIGNS, "neon": NEONS, "poster": POSTERS}
const DECOR_PLACED := ["rug", "plant", "bench", "sign", "neon", "poster"]      # put wherever you like
const MAX_DECOR_ITEMS := 60
const DECOR_START := {"wall": "chestnut", "trim": "teal", "floor": "timber", "mural": "arcade", "look": 3, "items": [
	{"kind": "bench", "id": "neon", "x": 4.9, "z": 5.62, "yaw": PI}, {"kind": "plant", "id": "fern", "x": 3.3, "z": 5.6, "yaw": 0.0},
	{"kind": "plant", "id": "fern", "x": 6.5, "z": 5.6, "yaw": 1.0}, {"kind": "plant", "id": "fern", "x": -7.6, "z": -5.55, "yaw": 2.0},
	{"kind": "sign", "id": "aqua", "x": -7.988, "y": 2.88, "z": 0.3, "yaw": PI * 0.5},
	{"kind": "neon", "id": "fish_pink", "x": 5.3, "y": 2.35, "z": -5.988, "yaw": 0.0},
	{"kind": "neon", "id": "weed", "x": 7.988, "y": 1.95, "z": -4.0, "yaw": -PI * 0.5}, {"kind": "neon", "id": "fish_blue", "x": 7.988, "y": 2.15, "z": -2.7, "yaw": -PI * 0.5},
	{"kind": "poster", "id": "neon", "x": -3.4, "y": 2.15, "z": -5.988, "yaw": 0.0}, {"kind": "poster", "id": "reef", "x": 2.5, "y": 2.15, "z": -5.988, "yaw": 0.0},
	{"kind": "poster", "id": "koi", "x": -7.988, "y": 1.98, "z": 0.0, "yaw": PI * 0.5}, {"kind": "poster", "id": "plants", "x": 7.988, "y": 2.1, "z": 0.0, "yaw": -PI * 0.5}]}

## Posters: drawn in code. bg = gradient top/bottom, fish = body colour, accent = fin/stripe colour.
const POSTERS := {
	"neon": {"name": "Neon Tetra", "title": "NEON TETRA", "sub": "Paracheirodon innesi", "bg1": Color(0.02, 0.06, 0.2),
		"bg2": Color(0.05, 0.25, 0.45), "fish": Color(0.2, 0.85, 1.0), "accent": Color(0.95, 0.2, 0.25), "shape": "slim", "cost": 40},
	"betta": {"name": "Betta Splendens", "title": "BETTA", "sub": "The Siamese fighting fish", "bg1": Color(0.15, 0.02, 0.2),
		"bg2": Color(0.45, 0.1, 0.35), "fish": Color(0.85, 0.1, 0.2), "accent": Color(0.55, 0.1, 0.9), "shape": "betta", "cost": 50},
	"reef": {"name": "Save the Reef", "title": "SAVE THE REEF", "sub": "Protect our oceans", "bg1": Color(0.0, 0.35, 0.45),
		"bg2": Color(0.3, 0.75, 0.75), "fish": Color(1.0, 0.5, 0.1), "accent": Color(1, 1, 1), "shape": "clown", "cost": 45},
	"koi": {"name": "Koi Pond", "title": "KOI", "sub": "Luck and perseverance", "bg1": Color(0.95, 0.92, 0.84),
		"bg2": Color(0.8, 0.88, 0.85), "fish": Color(0.95, 0.4, 0.1), "accent": Color(1, 1, 1), "shape": "koi", "cost": 50},
	"angel": {"name": "Angelfish", "title": "ANGELFISH", "sub": "Pterophyllum scalare", "bg1": Color(0.05, 0.2, 0.12),
		"bg2": Color(0.2, 0.5, 0.3), "fish": Color(0.92, 0.9, 0.8), "accent": Color(0.15, 0.15, 0.15), "shape": "angel", "cost": 45},
	"plants": {"name": "Grow Green", "title": "GROW GREEN", "sub": "Live plants, happy fish", "bg1": Color(0.1, 0.3, 0.12),
		"bg2": Color(0.55, 0.8, 0.4), "fish": Color(0.95, 0.85, 0.2), "accent": Color(0.2, 0.6, 0.25), "shape": "plants", "cost": 35},
	"deep": {"name": "Deep Sea", "title": "THE DEEP", "sub": "Life in the dark", "bg1": Color(0.0, 0.0, 0.02),
		"bg2": Color(0.02, 0.05, 0.15), "fish": Color(0.25, 0.25, 0.3), "accent": Color(0.6, 1.0, 0.9), "shape": "angler", "cost": 60},
	"vintage": {"name": "Aquarium Club", "title": "AQUARIUM CLUB", "sub": "Est. 1962", "bg1": Color(0.9, 0.82, 0.62),
		"bg2": Color(0.78, 0.66, 0.45), "fish": Color(0.2, 0.35, 0.4), "accent": Color(0.7, 0.25, 0.15), "shape": "slim", "cost": 55},
	"sale": {"name": "Big Sale", "title": "FISH SALE!", "sub": "Everything must swim", "bg1": Color(0.85, 0.1, 0.1),
		"bg2": Color(1.0, 0.75, 0.1), "fish": Color(1, 1, 1), "accent": Color(0.1, 0.1, 0.1), "shape": "koi", "cost": 30},
	"jelly": {"name": "Jellyfish", "title": "JELLIES", "sub": "Drift with the current", "bg1": Color(0.2, 0.05, 0.3),
		"bg2": Color(0.85, 0.45, 0.7), "fish": Color(1.0, 0.8, 0.95), "accent": Color(1.0, 0.6, 0.9), "shape": "jelly", "cost": 50},
}

