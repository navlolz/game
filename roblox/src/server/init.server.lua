--!nonstrict
-- Fish Store Tycoon - server entry point. Builds the town, gives every player a store plot,
-- runs the day/night clock, the tank simulation, customers, staff and saving.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.FishStore.Config)
local Builder = require(script.Builder)
local Stores = require(script.Stores)
local Customers = require(script.Customers)
local Save = require(script.Save)
local Shop = require(script.Shop)

-- ------------------------------------------------------------------ remotes
local remotes = Instance.new("Folder")
remotes.Name = "FishStoreRemotes"
for _, n in { "Notify", "State", "Report", "OpenComputer", "Cash", "Drop" } do
	local e = Instance.new("RemoteEvent")
	e.Name = n
	e.Parent = remotes
end
for _, n in { "Order", "BuyUpgrade", "Hire" } do
	local f = Instance.new("RemoteFunction")
	f.Name = n
	f.Parent = remotes
end
remotes.Parent = ReplicatedStorage
Stores.remotes = remotes

-- ------------------------------------------------------------------ world
Builder.world()
Lighting.Brightness = 2.2
Lighting.Ambient = Color3.fromRGB(70, 70, 80)
Lighting.OutdoorAmbient = Color3.fromRGB(120, 120, 130)
Lighting.EnvironmentDiffuseScale = 0.6
Lighting.EnvironmentSpecularScale = 0.6
pcall(function()
	Lighting.Technology = Enum.Technology.Future
end)
local atmo = Instance.new("Atmosphere")
atmo.Density = 0.28
atmo.Haze = 1.2
atmo.Color = Color3.fromRGB(200, 215, 230)
atmo.Parent = Lighting
local bloom = Instance.new("BloomEffect")
bloom.Intensity = 0.4
bloom.Size = 20
bloom.Threshold = 1.6
bloom.Parent = Lighting
local cc = Instance.new("ColorCorrectionEffect")
cc.Saturation = 0.08
cc.Contrast = 0.05
cc.Parent = Lighting

-- six plots, three on each side of the street, stores facing the road
local plots = {}
for i = 1, 6 do
	local row = (i - 1) % 2
	local col = math.floor((i - 1) / 2)
	local x = (col - 1) * 120
	local cf
	if row == 0 then
		cf = CFrame.new(x, 0, -70)
	else
		cf = CFrame.new(x, 0, 70) * CFrame.Angles(0, math.pi, 0)
	end
	plots[i] = { cf = cf, owner = nil }
end

-- ------------------------------------------------------------------ players
local canSave = {}

local function spawnAtStore(player: Player, s)
	local char = player.Character
	if char and s then
		char:PivotTo(s.b.L(0, 4, 40, math.pi))
	end
end

