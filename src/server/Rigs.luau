--!strict
-- Humanoid rigs for CPU players, keepers and the footballers that train on your plot.
-- The template is fetched once at startup (with timeout); a hand-built R6 rig is the
-- fallback, so a slow avatar service can never block a match or a plot from loading.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Rigs = {}

local rigTemplate: Model? = nil

local function buildFallbackRig(): Model
	local m = Instance.new("Model")
	local function p(name: string, size: Vector3): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.Material = Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = m
		return part
	end
	local root = p("HumanoidRootPart", Vector3.new(2, 2, 1))
	root.Transparency = 1
	local torso = p("Torso", Vector3.new(2, 2, 1))
	local head = p("Head", Vector3.new(2, 1, 1))
	local la = p("Left Arm", Vector3.new(1, 2, 1))
	local ra = p("Right Arm", Vector3.new(1, 2, 1))
	local ll = p("Left Leg", Vector3.new(1, 2, 1))
	local rl = p("Right Leg", Vector3.new(1, 2, 1))
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Head
	mesh.Scale = Vector3.new(1.25, 1.25, 1.25)
	mesh.Parent = head
	local function joint(name: string, p0: BasePart, p1: BasePart, c0: CFrame, c1: CFrame)
		local j = Instance.new("Motor6D")
		j.Name = name
		j.Part0 = p0
		j.Part1 = p1
		j.C0 = c0
		j.C1 = c1
		j.Parent = p0
	end
	joint("RootJoint", root, torso, CFrame.new(), CFrame.new())
	joint("Neck", torso, head, CFrame.new(0, 1, 0), CFrame.new(0, -0.5, 0))
	joint("Left Shoulder", torso, la, CFrame.new(-1, 0.5, 0), CFrame.new(0.5, 0.5, 0))
	joint("Right Shoulder", torso, ra, CFrame.new(1, 0.5, 0), CFrame.new(-0.5, 0.5, 0))
	joint("Left Hip", torso, ll, CFrame.new(-1, -1, 0), CFrame.new(-0.5, 1, 0))
	joint("Right Hip", torso, rl, CFrame.new(1, -1, 0), CFrame.new(0.5, 1, 0))
	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R6
	hum.Parent = m
	m.PrimaryPart = root
	return m
end

-- Rounded classic body ("Man" parts) instead of the default blocks. If Roblox can't load these
-- parts, the plain default body is used, so a match can always start.
local function roundedBody(): HumanoidDescription
	local d = Instance.new("HumanoidDescription")
	d.Torso = 86500008
	d.RightArm = 86500036
	d.LeftArm = 86500054
	d.LeftLeg = 86500064
	d.RightLeg = 86500078
	return d
end

function Rigs.prefetch()
	local loaded = false
	task.spawn(function()
		for _, make in { roundedBody, function(): HumanoidDescription
			return Instance.new("HumanoidDescription")
		end } do
			local ok, rig = pcall(function()
				return Players:CreateHumanoidModelFromDescription(make(), Enum.HumanoidRigType.R15)
			end)
			if ok and rig then
				-- replaces the built-in rig if that one had to be used while waiting
				rigTemplate = rig
				loaded = true
				return
			end
			warn("[Rigs] body didn't load, trying a simpler one:", rig)
		end
	end)
	task.delay(6, function()
		if not loaded and not rigTemplate then
			warn("[Match] avatar service slow; using built-in rig")
			rigTemplate = buildFallbackRig()
		end
	end)
end

---------------------------------------------------------------- hair
local HAIR_COLORS = {
	Color3.fromRGB(35, 25, 20), Color3.fromRGB(70, 42, 25), Color3.fromRGB(120, 75, 35),
	Color3.fromRGB(225, 180, 90), Color3.fromRGB(165, 65, 30), Color3.fromRGB(20, 20, 25),
}

-- Each style is a list of round pieces: { offset x, y, z, size x, y, z } in head units (1 = head size). -Z is the face.
local HAIR: { { { number } } } = {
	{ { 0, 0.3, 0.06, 1.08, 0.62, 1.06 } }, -- short
	{ { 0, 0.32, 0.08, 1.12, 0.66, 1.08 }, { 0, 0.52, -0.3, 0.8, 0.36, 0.5 } }, -- quiff
	{ { 0, 0.36, 0.05, 1.3, 0.95, 1.25 } }, -- afro
	{ { 0, 0.52, -0.2, 0.26, 0.46, 0.5 }, { 0, 0.6, 0.08, 0.26, 0.46, 0.5 }, { 0, 0.42, 0.36, 0.26, 0.46, 0.5 } }, -- mohawk
	{ { 0, 0.3, 0.08, 1.1, 0.64, 1.08 }, { 0, 0.2, 0.62, 0.36, 0.36, 0.36 }, { 0, -0.12, 0.72, 0.26, 0.6, 0.26 } }, -- ponytail
	{ { 0, 0.3, 0.1, 1.14, 0.66, 1.08 }, { 0, -0.12, 0.38, 1.0, 0.9, 0.42 } }, -- long
	{}, -- bald
}

-- The same name always gets the same hair, so every footballer is easy to recognise.
local function hash(text: string): number
	local h = 7
	for i = 1, #text do
		h = (h * 31 + string.byte(text, i)) % 1000003
	end
	return h
end

local function addHair(rig: Model, name: string)
	local head = rig:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local h = hash(name)
	local color = HAIR_COLORS[h // 7 % #HAIR_COLORS + 1]
	-- the block head is wider than it looks, so size the hair from its height
	local unit = head.Size.Y
	for _, piece in HAIR[h % #HAIR + 1] do
		local p = Instance.new("Part")
		p.Name = "Hair"
		p.Size = Vector3.new(piece[4], piece[5], piece[6]) * unit
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.CastShadow = false
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
		p.CFrame = head.CFrame * CFrame.new(Vector3.new(piece[1], piece[2], piece[3]) * unit)
		local w = Instance.new("WeldConstraint")
		w.Part0 = head
		w.Part1 = p
		w.Parent = p
		p.Parent = rig
	end
end

function Rigs.color(rig: Model, primary: Color3, secondary: Color3, skin: Color3)
	for _, d in rig:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
			local n = d.Name
			if string.find(n, "Torso") then
				d.Color = primary
			elseif string.find(n, "Leg") or string.find(n, "Foot") then
				d.Color = secondary
			else
				d.Color = skin
			end
		elseif d:IsA("BodyColors") or d:IsA("Accessory") or d:IsA("Shirt") or d:IsA("Pants") then
			d:Destroy()
		end
	end
end

function Rigs.make(name: string, primary: Color3, secondary: Color3, skin: Color3): Model?
	local t0 = os.clock()
	while not rigTemplate and os.clock() - t0 < 7 do
		task.wait(0.1)
	end
	local template = rigTemplate or buildFallbackRig()
	local rig = template:Clone()
	rig.Name = name
	Rigs.color(rig, primary, secondary, skin)
	addHair(rig, name)
	local hum = rig:FindFirstChildOfClass("Humanoid") :: Humanoid
	hum.DisplayName = name
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	hum.NameDisplayDistance = 60
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.BreakJointsOnDeath = false
	for _, st in { Enum.HumanoidStateType.FallingDown, Enum.HumanoidStateType.Ragdoll, Enum.HumanoidStateType.Seated } do
		hum:SetStateEnabled(st, false)
	end
	if not hum:FindFirstChildOfClass("Animator") then
		Instance.new("Animator").Parent = hum
	end
	CollectionService:AddTag(rig, "FP_Npc") -- clients animate it (NpcAnim)
	return rig
end

return Rigs
