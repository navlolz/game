--!nonstrict
-- One store per player: owns the saved data (`s.data`) and the live objects (tanks, shelves,
-- boxes, staff). Everything that changes money or stock goes through here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.FishStore.Config)
local Builder = require(script.Parent.Builder)
local Npc = require(script.Parent.Npc)

local Stores = {}
Stores.byPlayer = {} -- Player -> store
Stores.remotes = nil -- set by Main
Stores.clock = 8
Stores.open = true

local SLOT_MAX = 8 -- items per shelf slot

-- ------------------------------------------------------------------ helpers
local function notify(s, text: string, kind: string?)
	if s.player and s.player.Parent then
		Stores.remotes.Notify:FireClient(s.player, text, kind or "info")
	end
end
Stores.notify = notify

local function tankCount(s): number
	return 1 + (s.data.upgrades.tank or 0)
end
local function shelfCount(s): number
	return 1 + (s.data.upgrades.shelf or 0)
end
Stores.tankCount = tankCount

function Stores.level(s): number
	return Config.level(s.data.xp)
end

local function addStorage(s, id: string, n: number)
	s.data.storage[id] = (s.data.storage[id] or 0) + n
	if s.data.storage[id] <= 0 then
		s.data.storage[id] = nil
	end
end

function Stores.earn(s, amount: number)
	local mult = 1
	if s.passes.double_cash then
		mult *= 2
	end
	if s.passes.vip then
		mult *= 1.1
	end
	if s.premium then
		mult *= 1 + Config.PREMIUM_BONUS
	end
	amount *= mult
	s.data.money += amount
	s.data.xp += amount
	s.today.sales += amount
	s.data.stats.sales += amount
	local lv = Stores.level(s)
	if lv > s.lastLevel then
		s.lastLevel = lv
		notify(s, "Level up! Your store is now level " .. lv .. ". New fish and upgrades unlocked.", "good")
	end
end

function Stores.changeRep(s, d: number)
	s.data.rep = math.clamp(s.data.rep + d, 0, 100)
end

function Stores.sendState(s)
	if not s.player or not s.player.Parent then
		return
	end
	local carrying = nil
	if s.carry and s.carry.Parent then
		carrying = Config.itemName(s.carry:GetAttribute("Item")) .. " x" .. s.carry:GetAttribute("Count")
	end
	Stores.remotes.State:FireClient(s.player, {
		money = s.data.money, xp = s.data.xp, level = Stores.level(s), rep = s.data.rep, day = s.data.day,
		open = Stores.open, clock = Stores.clock, storage = s.data.storage, upgrades = s.data.upgrades, staff = s.data.staff,
		tanks = tankCount(s), shelves = shelfCount(s), carrying = carrying, pending = s.pending,
		passes = s.passes, premium = s.premium, streak = s.data.streak or 0,
	})
	local ls = s.player:FindFirstChild("leaderstats")
	if ls then
		ls.Money.Value = math.floor(s.data.money)
		ls.Level.Value = Stores.level(s)
	end
end

-- ------------------------------------------------------------------ tanks
local function tankUnits(t): number
	local u = 0
	for _, f in t.fish do
		if not f.dead then
			local d = Config.FishById[f.id]
			u += f.fry and 0.5 or (d and d.units or 1)
		end
	end
	return u
end

function Stores.refreshTank(s, i: number)
	local rt = s.tanks[i]
	local t = s.data.tanks[i]
	if not rt then
		return
	end
	-- fish list for the client to animate: id:sick:dead:fry
	local parts = {}
	for _, f in t.fish do
		table.insert(parts, string.format("%s:%d:%d:%d", f.id, f.sick and 1 or 0, f.dead and 1 or 0, f.fry and 1 or 0))
	end
	rt.model:SetAttribute("Fish", table.concat(parts, ";"))
	-- water clouds and greens up as it gets dirty
	local clean = Color3.fromRGB(90, 170, 220)
	local murky = Color3.fromRGB(110, 140, 70)
	local k = math.clamp(math.max(t.dirt, t.algae) / 100, 0, 1)
	rt.water.Color = clean:Lerp(murky, k)
	rt.water.Transparency = 0.82 - 0.25 * k
	rt.algae.Transparency = 1 - math.clamp(t.algae / 100, 0, 1) * 0.75
	local sub = Config.ProductById[t.substrate]
	rt.gravel.Color = sub and sub.color or Color3.fromRGB(190, 170, 140)
	rt.gravel.Material = t.substrate == "black_sand" and Enum.Material.Sand or Enum.Material.Pebble
	rt.strip.Material = t.light ~= "" and Enum.Material.Neon or Enum.Material.SmoothPlastic
	rt.strip.Color = t.light ~= "" and Color3.new(1, 1, 0.97) or Color3.fromRGB(60, 60, 60)
	rt.light.Enabled = t.light ~= ""
	rt.light.Brightness = t.light == "led_plant" and 2.4 or 1.6
	-- equipment on the back glass (rebuilt only when it changes)
	local ekey = t.filter .. "|" .. t.heater
	if rt.equipKey ~= ekey then
		rt.equipKey = ekey
		rt.equip:ClearAllChildren()
		rt.heaterParts = nil
		rt.spongeParts = nil
		local topY = (rt.cf * CFrame.new(0, 8.8, 0)).Position.Y -- water surface
		if t.filter == "sponge_filter" then
			rt.spongeParts = Builder.spongeFilter(rt.equip, rt.cf * CFrame.new(3.9, 4.72, -1.3), topY)
		elseif t.filter ~= "" then
			-- hang-on-back filter: body behind the tank, intake tube down into the water, waterfall lip
			local fc = rt.cf * CFrame.new(3.2, 8.3, -2.45)
			Builder.part(rt.equip, Vector3.new(1.8, 2.0, 0.9), fc, Color3.fromRGB(30, 33, 38), Enum.Material.SmoothPlastic, { CanCollide = false })
			Builder.part(rt.equip, Vector3.new(1.4, 0.1, 0.7), fc * CFrame.new(0, 0.6, 0.75), Color3.fromRGB(40, 44, 50), Enum.Material.SmoothPlastic,
				{ CanCollide = false })
			Builder.part(rt.equip, Vector3.new(0.25, 3.2, 0.25), rt.cf * CFrame.new(2.6, 6.6, -1.6), Color3.fromRGB(30, 33, 38),
				Enum.Material.SmoothPlastic, { CanCollide = false })
		end
		if t.heater ~= "" then
			rt.heaterParts = Builder.heater(rt.equip, rt.cf * CFrame.new(-4.3, 5.3, -1.5), t.heater == "heater_big", topY)
			rt.heatOn = true
			rt.heatT = 4 + math.random() * 6
			Builder.setHeater(rt.heaterParts, true)
		end
	end
	if rt.spongeParts then
		Builder.setSpongeDirt(rt.spongeParts, t.dirt)
	end
	-- decorations and plants spread across the gravel
	if rt.decorKey ~= table.concat(t.decor, ",") then
		rt.decorKey = table.concat(t.decor, ",")
		rt.decor:ClearAllChildren()
		local n = #t.decor
		for k2, id in t.decor do
			local x = -3.6 + 7.2 * ((k2 - 0.5) / math.max(n, 1))
			local z = (k2 % 2 == 0) and -0.7 or 0.4
			Builder.tankDecor(rt.decor, id, rt.cf * CFrame.new(x, 4.7, z))
		end
	end
	-- price card on the stand
	local counts, order = {}, {}
	for _, f in t.fish do
		if not f.dead then
			if not counts[f.id] then
				table.insert(order, f.id)
			end
			counts[f.id] = (counts[f.id] or 0) + 1
		end
	end
	local lines = {}
	for _, id in order do
		table.insert(lines, string.format("%s x%d  $%.2f", Config.itemName(id), counts[id], Config.itemPrice(id)))
	end
	rt.infoText.Text = #lines > 0 and table.concat(lines, "\n") or "Empty tank"
	Stores.refreshPrompts(s)
