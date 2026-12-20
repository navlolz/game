--!nonstrict
-- Builds a fish out of parts: a tapered body of overlapping sections, see-through fins, proper
-- eyes, and per-species markings. Every piece belongs to one of five spine segments (head .. tail)
-- so the body can bend in a swimming wave instead of only flapping the tail.

local FishModel = {}

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.fromRGB(18, 18, 20)

-- spine segments: where each one bends from (fraction of length, + is towards the tail) and how
-- much of the swimming wave it gets
local SEG_Z = { -0.5, -0.08, 0.1, 0.26, 0.42 }
local SEG_W = { 0, 0.12, 0.38, 0.75, 1.25 }

local function mk(parent: Instance, size: Vector3, color: Color3, sphere: boolean?, mat: Enum.Material?): BasePart
	local p = Instance.new("Part")
	p.Size = size
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if sphere then
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	end
	p.Parent = parent
	return p
end

-- per-shape body proportions: height and width relative to length, and the body profile
local SHAPES = {
	slim = { h = 0.30, w = 0.17 },
	fancy = { h = 0.30, w = 0.18 },
	round = { h = 0.45, w = 0.24 },
	tall = { h = 0.80, w = 0.14 },
	flat = { h = 0.22, w = 0.30 },
	long = { h = 0.17, w = 0.11 },
	shrimp = { h = 0.26, w = 0.2 },
}

-- body sections: z centre, length, size factor, segment
local SECTIONS = {
	{ -0.31, 0.34, 0.78, 1 },
	{ -0.12, 0.42, 1.00, 2 },
	{ 0.09, 0.40, 0.88, 3 },
	{ 0.27, 0.30, 0.56, 4 },
	{ 0.40, 0.16, 0.30, 4 },
}

