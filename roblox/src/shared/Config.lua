--!nonstrict
-- Fish Store Tycoon: all game data (fish, products, upgrades, staff, bills, timings).
-- Edit numbers here to rebalance the game.

local C = {}

-- time: the store is open 8:00-20:00 (DAY_SECONDS real seconds), then night (NIGHT_SECONDS)
C.DAY_SECONDS = 480
C.NIGHT_SECONDS = 120
C.OPEN_HOUR = 8
C.CLOSE_HOUR = 20

C.START_MONEY = 600
C.MAX_TANKS = 6
C.MAX_SHELVES = 3
C.SHELF_SLOTS = 6
C.TANK_CAPACITY = 16          -- "fish units" per tank (small fish 1, medium 2, big 3-4)
C.MAX_CUSTOMERS = 6           -- per store at once
C.DELIVERY_SECONDS = 25
C.EXPRESS_SECONDS = 8

-- ------------------------------------------------------------------ monetization (Robux)
-- Create these in the Creator Dashboard (your experience > Monetization > Passes / Developer
-- Products), then paste each id here. Anything left at 0 is hidden from the in-game shop.
C.GAME_PASSES = {
	{ key = "double_cash", id = 0, name = "2x Cash", desc = "Every sale pays double, forever." },
	{ key = "vip", id = 0, name = "VIP Store", desc = "Gold sign, VIP tag, 25% more customers and +10% sale prices." },
	{ key = "free_cashier", id = 0, name = "Free Cashier", desc = "A cashier who never needs wages, from day one." },
	{ key = "instant_delivery", id = 0, name = "Instant Delivery", desc = "Every truck arrives in 3 seconds." },
}
C.DEV_PRODUCTS = {
	{ key = "cash_small", id = 0, name = "Cash Bag", desc = "+$1,000 store cash.", cash = 1000 },
	{ key = "cash_medium", id = 0, name = "Cash Crate", desc = "+$6,000 store cash.", cash = 6000 },
	{ key = "cash_large", id = 0, name = "Cash Vault", desc = "+$30,000 store cash.", cash = 30000 },
	{ key = "spa_day", id = 0, name = "Spa Day", desc = "Every tank cleaned, every fish fed and cured instantly.", spa = true },
}
C.PREMIUM_BONUS = 0.10        -- Roblox Premium members earn 10% more (and Premium playtime earns you Robux)
C.DAILY_REWARD = { 150, 250, 400, 600, 900, 1300, 2000 } -- day 1..7 login streak cash

function C.level(xp: number): number
	return 1 + math.floor(math.sqrt(xp / 250))
end
function C.xpForLevel(lv: number): number
	return 250 * (lv - 1) * (lv - 1)
end

local function rgb(hex: string): Color3
	return Color3.fromHex(hex)
end