end

-- the tank's prompts change their wording depending on what you're carrying
function Stores.refreshPrompts(s)
	local item = s.carry and s.carry.Parent and s.carry:GetAttribute("Item") or nil
	local kind = s.carry and s.carry.Parent and s.carry:GetAttribute("Kind") or nil
	for i, rt in s.tanks do
		local t = s.data.tanks[i]
		local a = rt.promptMain
		if item then
			local name = Config.itemName(item)
			if kind == "fish" then
				a.ActionText = "Release " .. name
			else
				local p = Config.ProductById[item]
				local cat = p and p.cat or ""
				if cat == "Plants" or cat == "Decor" then
					a.ActionText = "Add " .. name
				elseif cat == "Filters" or cat == "Heaters" or cat == "Lighting" then
					a.ActionText = "Install " .. name
				elseif cat == "Substrate" then
					a.ActionText = "Use " .. name
				elseif cat == "Food" then
					a.ActionText = "Feed with " .. name
				elseif item == "medicine" then
					a.ActionText = "Treat with " .. name
				else
					a.ActionText = "Feed fish"
				end
			end
		end
		-- E only uses what you're carrying; feeding has its own key (Q), so they can't both happen
		a.Enabled = item ~= nil
		if rt.promptFeed then
			rt.promptFeed.Enabled = item == nil
		end
		local dead, sick, live = 0, 0, 0
		for _, f in t.fish do
			if f.dead then
				dead += 1
			elseif f.sick then
				sick += 1
			else
				live += 1
			end
		end
		a.ObjectText = string.format("Tank %d - %d fish | dirt %d%% | algae %d%%%s", i, live + sick, t.dirt, t.algae,
			sick > 0 and (" | " .. sick .. " sick") or "")
		rt.promptCare.Enabled = dead > 0 or sick > 0
		rt.promptCare.ActionText = dead > 0 and "Remove dead fish" or "Treat sick fish"
	end
	for _, sh in s.shelves do
		sh.prompt.ActionText = (kind == "product") and ("Stock " .. Config.itemName(item)) or "Restock from storage"
	end
	if s.storagePrompt then
		s.storagePrompt.ActionText = item and "Put box in storage" or "Check storage"
	end
end

local function feedTank(s, i: number, silent: boolean?)
	local t = s.data.tanks[i]
	for _, f in t.fish do
		f.h = 0
	end
	t.dirt = math.min(100, t.dirt + 2)
	if not silent then
		notify(s, "Fed the fish in tank " .. i .. ".")
	end
	if s.tanks[i] then
		s.tanks[i].model:SetAttribute("FedAt", os.clock())
	end
	Stores.refreshTank(s, i)
end
Stores.feedTank = feedTank

local function cleanTank(s, i: number)
	local t = s.data.tanks[i]
	t.dirt = 0
	t.algae = 0
	s.today.cleans += 1
	Stores.refreshTank(s, i)
end
Stores.cleanTank = cleanTank

-- remove dead fish (returns how many), or treat the sick ones with medicine from storage
local function careTank(s, i: number, who: string?): boolean
	local t = s.data.tanks[i]
	local dead = 0
	for k = #t.fish, 1, -1 do
		if t.fish[k].dead then
			table.remove(t.fish, k)
			dead += 1
		end
	end
	if dead > 0 then
		if not who then
			notify(s, "Removed " .. dead .. " dead fish.")
		end
		Stores.refreshTank(s, i)
		return true
	end
	local sick = 0
	for _, f in t.fish do
		if f.sick then
			sick += 1
		end
	end
	if sick == 0 then
		return false
	end
	if (s.data.storage.medicine or 0) <= 0 then
		if not who then
			notify(s, "You need Fish Medicine in storage. Order some on the computer.", "bad")
		end
		return false
	end
	addStorage(s, "medicine", -1)
	for _, f in t.fish do
		f.sick = false
		f.st = 0
	end
	if not who then
		notify(s, "Treated " .. sick .. " sick fish. They'll be fine.", "good")
	end
	Stores.refreshTank(s, i)
	return true