-- body radius factor along the length, for placing markings on the surface
local function profile(zf: number): number
	local pts = { { -0.5, 0.15 }, { -0.36, 0.7 }, { -0.15, 1 }, { 0.05, 0.95 }, { 0.25, 0.62 }, { 0.4, 0.3 }, { 0.48, 0.25 } }
	if zf <= pts[1][1] then
		return pts[1][2]
	end
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		if zf <= b[1] then
			local t = (zf - a[1]) / (b[1] - a[1])
			return a[2] + (b[2] - a[2]) * t
		end
	end
	return pts[#pts][2]
end

local function segOf(zf: number): number
	local s = 1
	for i = 2, 5 do
		if zf >= SEG_Z[i] then
			s = i
		end
	end
	return s
end

-- Cheap stand-in for fish in tanks the player isn't standing near: four parts instead of ~40.
local function buildLow(def, scale: number)
	local L = def.size * scale
	local sh = SHAPES[def.shape] or SHAPES.slim
	local H, Wd = L * sh.h, L * sh.w
	local model = Instance.new("Model")
	model.Name = def.id
	model:SetAttribute("Len", L)
	local pieces = {}
	local body = mk(model, Vector3.new(Wd, H, L * 0.85), def.c1, true)
	table.insert(pieces, { body, CFrame.new(0, 0, -L * 0.05), 2 })
	model.PrimaryPart = body
	if def.shape == "shrimp" then
		body.Transparency = 0.15
		return model, pieces
	end
	local tail = mk(model, Vector3.new(0.02, H * 0.8, L * 0.32), def.c2, true)
	tail.Transparency = 0.3
	table.insert(pieces, { tail, CFrame.new(0, 0, L * 0.5), 5 })
	local dorsal = mk(model, Vector3.new(0.02, H * 0.5, L * 0.3), def.c2, true)
	dorsal.Transparency = 0.35
	table.insert(pieces, { dorsal, CFrame.new(0, H * 0.45, 0), 2 })
	return model, pieces
end

function FishModel.build(def, scale: number, low: boolean?)
	if low then
		return buildLow(def, scale)
	end
	local L = def.size * scale
	local sh = SHAPES[def.shape] or SHAPES.slim
	local H, Wd = L * sh.h, L * sh.w
	local id = def.id
	local model = Instance.new("Model")
	model.Name = id
	model:SetAttribute("Len", L)
	local pieces = {}
	local function add(p: BasePart, off: CFrame, seg: number)
		table.insert(pieces, { p, off, seg })
		return p
	end
	local base, accent = def.c1, def.c2
	local belly = base:Lerp(WHITE, 0.55)
	local finCol = accent
	local bodyMat = Enum.Material.SmoothPlastic
	if id == "neon" then
		base, belly = Color3.fromRGB(120, 112, 90), Color3.fromRGB(210, 205, 200)
	elseif id == "guppy" then
		base, belly = Color3.fromRGB(150, 160, 165), Color3.fromRGB(225, 228, 230)
	elseif id == "arowana" or id == "zebra" then
		bodyMat = Enum.Material.Foil
	elseif id == "goldfish" then
		belly = Color3.fromRGB(255, 200, 120)
	end
	local reflect = (bodyMat == Enum.Material.Foil) and 0.15 or 0.06

	-- ---------------------------------------------------------------- body
	local root
	if def.shape == "shrimp" then
		-- curled, translucent segmented body, little legs and long feelers
		for k = 0, 5 do
			local zf = -0.32 + k * 0.15
			local r = 1 - k * 0.12
			local p = mk(model, Vector3.new(Wd * r, H * r, L * 0.2), base, true)
			p.Transparency = 0.15
			add(p, CFrame.new(0, -k * k * H * 0.025, zf * L) * CFrame.Angles(k * 0.12, 0, 0), math.min(5, 1 + math.floor(k / 1.3)))
			if k == 0 then
				root = p
			end
		end
		for k = 0, 4 do
			local leg = mk(model, Vector3.new(Wd * 1.1, H * 0.35, 0.02), accent)
			add(leg, CFrame.new(0, -H * 0.45, (-0.2 + k * 0.08) * L) * CFrame.Angles(0.3, 0, 0), 2)
		end
		for _, sx in { -1, 1 } do
			local feel = mk(model, Vector3.new(0.012, 0.012, L * 0.9), accent)
			add(feel, CFrame.new(sx * Wd * 0.2, H * 0.25, -L * 0.75) * CFrame.Angles(0.35, sx * 0.25, 0), 1)
		end
		local tail = mk(model, Vector3.new(Wd * 1.2, H * 0.12, L * 0.22), accent, true)
		tail.Transparency = 0.3
		add(tail, CFrame.new(0, -H * 0.55, L * 0.5) * CFrame.Angles(-0.4, 0, 0), 5)
	else
		for i, s in SECTIONS do
			local p = mk(model, Vector3.new(Wd * s[3], H * s[3], L * s[2]), base, true, bodyMat)
			p.Reflectance = reflect
			add(p, CFrame.new(0, 0, s[1] * L), s[4])
			if i == 1 then
				root = p
			end
		end
		-- paler belly and darker back (countershading)
		for _, s in { { -0.2, 0.42, 1 }, { 0.02, 0.42, 2 }, { 0.2, 0.3, 3 } } do
			local r = profile(s[1])
			local p = mk(model, Vector3.new(Wd * r * 0.92, H * r * 0.55, L * s[2]), belly, true)
			add(p, CFrame.new(0, -H * r * 0.24, s[1] * L), s[3])
			local back = mk(model, Vector3.new(Wd * r * 0.7, H * r * 0.4, L * s[2] * 0.95), base:Lerp(BLACK, 0.3), true, bodyMat)
			add(back, CFrame.new(0, H * r * 0.31, s[1] * L), s[3])
		end
	end
	model.PrimaryPart = root

	local function ring(zf: number, thick: number, color: Color3, mat: Enum.Material?)
		local r = profile(zf)
		local p = mk(model, Vector3.new(Wd * r * 1.06, H * r * 1.04, thick), color, true, mat)
		add(p, CFrame.new(0, 0, zf * L), segOf(zf))
		return p
	end
	-- horizontal stripe along the side, split into pieces so it bends with the body
	local function stripe(yf: number, z0: number, z1: number, thick: number, color: Color3, mat: Enum.Material?)
		local n = 4
		for k = 0, n - 1 do
			local a = z0 + (z1 - z0) * k / n
			local b = z0 + (z1 - z0) * (k + 1) / n
			local zc = (a + b) / 2
			local r = profile(zc)
			local w = Wd * r * math.sqrt(math.max(0.05, 1 - (yf / 0.5) ^ 2)) * 1.06
			local p = mk(model, Vector3.new(w, H * thick, L * (b - a) * 1.25), color, true, mat)
			add(p, CFrame.new(0, yf * H * r, zc * L), segOf(zc))
		end
	end
	local rng = Random.new(#id * 977)
	local function spots(n: number, color: Color3, size: number, ymin: number, ymax: number)
		for _ = 1, n do
			local zf = rng:NextNumber(-0.3, 0.32)
			local r = profile(zf)
			local yf = rng:NextNumber(ymin, ymax)
			local side = rng:NextNumber() < 0.5 and -1 or 1
			local x = side * Wd * r * 0.5 * math.sqrt(math.max(0.05, 1 - (yf / 0.5) ^ 2))
			local p = mk(model, Vector3.new(L * size * 0.4, L * size, L * size), color, true)
			add(p, CFrame.new(x, yf * H * r, zf * L), segOf(zf))
		end
	end

	-- ---------------------------------------------------------------- markings
	if id == "neon" then
		stripe(0.12, -0.3, 0.36, 0.1, Color3.fromRGB(40, 190, 255), Enum.Material.Neon)
		local red = mk(model, Vector3.new(Wd * 0.62, H * 0.42, L * 0.42), Color3.fromRGB(220, 40, 40), true)
		add(red, CFrame.new(0, -H * 0.17, L * 0.16), 3)
	elseif id == "zebra" then
		for _, y in { -0.22, -0.02, 0.18 } do
			stripe(y, -0.28, 0.45, 0.07, Color3.fromRGB(30, 40, 110))
		end
	elseif id == "clownfish" then
		for _, z in { -0.24, 0.02, 0.33 } do
			ring(z, L * 0.1, BLACK)
			ring(z, L * 0.075, WHITE).Size *= Vector3.new(1.01, 1.01, 1)
		end
	elseif id == "angelfish" then
		for _, z in { -0.3, -0.08, 0.14, 0.34 } do
			ring(z, L * 0.05, BLACK)
		end
	elseif id == "discus" then
		for k = 0, 8 do
			ring(-0.32 + k * 0.08, L * 0.018, Color3.fromRGB(120, 70, 40))
		end
	elseif id == "lionfish" then
		for k = 0, 7 do
			ring(-0.3 + k * 0.09, L * 0.035, k % 2 == 0 and Color3.fromRGB(160, 30, 30) or Color3.fromRGB(245, 235, 225))
		end
	elseif id == "blue_tang" then
		stripe(0.15, -0.15, 0.3, 0.16, BLACK)
		stripe(-0.05, 0.05, 0.36, 0.1, BLACK)
	elseif id == "cory" or id == "pleco" or id == "puffer" or id == "ram" then
		local col = id == "ram" and Color3.fromRGB(60, 150, 255) or (id == "pleco" and Color3.fromRGB(210, 190, 150) or accent)
		spots(id == "ram" and 14 or 18, col, id == "pleco" and 0.03 or 0.045, -0.1, 0.45)
		if id == "cory" then
			ring(-0.3, L * 0.08, BLACK) -- panda eye mask
		end
	elseif id == "oscar" then
		spots(6, accent, 0.1, -0.2, 0.3)
	elseif id == "gourami" then
		for k = 0, 6 do
			local zf = -0.25 + k * 0.08
			local p = ring(zf, L * 0.03, Color3.fromRGB(220, 60, 50))
			p.Size *= Vector3.new(1, 1, 1)
		end
	elseif id == "rasbora" then
		local tri = mk(model, Vector3.new(Wd * 0.72, H * 0.55, L * 0.3), BLACK, true)
		add(tri, CFrame.new(0, -H * 0.02, L * 0.18) * CFrame.Angles(0.5, 0, 0), 3)
	elseif id == "cherry_barb" or id == "molly" or id == "platy" or id == "swordtail" then
		stripe(0.02, -0.25, 0.38, 0.05, base:Lerp(BLACK, 0.45))
	end

	-- ---------------------------------------------------------------- head details
	if def.shape ~= "shrimp" then
		-- gill cover line and mouth
		local gill = ring(-0.2, L * 0.012, base:Lerp(BLACK, 0.4))
		gill.Transparency = 0.3
		local mouth = mk(model, Vector3.new(Wd * 0.28, H * 0.1, L * 0.06), base:Lerp(BLACK, 0.5), true)
		add(mouth, CFrame.new(0, def.bottom and -H * 0.16 or -H * 0.02, -L * 0.47), 1)
		if def.bottom then
			-- barbels / sucker mouth for bottom feeders
			for _, sx in { -1, 1 } do
				local barb = mk(model, Vector3.new(0.015, 0.015, L * 0.14), belly)
				add(barb, CFrame.new(sx * Wd * 0.12, -H * 0.2, -L * 0.5) * CFrame.Angles(-0.4, sx * 0.4, 0), 1)
			end
		end
	end
	-- eyes: coloured iris, black pupil, a glint
	local eyeR = L * (def.shape == "shrimp" and 0.07 or 0.085)
	local iris = (id == "ram" and Color3.fromRGB(220, 30, 30)) or (id == "neon" and Color3.fromRGB(80, 200, 255))
		or Color3.fromRGB(210, 190, 120)
	for _, sx in { -1, 1 } do
		local ez = def.shape == "shrimp" and -0.42 or -0.36
		local ex = sx * Wd * profile(ez) * 0.42
		local ey = H * (def.shape == "shrimp" and 0.2 or 0.12)
		local e1 = mk(model, Vector3.new(eyeR * 0.5, eyeR, eyeR), iris, true)
		add(e1, CFrame.new(ex, ey, ez * L), 1)
		local e2 = mk(model, Vector3.new(eyeR * 0.5, eyeR * 0.62, eyeR * 0.62), BLACK, true)
		add(e2, CFrame.new(ex + sx * eyeR * 0.06, ey, ez * L), 1)
		local e3 = mk(model, Vector3.new(eyeR * 0.2, eyeR * 0.2, eyeR * 0.2), WHITE, true, Enum.Material.Neon)
		add(e3, CFrame.new(ex + sx * eyeR * 0.2, ey + eyeR * 0.14, ez * L - eyeR * 0.12), 1)
	end

	if def.shape == "shrimp" then
		return model, pieces
	end

	-- ---------------------------------------------------------------- fins
	local finT = 0.35
	local function fin(size: Vector3, off: CFrame, seg: number, color: Color3?, transp: number?)
		local p = mk(model, size, color or finCol, true)
		p.Transparency = transp or finT
		return add(p, off, seg)
	end
	local fancy = def.shape == "fancy" or id == "guppy" or id == "betta"
	-- tail
	if id == "guppy" or id == "betta" or id == "goldfish" then
		-- big flowing fan of overlapping rays
		local n = id == "goldfish" and 4 or 6
		local tl = L * (id == "betta" and 0.75 or (id == "goldfish" and 0.45 or 0.6))
		for k = 0, n - 1 do
			local a = (k / (n - 1) - 0.5) * (id == "goldfish" and 1.0 or 1.5)
			local c = accent:Lerp(id == "guppy" and Color3.fromRGB(255, 220, 80) or accent:Lerp(WHITE, 0.2), (k % 2) * 0.35)
			fin(Vector3.new(0.02, H * 0.55, tl), CFrame.new(0, 0, L * 0.44) * CFrame.Angles(a, 0, 0) * CFrame.new(0, 0, tl * 0.45), 5, c, 0.25)
		end
		if id == "goldfish" then
			-- double tail: a second fan splayed sideways
			for _, sx in { -1, 1 } do
				fin(Vector3.new(0.02, H * 0.5, tl), CFrame.new(sx * Wd * 0.1, 0, L * 0.44) * CFrame.Angles(0, sx * 0.35, 0) * CFrame.new(0, 0, tl * 0.4), 5, accent, 0.3)
			end
		end
		if id == "guppy" then
			-- spots on the tail
			for k = 1, 7 do
				local p = mk(model, Vector3.new(0.025, L * 0.06, L * 0.06), BLACK, true)
				add(p, CFrame.new(0, rng:NextNumber(-0.18, 0.18) * H * 1.5, L * (0.62 + rng:NextNumber(0, 0.4))), 5)
			end
		end
	else
		-- forked tail: two lobes
		local tl = L * (def.shape == "long" and 0.22 or 0.3)
		local spread = def.shape == "tall" and 0.5 or 0.42
		for _, sy in { 1, -1 } do
			local c = (id == "blue_tang") and Color3.fromRGB(250, 210, 40) or finCol
			fin(Vector3.new(0.02, H * 0.38, tl), CFrame.new(0, sy * H * 0.06, L * 0.46) * CFrame.Angles(sy * spread, 0, 0) * CFrame.new(0, 0, tl * 0.42), 5, c,
				id == "blue_tang" and 0.05 or finT)
		end
		if id == "swordtail" then
			fin(Vector3.new(0.02, H * 0.08, L * 0.45), CFrame.new(0, -H * 0.18, L * 0.68), 5, BLACK, 0.05)
		end
	end
	-- dorsal fin
	if id == "lionfish" then
		for k = 0, 10 do
			local spine = mk(model, Vector3.new(0.02, H * 1.1, 0.02), k % 2 == 0 and Color3.fromRGB(200, 40, 40) or WHITE)
			add(spine, CFrame.new(0, H * 0.4, (-0.25 + k * 0.05) * L) * CFrame.Angles(-0.3, 0, 0) * CFrame.new(0, H * 0.5, 0), segOf(-0.25 + k * 0.05))
		end
		for _, sx in { -1, 1 } do
			for k = 0, 4 do
				local ray = mk(model, Vector3.new(0.02, 0.02, L * 0.5), k % 2 == 0 and Color3.fromRGB(200, 40, 40) or WHITE)
				add(ray, CFrame.new(sx * Wd * 0.45, -H * 0.1, -L * 0.1) * CFrame.Angles(0.2 - k * 0.15, sx * (0.9 + k * 0.1), 0) * CFrame.new(0, 0, L * 0.25), 2)
			end
		end
	else
		local dh = H * ((def.shape == "tall" and 0.9) or (fancy and 0.8) or 0.4)
		local dl = L * ((def.shape == "long" and 0.2) or (fancy and 0.45) or 0.32)
		fin(Vector3.new(0.02, dh, dl), CFrame.new(0, H * 0.4, L * 0.02) * CFrame.Angles(-0.35, 0, 0) * CFrame.new(0, dh * 0.38, 0), 2)
		-- anal fin under the rear
		local ah = H * ((def.shape == "tall" and 0.9) or (id == "betta" and 0.8) or 0.3)
		fin(Vector3.new(0.02, ah, L * (id == "betta" and 0.5 or 0.25)), CFrame.new(0, -H * 0.35, L * 0.16) * CFrame.Angles(0.4, 0, 0) * CFrame.new(0, -ah * 0.35, 0), 3)
	end
	-- pectoral and ventral fins
	for _, sx in { -1, 1 } do
		fin(Vector3.new(0.02, H * 0.3, L * (def.bottom and 0.3 or 0.18)), CFrame.new(sx * Wd * 0.42, -H * 0.12, -L * 0.2) * CFrame.Angles(0.2, sx * 0.7, 0)
			* CFrame.new(0, 0, L * 0.08), 1, nil, 0.45)
		if def.shape == "tall" then
			-- angelfish feelers
			local feel = mk(model, Vector3.new(0.015, 0.015, L * 0.8), finCol)
			add(feel, CFrame.new(sx * Wd * 0.08, -H * 0.3, -L * 0.1) * CFrame.Angles(1.2, 0, 0) * CFrame.new(0, 0, L * 0.4), 2)
		end
	end
	return model, pieces
end

-- Spine poses for this frame: segment k bends `wag * SEG_W[k]` around SEG_Z[k], chained head->tail.
local segCF = table.create(5)
-- Adds the fish's parts and their target CFrames to `parts` / `cfs` (moved later in one BulkMoveTo).
function FishModel.pose(model: Model, pieces, cf: CFrame, wag: number, parts, cfs)
	local L = model:GetAttribute("Len") or 1
	local prev = cf
	segCF[1] = cf
	for k = 2, 5 do
		local z = SEG_Z[k] * L
		local a = wag * (SEG_W[k] - SEG_W[k - 1])
		prev = prev * CFrame.new(0, 0, z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -z)
		segCF[k] = prev
	end
	for _, pc in pieces do
		table.insert(parts, pc[1])
		table.insert(cfs, segCF[pc[3]] * pc[2])
	end
end

-- convenience: place one fish right away
function FishModel.place(model: Model, pieces, cf: CFrame, wag: number)
	local parts, cfs = {}, {}
	FishModel.pose(model, pieces, cf, wag, parts, cfs)
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

return FishModel