-- id, name, cost, price, colour 1, colour 2, length (studs), shape, level, flags
C.FISH = {}
C.FishById = {}
local fish = {
	{ "guppy", "Fancy Guppy", 1.5, 4.5, "4fc3f7", "ff7043", 0.55, "slim", 1, { school = true, breeds = true } },
	{ "neon", "Neon Tetra", 1.0, 3.5, "29b6f6", "e53935", 0.45, "slim", 1, { school = true } },
	{ "platy", "Red Platy", 1.5, 4.0, "e53935", "ff8a65", 0.55, "slim", 1, { breeds = true } },
	{ "molly", "Black Molly", 2.0, 5.0, "212121", "424242", 0.65, "slim", 1, { breeds = true } },
	{ "zebra", "Zebra Danio", 1.0, 3.0, "cfd8dc", "1a237e", 0.5, "slim", 1, { school = true } },
	{ "betta", "Betta", 4.0, 12.0, "c62828", "6a1b9a", 0.7, "fancy", 1, {} },
	{ "goldfish", "Goldfish", 2.0, 6.0, "ff9800", "ffcc80", 0.8, "round", 1, { coldwater = true } },
	{ "cory", "Panda Cory", 3.0, 7.0, "eeeeee", "212121", 0.5, "flat", 1, { bottom = true, school = true } },
	{ "swordtail", "Swordtail", 2.0, 6.0, "ff7043", "212121", 0.7, "slim", 2, { breeds = true } },
	{ "pleco", "Bristlenose Pleco", 5.0, 14.0, "5d4037", "8d6e63", 0.8, "flat", 2, { bottom = true, algae = true } },
	{ "angelfish", "Angelfish", 6.0, 16.0, "e0e0e0", "212121", 1.0, "tall", 2, {} },
	{ "gourami", "Dwarf Gourami", 4.0, 11.0, "1e88e5", "e53935", 0.7, "round", 2, {} },
	{ "rasbora", "Harlequin Rasbora", 1.5, 4.0, "ff8a65", "263238", 0.45, "slim", 2, { school = true } },
	{ "cherry_barb", "Cherry Barb", 1.5, 4.0, "d32f2f", "ff8a80", 0.5, "slim", 2, { school = true } },
	{ "shrimp", "Cherry Shrimp", 1.0, 3.0, "e53935", "ff5252", 0.3, "shrimp", 2, { bottom = true, algae = true } },
	{ "ram", "German Blue Ram", 6.0, 16.0, "fdd835", "1e88e5", 0.6, "round", 3, {} },
	{ "puffer", "Dwarf Puffer", 5.0, 13.0, "fbc02d", "558b2f", 0.4, "round", 3, {} },
	{ "oscar", "Oscar", 12.0, 32.0, "455a64", "ff6d00", 1.5, "round", 4, { big = true } },
	{ "clownfish", "Clownfish", 10.0, 26.0, "ff6f00", "ffffff", 0.6, "round", 4, {} },
	{ "discus", "Discus", 20.0, 55.0, "26c6da", "8d6e63", 1.1, "tall", 5, {} },
	{ "blue_tang", "Blue Tang", 18.0, 45.0, "1565c0", "fdd835", 0.9, "tall", 5, {} },
	{ "lionfish", "Lionfish", 30.0, 80.0, "c62828", "fafafa", 1.2, "fancy", 6, { big = true } },
	{ "arowana", "Silver Arowana", 40.0, 110.0, "cfd8dc", "90a4ae", 2.0, "long", 6, { big = true } },
}
for _, f in fish do
	local d = {
		id = f[1], name = f[2], cost = f[3], price = f[4], c1 = rgb(f[5]), c2 = rgb(f[6]),
		size = f[7], shape = f[8], level = f[9],
	}
	for k, v in f[10] do
		d[k] = v
	end
	-- tank space a fish takes up
	d.units = d.size < 0.6 and 1 or (d.size < 1.0 and 2 or (d.size < 1.6 and 3 or 4))
	d.batch = d.school and 6 or (d.big and 1 or 2)   -- fish per delivery bag
	table.insert(C.FISH, d)
	C.FishById[d.id] = d
end

-- id, name, cost, price, category, level, colour, per box
C.PRODUCTS = {}
C.ProductById = {}
C.CATEGORIES = { "Food", "Filters", "Heaters", "Lighting", "Substrate", "Plants", "Decor", "Care", "Tanks" }
local products = {
	{ "flakes", "Tropical Flakes", 2, 6, "Food", 1, "ffb300", 12 },
	{ "pellets", "Sinking Pellets", 3, 8, "Food", 1, "8d6e63", 12 },
	{ "bloodworms", "Frozen Bloodworms", 4, 10, "Food", 2, "c62828", 10 },
	{ "sponge_filter", "Sponge Filter", 6, 15, "Filters", 1, "37474f", 6 },
	{ "hob_filter", "Hang-On-Back Filter", 15, 35, "Filters", 1, "263238", 4 },
	{ "canister", "Canister Filter", 45, 99, "Filters", 3, "212121", 2 },
	{ "heater", "50W Heater", 8, 19, "Heaters", 1, "90a4ae", 6 },
	{ "heater_big", "150W Heater", 14, 32, "Heaters", 2, "78909c", 4 },
	{ "led", "LED Light Bar", 12, 29, "Lighting", 1, "eceff1", 4 },
	{ "led_plant", "Planted LED", 30, 69, "Lighting", 2, "fff9c4", 3 },
	{ "gravel", "Natural Gravel", 5, 12, "Substrate", 1, "bcaaa4", 6 },
	{ "black_sand", "Black Sand", 7, 15, "Substrate", 1, "37474f", 6 },
	{ "aqua_soil", "Aqua Soil", 12, 28, "Substrate", 2, "4e342e", 6 },
	{ "java_fern", "Java Fern", 3, 8, "Plants", 1, "2e7d32", 6 },
	{ "anubias", "Anubias Nana", 3.5, 9, "Plants", 1, "1b5e20", 6 },
	{ "amazon_sword", "Amazon Sword", 4, 10, "Plants", 1, "43a047", 6 },
	{ "vallisneria", "Vallisneria", 2.5, 7, "Plants", 1, "7cb342", 6 },
	{ "java_moss", "Java Moss", 2, 6, "Plants", 2, "33691e", 6 },
	{ "skull", "Giant Skull", 8, 20, "Decor", 1, "f5f5f5", 4 },
	{ "castle", "Castle", 10, 25, "Decor", 1, "9e9e9e", 4 },
	{ "driftwood", "Driftwood", 7, 17, "Decor", 1, "6d4c41", 4 },
	{ "volcano", "Bubbling Volcano", 9, 22, "Decor", 2, "4e342e", 4 },
	{ "treasure", "Treasure Chest", 5, 13, "Decor", 1, "8d6e63", 4 },
	{ "medicine", "Fish Medicine", 4, 10, "Care", 1, "7e57c2", 10 },
	{ "conditioner", "Water Conditioner", 3, 8, "Care", 1, "29b6f6", 10 },
	{ "test_kit", "Water Test Kit", 8, 18, "Care", 2, "ffffff", 6 },
	{ "net", "Fish Net", 1.5, 4, "Care", 1, "00897b", 12 },
	{ "tank_kit", "10 Gallon Tank Kit", 20, 45, "Tanks", 1, "b3e5fc", 2 },
	{ "tank_kit_big", "29 Gallon Tank Kit", 45, 99, "Tanks", 3, "81d4fa", 2 },
}
for _, p in products do
	local d = { id = p[1], name = p[2], cost = p[3], price = p[4], cat = p[5], level = p[6], color = rgb(p[7]), box = p[8] }
	table.insert(C.PRODUCTS, d)
	C.ProductById[d.id] = d