end
Stores.careTank = careTank

-- live fish of a species a customer can take (healthy grown-ups)
function Stores.takeFish(s, id: string, want: number): number
	local got = 0
	for _, i in s.tankOrder do
		local t = s.data.tanks[i]
		for k = #t.fish, 1, -1 do
			local f = t.fish[k]
			if got < want and f.id == id and not f.dead and not f.sick and not f.fry then
				table.remove(t.fish, k)
				got += 1
			end
		end
		if got > 0 then
			Stores.refreshTank(s, i)
		end
		if got >= want then
			break
		end
	end
	return got
end

-- ------------------------------------------------------------------ shelves
function Stores.refreshShelf(s, i: number)
	local sh = s.shelves[i]
	if not sh then
		return
	end
	sh.items:ClearAllChildren()
	for k, slot in s.data.shelves[i].slots do
		local cf = sh.slotCFs[k]
		local def = Config.ProductById[slot.id]
		if def and slot.n > 0 then
			for j = 0, math.min(slot.n, 6) - 1 do
				local x = -0.9 + (j % 3) * 0.9
				local z = 0.5 - math.floor(j / 3) * 0.9
				Builder.productModel(sh.items, def, cf * CFrame.new(x, 0, z))
			end
			sh.tags[k].Text = string.format("%s  $%.2f (%d)", def.name, def.price, slot.n)
		else
			sh.tags[k].Text = slot.id ~= "" and (Config.itemName(slot.id) .. "  SOLD OUT") or "(empty)"
		end
	end
end

-- put up to n of `id` on the shelves; returns how many fit
function Stores.stock(s, id: string, n: number): number
	local placed = 0
	for pass = 1, 2 do
		for i = 1, shelfCount(s) do
			for _, slot in s.data.shelves[i].slots do
				if n - placed <= 0 then
					break
				end
				local ok = (pass == 1 and slot.id == id) or (pass == 2 and (slot.id == "" or slot.n <= 0))
				if ok and slot.n < SLOT_MAX then
					if slot.n <= 0 then
						slot.id = id
					end
					local k = math.min(SLOT_MAX - slot.n, n - placed)
					slot.n += k
					placed += k
				end
			end
		end
	end
	if placed > 0 then
		for i = 1, shelfCount(s) do
			Stores.refreshShelf(s, i)
		end
	end
	return placed
end

-- move everything in storage onto free shelf space
function Stores.restockFromStorage(s): number
	local moved = 0
	for id, n in table.clone(s.data.storage) do
		if Config.ProductById[id] and id ~= "medicine" then
			local k = Stores.stock(s, id, n)
			addStorage(s, id, -k)
			moved += k
		end
	end
	return moved
end

function Stores.takeProduct(s, id: string, want: number): number
	for i = 1, shelfCount(s) do
		for _, slot in s.data.shelves[i].slots do
			if slot.id == id and slot.n > 0 then
				local k = math.min(slot.n, want)
				slot.n -= k
				Stores.refreshShelf(s, i)
				return k
			end
		end
	end
	return 0
end

-- everything a customer could buy right now
function Stores.available(s)
	local out, seen = {}, {}
	for _, i in s.tankOrder do
		for _, f in s.data.tanks[i].fish do
			if not f.dead and not f.sick and not f.fry and not seen[f.id] then
				seen[f.id] = true
				table.insert(out, { kind = "fish", id = f.id })
			end
		end
	end
	for i = 1, shelfCount(s) do
		for _, slot in s.data.shelves[i].slots do
			if slot.n > 0 and not seen[slot.id] then
				seen[slot.id] = true
				table.insert(out, { kind = "product", id = slot.id })
			end
		end
	end
	return out
end

-- where a customer goes to get an item
function Stores.spotFor(s, want)
	if want.kind == "fish" then
		for _, i in s.tankOrder do
			for _, f in s.data.tanks[i].fish do
				if f.id == want.id and not f.dead then
					return s.tanks[i].front, i
				end
			end
		end
	else
		for i = 1, shelfCount(s) do
			for _, slot in s.data.shelves[i].slots do
				if slot.id == want.id and slot.n > 0 then
					return s.shelves[i].front, i
				end
			end
		end
	end
	return nil
end

-- ------------------------------------------------------------------ boxes
function Stores.spawnBox(s, kind: string, id: string, count: number, cf: CFrame)
	local box = Builder.part(s.boxRoot, Vector3.new(2.2, 1.8, 2.2), cf, kind == "fish" and Color3.fromRGB(120, 180, 220) or Color3.fromRGB(196, 160, 112),
		Enum.Material.Cardboard, { Name = "Box", Anchored = true, CanCollide = true })
	box:SetAttribute("Kind", kind)
	box:SetAttribute("Item", id)
	box:SetAttribute("Count", count)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Top } do
		local g = Instance.new("SurfaceGui")
		g.Name = face == Enum.NormalId.Front and "Label" or "Label" .. face.Name
		g.Face = face
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 50
		local t = Instance.new("TextLabel")
		t.Name = "TextLabel"
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.TextScaled = true
		t.Font = Enum.Font.GothamBold
		t.TextColor3 = Color3.fromRGB(40, 30, 20)
		t.Text = Config.itemName(id) .. "\nx" .. count
		t.Parent = g
		g.Parent = box
	end
	if kind == "fish" then
		-- bag of water with fish inside sticking out the top
		Builder.part(box, Vector3.new(1.2, 1.4, 1.2), cf * CFrame.new(0, 1.2, 0), Color3.fromRGB(180, 220, 255), Enum.Material.Glass,
			{ Transparency = 0.5, CanCollide = false, Name = "Bag", Shape = Enum.PartType.Ball })
	end
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = "Pick up"
	pp.ObjectText = Config.itemName(id)
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp.MaxActivationDistance = 9
	pp.RequiresLineOfSight = false
	pp.Parent = box
	pp.Triggered:Connect(function(plr)
		if plr ~= s.player then
			return
		end
		Stores.pickUp(s, box)
	end)
	return box
