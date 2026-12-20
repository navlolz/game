--!nonstrict
-- Saves each player's store with DataStoreService. In Roblox Studio this only works after
-- Game Settings > Security > "Enable Studio Access to API Services" is turned on; without it the
-- game still runs, it just starts fresh each time.

local DataStoreService = game:GetService("DataStoreService")
local Config = require(game:GetService("ReplicatedStorage").FishStore.Config)

local Save = {}
local VERSION = 1
local store = nil
pcall(function()
	store = DataStoreService:GetDataStore("FishStoreTycoon_v1")
end)

function Save.fresh()
	local shelves = {}
	for i = 1, Config.MAX_SHELVES do
		local slots = {}
		for k = 1, Config.SHELF_SLOTS do
			slots[k] = { id = "", n = 0 }
		end
		shelves[i] = { slots = slots }
	end
	-- the first shelf starts with a bit of stock so customers have something to buy
	shelves[1].slots[1] = { id = "flakes", n = 6 }
	shelves[1].slots[2] = { id = "java_fern", n = 4 }
	shelves[1].slots[3] = { id = "sponge_filter", n = 3 }
	local tanks = {}
	for i = 1, Config.MAX_TANKS do
		tanks[i] = { fish = {}, dirt = 5, algae = 0, decor = {}, filter = "", heater = "", light = "", substrate = "gravel" }
	end
	tanks[1].filter = "sponge_filter"
	tanks[1].heater = "heater"
	tanks[1].light = "led"
	tanks[1].decor = { "java_fern", "vallisneria" }
	for _ = 1, 6 do
		table.insert(tanks[1].fish, { id = "neon", h = 20 })
	end
	for _ = 1, 3 do
		table.insert(tanks[1].fish, { id = "guppy", h = 20 })
	end
	return {
		v = VERSION, money = Config.START_MONEY, xp = 0, day = 1, rep = 50,
		upgrades = {}, staff = {}, storage = { medicine = 2 },
		tanks = tanks, shelves = shelves,
		stats = { sales = 0, customers = 0, fish = 0 },
	}
end

-- fills in anything missing from an older save
local function upgrade(data)
	local base = Save.fresh()
	for k, v in base do
		if data[k] == nil then
			data[k] = v
		end
	end
	for i = 1, Config.MAX_TANKS do
		data.tanks[i] = data.tanks[i] or base.tanks[i]
	end
	for i = 1, Config.MAX_SHELVES do
		data.shelves[i] = data.shelves[i] or base.shelves[i]
	end
	return data
end

function Save.load(player: Player)
	if not store then
		return Save.fresh(), false
	end
	local ok, data = pcall(function()
		return store:GetAsync("p_" .. player.UserId)
	end)
	if ok and type(data) == "table" then
		return upgrade(data), true
	end
	if not ok then
		warn("Fish Store: couldn't load save (" .. tostring(data) .. ") - starting fresh, saving disabled for this session")
		return Save.fresh(), false
	end
	return Save.fresh(), true
end

function Save.write(player: Player, data)
	if not store then
		return
	end
	local ok, err = pcall(function()
		store:SetAsync("p_" .. player.UserId, data)
	end)
	if not ok then
		warn("Fish Store: save failed: " .. tostring(err))
	end
end

return Save
