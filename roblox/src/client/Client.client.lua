--!nonstrict
-- Fish Store Tycoon - client: HUD, order computer, nightly report, notifications, and the fish
-- swimming around in every tank (animated locally so it's smooth and costs no network).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local MarketplaceService = game:GetService("MarketplaceService")

local Config = require(ReplicatedStorage:WaitForChild("FishStore"):WaitForChild("Config"))
local FishModel = require(ReplicatedStorage.FishStore:WaitForChild("FishModel"))
local remotes = ReplicatedStorage:WaitForChild("FishStoreRemotes")

local player = Players.LocalPlayer
local state = { money = 0, xp = 0, level = 1, rep = 50, day = 1, open = true, clock = 8, storage = {}, upgrades = {}, staff = {}, tanks = 1 }

-- ------------------------------------------------------------------ UI helpers
local THEME = {
	bg = Color3.fromRGB(16, 28, 40), panel = Color3.fromRGB(24, 42, 58), accent = Color3.fromRGB(40, 170, 210),
	text = Color3.fromRGB(235, 245, 250), dim = Color3.fromRGB(150, 175, 190), good = Color3.fromRGB(90, 220, 130),
	bad = Color3.fromRGB(240, 100, 90), money = Color3.fromRGB(120, 230, 120), gold = Color3.fromRGB(255, 205, 80),
}

local gui = Instance.new("ScreenGui")
gui.Name = "FishStoreUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local function new(class: string, props, parent: Instance?)
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	if parent then
		o.Parent = parent
	end
	return o
end
local function corner(o, r)
	new("UICorner", { CornerRadius = UDim.new(0, r or 10) }, o)
end
local function text(parent, props)
	local t = new("TextLabel", { BackgroundTransparency = 1, TextColor3 = THEME.text, Font = Enum.Font.GothamMedium, TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left }, parent)
	for k, v in props do
		(t :: any)[k] = v
	end
	return t
end
local function button(parent, label: string, color: Color3?, onClick)
	local b = new("TextButton", { BackgroundColor3 = color or THEME.accent, TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold,
		TextSize = 15, Text = label, AutoButtonColor = true }, parent)
	corner(b, 8)
	b.MouseButton1Click:Connect(onClick)
	return b
end
local function money(n: number): string
	local neg = n < 0
	n = math.abs(n)
	local s = string.format("%.2f", n)
	local int, frac = s:match("(%d+)%.(%d+)")
	int = int:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return (neg and "-$" or "$") .. int .. "." .. frac
end

-- ------------------------------------------------------------------ HUD
local hud = new("Frame", { Size = UDim2.fromOffset(300, 96), Position = UDim2.fromOffset(12, 12), BackgroundColor3 = THEME.bg,
	BackgroundTransparency = 0.15 }, gui)
corner(hud, 12)
new("UIStroke", { Color = THEME.accent, Thickness = 1.5, Transparency = 0.3 }, hud)
local moneyLbl = text(hud, { Size = UDim2.new(1, -20, 0, 32), Position = UDim2.fromOffset(12, 6), Font = Enum.Font.GothamBlack, TextSize = 26,
	TextColor3 = THEME.money, Text = "$0.00" })
local timeLbl = text(hud, { Size = UDim2.new(1, -20, 0, 20), Position = UDim2.fromOffset(12, 38), TextSize = 15, Text = "Day 1" })
local lvlBack = new("Frame", { Size = UDim2.new(1, -24, 0, 18), Position = UDim2.fromOffset(12, 66), BackgroundColor3 = THEME.panel }, hud)
corner(lvlBack, 6)
local lvlFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = THEME.gold }, lvlBack)
corner(lvlFill, 6)
local lvlLbl = text(lvlBack, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 12,
	Font = Enum.Font.GothamBold, Text = "Level 1" })

local shopBtn = new("TextButton", { Size = UDim2.fromOffset(110, 36), Position = UDim2.fromOffset(12, 116),
	BackgroundColor3 = Color3.fromRGB(0, 170, 90), TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBlack, TextSize = 16,
	Text = "SHOP" }, gui)
corner(shopBtn, 10)

local carryLbl = new("TextButton", { Size = UDim2.fromOffset(340, 40), Position = UDim2.new(0.5, -170, 1, -150), BackgroundColor3 = THEME.bg,
	BackgroundTransparency = 0.15, TextColor3 = THEME.text, Font = Enum.Font.GothamBold, TextSize = 16, Visible = false, Text = "" }, gui)
corner(carryLbl, 10)
carryLbl.MouseButton1Click:Connect(function()
	remotes.Drop:FireServer()
end)

