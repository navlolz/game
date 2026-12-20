--!nonstrict
-- Builds the town and each player's store out of parts. Layout is in store-local studs:
-- the shop floor spans x -36..36, z -24..24, the front wall (with the door) is at z = +24 and
-- faces the shared street at z = +70.

local Builder = {}

local W, D, WALL_H = 72, 48, 16

function Builder.part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, opts): BasePart
	local p = Instance.new("Part")
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if opts then
		for k, v in opts do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end
local P = Builder.part

local function label(part: BasePart, face: Enum.NormalId, text: string, color: Color3?, bg: Color3?)
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 40
	g.LightInfluence = 0.3
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = bg and 0 or 1
	t.BackgroundColor3 = bg or Color3.new()
	t.TextScaled = true
	t.Font = Enum.Font.GothamBold
	t.TextColor3 = color or Color3.new(1, 1, 1)
	t.Text = text
	t.Parent = g
	g.Parent = part
	return t
end
Builder.label = label

local C3 = Color3.fromRGB

-- ------------------------------------------------------------------ town
function Builder.world()
	local town = Instance.new("Folder")
	town.Name = "Town"
	town.Parent = workspace
	P(town, Vector3.new(800, 2, 600), CFrame.new(0, -1, 0), C3(86, 140, 70), Enum.Material.Grass, { Name = "Ground" })
	-- the street between the two rows of stores
	P(town, Vector3.new(800, 0.2, 34), CFrame.new(0, 0.1, 0), C3(52, 54, 58), Enum.Material.Asphalt, { Name = "Road" })
	for x = -380, 380, 16 do
		P(town, Vector3.new(7, 0.05, 0.5), CFrame.new(x, 0.22, 0), C3(240, 200, 60), Enum.Material.SmoothPlastic, { CanCollide = false })
	end
	for _, z in { -19, 19 } do
		P(town, Vector3.new(800, 0.6, 4), CFrame.new(0, 0.3, z), C3(190, 190, 185), Enum.Material.Concrete, { Name = "Sidewalk" })
	end
	-- street lamps
	for x = -360, 360, 60 do
		for _, z in { -21.5, 21.5 } do
			P(town, Vector3.new(0.6, 14, 0.6), CFrame.new(x, 7, z), C3(40, 40, 45), Enum.Material.Metal)
			local head = P(town, Vector3.new(2.4, 0.6, 1.2), CFrame.new(x, 14, z - math.sign(z) * 1), C3(30, 30, 35), Enum.Material.Metal)
			local lamp = P(town, Vector3.new(1.8, 0.2, 0.9), head.CFrame * CFrame.new(0, -0.35, 0), C3(255, 240, 200), Enum.Material.Neon)
			lamp:AddTag("StreetLamp")
			local l = Instance.new("SpotLight")
			l.Face = Enum.NormalId.Bottom
			l.Range = 40
			l.Angle = 110
			l.Brightness = 2
			l.Color = C3(255, 225, 170)
			l.Parent = lamp
		end
	end
	-- trees along the back of the plots
	local rng = Random.new(7)
	for i = 1, 70 do
		local x = rng:NextNumber(-380, 380)
		local z = (rng:NextNumber() < 0.5 and -1 or 1) * rng:NextNumber(150, 280)
		local hgt = rng:NextNumber(10, 18)
		P(town, Vector3.new(1.6, hgt, 1.6), CFrame.new(x, hgt / 2, z), C3(100, 70, 45), Enum.Material.Wood)
		for k = 1, 3 do
			local r = rng:NextNumber(6, 10)
			P(town, Vector3.new(r, r, r), CFrame.new(x + rng:NextNumber(-2, 2), hgt + rng:NextNumber(-1, 3), z + rng:NextNumber(-2, 2)),
				C3(50 + k * 10, 110 + k * 12, 50), Enum.Material.Grass, { Shape = Enum.PartType.Ball })
		end
	end
	local spawn = Instance.new("SpawnLocation")
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.CFrame = CFrame.new(0, 0.5, 0)
	spawn.Anchored = true
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Parent = town
	return town
end

