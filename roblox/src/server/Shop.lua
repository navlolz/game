--!nonstrict
-- Robux purchases: Game Passes (bought once) and Developer Products (bought any number of times),
-- plus the Premium bonus and the daily login reward.
--
-- Developer Products are granted in MarketplaceService.ProcessReceipt. Roblox keeps calling it until
-- we answer PurchaseGranted, so every purchase id is remembered in the player's save to make sure
-- nothing is ever given twice.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.FishStore.Config)
local Stores = require(script.Parent.Stores)

local Shop = {}
Shop.save = nil -- function(player) set by the server script

local passByKey, passById, productById = {}, {}, {}
for _, p in Config.GAME_PASSES do
	passByKey[p.key] = p
	if p.id ~= 0 then
		passById[p.id] = p
	end
end
for _, p in Config.DEV_PRODUCTS do
	if p.id ~= 0 then
		productById[p.id] = p
	end
end

local function applyPass(s, key: string)
	if s.passes[key] then
		return
	end
	s.passes[key] = true
	if key == "free_cashier" then
		Stores.spawnStaff(s)
	elseif key == "vip" then
		Stores.applyVip(s)
	end
	Stores.notify(s, "Thanks for buying " .. passByKey[key].name .. "! It's active now.", "good")
	Stores.sendState(s)
end

-- check what the player already owns when they join
function Shop.loadPasses(s)
	for _, p in Config.GAME_PASSES do
		if p.id ~= 0 then
			task.spawn(function()
				local ok, has = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(s.player.UserId, p.id)
				end)
				if ok and has then
					s.passes[p.key] = true
					if p.key == "free_cashier" then
						Stores.spawnStaff(s)
					elseif p.key == "vip" then
						Stores.applyVip(s)
					end
					Stores.sendState(s)
				end
			end)
		end
	end
	s.premium = s.player.MembershipType == Enum.MembershipType.Premium
	s.player:GetPropertyChangedSignal("MembershipType"):Connect(function()
		s.premium = s.player.MembershipType == Enum.MembershipType.Premium
		Stores.sendState(s)
	end)
end

-- once-a-day login reward with a 7-day streak
function Shop.daily(s)
	local today = math.floor(os.time() / 86400)
	local last = s.data.lastDaily
	if last == nil then
		-- brand-new player: no reward on the first visit (they start with exactly START_MONEY);
		-- the streak begins when they come back tomorrow
		s.data.lastDaily = today
		s.data.streak = 0
		return
	end
	if last == today then
		return
	end
	if last == today - 1 then
		s.data.streak = (s.data.streak or 0) % #Config.DAILY_REWARD + 1
	else
		s.data.streak = 1
	end
	s.data.lastDaily = today
	local cash = Config.DAILY_REWARD[s.data.streak]
	s.data.money += cash
	task.delay(4, function()
		Stores.notify(s, string.format("Daily reward (day %d streak): +$%d! Come back tomorrow for more.", s.data.streak, cash), "good")
		Stores.sendState(s)
	end)
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
	local p = passById[passId]
	local s = Stores.byPlayer[player]
	if purchased and p and s then
		applyPass(s, p.key)
	end
end)

MarketplaceService.ProcessReceipt = function(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local s = player and Stores.byPlayer[player]
	local p = productById[receipt.ProductId]
	if not s or not p then
		-- player left or the store isn't ready: Roblox will retry later
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	s.data.receipts = s.data.receipts or {}
	if table.find(s.data.receipts, receipt.PurchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	if p.cash then
		s.data.money += p.cash
		Stores.notify(s, string.format("+$%d added to your store. Thank you!", p.cash), "good")
	elseif p.spa then
		for _, i in s.tankOrder do
			local t = s.data.tanks[i]
			for k = #t.fish, 1, -1 do
				if t.fish[k].dead then
					table.remove(t.fish, k)
				end
			end
			for _, f in t.fish do
				f.sick = false
				f.st = 0
				f.h = 0
			end
			t.dirt = 0
			t.algae = 0
			Stores.refreshTank(s, i)
		end
		Stores.notify(s, "Spa day! Every tank is spotless and every fish is happy.", "good")
	end
	table.insert(s.data.receipts, receipt.PurchaseId)
	while #s.data.receipts > 60 do
		table.remove(s.data.receipts, 1)
	end
	if Shop.save then
		Shop.save(player)
	end
	Stores.sendState(s)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

return Shop