local helpLbl = text(gui, { Size = UDim2.fromOffset(420, 60), Position = UDim2.new(1, -432, 0, 12), TextXAlignment = Enum.TextXAlignment.Right,
	TextYAlignment = Enum.TextYAlignment.Top, TextSize = 14, TextColor3 = THEME.dim, TextWrapped = true,
	Text = "Order stock at the ORDER computer. Carry boxes to shelves and tanks.\nE: interact / use box   Q: feed fish   F (hold): clean tank   R: care   G: drop box" })
helpLbl.TextStrokeTransparency = 0.6

local function fmtClock(h: number): string
	local hh = math.floor(h)
	local mm = math.floor((h - hh) * 60 / 10) * 10
	local ap = hh >= 12 and "PM" or "AM"
	local h12 = hh % 12
	if h12 == 0 then
		h12 = 12
	end
	return string.format("%d:%02d %s", h12, mm, ap)
end

local function refreshHud()
	moneyLbl.Text = money(state.money)
	timeLbl.Text = string.format("Day %d   %s   %s   Rep %d%%", state.day, fmtClock(state.clock), state.open and "OPEN" or "CLOSED", state.rep)
	local lv = state.level
	local a, b = Config.xpForLevel(lv), Config.xpForLevel(lv + 1)
	lvlFill.Size = UDim2.fromScale(math.clamp((state.xp - a) / math.max(b - a, 1), 0, 1), 1)
	lvlLbl.Text = string.format("Level %d   (%s / %s XP)", lv, math.floor(state.xp), b)
	if state.carrying then
		carryLbl.Visible = true
		carryLbl.Text = "Carrying: " .. state.carrying .. "   [G] Drop"
	else
		carryLbl.Visible = false
	end
end

-- ------------------------------------------------------------------ notifications
local toastBox = new("Frame", { Size = UDim2.fromOffset(520, 300), Position = UDim2.new(0.5, -260, 1, -470), BackgroundTransparency = 1 }, gui)
new("UIListLayout", { VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center }, toastBox)
local function toast(msg: string, kind: string?)
	local col = kind == "good" and THEME.good or (kind == "bad" and THEME.bad or (kind == "money" and THEME.money or THEME.text))
	local f = new("Frame", { Size = UDim2.fromOffset(500, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = THEME.bg,
		BackgroundTransparency = 0.12 }, toastBox)
	corner(f, 8)
	new("UIStroke", { Color = col, Transparency = 0.4 }, f)
	new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, f)
	text(f, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, TextColor3 = col, Text = msg,
		TextXAlignment = Enum.TextXAlignment.Center })
	task.delay(5, function()
		if f.Parent then
			f:Destroy()
		end
	end)
	local kids = 0
	for _, k in toastBox:GetChildren() do
		if k:IsA("Frame") then
			kids += 1
		end
	end
	if kids > 5 then
		for _, k in toastBox:GetChildren() do
			if k:IsA("Frame") then
				k:Destroy()
				break
			end
		end
	end
end
remotes.Notify.OnClientEvent:Connect(function(msg, kind)
	if kind ~= "money" then
		toast(msg, kind)
	end
end)

-- "+$12.50" floating up from the register
remotes.Cash.OnClientEvent:Connect(function(amount: number, pos: Vector3)
	local a = Instance.new("Part")
	a.Anchored = true
	a.CanCollide = false
	a.CanQuery = false
	a.Transparency = 1
	a.Size = Vector3.new(0.2, 0.2, 0.2)
	a.Position = pos + Vector3.new(0, 2, 0)
	a.Parent = workspace
	local bb = new("BillboardGui", { Size = UDim2.fromOffset(160, 40), AlwaysOnTop = true }, a)
	local l = new("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextScaled = true,
		TextColor3 = THEME.money, TextStrokeTransparency = 0.3, Text = "+" .. money(amount) }, bb)
	TweenService:Create(a, TweenInfo.new(1.6), { Position = a.Position + Vector3.new(0, 4, 0) }):Play()
	TweenService:Create(l, TweenInfo.new(1.6), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	game:GetService("Debris"):AddItem(a, 1.7)
end)

-- ------------------------------------------------------------------ order computer
local comp = new("Frame", { Size = UDim2.fromScale(0.7, 0.75), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	BackgroundColor3 = THEME.bg,
	Visible = false }, gui)
new("UISizeConstraint", { MaxSize = Vector2.new(980, 720), MinSize = Vector2.new(320, 240) }, comp)
corner(comp, 14)
new("UIStroke", { Color = THEME.accent, Thickness = 2 }, comp)
-- build number, so screenshots show which version is running
text(comp, { Size = UDim2.fromOffset(120, 16), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -10, 1, -2),
	TextXAlignment = Enum.TextXAlignment.Right, TextSize = 11, TextColor3 = THEME.dim, Text = "build 12" })
