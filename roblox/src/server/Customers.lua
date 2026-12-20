--!nonstrict
-- Customers walk in from the street, pick fish out of the tanks and supplies off the shelves,
-- queue at the register, pay and leave. They complain about dirty tanks, dead fish and empty shelves.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.FishStore.Config)
local Npc = require(script.Parent.Npc)
local Stores = require(script.Parent.Stores)

local Customers = {}

local GREET = { "Ooh, nice fish!", "Love this store!", "So pretty!", "Exactly what I needed.", "What a cool tank!" }

local function makeWants(s)
	local avail = Stores.available(s)
	local wants = {}
	local n = math.random() < 0.55 and 1 or (math.random() < 0.7 and 2 or 3)
	for _ = 1, n do
		local w
		if #avail > 0 and math.random() < 0.85 then
			w = table.clone(avail[math.random(#avail)])
		else
			-- something the store might not have (they'll be disappointed)
			if math.random() < 0.5 then
				local f = Config.FISH[math.random(#Config.FISH)]
				w = { kind = "fish", id = f.id }
			else
				local p = Config.PRODUCTS[math.random(#Config.PRODUCTS)]
				w = { kind = "product", id = p.id }
			end
		end
		local dup = false
		for _, o in wants do
			if o.id == w.id then
				dup = true
			end
		end
		if not dup then
			if w.kind == "fish" then
				local d = Config.FishById[w.id]
				w.qty = d.school and math.random(2, 5) or 1
			else
				w.qty = math.random() < 0.2 and 2 or 1
			end
			table.insert(wants, w)
		end
	end
	return wants
end

local function complain(s, c, text: string)
	Npc.say(c.rig, text, Color3.fromRGB(170, 40, 40))
	c.happy = false
	s.today.complaints += 1
	Stores.changeRep(s, -0.8)
end

local function run(s, c)
	local b = s.b
	local start = b.street[math.random(2)]
	c.rig = Npc.make("Customer", start)
	if not c.rig then
		return
	end
	c.rig.Parent = s.b.model
	Npc.walk(c.rig, b.doorOut.Position)
	Npc.walk(c.rig, b.doorIn.Position)
	for _, w in c.wants do
		if not Stores.open then
			break
		end
		local spot, idx = Stores.spotFor(s, w)
		if not spot then
			complain(s, c, w.kind == "fish" and ("No " .. Config.itemName(w.id) .. "?") or ("Out of " .. Config.itemName(w.id) .. "..."))
			task.wait(1)
			continue
		end
		Npc.walk(c.rig, spot.Position + Vector3.new(math.random() * 3 - 1.5, 0, 0))
		if w.kind == "fish" then
			Npc.face(c.rig, s.tanks[idx].cf.Position)
			task.wait(1.5)
			local t = s.data.tanks[idx]
			local dead = false
			for _, f in t.fish do
				if f.dead then
					dead = true
				end
			end
			if dead then
				complain(s, c, "Ew! There's a dead fish in there!")
			elseif t.dirt > 65 or t.algae > 65 then
				complain(s, c, "That tank is filthy...")
			else
				local got = Stores.takeFish(s, w.id, w.qty)
				if got > 0 then
					table.insert(c.cart, { kind = "fish", id = w.id, qty = got })
					local beauty = #t.decor
					Npc.say(c.rig, beauty >= 2 and GREET[math.random(#GREET)] or ("I'll take " .. got .. " " .. Config.itemName(w.id) .. "!"))
				else
					complain(s, c, "All the " .. Config.itemName(w.id) .. " look sick...")
				end
			end
		else
			Npc.face(c.rig, s.shelves[idx].model:GetPivot().Position)
			task.wait(1)
			local got = Stores.takeProduct(s, w.id, w.qty)
			if got > 0 then
				table.insert(c.cart, { kind = "product", id = w.id, qty = got })
			else
				complain(s, c, "Someone took the last one!")
			end
		end
		task.wait(0.5)
	end
	if #c.cart > 0 then
		-- line up at the register
		table.insert(s.queue, c)
		c.queueIndex = #s.queue
		local patience = 70 * ((s.data.upgrades.music or 0) > 0 and 1.5 or 1)
		local waited = 0
		local lastIndex = -1
		while not c.paid and waited < patience and c.rig.Parent do
			if c.queueIndex ~= lastIndex then
				lastIndex = c.queueIndex
				local spot = b.queue[math.min(c.queueIndex, #b.queue)]
				Npc.walk(c.rig, spot.Position, 10)
				Npc.face(c.rig, b.register.Position)
				c.atRegister = c.queueIndex == 1
			end
			task.wait(0.4)
			waited += 0.4
			if waited > patience * 0.6 and not c.grumbled then
				c.grumbled = true
				Npc.say(c.rig, "Is anyone working here?", Color3.fromRGB(170, 90, 20))
			end
		end
		if not c.paid then
			-- gave up: put the fish/items back and leave
			local i = table.find(s.queue, c)
			if i then
				table.remove(s.queue, i)
				for k, q in s.queue do
					q.queueIndex = k
				end
			end
			for _, it in c.cart do
				if it.kind == "fish" then
					for _, ti in s.tankOrder do
						local t = s.data.tanks[ti]
						for _ = 1, it.qty do
							table.insert(t.fish, { id = it.id, h = 40 })
						end
						Stores.refreshTank(s, ti)
						break
					end
				else
					Stores.stock(s, it.id, it.qty)
				end
			end
			complain(s, c, "I waited forever! I'm leaving.")
		else
			Npc.say(c.rig, c.happy and "Thanks, see you again!" or "Bye.")
			-- a little shopping bag in hand
			local hand = c.rig:FindFirstChild("RightHand")
			if hand then
				local bag = Instance.new("Part")
				bag.Size = Vector3.new(1.1, 1.2, 0.5)
				bag.Color = Color3.fromRGB(30, 130, 160)
				bag.Material = Enum.Material.Fabric
				bag.CanCollide = false
				bag.Massless = true
				bag.CFrame = hand.CFrame * CFrame.new(0, -0.8, 0)
				local wld = Instance.new("WeldConstraint")
				wld.Part0 = hand
				wld.Part1 = bag
				wld.Parent = bag
				bag.Parent = c.rig
			end
		end
	end
	Npc.walk(c.rig, b.doorIn.Position)
	Npc.walk(c.rig, b.doorOut.Position)
	Npc.walk(c.rig, b.street[math.random(2)].Position, 14)
end

function Customers.spawn(s)
	local c = { wants = makeWants(s), cart = {}, happy = true, paid = false }
	table.insert(s.customers, c)
	task.spawn(function()
		local ok, err = pcall(run, s, c)
		if not ok then
			warn("Fish Store customer error: " .. tostring(err))
		end
		local i = table.find(s.queue, c)
		if i then
			table.remove(s.queue, i)
		end
		local j = table.find(s.customers, c)
		if j then
			table.remove(s.customers, j)
		end
		if c.rig then
			c.rig:Destroy()
		end
	end)
end

-- seconds between customers: busier with better reputation, more tanks and advertising
function Customers.interval(s): number
	local ads = s.data.upgrades.ads or 0
	local base = 22 - s.data.rep * 0.1 - ads * 3 - (Stores.tankCount(s) - 1) * 1.2
	if s.passes.vip then
		base *= 0.75
	end
	return math.clamp(base, 4, 30)
end

-- doors slide open when someone is near
function Customers.doors(s)
	local near = false
	local doorPos = s.b.doorOut.Position
	local function close(p: Vector3)
		return (Vector3.new(p.X, 0, p.Z) - Vector3.new(doorPos.X, 0, doorPos.Z)).Magnitude < 13
	end
	for _, c in s.customers do
		local r = c.rig and c.rig:FindFirstChild("HumanoidRootPart")
		if r and close(r.Position) then
			near = true
		end
	end
	for _, plr in game:GetService("Players"):GetPlayers() do
		local r = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		if r and close(r.Position) then
			near = true
		end
	end
	for _, d in s.b.doors do
		local side = d:GetAttribute("Side")
		local want = near and side * 9.5 or side * 3.5
		local cur = d:GetAttribute("X") or d:GetAttribute("ClosedX")
		local nx = cur + math.clamp(want - cur, -0.9, 0.9)
		if nx ~= cur then
			d:SetAttribute("X", nx)
			d.CFrame = s.b.L(nx, 5, 24.5)
			d.CanCollide = math.abs(nx - side * 3.5) < 1
		end
	end
end

return Customers