Players.PlayerAdded:Connect(function(player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local money = Instance.new("IntValue")
	money.Name = "Money"
	money.Parent = ls
	local lvl = Instance.new("IntValue")
	lvl.Name = "Level"
	lvl.Parent = ls
	ls.Parent = player

	local idx = nil
	for i, p in plots do
		if not p.owner then
			idx = i
			break
		end
	end
	if not idx then
		player:Kick("This server's street is full (6 stores). Please join another server!")
		return
	end
	plots[idx].owner = player
	local data, ok = Save.load(player)
	canSave[player] = ok
	if not player.Parent then
		plots[idx].owner = nil
		return
	end
	local s = Stores.create(player, data, plots[idx].cf, idx)
	Shop.loadPasses(s)
	Shop.daily(s)
	player.CharacterAdded:Connect(function()
		task.wait(0.1)
		spawnAtStore(player, s)
	end)
	player.CharacterRemoving:Connect(function()
		if s.carry then
			Stores.drop(s)
		end
	end)
	if player.Character then
		spawnAtStore(player, s)
	end
	Stores.sendState(s)
	task.delay(2, function()
		Stores.notify(s, "Welcome to your fish store! Use the ORDER computer at the counter to buy fish and supplies.", "good")
	end)
end)

local function saveData(player: Player, s)
	if canSave[player] and s then
		Save.write(player, s.data)
	end
end

Shop.save = function(player)
	local s = Stores.byPlayer[player]
	if s then
		saveData(player, s)
	end
end

Players.PlayerRemoving:Connect(function(player)
	local s = Stores.byPlayer[player]
	if s then
		if s.carry and s.carry.Parent then
			-- whatever was in the carried box goes to storage so it isn't lost
			local kind, id, n = s.carry:GetAttribute("Kind"), s.carry:GetAttribute("Item"), s.carry:GetAttribute("Count")
			if kind == "product" then
				s.data.storage[id] = (s.data.storage[id] or 0) + n
			end
		end
		saveData(player, s)
		Stores.destroy(s)
	end
	for _, p in plots do
		if p.owner == player then
			p.owner = nil
		end
	end
	canSave[player] = nil
end)

game:BindToClose(function()
	for player, s in Stores.byPlayer do
		saveData(player, s)
	end
end)

-- autosave every 2 minutes
task.spawn(function()
	while true do
		task.wait(120)
		for player, s in Stores.byPlayer do
			task.spawn(saveData, player, s)
		end
	end
end)

-- ------------------------------------------------------------------ client requests
remotes.Order.OnServerInvoke = function(player, id, qty)
	local s = Stores.byPlayer[player]
	if not s or type(id) ~= "string" then
		return false, "No store"
	end
	return Stores.order(s, id, qty)
end
remotes.BuyUpgrade.OnServerInvoke = function(player, id)
	local s = Stores.byPlayer[player]
	if not s or type(id) ~= "string" then
		return false, "No store"
	end
	return Stores.buyUpgrade(s, id)
end
remotes.Hire.OnServerInvoke = function(player, id, on)
	local s = Stores.byPlayer[player]
	if not s or type(id) ~= "string" then
		return false, "No store"
	end
	return Stores.hire(s, id, on == true)
end
remotes.Drop.OnServerEvent:Connect(function(player)
	local s = Stores.byPlayer[player]
	if s and s.carry then
		Stores.drop(s)
	end
end)

-- ------------------------------------------------------------------ clock and simulation
local dayLen = Config.DAY_SECONDS
local nightLen = Config.NIGHT_SECONDS
local t = 0 -- seconds into the current day/night cycle
local lastHour = 8
local spawnTimers = {}

local function hourAt(tt: number): number
	if tt < dayLen then
		return Config.OPEN_HOUR + (Config.CLOSE_HOUR - Config.OPEN_HOUR) * tt / dayLen
	end
	local n = (tt - dayLen) / nightLen
	return (Config.CLOSE_HOUR + (24 - Config.CLOSE_HOUR + Config.OPEN_HOUR) * n) % 24
end

local simAcc, staffAcc, stateAcc, doorAcc = 0, 0, 0, 0
RunService.Heartbeat:Connect(function(dt)
	t += dt
	if t >= dayLen + nightLen then
		t -= dayLen + nightLen
	end
	local hour = hourAt(t)
	Stores.clock = hour
	Lighting.ClockTime = hour
	workspace:SetAttribute("Clock", hour)
	local wasOpen = Stores.open
	Stores.open = t < dayLen
	workspace:SetAttribute("Open", Stores.open)
	if wasOpen and not Stores.open then
		for _, s in Stores.byPlayer do
			Stores.closeDay(s)
		end
	elseif Stores.open and not wasOpen then
		for _, s in Stores.byPlayer do
			Stores.notify(s, "Good morning! Day " .. s.data.day .. " - the store is open.", "good")
		end
	end
	-- auto feeders at 9:00 and 17:00
	for _, h in { 9, 17 } do
		if lastHour < h and hour >= h then
			for _, s in Stores.byPlayer do
				Stores.autoFeed(s)
			end
		end
	end
	lastHour = hour
	-- street lamps and shop signs light up at night
	local dark = hour >= 19 or hour < 7
	if workspace:GetAttribute("Dark") ~= dark then
		workspace:SetAttribute("Dark", dark)
		for _, lamp in game:GetService("CollectionService"):GetTagged("StreetLamp") do
			local l = lamp:FindFirstChildOfClass("SpotLight")
			if l then
				l.Enabled = dark
			end
			lamp.Material = dark and Enum.Material.Neon or Enum.Material.SmoothPlastic
		end
	end

	simAcc += dt
	if simAcc >= 2 then
		local step = simAcc
		simAcc = 0
		for _, s in Stores.byPlayer do
			local ok, err = pcall(Stores.tick, s, step)
			if not ok then
				warn("Fish Store sim error: " .. tostring(err))
			end
		end
	end
	staffAcc += dt
	if staffAcc >= 1 then
		staffAcc = 0
		for player, s in Stores.byPlayer do
			pcall(Stores.staffTick, s)
			-- customers
			if Stores.open and hour < Config.CLOSE_HOUR - 0.5 then
				spawnTimers[player] = (spawnTimers[player] or 3) - 1
				if spawnTimers[player] <= 0 and #s.customers < Config.MAX_CUSTOMERS then
					spawnTimers[player] = Customers.interval(s) * (0.7 + math.random() * 0.6)
					Customers.spawn(s)
				end
			end
		end
	end
	stateAcc += dt
	if stateAcc >= 1 then
		stateAcc = 0
		for _, s in Stores.byPlayer do
			Stores.sendState(s)
		end
	end
	doorAcc += dt
	if doorAcc >= 0.05 then
		doorAcc = 0
		for _, s in Stores.byPlayer do
			Customers.doors(s)
		end
	end
end)