-- ------------------------------------------------------------------ store building
-- Returns a table of handy points (all world CFrames) for the store at plot CFrame `cf`.
function Builder.store(cf: CFrame, ownerName: string)
	local model = Instance.new("Model")
	model.Name = ownerName .. "'s Store"
	local function L(x, y, z, ry)
		return cf * CFrame.new(x, y, z) * CFrame.Angles(0, ry or 0, 0)
	end
	-- lot, parking and path to the street
	P(model, Vector3.new(W + 24, 0.4, 95), L(0, 0.2, 1.5), C3(120, 120, 118), Enum.Material.Concrete)
	P(model, Vector3.new(12, 0.45, 26), L(0, 0.23, 36), C3(180, 175, 165), Enum.Material.Concrete)
	for x = -30, 30, 10 do
		if math.abs(x) > 8 then
			P(model, Vector3.new(0.4, 0.05, 14), L(x, 0.45, 40), C3(240, 240, 240), Enum.Material.SmoothPlastic, { CanCollide = false })
		end
	end
	-- floor tiles (checkerboard) inside
	P(model, Vector3.new(W, 0.6, D), L(0, 0.5, 0), C3(168, 162, 150), Enum.Material.Marble, { Name = "Floor" })
	for ix = 0, 8 do
		for iz = 0, 5 do
			if (ix + iz) % 2 == 0 then
				P(model, Vector3.new(8, 0.05, 8), L(-W / 2 + 4 + ix * 8, 0.82, -D / 2 + 4 + iz * 8), C3(92, 108, 116),
					Enum.Material.SmoothPlastic, { CanCollide = false })
			end
		end
	end
	-- muted sage walls: easy on the eyes, and the tanks stand out against them
	local wallC, trimC = C3(146, 164, 154), C3(40, 80, 95)
	-- back and side walls
	P(model, Vector3.new(W + 2, WALL_H, 1), L(0, WALL_H / 2, -D / 2 - 0.5), wallC, Enum.Material.Plaster)
	for _, sx in { -1, 1 } do
		P(model, Vector3.new(1, WALL_H, D + 2), L(sx * (W / 2 + 0.5), WALL_H / 2, 0), wallC, Enum.Material.Plaster)
	end
	-- front: brick pillars, big windows, sliding glass door gap in the middle
	local brick = C3(150, 80, 60)
	P(model, Vector3.new(W + 2, 4, 1.2), L(0, WALL_H - 2, D / 2 + 0.5), brick, Enum.Material.Brick)
	for _, sx in { -1, 1 } do
		P(model, Vector3.new(30, 2.5, 1.2), L(sx * 22, 1.25, D / 2 + 0.5), brick, Enum.Material.Brick, { Name = "Sill" })
	end
	for _, x in { -36.5, -20, 20, 36.5 } do
		P(model, Vector3.new(2, WALL_H, 1.4), L(x, WALL_H / 2, D / 2 + 0.5), brick, Enum.Material.Brick)
	end
	for _, x in { -13, 13 } do
		P(model, Vector3.new(12, WALL_H, 1.4), L(x, WALL_H / 2, D / 2 + 0.5), brick, Enum.Material.Brick)
	end
	for _, seg in { { -28.25, 14.5 }, { 28.25, 14.5 } } do
		P(model, Vector3.new(seg[2], WALL_H - 6.5, 0.3), L(seg[1], 2.5 + (WALL_H - 6.5) / 2, D / 2 + 0.5), C3(170, 210, 230),
			Enum.Material.Glass, { Transparency = 0.6, Name = "Window" })
	end
	-- door frame and auto-sliding doors
	P(model, Vector3.new(14, 1, 1.6), L(0, 10.5, D / 2 + 0.5), C3(50, 50, 55), Enum.Material.Metal)
	local doors = {}
	for _, sx in { -1, 1 } do
		local d = P(model, Vector3.new(7, 10, 0.3), L(sx * 3.5, 5, D / 2 + 0.5), C3(170, 210, 230), Enum.Material.Glass,
			{ Transparency = 0.55, Name = "Door" })
		d:SetAttribute("ClosedX", sx * 3.5)
		d:SetAttribute("Side", sx)
		table.insert(doors, d)
	end
	-- roof with a parapet and awning
	P(model, Vector3.new(W + 2, 1, D + 2), L(0, WALL_H + 0.5, 0), C3(90, 90, 95), Enum.Material.Concrete)
	P(model, Vector3.new(W + 4, 3, 1), L(0, WALL_H + 1.5, D / 2 + 1.2), trimC, Enum.Material.SmoothPlastic)
	local awning = P(model, Vector3.new(W, 0.4, 5), L(0, WALL_H - 4.3, D / 2 + 3.2) * CFrame.Angles(-0.25, 0, 0), C3(30, 130, 160),
		Enum.Material.Fabric)
	awning.CanCollide = false
	-- sign
	local sign = P(model, Vector3.new(36, 4, 0.6), L(0, WALL_H + 2.6, D / 2 + 1.9), C3(20, 60, 90), Enum.Material.SmoothPlastic)
	local signText = label(sign, Enum.NormalId.Back, ownerName .. "'s Fish Store", C3(140, 230, 255))
	-- ceiling lights
	for _, x in { -24, 0, 24 } do
		for _, z in { -12, 8 } do
			local lp = P(model, Vector3.new(10, 0.3, 1.5), L(x, WALL_H - 0.2, z), C3(255, 236, 205), Enum.Material.Neon)
			local pl = Instance.new("PointLight")
			pl.Range = 26
			pl.Brightness = 0.85
			pl.Color = C3(255, 232, 200)
			pl.Parent = lp
		end
	end
	-- checkout counter with register and the order computer
	local wood = C3(110, 75, 50)
	P(model, Vector3.new(14, 3.6, 3), L(-19, 2.6, 15.5), wood, Enum.Material.Wood)
	P(model, Vector3.new(14.4, 0.3, 3.4), L(-19, 4.5, 15.5), C3(40, 40, 45), Enum.Material.Granite)
	local register = P(model, Vector3.new(2, 1.2, 1.6), L(-21, 5.2, 15.5), C3(35, 35, 40), Enum.Material.SmoothPlastic, { Name = "Register" })
	P(model, Vector3.new(1.6, 1, 0.15), register.CFrame * CFrame.new(0, 1, -0.3) * CFrame.Angles(0.4, 0, 0), C3(60, 200, 120), Enum.Material.Neon)
	local computer = P(model, Vector3.new(2.6, 1.8, 0.2), L(-15, 5.6, 15.2), C3(25, 25, 30), Enum.Material.SmoothPlastic, { Name = "Computer" })
	P(model, Vector3.new(2.3, 1.5, 0.05), computer.CFrame * CFrame.new(0, 0, -0.12), C3(70, 140, 220), Enum.Material.Neon)
	P(model, Vector3.new(0.3, 0.8, 0.3), L(-15, 4.9, 15.4), C3(25, 25, 30), Enum.Material.Metal)
	label(P(model, Vector3.new(2.2, 0.5, 0.06), computer.CFrame * CFrame.new(0, 0.25, -0.15), C3(70, 140, 220), Enum.Material.Neon,
		{ CanCollide = false }), Enum.NormalId.Front, "ORDER", C3(255, 255, 255))
	-- storage rack in the back right corner
	local rack = P(model, Vector3.new(10, 9, 3.5), L(29, 4.8, -21.5), C3(70, 75, 80), Enum.Material.DiamondPlate, { Name = "Storage" })
	for y = 1, 3 do
		P(model, Vector3.new(10.2, 0.3, 3.8), L(29, y * 2.8, -21.5), C3(200, 120, 40), Enum.Material.Metal)
	end
	label(P(model, Vector3.new(6, 1, 0.1), L(29, 9.8, -19.7), C3(255, 200, 40), Enum.Material.SmoothPlastic, { CanCollide = false }),
		Enum.NormalId.Back, "STORAGE", C3(30, 30, 30))
	-- delivery pad out front
	local pad = P(model, Vector3.new(10, 0.2, 8), L(28, 0.5, 34), C3(230, 190, 40), Enum.Material.SmoothPlastic, { Name = "DeliveryPad" })
	label(pad, Enum.NormalId.Top, "DELIVERIES", C3(30, 30, 30))
	-- shared paths: customers walk street -> door -> inside
	model.Parent = workspace
	return {
		model = model,
		cf = cf,
		doors = doors,
		signText = signText,
		register = register,
		computer = computer,
		storage = rack,
		pad = pad.CFrame,
		street = { L(-30, 1, 62), L(30, 1, 62) },
		doorOut = L(0, 1, 30),
		doorIn = L(0, 1, 19),
		queue = { L(-21, 1, 19.5), L(-15, 1, 21), L(-9, 1, 21), L(-3, 1, 21), L(3, 1, 21.5), L(9, 1, 21.5) },
		cashierPost = L(-21, 1, 12.5, math.pi),
		stockerPost = L(26, 1, -15, math.pi),
		aquaristPost = L(0, 1, -10),
		-- display tank spots: 4 along the back wall, 2 along the left wall
		tankSlots = { L(-26, 0, -20.5), L(-13, 0, -20.5), L(0, 0, -20.5), L(13, 0, -20.5),
			L(-32.5, 0, -6, math.pi / 2), L(-32.5, 0, 6, math.pi / 2) },
		-- shelves along the right wall
		shelfSlots = { L(33, 0, -8, -math.pi / 2), L(33, 0, 2, -math.pi / 2), L(33, 0, 12, -math.pi / 2) },
		L = L,
	}