end

function Stores.pickUp(s, box: BasePart)
	if s.carry and s.carry.Parent then
		notify(s, "You're already carrying a box. Press G to drop it.", "bad")
		return
	end
	local char = s.player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	box:SetAttribute("Claimed", nil)
	for _, d in box:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.Massless = true
		end
	end
	box.Anchored = false
	box.CanCollide = false
	box.Massless = true
	local bag = box:FindFirstChild("Bag")
	if bag then
		local wb = Instance.new("WeldConstraint")
		wb.Part0 = box
		wb.Part1 = bag
		wb.Parent = bag
	end
	box.CFrame = root.CFrame * CFrame.new(0, 0.3, -2.3)
	local w = Instance.new("WeldConstraint")
	w.Name = "CarryWeld"
	w.Part0 = root
	w.Part1 = box
	w.Parent = box
	box:FindFirstChildOfClass("ProximityPrompt").Enabled = false
	s.carry = box
	Stores.refreshPrompts(s)
	Stores.sendState(s)
end

function Stores.drop(s)
	local box = s.carry
	s.carry = nil
	if box and box.Parent then
		local w = box:FindFirstChild("CarryWeld")
		if w then
			w:Destroy()
		end
		local char = s.player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local cf = root and (root.CFrame * CFrame.new(0, 0, -3)) or box.CFrame
		box.CFrame = CFrame.new(cf.Position.X, 1.7, cf.Position.Z)
		box.Anchored = true
		box.CanCollide = true
		box:FindFirstChildOfClass("ProximityPrompt").Enabled = true
	end
	Stores.refreshPrompts(s)
	Stores.sendState(s)
end

local function useFromBox(s, box: BasePart, n: number)
	local left = box:GetAttribute("Count") - n
	if left <= 0 then
		if s.carry == box then
			s.carry = nil
		end
		box:Destroy()
	else
		box:SetAttribute("Count", left)
		for _, g in box:GetChildren() do
			if g:IsA("SurfaceGui") then
				(g :: any).TextLabel.Text = Config.itemName(box:GetAttribute("Item")) .. "\nx" .. left
			end
		end
	end
	Stores.refreshPrompts(s)
	Stores.sendState(s)
end
Stores.useFromBox = useFromBox

-- the player pressed E at tank i
local function tankAction(s, i: number)
	local t = s.data.tanks[i]
	local box = s.carry
	if not (box and box.Parent) then
		feedTank(s, i)
		return
	end
	local kind, id, n = box:GetAttribute("Kind"), box:GetAttribute("Item"), box:GetAttribute("Count")
	if kind == "fish" then
		local def = Config.FishById[id]
		local added = 0
		for _ = 1, n do
			if tankUnits(t) + def.units > Config.TANK_CAPACITY then
				break
			end
			table.insert(t.fish, { id = id, h = 30 })
			added += 1
		end
		if added == 0 then
			notify(s, "Tank " .. i .. " is full! Buy another tank or sell some fish.", "bad")
			return
		end
		notify(s, string.format("Released %d %s into tank %d.", added, def.name, i), "good")
		useFromBox(s, box, added)
	else
		local def = Config.ProductById[id]
		if def.cat == "Plants" or def.cat == "Decor" then
			if #t.decor >= 6 then
				notify(s, "No room for more decorations in this tank.", "bad")
				return
			end
			table.insert(t.decor, id)
			notify(s, "Added " .. def.name .. " to tank " .. i .. ". Fish love it!", "good")
			Stores.changeRep(s, 0.3)
		elseif def.cat == "Filters" then
			t.filter = id
			notify(s, "Installed " .. def.name .. ". The tank will stay cleaner.", "good")
		elseif def.cat == "Heaters" then
			t.heater = id
			notify(s, "Installed " .. def.name .. ". Tropical fish stay healthy.", "good")
		elseif def.cat == "Lighting" then
			t.light = id
			notify(s, "Installed " .. def.name .. ". Customers can see your fish better!", "good")
		elseif def.cat == "Substrate" then
			t.substrate = id
			notify(s, "Swapped the gravel for " .. def.name .. ".", "good")
		elseif def.cat == "Food" then
			feedTank(s, i, true)
			notify(s, "Fed tank " .. i .. " with " .. def.name .. ".")
		elseif id == "medicine" then
			local sick = false
			for _, f in t.fish do
				if f.sick then
					f.sick = false
					f.st = 0
					sick = true
				end
			end
			if not sick then
				notify(s, "Nobody in tank " .. i .. " is sick.")
				return
			end
			notify(s, "Treated the sick fish in tank " .. i .. ".", "good")
		else
			notify(s, "That doesn't go in a tank. Put it on a shelf to sell it.", "bad")
			return
		end
		useFromBox(s, box, 1)
	end
	Stores.refreshTank(s, i)
end

-- ------------------------------------------------------------------ building the live store
local function prompt(parent: Instance, action: string, key: Enum.KeyCode, hold: number?, offsetY: number?): ProximityPrompt
	local a = Instance.new("Attachment")
	a.Position = Vector3.new(0, offsetY or 0, 0)
	a.Parent = parent
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = action
	pp.KeyboardKeyCode = key
	pp.HoldDuration = hold or 0
	pp.MaxActivationDistance = 10
	pp.RequiresLineOfSight = false
	pp.Parent = a
	return pp