end

-- what installing a product into a tank does
C.FILTER_POWER = { sponge_filter = 0.7, hob_filter = 0.5, canister = 0.35 }
C.LIGHTS = { led = 1, led_plant = 2 }
C.HEATERS = { heater = true, heater_big = true }

-- upgrades: costs per level, level needed per level
C.UPGRADES = {
	{ id = "tank", name = "Extra Display Tank", desc = "Adds another display tank to your store.",
		costs = { 300, 600, 1200, 2500, 5000 }, levels = { 1, 2, 3, 4, 5 } },
	{ id = "shelf", name = "Extra Shelf", desc = "Another shelf for supplies (6 more slots).",
		costs = { 250, 700 }, levels = { 1, 3 } },
	{ id = "ads", name = "Advertising", desc = "More customers visit every day.",
		costs = { 400, 1000, 2500 }, levels = { 1, 3, 5 } },
	{ id = "music", name = "Store Music", desc = "Customers wait longer in line.", costs = { 250 }, levels = { 1 } },
	{ id = "auto_feeder", name = "Auto Feeders", desc = "Every tank is fed at 9:00 and 17:00.", costs = { 600 }, levels = { 2 } },
	{ id = "filtration", name = "Central Filtration", desc = "Tanks get dirty 25% slower.", costs = { 800 }, levels = { 2 } },
	{ id = "uv", name = "UV Sterilizers", desc = "Half the chance of disease, less algae.", costs = { 1200 }, levels = { 3 } },
	{ id = "express", name = "Express Delivery", desc = "Deliveries arrive 3x faster.", costs = { 700 }, levels = { 2 } },
}
C.UpgradeById = {}
for _, u in C.UPGRADES do
	C.UpgradeById[u.id] = u
end

C.STAFF = {
	{ id = "cashier", name = "Cashier", desc = "Checks out customers at the register.", wage = 45, level = 2 },
	{ id = "stocker", name = "Stocker", desc = "Moves boxes to storage and keeps shelves full.", wage = 45, level = 2 },
	{ id = "aquarist", name = "Aquarist", desc = "Feeds fish, cleans tanks, treats sick fish.", wage = 65, level = 3 },
}
C.StaffById = {}
for _, s in C.STAFF do
	C.StaffById[s.id] = s
end

-- nightly bills
function C.bills(tanks: number, shelves: number, cleans: number)
	return {
		{ "Rent", 40 + 15 * (tanks - 1) + 10 * (shelves - 1) },
		{ "Electricity", 6 * tanks + 2 * shelves },
		{ "Water", 3 * tanks + 2 * cleans },
	}
end

function C.itemName(id: string): string
	local f = C.FishById[id]
	if f then
		return f.name
	end
	local p = C.ProductById[id]
	return p and p.name or id
end

function C.itemPrice(id: string): number
	local f = C.FishById[id]
	if f then
		return f.price
	end
	local p = C.ProductById[id]
	return p and p.price or 0
end

return C