text(comp, { Size = UDim2.new(1, -140, 0, 44), Position = UDim2.fromOffset(18, 8), Font = Enum.Font.GothamBlack, TextSize = 24,
	TextColor3 = THEME.accent, Text = "AquaSupply - Store Computer" })
local compMoney = text(comp, { Size = UDim2.new(0, 220, 0, 44), Position = UDim2.new(1, -330, 0, 8), Font = Enum.Font.GothamBold,
	TextSize = 18, TextColor3 = THEME.money, TextXAlignment = Enum.TextXAlignment.Right })
local closeBtn = button(comp, "Close", THEME.bad, function()
	comp.Visible = false
end)
closeBtn.Size = UDim2.fromOffset(90, 34)
closeBtn.Position = UDim2.new(1, -102, 0, 12)

local tabsBar = new("Frame", { Size = UDim2.new(1, -36, 0, 36), Position = UDim2.fromOffset(18, 56), BackgroundTransparency = 1 }, comp)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8) }, tabsBar)
local subBar = new("Frame", { Size = UDim2.new(1, -36, 0, 30), Position = UDim2.fromOffset(18, 98), BackgroundTransparency = 1 }, comp)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }, subBar)
local list = new("ScrollingFrame", { Size = UDim2.new(1, -36, 1, -150), Position = UDim2.fromOffset(18, 136), BackgroundColor3 = THEME.panel,
	BorderSizePixel = 0, ScrollBarThickness = 8, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new() }, comp)
corner(list, 10)
new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)
new("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 14), PaddingBottom = UDim.new(0, 8) }, list)

local tab, sub = "Fish", "Food"
local priceCache = {}
local renderList

local function row(order: number, title: string, desc: string, swatch: Color3?)
	local r = new("Frame", { Size = UDim2.new(1, 0, 0, 58), BackgroundColor3 = THEME.bg, LayoutOrder = order }, list)
	corner(r, 8)
	local x = 12
	if swatch then
		local sw = new("Frame", { Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(12, 12), BackgroundColor3 = swatch }, r)
		corner(sw, 17)
		x = 56
	end
	text(r, { Size = UDim2.new(0.5, -x, 0, 24), Position = UDim2.fromOffset(x, 6), Font = Enum.Font.GothamBold, TextSize = 17, Text = title })
	text(r, { Size = UDim2.new(0.55, -x, 0, 22), Position = UDim2.fromOffset(x, 30), TextSize = 13, TextColor3 = THEME.dim, Text = desc,
		TextTruncate = Enum.TextTruncate.AtEnd })
	return r
end

local function actionButtons(r: Frame, items)
	local holder = new("Frame", { Size = UDim2.new(0.42, 0, 1, -16), Position = UDim2.new(0.58, -8, 0, 8), BackgroundTransparency = 1 }, r)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right,
		Padding = UDim.new(0, 6) }, holder)
	for _, it in items do
		local b = button(holder, it[1], it[3] and Color3.fromRGB(70, 80, 90) or it[4] or THEME.accent, function()
			if not it[3] then
				it[2]()
			end
		end)
		b.Size = UDim2.new(0, it[5] or 130, 1, 0)
		b.AutoButtonColor = not it[3]
	end
end

local function call(fn: RemoteFunction, ...)
	local ok, res, msg = pcall(fn.InvokeServer, fn, ...)
	if not ok then
		toast("Couldn't reach the server", "bad")
	elseif not res then
		toast(msg or "Couldn't do that", "bad")
	end
	task.wait(0.15)
	renderList()
end