end

local function owned(s, plr): boolean
	return plr == s.player
end

function Stores.buildTank(s, i: number)
	if s.tanks[i] then
		return
	end
	local rt = Builder.tank(s.b.model, s.b.tankSlots[i], i)
	s.tanks[i] = rt
	rt.promptMain = prompt(rt.prompt, "Release fish", Enum.KeyCode.E, 0, 0.8)
	rt.promptMain.Enabled = false
	rt.promptFeed = prompt(rt.prompt, "Feed fish", Enum.KeyCode.Q, 0, 1.8)
	local clean = prompt(rt.prompt, "Clean tank", Enum.KeyCode.F, 1.5, -0.2)
	rt.promptCare = prompt(rt.prompt, "Treat sick fish", Enum.KeyCode.R, 0.5, -1.2)
	local lastAct = 0
	rt.promptMain.Triggered:Connect(function(plr)
		-- only with a box in hand, and never twice from one key press
		if owned(s, plr) and s.carry and s.carry.Parent and os.clock() - lastAct > 0.4 then
			lastAct = os.clock()
			tankAction(s, i)
		end
	end)
	rt.promptFeed.Triggered:Connect(function(plr)
		if owned(s, plr) and not (s.carry and s.carry.Parent) and os.clock() - lastAct > 0.4 then
			lastAct = os.clock()
			feedTank(s, i)
		end
	end)
	clean.Triggered:Connect(function(plr)
		if owned(s, plr) then
			cleanTank(s, i)
			notify(s, "Scrubbed the algae and vacuumed the gravel in tank " .. i .. ". Sparkling!", "good")
		end
	end)
	rt.promptCare.Triggered:Connect(function(plr)
		if owned(s, plr) then
			careTank(s, i)
		end
	end)
	table.insert(s.tankOrder, i)
	Stores.refreshTank(s, i)
end

function Stores.buildShelf(s, i: number)
	if s.shelves[i] then
		return
	end
	local sh = Builder.shelf(s.b.model, s.b.shelfSlots[i], i)
	s.shelves[i] = sh
	sh.prompt = prompt(sh.prompt, "Restock from storage", Enum.KeyCode.E, 0)
	sh.prompt.ObjectText = "Shelf " .. i
	sh.prompt.Triggered:Connect(function(plr)
		if not owned(s, plr) then
			return
		end
		local box = s.carry
		if box and box.Parent and box:GetAttribute("Kind") == "product" then
			local id = box:GetAttribute("Item")
			local k = Stores.stock(s, id, box:GetAttribute("Count"))
			if k == 0 then
				notify(s, "The shelves are full. Buy another shelf, or put the box in storage.", "bad")
				return
			end
			notify(s, string.format("Put %d %s on the shelf.", k, Config.itemName(id)), "good")
			useFromBox(s, box, k)
		elseif box and box.Parent then
			notify(s, "Fish go in a tank, not on a shelf!", "bad")
		else
			local k = Stores.restockFromStorage(s)
			notify(s, k > 0 and ("Restocked " .. k .. " items from storage.") or "Nothing in storage to restock with.")
			Stores.sendState(s)
		end
	end)
	Stores.refreshShelf(s, i)
end

