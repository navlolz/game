--!nonstrict
-- Shared helpers for customer and staff characters: make a real Roblox avatar rig and walk it around.

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")

local Npc = {}

local GROUP = "FishStoreNPC"
pcall(function()
	PhysicsService:RegisterCollisionGroup(GROUP)
end)
pcall(function()
	PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, false)
	PhysicsService:CollisionGroupSetCollidable(GROUP, "Default", true)
end)

local SKIN = {
	Color3.fromRGB(255, 220, 190), Color3.fromRGB(234, 192, 150), Color3.fromRGB(198, 150, 110),
	Color3.fromRGB(160, 110, 75), Color3.fromRGB(110, 75, 50), Color3.fromRGB(80, 55, 40),
}
local CLOTHES = {
	Color3.fromRGB(40, 90, 160), Color3.fromRGB(170, 40, 50), Color3.fromRGB(40, 120, 70), Color3.fromRGB(230, 180, 40),
	Color3.fromRGB(110, 60, 150), Color3.fromRGB(240, 240, 240), Color3.fromRGB(40, 40, 45), Color3.fromRGB(230, 120, 40),
	Color3.fromRGB(90, 160, 200), Color3.fromRGB(150, 110, 80),
}

-- Roblox's own default R15 animations (usable in any game)
local ANIM = {
	walk = "rbxassetid://507777826",
	idle = "rbxassetid://507766388",
}

-- Plays a walk cycle while the character moves (sped up or slowed to match its speed) and the
-- idle breathing animation while it stands. Script-made rigs have no Animate script, so do it here;
-- animations played by the server's Animator show for every player.
function Npc.animate(hum: Humanoid)
	local animator = hum:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = hum
	end
	local function load(id: string, prio: Enum.AnimationPriority)
		local a = Instance.new("Animation")
		a.AnimationId = id
		local ok, track = pcall(function()
			return (animator :: Animator):LoadAnimation(a)
		end)
		if ok and track then
			track.Priority = prio
			track.Looped = true
			return track
		end
		return nil
	end
	local walk = load(ANIM.walk, Enum.AnimationPriority.Movement)
	local idle = load(ANIM.idle, Enum.AnimationPriority.Idle)
	if idle then
		idle:Play(0.2)
	end
	local moving = false
	hum.Running:Connect(function(speed: number)
		if not walk then
			return
		end
		if speed > 0.5 then
			if not moving then
				moving = true
				walk:Play(0.15)
			end
			-- the default walk is made for 16 studs/s; match the feet to the real speed
			walk:AdjustSpeed(speed / 14.5)
		elseif moving then
			moving = false
			walk:Stop(0.2)
		end
	end)
end

-- Builds an R15 avatar with random skin and clothing colours. `uniform` gives staff a shirt colour.
function Npc.make(name: string, cf: CFrame, uniform: Color3?): Model?
	local desc = Instance.new("HumanoidDescription")
	local skin = SKIN[math.random(#SKIN)]
	desc.HeadColor = skin
	desc.LeftArmColor = skin
	desc.RightArmColor = skin
	local top = uniform or CLOTHES[math.random(#CLOTHES)]
	local legs = CLOTHES[math.random(#CLOTHES)]
	desc.TorsoColor = top
	desc.LeftLegColor = legs
	desc.RightLegColor = legs
	local ok, rig = pcall(function()
		return (Players :: any):CreateHumanoidModelFromDescriptionAsync(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok or not rig then
		ok, rig = pcall(function()
			return (Players :: any):CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
		end)
	end
	if not ok or not rig then
		warn("Fish Store: couldn't make an NPC rig: " .. tostring(rig))
		return nil
	end
	rig.Name = name
	-- arms/hands keep the torso colour so they look like sleeves on staff
	if uniform then
		for _, p in rig:GetDescendants() do
			if p:IsA("BasePart") and (p.Name:find("UpperArm")) then
				p.Color = uniform
			end
		end
	end
	local hum = rig:FindFirstChildOfClass("Humanoid") :: Humanoid
	hum.WalkSpeed = 10
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	for _, p in rig:GetDescendants() do
		if p:IsA("BasePart") then
			p.CollisionGroup = GROUP
		end
	end
	rig:PivotTo(cf + Vector3.new(0, 2.5, 0))
	rig.Parent = workspace
	local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	Npc.animate(hum)
	return rig
end

-- Walks to a point; returns true if it arrived. Gives up after `timeout` seconds and snaps there.
function Npc.walk(rig: Model, target: Vector3, timeout: number?): boolean
	if not rig or not rig.Parent then
		return false
	end
	local hum = rig:FindFirstChildOfClass("Humanoid")
	local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not root then
		return false
	end
	local limit = os.clock() + (timeout or 12)
	hum:MoveTo(target)
	while rig.Parent and os.clock() < limit do
		local flat = Vector3.new(root.Position.X - target.X, 0, root.Position.Z - target.Z)
		if flat.Magnitude < 1.6 then
			return true
		end
		task.wait(0.15)
		hum:MoveTo(target) -- MoveTo times out after 8s on its own, so keep re-issuing it
	end
	if rig.Parent then
		rig:PivotTo(CFrame.new(target + Vector3.new(0, 2.5, 0)) * root.CFrame.Rotation)
	end
	return false
end

function Npc.face(rig: Model, point: Vector3)
	local root = rig and rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local p = root.Position
		root.CFrame = CFrame.lookAt(p, Vector3.new(point.X, p.Y, point.Z))
	end
end

-- a speech bubble above the head for a few seconds
function Npc.say(rig: Model, text: string, color: Color3?)
	local head = rig and rig:FindFirstChild("Head")
	if not head then
		return
	end
	local old = head:FindFirstChild("Bubble")
	if old then
		old:Destroy()
	end
	local g = Instance.new("BillboardGui")
	g.Name = "Bubble"
	g.Size = UDim2.fromOffset(220, 46)
	g.StudsOffset = Vector3.new(0, 2.6, 0)
	g.AlwaysOnTop = true
	g.MaxDistance = 70
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundColor3 = Color3.new(1, 1, 1)
	t.BackgroundTransparency = 0.1
	t.TextColor3 = color or Color3.fromRGB(30, 30, 30)
	t.Font = Enum.Font.GothamMedium
	t.TextScaled = true
	t.Text = text
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = t
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = t
	t.Parent = g
	g.Parent = head
	task.delay(3, function()
		if g.Parent then
			g:Destroy()
		end
	end)
end

-- name tag for staff
function Npc.tag(rig: Model, text: string)
	local head = rig and rig:FindFirstChild("Head")
	if not head then
		return
	end
	local g = Instance.new("BillboardGui")
	g.Size = UDim2.fromOffset(160, 24)
	g.StudsOffset = Vector3.new(0, 1.8, 0)
	g.MaxDistance = 50
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.4
	t.Font = Enum.Font.GothamBold
	t.TextScaled = true
	t.Text = text
	t.Parent = g
	g.Parent = head
end

return Npc
