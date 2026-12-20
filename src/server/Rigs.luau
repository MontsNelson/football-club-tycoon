--!strict
-- Humanoid rigs for CPU players, keepers and the footballers that train on your plot.
-- The template is fetched once at startup (with timeout); a hand-built R6 rig is the
-- fallback, so a slow avatar service can never block a match or a plot from loading.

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

function Rigs.prefetch()
	local done = false
	task.spawn(function()
		local ok, rig = pcall(function()
			return Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
		end)
		if ok and rig and not rigTemplate then
			rigTemplate = rig
		end
		done = true
	end)
	task.delay(6, function()
		if not done and not rigTemplate then
			warn("[Match] avatar service slow; using built-in rig")
			rigTemplate = buildFallbackRig()
		end
	end)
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
	local hum = rig:FindFirstChildOfClass("Humanoid") :: Humanoid
	hum.DisplayName = name
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	hum.NameDisplayDistance = 60
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.BreakJointsOnDeath = false
	for _, st in { Enum.HumanoidStateType.FallingDown, Enum.HumanoidStateType.Ragdoll, Enum.HumanoidStateType.Seated } do
		hum:SetStateEnabled(st, false)
	end
	return rig
end

return Rigs