end

-- ------------------------------------------------------------------ fixtures
-- Display tank on a wooden stand. Returns { model, water, glass, algae, decorRoot, front (customer spot) }
function Builder.tank(parent: Instance, cf: CFrame, index: number)
	local m = Instance.new("Model")
	m.Name = "Tank" .. index
	local wood = C3(80, 55, 40)
	P(m, Vector3.new(10, 3, 4.2), cf * CFrame.new(0, 2.3, 0), wood, Enum.Material.Wood, { Name = "Stand" })
	P(m, Vector3.new(10.2, 0.2, 4.4), cf * CFrame.new(0, 3.9, 0), C3(30, 30, 30), Enum.Material.SmoothPlastic)
	local gravel = P(m, Vector3.new(9.6, 0.7, 3.6), cf * CFrame.new(0, 4.35, 0), C3(190, 170, 140), Enum.Material.Pebble, { Name = "Gravel" })
	local water = P(m, Vector3.new(9.6, 4.1, 3.6), cf * CFrame.new(0, 6.75, 0), C3(90, 170, 220), Enum.Material.SmoothPlastic,
		{ Name = "Water", Transparency = 0.82, CanCollide = false, CastShadow = false })
	local glassC = C3(200, 230, 240)
	-- glass walls (thin panels so you can see in from every side)
	local panels = {}
	for _, d in {
		{ Vector3.new(10, 5, 0.15), CFrame.new(0, 6.5, 1.9) }, { Vector3.new(10, 5, 0.15), CFrame.new(0, 6.5, -1.9) },
		{ Vector3.new(0.15, 5, 3.8), CFrame.new(4.95, 6.5, 0) }, { Vector3.new(0.15, 5, 3.8), CFrame.new(-4.95, 6.5, 0) },
	} do
		-- plain see-through plastic, not Glass: Glass stops bubbles and clear parts behind it from showing
		table.insert(panels, P(m, d[1], cf * d[2], glassC, Enum.Material.SmoothPlastic,
			{ Transparency = 0.85, Reflectance = 0.15, CastShadow = false }))
	end
	-- green algae film on the inside of the front glass (fades in as algae grows)
	local algae = P(m, Vector3.new(9.6, 4.6, 0.05), cf * CFrame.new(0, 6.5, 1.78), C3(80, 140, 50), Enum.Material.SmoothPlastic,
		{ Name = "Algae", Transparency = 1, CanCollide = false, CastShadow = false })
	-- background and rim + hood with a light strip
	P(m, Vector3.new(9.8, 4.8, 0.1), cf * CFrame.new(0, 6.5, -1.98), C3(10, 22, 32), Enum.Material.SmoothPlastic, { Name = "Background" })
	P(m, Vector3.new(10.3, 0.5, 4.3), cf * CFrame.new(0, 9.2, 0), C3(25, 30, 40), Enum.Material.SmoothPlastic, { Name = "Hood" })
	local strip = P(m, Vector3.new(9, 0.1, 1), cf * CFrame.new(0, 8.92, 0), C3(255, 255, 250), Enum.Material.Neon, { Name = "LightStrip", CanCollide = false })
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Bottom
	light.Range = 8
	light.Angle = 120
	light.Brightness = 1.6
	light.Color = C3(220, 240, 255)
	light.Parent = strip
	local info = P(m, Vector3.new(3, 0.8, 0.1), cf * CFrame.new(0, 2.3, 2.12), C3(245, 245, 240), Enum.Material.SmoothPlastic,
		{ CanCollide = false, Name = "PriceCard" })
	local infoText = label(info, Enum.NormalId.Back, "", C3(20, 20, 20))
	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = m
	local equip = Instance.new("Folder")
	equip.Name = "Equipment"
	equip.Parent = m
	-- the invisible part fish swim inside (the client reads its size)
	local swim = P(m, Vector3.new(9, 3.4, 3.1), cf * CFrame.new(0, 6.6, 0), C3(0, 0, 0), Enum.Material.SmoothPlastic,
		{ Name = "SwimArea", Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	m:AddTag("FishTank")
	m.Parent = parent
	return {
		model = m, water = water, gravel = gravel, algae = algae, strip = strip, light = light, decor = decor, equip = equip,
		infoText = infoText, swim = swim, front = cf * CFrame.new(0, 1, 5.5), cf = cf, prompt = P(m, Vector3.new(10, 5, 0.2),
			cf * CFrame.new(0, 6.5, 2.1), C3(0, 0, 0), Enum.Material.SmoothPlastic, { Transparency = 1, CanCollide = false, Name = "PromptPart" }),
	}
end

-- Tall metal shelf: 2 levels x 3 slots. Returns { model, slotCFs, front, prompt }
function Builder.shelf(parent: Instance, cf: CFrame, index: number)
	local m = Instance.new("Model")
	m.Name = "Shelf" .. index
	local metal = C3(200, 205, 210)
	P(m, Vector3.new(9, 7, 0.3), cf * CFrame.new(0, 4.3, -1.1), C3(230, 230, 225), Enum.Material.SmoothPlastic)
	for _, sx in { -1, 1 } do
		P(m, Vector3.new(0.3, 7.4, 2.4), cf * CFrame.new(sx * 4.5, 4.5, 0), metal, Enum.Material.Metal)
	end
	local slots = {}
	for lv = 0, 1 do
		local y = 1.4 + lv * 3.2
		P(m, Vector3.new(9, 0.25, 2.4), cf * CFrame.new(0, y, 0), metal, Enum.Material.Metal)
		P(m, Vector3.new(9, 0.35, 0.08), cf * CFrame.new(0, y + 0.05, 1.22), C3(255, 210, 60), Enum.Material.SmoothPlastic)
		for c = 0, 2 do
			table.insert(slots, cf * CFrame.new(-3 + c * 3, y + 0.13, 0))
		end
	end
	P(m, Vector3.new(9, 0.25, 2.4), cf * CFrame.new(0, 7.8, 0), metal, Enum.Material.Metal)
	local items = Instance.new("Folder")
	items.Name = "Items"
	items.Parent = m
	local tags = {}
	for i, s in slots do
		local tag = P(m, Vector3.new(2.6, 0.32, 0.05), s * CFrame.new(0, -0.08, 1.28), C3(255, 255, 255), Enum.Material.SmoothPlastic,
			{ CanCollide = false })
		tags[i] = label(tag, Enum.NormalId.Back, "", C3(20, 20, 20))
	end
	m.Parent = parent
	return { model = m, slotCFs = slots, items = items, tags = tags, front = cf * CFrame.new(0, 1, 4.5),
		prompt = P(m, Vector3.new(9, 6, 0.2), cf * CFrame.new(0, 4, 1.3), C3(0, 0, 0), Enum.Material.SmoothPlastic,
			{ Transparency = 1, CanCollide = false, Name = "PromptPart" }) }
end

-- small product model for a shelf slot / a box
function Builder.productModel(parent: Instance, def, cf: CFrame)
	local cat = def.cat
	if cat == "Plants" then
		-- clear cup with the plant inside
		P(parent, Vector3.new(0.7, 0.9, 0.7), cf * CFrame.new(0, 0.45, 0), C3(220, 240, 255), Enum.Material.SmoothPlastic,
			{ Transparency = 0.6, CanCollide = false, Shape = Enum.PartType.Cylinder, Orientation = Vector3.new(0, 0, 90) })
		for k = 0, 3 do
			P(parent, Vector3.new(0.06, 0.6, 0.2), cf * CFrame.new(0, 0.5, 0) * CFrame.Angles(0.2, k * 1.6, 0.25), def.color,
				Enum.Material.Grass, { CanCollide = false })
		end
	elseif cat == "Food" or cat == "Care" then
		P(parent, Vector3.new(0.5, 0.8, 0.5), cf * CFrame.new(0, 0.4, 0), def.color, Enum.Material.SmoothPlastic,
			{ CanCollide = false, Shape = Enum.PartType.Cylinder, Orientation = Vector3.new(0, 0, 90) })
		P(parent, Vector3.new(0.2, 0.52, 0.52), cf * CFrame.new(0, 0.9, 0), C3(250, 250, 250), Enum.Material.SmoothPlastic,
			{ CanCollide = false, Shape = Enum.PartType.Cylinder, Orientation = Vector3.new(0, 0, 90) })
	elseif cat == "Substrate" then
		P(parent, Vector3.new(0.9, 0.7, 0.5), cf * CFrame.new(0, 0.35, 0), def.color, Enum.Material.Fabric, { CanCollide = false })
		P(parent, Vector3.new(0.6, 0.3, 0.52), cf * CFrame.new(0, 0.45, 0), C3(250, 250, 250), Enum.Material.SmoothPlastic, { CanCollide = false })
	elseif cat == "Tanks" then
		P(parent, Vector3.new(1.2, 0.8, 0.7), cf * CFrame.new(0, 0.4, 0), C3(205, 170, 120), Enum.Material.Cardboard, { CanCollide = false })
		P(parent, Vector3.new(0.8, 0.5, 0.05), cf * CFrame.new(0, 0.45, 0.36), def.color, Enum.Material.SmoothPlastic, { CanCollide = false })
	else
		P(parent, Vector3.new(0.8, 0.8, 0.5), cf * CFrame.new(0, 0.4, 0), C3(245, 245, 245), Enum.Material.SmoothPlastic, { CanCollide = false })
		P(parent, Vector3.new(0.6, 0.5, 0.05), cf * CFrame.new(0, 0.45, 0.26), def.color, Enum.Material.SmoothPlastic, { CanCollide = false })
	end
end

-- decoration / plant inside a tank, sitting on the gravel at cf
-- vertical cylinder (Roblox cylinders run along X, so turn it upright)
local function vcyl(parent: Instance, height: number, dia: number, cf: CFrame, color: Color3, mat: Enum.Material?, opts)
	local o = { Shape = Enum.PartType.Cylinder, CanCollide = false, CastShadow = false }
	if opts then
		for k, v in opts do
			o[k] = v
		end
	end
	return P(parent, Vector3.new(height, dia, dia), cf * CFrame.Angles(0, 0, math.pi / 2), color, mat, o)
end

local CLEAR = C3(225, 238, 242)
local function clear(t: number?)
	return { Transparency = t or 0.55, Reflectance = 0.2, CanCollide = false, CastShadow = false }
end

-- power cord from a point inside the tank up the back glass, over the back rim (under the hood)
-- and down behind the tank, so nothing pokes out of the top
local function cord(m: Instance, from: CFrame, topY: number, backZ: number)
	local up = topY - from.Position.Y
	if up > 0.05 then
		P(m, Vector3.new(0.07, up, 0.07), from * CFrame.new(0, up / 2, 0), C3(20, 20, 20), Enum.Material.SmoothPlastic,
			{ CanCollide = false, CastShadow = false })
	end
	local top = from * CFrame.new(0, up, 0)
	local back = backZ -- local z offset to behind the back glass
	P(m, Vector3.new(0.07, 0.07, math.abs(back) + 0.07), top * CFrame.new(0, 0, back / 2), C3(20, 20, 20), Enum.Material.SmoothPlastic,
		{ CanCollide = false, CastShadow = false })
	P(m, Vector3.new(0.07, 2.5, 0.07), top * CFrame.new(0, -1.25, back), C3(20, 20, 20), Enum.Material.SmoothPlastic,
		{ CanCollide = false, CastShadow = false })
end

-- Submersible glass heater: clear tube with a coiled element inside that glows orange while it
-- heats, a black control head with a temperature dial and an indicator light, suction cups holding
-- it to the back glass, and the power cord running up the back and over the rim.
-- `cf` = bottom of the tube; `topY` = world height of the water surface.
function Builder.heater(parent: Instance, cf: CFrame, big: boolean?, topY: number)
	local h = big and 2.6 or 2.1
	local r = 0.2
	local m = Instance.new("Model")
	m.Name = "Heater"
	m.Parent = parent
	-- glass tube (only a faint tint, so the element inside is what you see) and a black end cap
	vcyl(m, h, r * 2, cf * CFrame.new(0, h / 2, 0), C3(200, 215, 210), Enum.Material.SmoothPlastic,
		{ Transparency = 0.78, Reflectance = 0, CanCollide = false, CastShadow = false })
	vcyl(m, 0.22, r * 2 + 0.03, cf * CFrame.new(0, 0.05, 0), C3(25, 25, 28), Enum.Material.SmoothPlastic)
	-- grey core running the full length, copper element wound tightly around it
	vcyl(m, h * 0.92, 0.14, cf * CFrame.new(0, h * 0.5, 0), C3(110, 105, 98), Enum.Material.SmoothPlastic)
	local coils = {}
	local n = big and 16 or 13
	for k = 0, n - 1 do
		local y = h * 0.08 + (h * 0.8) * k / (n - 1)
		table.insert(coils, vcyl(m, 0.05, 0.22, cf * CFrame.new(0, y, 0) * CFrame.Angles(0.15, 0, 0), C3(160, 95, 55), Enum.Material.Metal))
	end
	-- control head sitting right on the tube
	vcyl(m, 0.55, 0.46, cf * CFrame.new(0, h + 0.27, 0), C3(25, 25, 28), Enum.Material.SmoothPlastic)
	vcyl(m, 0.14, 0.36, cf * CFrame.new(0, h + 0.6, 0), C3(50, 50, 56), Enum.Material.SmoothPlastic)
	P(m, Vector3.new(0.04, 0.05, 0.15), cf * CFrame.new(0, h + 0.68, 0.08), C3(235, 235, 235), Enum.Material.SmoothPlastic,
		{ CanCollide = false, CastShadow = false })
	-- indicator light set into the front of the head
	local led = P(m, Vector3.new(0.09, 0.09, 0.06), cf * CFrame.new(0, h + 0.3, 0.22), C3(255, 70, 40), Enum.Material.Neon,
		{ CanCollide = false, CastShadow = false })
	-- suction-cup clips onto the back glass
	for _, y in { h * 0.2, h * 0.75 } do
		P(m, Vector3.new(0.12, 0.1, 0.12), cf * CFrame.new(0, y, -0.24), C3(230, 240, 245), Enum.Material.SmoothPlastic,
			{ Transparency = 0.3, CanCollide = false, CastShadow = false })
		P(m, Vector3.new(0.06, 0.34, 0.34), cf * CFrame.new(0, y, -0.32) * CFrame.Angles(0, math.pi / 2, 0), CLEAR, Enum.Material.SmoothPlastic,
			(function()
				local o = clear(0.3)
				o.Shape = Enum.PartType.Cylinder
				return o
			end)())
	end
	cord(m, cf * CFrame.new(0, h + 0.67, -0.12), topY + 0.05, -0.45)
	local glow = Instance.new("PointLight")
	glow.Color = C3(255, 120, 40)
	glow.Range = 3.5
	glow.Brightness = 1.2
	glow.Shadows = false
	glow.Parent = coils[math.ceil(n / 2)]
	return { coils = coils, led = led, light = glow }
end

-- Turns a heater's element on (glowing orange, light on, red indicator) or off (dull metal, green).
function Builder.setHeater(hp, on: boolean)
	for _, c in hp.coils do
		c.Material = on and Enum.Material.Neon or Enum.Material.Metal
		c.Color = on and C3(255, 110, 30) or C3(160, 95, 55)
	end
	hp.light.Enabled = on
	hp.led.Color = on and C3(255, 60, 40) or C3(60, 220, 90)
end

-- Air-driven sponge filter: a weighted base, a ribbed foam sponge, the clear uplift tube and the
-- black airline running up out of the tank. The rising bubbles are animated by the client: it
-- looks for parts tagged "Bubbler" (attributes Rise = height to the surface, Out = outlet side).
-- `cf` = centre of the base, sitting on the gravel; `topY` = world height of the water surface.
function Builder.spongeFilter(parent: Instance, cf: CFrame, topY: number)
	local m = Instance.new("Model")
	m.Name = "SpongeFilter"
	m.Parent = parent
	vcyl(m, 0.1, 0.72, cf * CFrame.new(0, 0.05, 0), C3(40, 40, 44), Enum.Material.SmoothPlastic)
	local foam = {}
	for k = 0, 4 do
		table.insert(foam, vcyl(m, 0.2, k % 2 == 0 and 0.62 or 0.56, cf * CFrame.new(0, 0.2 + k * 0.19, 0), C3(45, 45, 48), Enum.Material.Fabric))
	end
	vcyl(m, 0.08, 0.36, cf * CFrame.new(0, 1.12, 0), C3(40, 40, 44), Enum.Material.SmoothPlastic)
	-- clear uplift tube to just under the surface, then a short elbow outlet
	local base = cf.Position.Y + 1.16
	local tubeH = math.max(0.5, topY - 0.15 - base)
	vcyl(m, tubeH, 0.18, cf * CFrame.new(0, 1.16 + tubeH / 2, 0), CLEAR, Enum.Material.SmoothPlastic, clear(0.5))
	P(m, Vector3.new(0.32, 0.18, 0.18), cf * CFrame.new(-0.12, 1.16 + tubeH, 0), CLEAR, Enum.Material.SmoothPlastic, (function()
		local o = clear(0.5)
		o.Shape = Enum.PartType.Cylinder
		return o
	end)())
	-- airline from the top of the tube, up the back and out
	cord(m, cf * CFrame.new(0.12, 1.16 + tubeH, -0.05), topY + 0.05, -0.8)
	-- where the bubbles start (inside the tube, just above the sponge)
	local src = P(m, Vector3.new(0.1, 0.1, 0.1), cf * CFrame.new(0, 1.2, 0), C3(0, 0, 0), Enum.Material.SmoothPlastic,
		{ Name = "BubbleSrc", Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	src:SetAttribute("Rise", tubeH)
	src:SetAttribute("Out", -1)
	src:AddTag("Bubbler")
	return { foam = foam }
end

-- sponge goes from charcoal to brown as the tank gets dirty
function Builder.setSpongeDirt(fp, dirt: number)
	local c = C3(45, 45, 48):Lerp(C3(105, 80, 45), math.clamp(dirt / 80, 0, 1))
	for _, f in fp.foam do
		f.Color = c
	end
end

function Builder.tankDecor(parent: Instance, id: string, cf: CFrame)
	local rng = Random.new(#parent:GetChildren() * 31 + #id)
	if id == "skull" then
		P(parent, Vector3.new(1.4, 1.2, 1.3), cf * CFrame.new(0, 0.6, 0), C3(240, 235, 225), Enum.Material.SmoothPlastic,
			{ Shape = Enum.PartType.Ball, CanCollide = false })
		for _, sx in { -1, 1 } do
			P(parent, Vector3.new(0.35, 0.35, 0.1), cf * CFrame.new(sx * 0.3, 0.7, 0.62), C3(20, 20, 20), Enum.Material.SmoothPlastic,
				{ CanCollide = false })
		end
		P(parent, Vector3.new(0.7, 0.3, 0.4), cf * CFrame.new(0, 0.15, 0.45), C3(225, 220, 210), Enum.Material.SmoothPlastic, { CanCollide = false })
	elseif id == "castle" then
		P(parent, Vector3.new(1.6, 1.6, 1.2), cf * CFrame.new(0, 0.8, 0), C3(160, 160, 160), Enum.Material.Cobblestone, { CanCollide = false })
		for _, sx in { -1, 1 } do
			P(parent, Vector3.new(0.6, 2.4, 0.6), cf * CFrame.new(sx * 0.8, 1.2, 0), C3(150, 150, 150), Enum.Material.Cobblestone,
				{ CanCollide = false })
			P(parent, Vector3.new(0.4, 0.6, 0.4), cf * CFrame.new(sx * 0.8, 2.7, 0), C3(180, 60, 50), Enum.Material.SmoothPlastic,
				{ CanCollide = false })
		end
		P(parent, Vector3.new(0.5, 0.8, 0.1), cf * CFrame.new(0, 0.4, 0.61), C3(30, 30, 30), Enum.Material.SmoothPlastic, { CanCollide = false })
	elseif id == "driftwood" then
		for k = 0, 2 do
			P(parent, Vector3.new(0.3, 0.3, 2.4 - k * 0.5), cf * CFrame.new(0, 0.3 + k * 0.4, 0) * CFrame.Angles(0.5 + k * 0.3, k * 1.2, 0.2),
				C3(110, 75, 50), Enum.Material.Wood, { CanCollide = false })
		end
	elseif id == "volcano" then
		-- rocky cone: stacked, slightly twisted basalt discs getting narrower towards the crater
		local cone
		for k = 0, 4 do
			local r = 1.8 - k * 0.32
			cone = P(parent, Vector3.new(0.36, r, r), cf * CFrame.new(0, 0.18 + k * 0.34, 0) * CFrame.Angles(0, k * 0.7, math.pi / 2),
				C3(70 - k * 4, 55, 50), Enum.Material.Basalt, { CanCollide = false, Shape = Enum.PartType.Cylinder })
		end
		P(parent, Vector3.new(0.4, 0.1, 0.4), cf * CFrame.new(0, 1.62, 0), C3(255, 120, 30), Enum.Material.Neon, { CanCollide = false })
		local b = Instance.new("ParticleEmitter")
		b.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		b.Rate = 6
		b.Lifetime = NumberRange.new(1.2, 1.8)
		b.Speed = NumberRange.new(2, 3)
		b.Size = NumberSequence.new(0.15)
		b.Color = ColorSequence.new(Color3.new(0.9, 0.95, 1))
		b.SpreadAngle = Vector2.new(8, 8)
		b.EmissionDirection = Enum.NormalId.Top
		local a = Instance.new("Attachment")
		a.Parent = cone
		a.WorldPosition = (cf * CFrame.new(0, 1.7, 0)).Position
		b.Parent = a
	elseif id == "treasure" then
		P(parent, Vector3.new(1.2, 0.6, 0.8), cf * CFrame.new(0, 0.3, 0), C3(130, 90, 60), Enum.Material.Wood, { CanCollide = false })
		P(parent, Vector3.new(1.2, 0.4, 0.8), cf * CFrame.new(0, 0.8, -0.2) * CFrame.Angles(-0.6, 0, 0), C3(120, 85, 55), Enum.Material.Wood,
			{ CanCollide = false })
		P(parent, Vector3.new(0.9, 0.15, 0.5), cf * CFrame.new(0, 0.62, 0), C3(255, 210, 60), Enum.Material.Neon, { CanCollide = false })
	else
		-- live plant: a bunch of leaves
		local def = require(game:GetService("ReplicatedStorage").FishStore.Config).ProductById[id]
		local col = def and def.color or C3(60, 150, 60)
		local tall = (id == "vallisneria" or id == "amazon_sword") and 2.6 or (id == "java_moss" and 0.5 or 1.4)
		local n = id == "java_moss" and 6 or 7
		for k = 1, n do
			local hgt = tall * rng:NextNumber(0.6, 1.0)
			local leaf = P(parent, Vector3.new(id == "vallisneria" and 0.12 or 0.35, hgt, 0.05),
				cf * CFrame.Angles(0, k * 2.4, 0) * CFrame.new(0, hgt / 2, 0.1) * CFrame.Angles(rng:NextNumber(0.1, 0.4), 0, 0),
				col:Lerp(Color3.new(0.6, 0.9, 0.4), rng:NextNumber(0, 0.3)), Enum.Material.Grass, { CanCollide = false })
			if id == "java_moss" then
				leaf.Size = Vector3.new(0.6, 0.4, 0.6)
				leaf.Shape = Enum.PartType.Ball
			end
		end
	end
end

-- delivery truck that drives up to a store and back
function Builder.truck(): Model
	local m = Instance.new("Model")
	m.Name = "DeliveryTruck"
	local body = P(m, Vector3.new(8, 7, 14), CFrame.new(0, 4.5, 0), C3(240, 240, 240), Enum.Material.SmoothPlastic, { CanCollide = false })
	m.PrimaryPart = body
	P(m, Vector3.new(7.6, 5, 5), CFrame.new(0, 3.5, -9.5), C3(30, 110, 170), Enum.Material.SmoothPlastic, { CanCollide = false })
	P(m, Vector3.new(7, 2, 0.2), CFrame.new(0, 5, -12.05), C3(150, 200, 230), Enum.Material.SmoothPlastic,
		{ Transparency = 0.3, Reflectance = 0.3, CanCollide = false })
	for _, sx in { -1, 1 } do
		label(P(m, Vector3.new(0.1, 3, 10), CFrame.new(sx * 4.06, 5, 0), C3(240, 240, 240), Enum.Material.SmoothPlastic, { CanCollide = false }),
			sx > 0 and Enum.NormalId.Right or Enum.NormalId.Left, "AQUA SUPPLY CO.", C3(30, 110, 170))
		for _, z in { -9, 4 } do
			-- tyre (cylinder axis runs sideways) and a grey hub cap
			P(m, Vector3.new(1.2, 3, 3), CFrame.new(sx * 3.7, 1.5, z), C3(25, 25, 25), Enum.Material.SmoothPlastic,
				{ Shape = Enum.PartType.Cylinder, CanCollide = false })
			P(m, Vector3.new(1.25, 1.6, 1.6), CFrame.new(sx * 3.72, 1.5, z), C3(150, 150, 155), Enum.Material.Metal,
				{ Shape = Enum.PartType.Cylinder, CanCollide = false })
		end
	end
	-- headlights and bumper
	for _, sx in { -1, 1 } do
		P(m, Vector3.new(1, 0.6, 0.2), CFrame.new(sx * 2.8, 2.4, -12.05), C3(255, 250, 220), Enum.Material.Neon, { CanCollide = false })
	end
	P(m, Vector3.new(7.8, 0.6, 0.5), CFrame.new(0, 1.4, -12.1), C3(60, 60, 65), Enum.Material.Metal, { CanCollide = false })
	-- the truck is placed by the road surface under its wheels (road top is 0.2 above the plot)
	-- (the model's pivot follows its PrimaryPart, the body at y 4.5)
	body.PivotOffset = CFrame.new(0, -4.7, 0)
	return m
end

return Builder