renderList = function()
	for _, c in list:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	for _, c in subBar:GetChildren() do
		if c:IsA("TextButton") then
			c:Destroy()
		end
	end
	compMoney.Text = money(state.money) .. "   Lv " .. state.level
	local lv = state.level
	if tab == "Fish" then
		for i, f in Config.FISH do
			local per = f.batch
			local cost = f.cost * per
			local locked = lv < f.level
			local r = row(i, f.name, string.format("Bag of %d  -  sells for %s each%s", per, money(f.price),
				f.school and "  -  schooling" or ""), f.c1)
			actionButtons(r, {
				{ locked and ("Need level " .. f.level) or ("Buy " .. money(cost)), function()
					call(remotes.Order, f.id, 1)
				end, locked or state.money < cost, nil, 150 },
				{ "x5", function()
					call(remotes.Order, f.id, 5)
				end, locked or state.money < cost * 5, nil, 56 },
			})
		end
	elseif tab == "Supplies" then
		for _, cat in Config.CATEGORIES do
			local b = button(subBar, cat, cat == sub and THEME.gold or THEME.panel, function()
				sub = cat
				renderList()
			end)
			b.Size = UDim2.fromOffset(92, 30)
			b.TextSize = 13
			b.TextColor3 = cat == sub and Color3.new(0.1, 0.1, 0.1) or THEME.text
		end
		local i = 0
		for _, p in Config.PRODUCTS do
			if p.cat == sub then
				i += 1
				local cost = p.cost * p.box
				local locked = lv < p.level
				local have = state.storage[p.id] or 0
				local r = row(i, p.name, string.format("Box of %d  -  sells for %s each%s", p.box, money(p.price),
					have > 0 and ("  -  %d in storage"):format(have) or ""), p.color)
				actionButtons(r, {
					{ locked and ("Need level " .. p.level) or ("Buy " .. money(cost)), function()
						call(remotes.Order, p.id, 1)
					end, locked or state.money < cost, nil, 150 },
					{ "x5", function()
						call(remotes.Order, p.id, 5)
					end, locked or state.money < cost * 5, nil, 56 },
				})
			end
		end
	elseif tab == "Upgrades" then
		for i, u in Config.UPGRADES do
			local have = state.upgrades[u.id] or 0
			local maxed = have >= #u.costs
			local cost = maxed and 0 or u.costs[have + 1]
			local need = maxed and 0 or u.levels[have + 1]
			local r = row(i, u.name .. (#u.costs > 1 and string.format("  (%d/%d)", have, #u.costs) or ""), u.desc)
			local label = maxed and "Owned" or (lv < need and ("Need level " .. need) or ("Buy " .. money(cost)))
			actionButtons(r, { { label, function()
				call(remotes.BuyUpgrade, u.id)
			end, maxed or lv < need or state.money < cost, maxed and THEME.good or nil, 170 } })
		end
	elseif tab == "Shop" then
		local i = 0
		local any = false
		local function robux(id: number, info): string
			local key = info .. id
			if priceCache[key] == nil then
				priceCache[key] = false
				task.spawn(function()
					local kind = info == "pass" and Enum.InfoType.GamePass or Enum.InfoType.Product
					local ms = MarketplaceService :: any
					-- newer engines call it GetProductInfoAsync; reading a missing member errors, so try each in pcall
					local ok, res = pcall(function()
						return ms:GetProductInfoAsync(id, kind)
					end)
					if not ok then
						ok, res = pcall(function()
							return ms:GetProductInfo(id, kind)
						end)
					end
					if ok and res and res.PriceInRobux then
						priceCache[key] = res.PriceInRobux
						if comp.Visible and tab == "Shop" then
							renderList()
						end
					end
				end)
			end
			local v = priceCache[key]
			return v and ("R$ " .. v) or "Buy"
		end
		for _, gp in Config.GAME_PASSES do
			if gp.id ~= 0 then
				any = true
				i += 1
				local owned = state.passes and state.passes[gp.key]
				local r = row(i, gp.name .. "  (Game Pass)", gp.desc, THEME.gold)
				actionButtons(r, { { owned and "Owned" or robux(gp.id, "pass"), function()
					MarketplaceService:PromptGamePassPurchase(player, gp.id)
				end, owned, owned and THEME.good or Color3.fromRGB(0, 170, 90), 150 } })
			end
		end
		for _, dp in Config.DEV_PRODUCTS do
			if dp.id ~= 0 then
				any = true
				i += 1
				local r = row(i, dp.name, dp.desc, THEME.money)
				actionButtons(r, { { robux(dp.id, "product"), function()
					MarketplaceService:PromptProductPurchase(player, dp.id)
				end, false, Color3.fromRGB(0, 170, 90), 150 } })
			end
		end
		i += 1
		local perks = {}
		if state.premium then
			table.insert(perks, string.format("Premium bonus: +%d%% on every sale", Config.PREMIUM_BONUS * 100))
		else
			table.insert(perks, string.format("Roblox Premium members earn +%d%% on every sale", Config.PREMIUM_BONUS * 100))
		end
		table.insert(perks, "Daily reward streak: day " .. (state.streak or 0) .. " of " .. #Config.DAILY_REWARD)
		row(i, "Perks", table.concat(perks, "   -   "))
		if not any then
			i += 1
			row(i, "Shop coming soon", "(Developer: add your Game Pass / Developer Product ids in Config.lua)")
		end
	elseif tab == "Staff" then
		for i, st in Config.STAFF do
			local hired = state.staff[st.id]
			local r = row(i, st.name, st.desc .. "  Wage " .. money(st.wage) .. "/day")
			if hired then
				actionButtons(r, { { "Fire", function()
					call(remotes.Hire, st.id, false)
				end, false, THEME.bad, 120 } })
			else
				actionButtons(r, { { lv < st.level and ("Need level " .. st.level) or "Hire", function()
					call(remotes.Hire, st.id, true)
				end, lv < st.level, THEME.good, 150 } })
			end
		end
	end
end

for _, name in { "Fish", "Supplies", "Upgrades", "Staff", "Shop" } do
	local b
	b = button(tabsBar, name, THEME.panel, function()
		tab = name
		for _, o in tabsBar:GetChildren() do
			if o:IsA("TextButton") then
				o.BackgroundColor3 = o.Text == tab and THEME.accent or THEME.panel
			end
		end
		renderList()
	end)
	b.Size = UDim2.fromOffset(120, 36)
	b.BackgroundColor3 = name == tab and THEME.accent or THEME.panel
end

local function selectTab(name: string)
	tab = name
	for _, o in tabsBar:GetChildren() do
		if o:IsA("TextButton") then
			o.BackgroundColor3 = o.Text == tab and THEME.accent or THEME.panel
		end
	end
	comp.Visible = true
	renderList()
end
shopBtn.MouseButton1Click:Connect(function()
	selectTab("Shop")
end)

remotes.OpenComputer.OnClientEvent:Connect(function()
	comp.Visible = true
	renderList()
end)

-- ------------------------------------------------------------------ night report
local report = new("Frame", { Size = UDim2.fromOffset(460, 0), AutomaticSize = Enum.AutomaticSize.Y, Position = UDim2.new(0.5, -230, 0.15, 0),
	BackgroundColor3 = THEME.bg, Visible = false }, gui)
corner(report, 14)
new("UIStroke", { Color = THEME.gold, Thickness = 2 }, report)
new("UIPadding", { PaddingTop = UDim.new(0, 14), PaddingBottom = UDim.new(0, 14), PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18) }, report)
new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, report)

remotes.Report.OnClientEvent:Connect(function(r)
	for _, c in report:GetChildren() do
		if c:IsA("TextLabel") or c:IsA("TextButton") or c:IsA("Frame") then
			c:Destroy()
		end
	end
	local n = 0
	local function line(l: string, rgt: string?, col: Color3?, big: boolean?)
		n += 1
		local f = new("Frame", { Size = UDim2.new(1, 0, 0, big and 32 or 22), BackgroundTransparency = 1, LayoutOrder = n }, report)
		text(f, { Size = UDim2.fromScale(1, 1), Text = l, TextColor3 = col or THEME.text, TextSize = big and 22 or 16,
			Font = big and Enum.Font.GothamBlack or Enum.Font.GothamMedium })
		if rgt then
			text(f, { Size = UDim2.fromScale(1, 1), Text = rgt, TextColor3 = col or THEME.text, TextSize = big and 22 or 16,
				TextXAlignment = Enum.TextXAlignment.Right, Font = Enum.Font.GothamBold })
		end
	end
	line("End of Day " .. r.day, nil, THEME.gold, true)
	line("Customers served", tostring(r.customers))
	line("Fish sold", tostring(r.fish))
	line("Supplies sold", tostring(r.items))
	line("Happy customers", tostring(r.happy), THEME.good)
	line("Complaints", tostring(r.complaints), r.complaints > 0 and THEME.bad or THEME.dim)
	line("Sales", money(r.sales), THEME.money)
	line("Stock ordered", "-" .. money(r.spent), THEME.dim)
	for _, b in r.bills do
		line(b[1], "-" .. money(b[2]), THEME.bad)
	end
	for _, w in r.wages do
		line(w[1], "-" .. money(w[2]), THEME.bad)
	end
	line("Profit today", money(r.profit), r.profit >= 0 and THEME.good or THEME.bad, true)
	line("Reputation", string.format("%d%%", r.rep))
	line("Cash", money(r.money), THEME.money)
	n += 1
	local b = button(report, "Good night!", THEME.accent, function()
		report.Visible = false
	end)
	b.Size = UDim2.new(1, 0, 0, 38)
	b.LayoutOrder = n
	report.Visible = true
end)

-- ------------------------------------------------------------------ state + keys
remotes.State.OnClientEvent:Connect(function(st)
	state = st
	refreshHud()
	if comp.Visible then
		compMoney.Text = money(state.money) .. "   Lv " .. state.level
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.G then
		remotes.Drop:FireServer()
	elseif input.KeyCode == Enum.KeyCode.M then
		comp.Visible = false
		report.Visible = false
	end
end)

-- ------------------------------------------------------------------ swimming fish
local tanks = {} -- model -> { fish = { ... }, area = BasePart }

local function parseFish(s: string?)
	local out = {}
	if not s or s == "" then
		return out
	end
	for entry in s:gmatch("[^;]+") do
		local id, sick, dead, fry = entry:match("([^:]+):(%d):(%d):(%d)")
		if id then
			table.insert(out, { id = id, sick = sick == "1", dead = dead == "1", fry = fry == "1" })
		end
	end
	return out
end

local function randomPoint(area: BasePart, def)
	local sz = area.Size
	local y
	if def.bottom then
		y = -sz.Y / 2 + def.size * 0.3
	else
		y = (math.random() - 0.5) * sz.Y * 0.8
	end
	return area.CFrame * Vector3.new((math.random() - 0.5) * (sz.X - 0.8), y, (math.random() - 0.5) * (sz.Z - 0.6))
end

local function syncTank(model: Model)
	local rec = tanks[model]
	if not rec then
		return
	end
	local want = parseFish(model:GetAttribute("Fish"))
	local keep = {}
	-- reuse visuals that still match (same species, same fry state)
	local pool = rec.fish
	rec.fish = {}
	for _, w in want do
		local found = nil
		for i, f in pool do
			if f.id == w.id and f.fry == w.fry and f.low == rec.low then
				found = table.remove(pool, i)
				break
			end
		end
		if not found then
			local def = Config.FishById[w.id]
			if def then
				local m, pieces = FishModel.build(def, w.fry and 0.4 or 1, rec.low)
				m.Parent = rec.folder
				local old = rec.keepPos and table.remove(rec.keepPos)
				local p = old or randomPoint(rec.area, def)
				found = { id = w.id, fry = w.fry, low = rec.low, def = def, model = m, pieces = pieces, pos = p, target = randomPoint(rec.area, def),
					dir = Vector3.new(1, 0, 0), speed = 1.2 + math.random(), phase = math.random() * 10, wait = 0 }
			end
		end
		if found then
			found.sick = w.sick
			found.dead = w.dead
			table.insert(rec.fish, found)
			keep[found] = true
		end
	end
	for _, f in pool do
		f.model:Destroy()
	end
end

local function addTank(model: Instance)
	if not model:IsA("Model") or tanks[model] then
		return
	end
	local area = model:WaitForChild("SwimArea", 10)
	if not area then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "LocalFish"
	folder.Parent = model
	tanks[model] = { area = area, fish = {}, folder = folder, fedUntil = 0, low = true, lod = 0, skip = 0 }
	syncTank(model)
	model:GetAttributeChangedSignal("Fish"):Connect(function()
		syncTank(model)
	end)
	model:GetAttributeChangedSignal("FedAt"):Connect(function()
		local rec = tanks[model]
		if rec then
			rec.fedUntil = os.clock() + 6
			-- sprinkle of food flakes on the surface
			for _ = 1, 14 do
				local fl = new("Part", { Size = Vector3.new(0.12, 0.03, 0.12), Color = Color3.fromRGB(220, 150, 60), Anchored = true,
					CanCollide = false, CanQuery = false, Material = Enum.Material.SmoothPlastic }, workspace)
				local a = rec.area
				fl.CFrame = a.CFrame * CFrame.new((math.random() - 0.5) * 3, a.Size.Y / 2 + 0.2, (math.random() - 0.5) * 2)
				TweenService:Create(fl, TweenInfo.new(5, Enum.EasingStyle.Linear), { CFrame = fl.CFrame * CFrame.new(0, -a.Size.Y * 0.9, 0),
					Transparency = 1 }):Play()
				game:GetService("Debris"):AddItem(fl, 5.1)
			end
		end
	end)
end

local function removeTank(model: Instance)
	local rec = tanks[model]
	if rec then
		rec.folder:Destroy()
		tanks[model] = nil
	end
end

CollectionService:GetInstanceAddedSignal("FishTank"):Connect(addTank)
CollectionService:GetInstanceRemovedSignal("FishTank"):Connect(removeTank)
for _, m in CollectionService:GetTagged("FishTank") do
	task.spawn(addTank, m)
end

-- Sponge-filter bubbles: little clear balls streaming up the uplift tube and spilling out at the
-- surface. Built only for filters near the camera.
local bubblers = {}
local function addBubbler(src: Instance)
	if src:IsA("BasePart") and not bubblers[src] then
		bubblers[src] = { src = src, balls = nil }
	end
end
local function removeBubbler(src: Instance)
	local b = bubblers[src]
	if b then
		if b.balls then
			for _, ball in b.balls do
				ball.part:Destroy()
			end
		end
		bubblers[src] = nil
	end
end
CollectionService:GetInstanceAddedSignal("Bubbler"):Connect(addBubbler)
CollectionService:GetInstanceRemovedSignal("Bubbler"):Connect(removeBubbler)
for _, b in CollectionService:GetTagged("Bubbler") do
	addBubbler(b)
end
local bubbleFolder = Instance.new("Folder")
bubbleFolder.Name = "LocalBubbles"
bubbleFolder.Parent = workspace
local function updateBubbles(dt: number, camPos: Vector3, maxDist: number, parts, cfs)
	for src, b in bubblers do
		if not src.Parent then
			continue
		end
		local near = (src.Position - camPos).Magnitude < maxDist
		if not near then
			if b.balls then
				for _, ball in b.balls do
					ball.part:Destroy()
				end
				b.balls = nil
			end
			continue
		end
		local rise = src:GetAttribute("Rise") or 2
		local out = src:GetAttribute("Out") or -1
		if not b.balls then
			b.balls = {}
			for k = 1, 10 do
				local sz = 0.06 + math.random() * 0.06
				local part = Instance.new("Part")
				part.Shape = Enum.PartType.Ball
				part.Size = Vector3.new(sz, sz, sz)
				part.Color = Color3.fromRGB(235, 248, 255)
				part.Material = Enum.Material.SmoothPlastic
				part.Reflectance = 0.35
				part.Transparency = 0.3
				part.Anchored = true
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
				part.CastShadow = false
				part.Parent = bubbleFolder
				table.insert(b.balls, { part = part, p = (k - 1) / 10 * 1.3, w = math.random() * 6, sp = 2.2 + math.random() * 0.8 })
			end
		end
		for _, ball in b.balls do
			ball.p += dt * ball.sp / rise
			if ball.p > 1.3 then
				ball.p -= 1.3
			end
			local x, y
			if ball.p <= 1 then
				-- inside the tube: rise with a little wobble
				x = math.sin(ball.w + ball.p * 20) * 0.03
				y = ball.p * rise
			else
				-- out of the outlet, drifting along the surface
				local q = ball.p - 1
				x = out * (0.15 + q * 1.6) + math.sin(ball.w + q * 15) * 0.05
				y = rise + q * 0.15
			end
			table.insert(parts, ball.part)
			table.insert(cfs, src.CFrame * CFrame.new(x, y, math.cos(ball.w + ball.p * 17) * 0.03))
		end
	end
end

local camera = workspace.CurrentCamera
-- Level of detail, so phones keep a good frame rate: tanks near the camera get full fish, tanks
-- further off get simple 3-part fish moved every other frame, and distant tanks aren't animated.
local onPhone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local NEAR = onPhone and 28 or 45
local FAR = onPhone and 90 or 160
local function setDetail(model: Model, rec, low: boolean)
	if rec.low == low then
		return
	end
	rec.low = low
	rec.keepPos = {}
	for _, f in rec.fish do
		table.insert(rec.keepPos, f.pos)
		f.model:Destroy()
	end
	rec.fish = {}
	syncTank(model)
	rec.keepPos = nil
end
RunService.RenderStepped:Connect(function(frameDt)
	frameDt = math.min(frameDt, 0.1)
	local now = os.clock()
	local camPos = camera.CFrame.Position
	local parts, cfs = {}, {}
	for model, rec in tanks do
		local area = rec.area
		if not area.Parent then
			continue
		end
		local dist = (area.Position - camPos).Magnitude
		if now > rec.lod then
			rec.lod = now + 0.5 + math.random() * 0.3
			setDetail(model, rec, dist > NEAR + (rec.low and -3 or 3))
		end
		-- distant tanks: too small to see, don't animate
		if dist > FAR then
			continue
		end
		local dt = frameDt
		if rec.low then
			rec.skip += frameDt
			rec.flip = not rec.flip
			if rec.flip then
				continue
			end
			dt = math.min(rec.skip, 0.2)
			rec.skip = 0
		end
		local feeding = now < rec.fedUntil
		local top = area.CFrame * Vector3.new(0, area.Size.Y / 2 - 0.3, 0)
		for _, f in rec.fish do
			if f.dead then
				-- belly-up at the surface, drifting slowly
				local p = Vector3.new(f.pos.X, top.Y + 0.1, f.pos.Z)
				f.pos = f.pos:Lerp(p, dt)
				FishModel.pose(f.model, f.pieces, CFrame.lookAt(f.pos, f.pos + f.dir) * CFrame.Angles(0, 0, math.pi), 0, parts, cfs)
				continue
			end
			local def = f.def
			local speed = f.speed * (f.sick and 0.35 or 1) * (f.fry and 0.8 or 1) * (def.size > 1.2 and 0.7 or 1)
			local target = f.target
			if feeding and not def.bottom then
				-- crowd the surface where the flakes land (in the tank's own space, so never outside it)
				local hx = area.Size.X / 2 - 0.4 - def.size * 0.5
				local hz = area.Size.Z / 2 - 0.3 - def.size * 0.3
				target = area.CFrame * Vector3.new(math.clamp(math.sin(f.phase * 0.3) * 1.5, -hx, hx), area.Size.Y / 2 - 0.3 - def.size * 0.2,
					math.clamp(math.cos(f.phase * 0.3) * 0.8, -hz, hz))
				speed *= 1.8
			end
			local to = target - f.pos
			if to.Magnitude < 0.25 then
				if f.wait <= 0 then
					f.wait = def.bottom and (1 + math.random() * 3) or math.random() * 1.2
				end
				f.wait -= dt
				if f.wait <= 0 then
					f.target = randomPoint(area, def)
				end
			else
				local want = to.Unit
				f.dir = f.dir:Lerp(want, math.clamp(dt * 3, 0, 1))
				if f.dir.Magnitude < 0.01 then
					f.dir = want
				end
				f.dir = f.dir.Unit
				f.pos += f.dir * math.min(speed * dt, to.Magnitude)
			end
			-- never leave the tank: keep the fish inside the swim area (allowing for its size)
			do
				local lp = area.CFrame:PointToObjectSpace(f.pos)
				local m = def.size * 0.45
				local hs = area.Size / 2
				local cx = math.clamp(lp.X, -hs.X + m, hs.X - m)
				local cy = math.clamp(lp.Y, -hs.Y + def.size * 0.15, hs.Y - def.size * 0.15)
				local cz = math.clamp(lp.Z, -hs.Z + m * 0.6, hs.Z - m * 0.6)
				if cx ~= lp.X or cy ~= lp.Y or cz ~= lp.Z then
					f.pos = area.CFrame * Vector3.new(cx, cy, cz)
				end
			end
			f.phase += dt * (6 + speed * 4)
			local flat = Vector3.new(f.dir.X, math.clamp(f.dir.Y, -0.5, 0.5), f.dir.Z)
			if flat.Magnitude < 0.01 then
				flat = Vector3.new(1, 0, 0)
			end
			local cf = CFrame.lookAt(f.pos, f.pos + flat)
			if f.sick then
				cf *= CFrame.Angles(0, 0, 0.5) -- sick fish list to one side
			end
			FishModel.pose(f.model, f.pieces, cf, math.sin(f.phase) * 0.35, parts, cfs)
		end
	end
	updateBubbles(frameDt, camPos, NEAR * 1.6, parts, cfs)
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)

-- Small screens (phones): shrink the whole UI so it fits, keep the computer window big, and hide
-- the keyboard hints (phones use the on-screen prompt buttons instead).
do
	-- everything goes in one centred frame that is 1/scale the size of the screen, then shrunk by
	-- the UIScale, so it fills the screen exactly and edge-anchored items stay at the edges
	local root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	for _, c in gui:GetChildren() do
		c.Parent = root
	end
	root.Parent = gui
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = root
	local function fit()
		local v = camera.ViewportSize
		local sc = math.clamp(math.min(v.X / 1150, v.Y / 720), 0.5, 1)
		uiScale.Scale = sc
		root.Size = UDim2.fromScale(1 / sc, 1 / sc)
		-- the computer window takes more of a small screen
		local w, h = math.min(0.98, 0.7 / sc), math.min(0.96, 0.75 / sc)
		comp.Size = UDim2.fromScale(w, h)
	end
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	fit()
	if onPhone then
		helpLbl.Visible = false
	end
end

-- Chat: keep it in the bottom-left corner, away from the money panel, and hide it while the store
-- computer or the night report is open so it never covers them.
do
	local TextChatService = game:GetService("TextChatService")
	local StarterGui = game:GetService("StarterGui")
	pcall(function()
		local w = TextChatService.ChatWindowConfiguration
		w.HorizontalAlignment = Enum.HorizontalAlignment.Left
		w.VerticalAlignment = Enum.VerticalAlignment.Bottom
	end)
	local function setChat(on: boolean)
		-- the core-GUI switch hides the chat in both the new and the old chat system
		local ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, on)
		end)
		if not ok then
			task.delay(0.5, function()
				pcall(function()
					StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, on)
				end)
			end)
		end
		pcall(function()
			TextChatService.ChatWindowConfiguration.Enabled = on
			TextChatService.ChatInputBarConfiguration.Enabled = on
		end)
	end
	local function update()
		setChat(not ((comp :: any).Visible or (report :: any).Visible))
	end
	local compAny: any, reportAny: any = comp, report
	compAny:GetPropertyChangedSignal("Visible"):Connect(update)
	reportAny:GetPropertyChangedSignal("Visible"):Connect(update)
end

-- only show interaction prompts for your own store
local ProximityPromptService = game:GetService("ProximityPromptService")
local function storeOf(inst: Instance): Instance?
	local m = inst:FindFirstAncestorWhichIsA("Model")
	while m and m:GetAttribute("OwnerId") == nil do
		m = m:FindFirstAncestorWhichIsA("Model")
	end
	return m
end
ProximityPromptService.PromptShown:Connect(function(prompt)
	local m = storeOf(prompt)
	if m and m:GetAttribute("OwnerId") ~= player.UserId then
		prompt.MaxActivationDistance = 0
	end
end)

refreshHud()