function Stores.create(player: Player, data, plotCF: CFrame, plotIndex: number)
	local s = {
		player = player, data = data, plot = plotIndex, tanks = {}, shelves = {}, tankOrder = {},
		customers = {}, queue = {}, carry = nil, pending = 0, staffRigs = {}, staffBusy = {},
		today = { sales = 0, customers = 0, fish = 0, items = 0, cleans = 0, complaints = 0, happy = 0 },
		passes = {}, premium = false,
		lastLevel = Config.level(data.xp),
	}
	s.b = Builder.store(plotCF, player.DisplayName)
	s.b.model:SetAttribute("OwnerId", player.UserId)
	s.boxRoot = Instance.new("Folder")
	s.boxRoot.Name = "Boxes"
	s.boxRoot.Parent = s.b.model
	for i = 1, tankCount(s) do
		Stores.buildTank(s, i)
	end
	for i = 1, shelfCount(s) do
		Stores.buildShelf(s, i)
	end
	-- register
	local reg = prompt(s.b.register, "Check out customer", Enum.KeyCode.E, 0, 1)
	reg.ObjectText = "Register"
	reg.Triggered:Connect(function(plr)
		if owned(s, plr) then
			if not Stores.checkout(s) then
				notify(s, "Nobody is waiting at the register.")
			end
		end
	end)
	-- computer
	local comp = prompt(s.b.computer, "Use computer", Enum.KeyCode.E, 0, 0)
	comp.ObjectText = "Order Computer"
	comp.Triggered:Connect(function(plr)
		if owned(s, plr) then
			Stores.remotes.OpenComputer:FireClient(plr)
		end
	end)
	-- storage rack
	s.storagePrompt = prompt(s.b.storage, "Check storage", Enum.KeyCode.E, 0, 0)
	s.storagePrompt.ObjectText = "Storage"
	s.storagePrompt.Triggered:Connect(function(plr)
		if not owned(s, plr) then
			return
		end
		local box = s.carry
		if box and box.Parent then
			if box:GetAttribute("Kind") == "fish" then
				notify(s, "Fish can't wait in storage. Release them into a tank!", "bad")
				return
			end
			addStorage(s, box:GetAttribute("Item"), box:GetAttribute("Count"))
			notify(s, "Stored " .. box:GetAttribute("Count") .. " " .. Config.itemName(box:GetAttribute("Item")) .. ".", "good")
			useFromBox(s, box, box:GetAttribute("Count"))
		else
			local lines = {}
			for id, n in s.data.storage do
				table.insert(lines, Config.itemName(id) .. " x" .. n)
			end
			notify(s, #lines > 0 and ("Storage: " .. table.concat(lines, ", ")) or "Storage is empty.")
		end
	end)
	Stores.spawnStaff(s)
	Stores.byPlayer[player] = s
	Stores.refreshPrompts(s)
	return s
end

-- VIP pass: gold store sign and a VIP tag over the owner's head
function Stores.applyVip(s)
	s.b.signText.TextColor3 = Color3.fromRGB(255, 210, 70)
	s.b.signText.Text = "VIP  " .. s.player.DisplayName .. "'s Fish Store"
	local function tagChar(char)
		local head = char:WaitForChild("Head", 5)
		if not head or head:FindFirstChild("VipTag") then
			return
		end
		local g = Instance.new("BillboardGui")
		g.Name = "VipTag"
		g.Size = UDim2.fromOffset(70, 26)
		g.StudsOffset = Vector3.new(0, 2.4, 0)
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundColor3 = Color3.fromRGB(255, 200, 60)
		t.TextColor3 = Color3.fromRGB(40, 30, 0)
		t.Font = Enum.Font.GothamBlack
		t.TextScaled = true
		t.Text = "VIP"
		local c = Instance.new("UICorner")
		c.Parent = t
		t.Parent = g
		g.Parent = head
	end
	if s.player.Character then
		task.spawn(tagChar, s.player.Character)
	end
	if not s.vipConn then
		s.vipConn = s.player.CharacterAdded:Connect(tagChar)
	end
end

function Stores.destroy(s)
	for _, c in s.customers do
		if c.rig then
			c.rig:Destroy()
		end
	end
	for _, r in s.staffRigs do
		r:Destroy()
	end
	s.b.model:Destroy()
	Stores.byPlayer[s.player] = nil
end

-- ------------------------------------------------------------------ computer actions
function Stores.order(s, id: string, qty: number): (boolean, string)
	qty = math.clamp(math.floor(tonumber(qty) or 1), 1, 10)
	local fdef, pdef = Config.FishById[id], Config.ProductById[id]
	local def = fdef or pdef
	if not def then
		return false, "Unknown item"
	end
	if Stores.level(s) < def.level then
		return false, "Needs store level " .. def.level
	end
	local per = fdef and fdef.batch or pdef.box
	local cost = def.cost * per * qty
	if s.data.money < cost then
		return false, "Not enough money"
	end
	s.data.money -= cost
	s.today.spent = (s.today.spent or 0) + cost
	s.pending += qty
	local wait = (s.data.upgrades.express or 0) > 0 and Config.EXPRESS_SECONDS or Config.DELIVERY_SECONDS
	if s.passes.instant_delivery then
		wait = 3
	end
	notify(s, string.format("Ordered %d box%s of %s for $%.2f. Truck arrives in %ds.", qty, qty > 1 and "es" or "", def.name, cost, wait))
	task.delay(wait, function()
		if not s.b.model.Parent then
			return
		end
		Stores.deliver(s, fdef and "fish" or "product", id, per, qty)
	end)
	Stores.sendState(s)
	return true, "ok"
end

function Stores.deliver(s, kind: string, id: string, per: number, qty: number)
	-- the truck pulls up at the curb, then drives off
	local truck = Builder.truck()
	local stop = s.b.L(28, 0, 57, -math.pi / 2)
	truck:PivotTo(stop * CFrame.new(0, 0, 120))
	truck.Parent = workspace
	local cfv = Instance.new("CFrameValue")
	cfv.Value = truck:GetPivot()
	cfv.Changed:Connect(function(v)
		truck:PivotTo(v)
	end)
	local tw = TweenService:Create(cfv, TweenInfo.new(3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = stop })
	tw:Play()
	tw.Completed:Wait()
	for k = 1, qty do
		local x = ((k - 1) % 3 - 1) * 2.6
		local z = (math.floor((k - 1) / 3) % 2 - 0.5) * 2.6
		local y = 1.6 + math.floor((k - 1) / 6) * 1.9
		Stores.spawnBox(s, kind, id, per, s.b.pad * CFrame.new(x, y, z))
	end
	s.pending = math.max(0, s.pending - qty)
	notify(s, "Delivery! " .. qty .. " box" .. (qty > 1 and "es" or "") .. " of " .. Config.itemName(id) .. " on the delivery pad.", "good")
	Stores.sendState(s)
	task.wait(1.5)
	local tw2 = TweenService:Create(cfv, TweenInfo.new(3, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Value = stop * CFrame.new(0, 0, -140) })
	tw2:Play()
	tw2.Completed:Wait()
	truck:Destroy()
	cfv:Destroy()
end

function Stores.buyUpgrade(s, id: string): (boolean, string)
	local u = Config.UpgradeById[id]
	if not u then
		return false, "Unknown upgrade"
	end
	local lv = s.data.upgrades[id] or 0
	if lv >= #u.costs then
		return false, "Already maxed"
	end
	if Stores.level(s) < u.levels[lv + 1] then
		return false, "Needs store level " .. u.levels[lv + 1]
	end
	local cost = u.costs[lv + 1]
	if s.data.money < cost then
		return false, "Not enough money"
	end
	s.data.money -= cost
	s.data.upgrades[id] = lv + 1
	if id == "tank" then
		Stores.buildTank(s, tankCount(s))
		notify(s, "A new display tank is set up. Stock it with fish!", "good")
	elseif id == "shelf" then
		Stores.buildShelf(s, shelfCount(s))
		notify(s, "New shelf installed!", "good")
	else
		notify(s, u.name .. " purchased!", "good")
	end
	Stores.sendState(s)
	return true, "ok"
end

function Stores.hire(s, id: string, on: boolean): (boolean, string)
	local st = Config.StaffById[id]
	if not st then
		return false, "Unknown"
	end
	if on and Stores.level(s) < st.level then
		return false, "Needs store level " .. st.level
	end
	s.data.staff[id] = on or nil
	Stores.spawnStaff(s)
	notify(s, on and ("Hired a " .. st.name .. "! Wage: $" .. st.wage .. "/day.") or ("Let the " .. st.name .. " go."), on and "good" or "info")
	Stores.sendState(s)
	return true, "ok"
end

-- ------------------------------------------------------------------ checkout
function Stores.checkout(s): boolean
	local c = s.queue[1]
	if not c or not c.atRegister then
		return false
	end
	table.remove(s.queue, 1)
	local total = 0
	for _, it in c.cart do
		total += Config.itemPrice(it.id) * it.qty
		if it.kind == "fish" then
			s.today.fish += it.qty
			s.data.stats.fish += it.qty
		else
			s.today.items += it.qty
		end
	end
	Stores.earn(s, total)
	s.today.customers += 1
	s.data.stats.customers += 1
	if c.happy then
		s.today.happy += 1
		Stores.changeRep(s, 0.6)
	end
	c.paid = true
	notify(s, string.format("+$%.2f", total), "money")
	if s.player and s.player.Parent then
		Stores.remotes.Cash:FireClient(s.player, total, s.b.register.Position)
	end
	for k, q in s.queue do
		q.queueIndex = k
	end
	Stores.sendState(s)
	return true
end

-- ------------------------------------------------------------------ simulation (every 2 seconds)
function Stores.tick(s, dt: number)
	-- heaters switch on and off by themselves, like a real thermostat
	for _, rt in s.tanks do
		if rt.heaterParts then
			rt.heatT -= dt
			if rt.heatT <= 0 then
				rt.heatOn = not rt.heatOn
				rt.heatT = rt.heatOn and (14 + math.random() * 10) or (10 + math.random() * 10)
				Builder.setHeater(rt.heaterParts, rt.heatOn)
			end
		end
	end
	local up = s.data.upgrades
	local filtration = (up.filtration or 0) > 0 and 0.75 or 1
	local uv = (up.uv or 0) > 0
	for _, i in s.tankOrder do
		local t = s.data.tanks[i]
		local nfish = 0
		local cleaners = 0
		for _, f in t.fish do
			if not f.dead then
				nfish += 1
				local d = Config.FishById[f.id]
				if d and d.algae then
					cleaners += 1
				end
			end
		end
		-- no filter: the water fouls much faster and fish are more likely to get sick
		local filt = Config.FILTER_POWER[t.filter] or 1.6
		local plants = 0
		for _, id in t.decor do
			local p = Config.ProductById[id]
			if p and p.cat == "Plants" then
				plants += 1
			end
		end
		local changed = false
		local oldD, oldA = math.floor(t.dirt), math.floor(t.algae)
		t.dirt = math.min(100, t.dirt + dt * (0.03 + 0.012 * nfish) * filt * filtration)
		local light = Config.LIGHTS[t.light] or 0
		t.algae = math.min(100, t.algae + dt * (0.015 + 0.02 * light + t.dirt * 0.0004) * math.max(0.3, 1 - plants * 0.12)
			* math.max(0.25, 1 - cleaners * 0.35) * (uv and 0.7 or 1))
		if math.floor(t.dirt) ~= oldD or math.floor(t.algae) ~= oldA then
			changed = true
		end
		-- fish: hunger, sickness, death, growing up
		local livebearers = {}
		for _, f in t.fish do
			if not f.dead then
				local d = Config.FishById[f.id]
				f.h = math.min(100, (f.h or 0) + dt * 0.18)
				if f.fry then
					f.age = (f.age or 0) + dt
					if f.age > 240 then
						f.fry = nil
						f.age = nil
						changed = true
					end
				end
				local risk = 0
				if t.dirt > 60 then
					risk += 0.004 * (t.dirt - 60) / 40 + 0.002
				end
				if f.h > 85 then
					risk += 0.004
				end
				if t.filter == "" then
					risk += 0.0008
				end
				if t.heater == "" and not (d and d.coldwater) then
					risk += 0.0008
				end
				if uv then
					risk *= 0.5
				end
				if not f.sick and math.random() < risk * dt then
					f.sick = true
					f.st = 0
					changed = true
					notify(s, "A " .. Config.itemName(f.id) .. " in tank " .. i .. " looks sick! Clean the tank and treat it.", "bad")
				end
				if f.sick then
					f.st = (f.st or 0) + dt
					if f.st > 150 then
						f.dead = true
						changed = true
						Stores.changeRep(s, -1)
						notify(s, "A " .. Config.itemName(f.id) .. " died in tank " .. i .. ". Remove it before customers see!", "bad")
					end
				end
				if d and d.breeds and not f.fry and not f.sick then
					livebearers[f.id] = (livebearers[f.id] or 0) + 1
				end
			end
		end
		-- livebearers have babies in clean, fed tanks
		for id, n in livebearers do
			if n >= 2 and t.dirt < 50 and math.random() < 0.0015 * dt * math.min(n, 4) and tankUnits(t) < Config.TANK_CAPACITY - 2 then
				local born = math.random(2, 4)
				for _ = 1, born do
					table.insert(t.fish, { id = id, h = 20, fry = true, age = 0 })
				end
				changed = true
				notify(s, string.format("%d baby %s were born in tank %d!", born, Config.itemName(id), i), "good")
			end
		end
		if changed then
			Stores.refreshTank(s, i)
		end
	end
end

-- auto feeders
function Stores.autoFeed(s)
	if (s.data.upgrades.auto_feeder or 0) > 0 then
		for _, i in s.tankOrder do
			feedTank(s, i, true)
		end
	end
end

-- ------------------------------------------------------------------ night report
function Stores.closeDay(s)
	local bills = Config.bills(tankCount(s), shelfCount(s), s.today.cleans)
	local wages = {}
	for id, on in s.data.staff do
		if on and not (id == "cashier" and s.passes.free_cashier) then
			local st = Config.StaffById[id]
			table.insert(wages, { st.name .. " wage", st.wage })
		end
	end
	local total = 0
	for _, b in bills do
		total += b[2]
	end
	for _, w in wages do
		total += w[2]
	end
	s.data.money -= total
	local report = {
		day = s.data.day, sales = s.today.sales, customers = s.today.customers, fish = s.today.fish, items = s.today.items,
		spent = s.today.spent or 0, bills = bills, wages = wages, billTotal = total, profit = s.today.sales - (s.today.spent or 0) - total,
		complaints = s.today.complaints, happy = s.today.happy, rep = s.data.rep, money = s.data.money,
	}
	if s.player and s.player.Parent then
		Stores.remotes.Report:FireClient(s.player, report)
	end
	s.data.day += 1
	s.today = { sales = 0, customers = 0, fish = 0, items = 0, cleans = 0, complaints = 0, happy = 0, spent = 0 }
	Stores.sendState(s)
end

-- ------------------------------------------------------------------ staff
local STAFF_SHIRT = Color3.fromRGB(30, 130, 160)

local function hasStaff(s, id: string): boolean
	return s.data.staff[id] == true or (id == "cashier" and s.passes.free_cashier == true)
end
Stores.hasStaff = hasStaff

function Stores.spawnStaff(s)
	for id, rig in s.staffRigs do
		if not hasStaff(s, id) then
			rig:Destroy()
			s.staffRigs[id] = nil
		end
	end
	for _, st in Config.STAFF do
		local id = st.id
		if hasStaff(s, id) and not (s.staffRigs[id] and s.staffRigs[id].Parent) then
			local post = id == "cashier" and s.b.cashierPost or (id == "stocker" and s.b.stockerPost or s.b.aquaristPost)
			local rig = Npc.make("Staff_" .. id, post, STAFF_SHIRT)
			if rig then
				rig.Parent = s.b.model
				Npc.tag(rig, Config.StaffById[id].name)
				s.staffRigs[id] = rig
			end
		end
	end
end

-- called every second: staff look for something to do
function Stores.staffTick(s)
	-- cashier: checks out whoever is waiting
	if hasStaff(s, "cashier") and s.queue[1] and s.queue[1].atRegister and not s.staffBusy.cashier then
		s.staffBusy.cashier = true
		task.delay(1.5, function()
			s.staffBusy.cashier = false
			if s.b.model.Parent then
				Stores.checkout(s)
			end
		end)
	end
	-- stocker: carries boxes from the pad to storage, then fills the shelves
	local stocker = s.staffRigs.stocker
	if s.data.staff.stocker and stocker and not s.staffBusy.stocker then
		local target = nil
		for _, b in s.boxRoot:GetChildren() do
			if b:IsA("BasePart") and b.Anchored and b:GetAttribute("Kind") == "product" and not b:GetAttribute("Claimed") and b ~= s.carry then
				target = b
				break
			end
		end
		local needsStock = false
		if not target then
			for id, n in s.data.storage do
				if n > 0 and id ~= "medicine" and Config.ProductById[id] then
					needsStock = true
					break
				end
			end
		end
		if target or needsStock then
			s.staffBusy.stocker = true
			task.spawn(function()
				if target then
					target:SetAttribute("Claimed", true)
					Npc.walk(stocker, target.Position, 14)
					if target.Parent and target.Anchored and s.carry ~= target then
						local id, n = target:GetAttribute("Item"), target:GetAttribute("Count")
						target:Destroy()
						Npc.say(stocker, "Taking " .. Config.itemName(id) .. " to storage")
						Npc.walk(stocker, s.b.L(29, 1, -16).Position, 14)
						addStorage(s, id, n)
					end
				end
				-- then put things on the shelves
				local shelf = s.shelves[1]
				if shelf then
					Npc.walk(stocker, shelf.front.Position, 14)
					local k = Stores.restockFromStorage(s)
					if k > 0 then
						Npc.say(stocker, "Restocked " .. k .. " items")
					end
				end
				Npc.walk(stocker, s.b.stockerPost.Position, 14)
				Stores.sendState(s)
				s.staffBusy.stocker = false
			end)
		end
	end
	-- aquarist: dead fish first, then sick, hungry, dirty
	local aq = s.staffRigs.aquarist
	if s.data.staff.aquarist and aq and not s.staffBusy.aquarist then
		local best, bestP, job = nil, 0, ""
		for _, i in s.tankOrder do
			local t = s.data.tanks[i]
			local dead, sick, hungry = false, false, 0
			for _, f in t.fish do
				if f.dead then
					dead = true
				elseif f.sick then
					sick = true
				end
				hungry = math.max(hungry, f.h or 0)
			end
			local p, j = 0, ""
			if dead then
				p, j = 5, "care"
			elseif sick and (s.data.storage.medicine or 0) > 0 then
				p, j = 4, "care"
			elseif hungry > 55 then
				p, j = 3, "feed"
			elseif t.dirt > 45 or t.algae > 40 then
				p, j = 2, "clean"
			end
			if p > bestP then
				best, bestP, job = i, p, j
			end
		end
		if best then
			s.staffBusy.aquarist = true
			task.spawn(function()
				Npc.walk(aq, s.tanks[best].front.Position, 16)
				Npc.face(aq, s.tanks[best].cf.Position)
				Npc.say(aq, job == "feed" and "Feeding time!" or (job == "clean" and "Cleaning this tank..." or "Looking after the fish..."))
				task.wait(2)
				if job == "feed" then
					feedTank(s, best, true)
				elseif job == "clean" then
					cleanTank(s, best)
				else
					careTank(s, best, "staff")
				end
				Stores.sendState(s)
				task.wait(1)
				s.staffBusy.aquarist = false
			end)
		end
	end
end

return Stores
