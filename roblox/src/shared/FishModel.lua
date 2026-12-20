--!nonstrict
-- Builds a little fish out of parts. Returns the model plus the parts and their offsets from the
-- body, so the client can swim it around and wag the tail every frame cheaply.

local FishModel = {}

local function part(parent: Instance, size: Vector3, color: Color3, mesh: Enum.MeshType?): BasePart
	local p = Instance.new("Part")
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if mesh then
		local m = Instance.new("SpecialMesh")
		m.MeshType = mesh
		m.Parent = p
	end
	p.Parent = parent
	return p
end

-- def: a Config.FISH entry. scale: 1 for adults, smaller for fry.
-- returns model, list of { part, offsetCFrame, isTail }
function FishModel.build(def, scale: number)
	local L = def.size * scale
	local model = Instance.new("Model")
	model.Name = def.id
	local w, h = L * 0.32, L * 0.42
	if def.shape == "tall" then
		w, h = L * 0.22, L * 0.95
	elseif def.shape == "round" then
		w, h = L * 0.42, L * 0.55
	elseif def.shape == "flat" then
		w, h = L * 0.45, L * 0.28
	elseif def.shape == "long" then
		w, h = L * 0.18, L * 0.22
	elseif def.shape == "shrimp" then
		w, h = L * 0.3, L * 0.35
	end
	local pieces = {}
	local body = part(model, Vector3.new(w, h, L), def.c1, Enum.MeshType.Sphere)
	body.Name = "Body"
	model.PrimaryPart = body
	local function add(p: BasePart, off: CFrame, tail: boolean?)
		table.insert(pieces, { p, off, tail == true })
	end
	-- belly / side stripe in the second colour
	local belly = part(model, Vector3.new(w * 0.85, h * 0.5, L * 0.7), def.c2, Enum.MeshType.Sphere)
	add(belly, CFrame.new(0, -h * 0.18, 0.02 * L))
	if def.shape == "shrimp" then
		-- curled body segments and feelers
		for i = 1, 3 do
			local s = part(model, Vector3.new(w * (1 - i * 0.2), h * (1 - i * 0.2), L * 0.3), def.c1, Enum.MeshType.Sphere)
			add(s, CFrame.new(0, -i * h * 0.12, L * (0.3 + i * 0.15)), i == 3)
		end
		local feel = part(model, Vector3.new(0.02, 0.02, L * 0.8), def.c2)
		add(feel, CFrame.new(0, h * 0.2, -L * 0.7) * CFrame.Angles(0.4, 0, 0))
	else
		-- tail fin: two angled lobes, translucent at the edges
		local tl = L * (def.shape == "fancy" and 0.7 or 0.38)
		local th = h * (def.shape == "fancy" and 1.6 or 1.1)
		for _, sgn in { 1, -1 } do
			local lobe = part(model, Vector3.new(0.03, th * 0.55, tl), def.c2)
			lobe.Transparency = def.shape == "fancy" and 0.15 or 0.25
			add(lobe, CFrame.new(0, sgn * th * 0.18, L * 0.5 + tl * 0.42) * CFrame.Angles(sgn * 0.45, 0, 0), true)
		end
		-- dorsal fin
		local dh = h * (def.shape == "tall" and 0.9 or (def.shape == "fancy" and 0.8 or 0.45))
		local dorsal = part(model, Vector3.new(0.03, dh, L * 0.35), def.c2)
		dorsal.Transparency = 0.2
		add(dorsal, CFrame.new(0, h * 0.42 + dh * 0.3, L * 0.05) * CFrame.Angles(-0.35, 0, 0))
		-- pectoral fins
		for _, sgn in { 1, -1 } do
			local pec = part(model, Vector3.new(0.02, h * 0.3, L * 0.2), def.c2)
			pec.Transparency = 0.3
			add(pec, CFrame.new(sgn * w * 0.45, -h * 0.1, -L * 0.1) * CFrame.Angles(0, sgn * 0.6, 0))
		end
		if def.shape == "tall" then
			-- long trailing belly fin of angelfish / discus
			local anal = part(model, Vector3.new(0.03, h * 0.6, L * 0.3), def.c2)
			anal.Transparency = 0.2
			add(anal, CFrame.new(0, -h * 0.55, L * 0.12) * CFrame.Angles(0.35, 0, 0))
		end
	end
	-- eyes
	for _, sgn in { 1, -1 } do
		local eye = part(model, Vector3.new(L * 0.08, L * 0.08, L * 0.08), Color3.new(0.05, 0.05, 0.05), Enum.MeshType.Sphere)
		add(eye, CFrame.new(sgn * w * 0.38, h * 0.12, -L * 0.36))
		local glint = part(model, Vector3.new(L * 0.03, L * 0.03, L * 0.03), Color3.new(1, 1, 1), Enum.MeshType.Sphere)
		add(glint, CFrame.new(sgn * w * 0.45, h * 0.15, -L * 0.39))
	end
	return model, pieces
end

-- place the fish: body at cf, tail wagging by `wag` radians
function FishModel.place(model: Model, pieces, cf: CFrame, wag: number)
	local body = model.PrimaryPart :: BasePart
	body.CFrame = cf
	for _, pc in pieces do
		local p, off, tail = pc[1], pc[2], pc[3]
		if tail then
			p.CFrame = cf * CFrame.new(0, 0, body.Size.Z * 0.45) * CFrame.Angles(0, wag, 0) * CFrame.new(0, 0, -body.Size.Z * 0.45) * off
		else
			p.CFrame = cf * off
		end
	end
end

return FishModel
