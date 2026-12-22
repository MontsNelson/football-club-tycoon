--!strict
-- Every power is an object on a stand in front of your stadium: walk up to it to buy it with coins,
-- put it on or upgrade it. The power you have on also floats at your shoulder, so everyone can see it.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Net = require(ReplicatedStorage.Shared.Net)
local Build = require(script.Parent.Build)
local Data = require(script.Parent.Data)
local Plots = require(script.Parent.Plots)
local Powers = require(script.Parent.Powers)

local NotifyR = Net.event("Notify")
local C = Build.Colors
local NEON, METAL, GLASS = Enum.Material.Neon, Enum.Material.Metal, Enum.Material.Glass
local BALL, CYL = Enum.PartType.Ball, Enum.PartType.Cylinder

local PowerStands = {}

-- Two rows of four, left and right of the way in (plot-local x, all at STAND_Z).
local STAND_X = { -13, -19, -25, -31, 13, 19, 25, 31 }
local STAND_Z = 90

type Stand = { base: BasePart, label: TextLabel, prompt: ProximityPrompt }
local stands: { [Player]: { [string]: Stand } } = {}

local ORDER: { string } = {}
for id in Config.Powers do
	table.insert(ORDER, id)
end
table.sort(ORDER, function(a, b)
	return Config.Powers[a].order < Config.Powers[b].order
end)

---------------------------------------------------------------- the objects
-- Each object is about 4 studs big at scale 1, centred on cf.
type Add = (size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?) -> BasePart

local function ring(add: Add, radius: number, y: number, thick: number, color: Color3, material: Enum.Material, n: number)
	for i = 1, n do
		local a = i / n * math.pi * 2
		add(Vector3.new(thick, thick, radius * 2 * math.pi / n * 1.1), CFrame.new(math.cos(a) * radius, y, math.sin(a) * radius) * CFrame.Angles(0, -a, 0), color, material)
	end
end

local DARK = Color3.fromRGB(25, 25, 30)
local SHAPES: { [string]: (Add) -> () } = {
	FireShot = function(add) -- a burning football
		local ball = add(Vector3.one * 2.8, CFrame.new(0, 0, 0), C.White, nil, BALL)
		for i = 0, 5 do
			local a = i / 6 * math.pi * 2
			add(Vector3.one * 0.8, CFrame.new(math.cos(a) * 1.15, if i % 2 == 0 then 0.5 else -0.5, math.sin(a) * 1.15), DARK, nil, BALL)
		end
		local fire = Instance.new("Fire")
		fire.Size = 5 * ball.Size.X / 2.8
		fire.Heat = 8
		fire.Parent = ball
	end,
	LightningDash = function(add) -- a lightning bolt
		local y = Color3.fromRGB(255, 225, 60)
		add(Vector3.new(0.9, 2.4, 0.6), CFrame.new(0.5, 1.2, 0) * CFrame.Angles(0, 0, math.rad(-28)), y, NEON)
		add(Vector3.new(2, 0.7, 0.6), CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.rad(8)), y, NEON)
		add(Vector3.new(0.8, 2.4, 0.6), CFrame.new(-0.4, -1.1, 0) * CFrame.Angles(0, 0, math.rad(-28)), y, NEON)
	end,
	SpeedBurst = function(add) -- a boot with wings
		local blue = Color3.fromRGB(60, 170, 255)
		add(Vector3.new(1.2, 0.9, 2.8), CFrame.new(0, -0.7, -0.2), blue)
		add(Vector3.new(1.1, 1.6, 1.1), CFrame.new(0, 0.3, 0.6), blue)
		add(Vector3.new(1.3, 0.25, 2.9), CFrame.new(0, -1.25, -0.2), DARK)
		for _, dx in { -1, 1 } do
			for i = 0, 2 do
				add(Vector3.new(0.15, 0.45, 1.8 - i * 0.4), CFrame.new(dx * 0.8, 0.7 - i * 0.45, 1.5 - i * 0.2) * CFrame.Angles(math.rad(-25), 0, 0), C.White, NEON)
			end
		end
	end,
	IceTackle = function(add) -- ice crystals
		local ice = Color3.fromRGB(150, 225, 255)
		add(Vector3.new(1.1, 3.6, 1.1), CFrame.new(0, 0.2, 0) * CFrame.Angles(0, math.rad(45), 0), ice, GLASS)
		for i = 0, 3 do
			local a = i / 4 * math.pi * 2
			add(Vector3.new(0.7, 2.2, 0.7), CFrame.new(math.cos(a) * 0.9, -0.6, math.sin(a) * 0.9) * CFrame.Angles(math.sin(a) * 0.5, 0, -math.cos(a) * 0.5), ice, if i % 2 == 0 then NEON else GLASS)
		end
	end,
	CurveShot = function(add) -- a ball with a ring swinging round it
		add(Vector3.one * 1.9, CFrame.new(), C.White, nil, BALL)
		add(Vector3.one * 0.9, CFrame.new(0, 0.2, -0.6), DARK, nil, BALL)
		for i = 0, 11 do
			local a = i / 14 * math.pi * 2
			add(Vector3.new(0.35, 0.35, 0.95), CFrame.new(math.cos(a) * 1.9, -0.8 + i * 0.15, math.sin(a) * 1.9) * CFrame.Angles(0, -a, 0), Color3.fromRGB(190, 90, 255), NEON)
		end
	end,
	MagnetControl = function(add) -- a horseshoe magnet
		for i = 0, 6 do
			local a = i / 6 * math.pi
			add(Vector3.new(0.9, 0.85, 0.9), CFrame.new(math.cos(a) * 1.3, 0.3 + math.sin(a) * 1.3, 0) * CFrame.Angles(0, 0, a), Color3.fromRGB(225, 45, 50))
		end
		for _, dx in { -1.3, 1.3 } do
			add(Vector3.new(0.9, 1.1, 0.9), CFrame.new(dx, -0.5, 0), Color3.fromRGB(225, 45, 50))
			add(Vector3.new(0.92, 0.7, 0.92), CFrame.new(dx, -1.4, 0), C.White, METAL)
		end
	end,
	TornadoDribble = function(add) -- a whirlwind
		for i = 0, 4 do
			ring(add, 0.4 + i * 0.4, -1.7 + i * 0.85, 0.4, if i % 2 == 0 then Color3.fromRGB(205, 235, 255) else Color3.fromRGB(130, 180, 215), NEON, 8)
		end
	end,
	GiantKeeper = function(add) -- a huge keeper glove
		local green = Color3.fromRGB(60, 210, 110)
		add(Vector3.new(2.2, 2, 0.9), CFrame.new(0, -0.3, 0), green)
		for i = 0, 3 do
			add(Vector3.new(0.48, 1.5, 0.8), CFrame.new(-0.84 + i * 0.56, 1.3, 0), C.White)
		end
		add(Vector3.new(0.6, 1.4, 0.8), CFrame.new(1.4, 0.1, 0) * CFrame.Angles(0, 0, math.rad(-40)), C.White)
		add(Vector3.new(1.9, 0.7, 1), CFrame.new(0, -1.6, 0), DARK)
	end,
}

local function makeObject(id: string, cf: CFrame, scale: number): Model
	local m = Instance.new("Model")
	m.Name = "PowerObject"
	local core = Build.part(m, Vector3.one * 0.2, cf, C.White, { name = "Core", transparency = 1, collide = false })
	m.PrimaryPart = core
	local shape = SHAPES[id]
	if shape then
		shape(function(size, offset, color, material, partShape)
			local p = Build.part(m, size * scale, cf * CFrame.new(offset.Position * scale) * offset.Rotation, color, { material = material, shape = partShape, collide = false })
			p.CanQuery = false
			p.CastShadow = false
			return p
		end)
	end
	return m
end

---------------------------------------------------------------- at your shoulder
local function wear(player: Player)
	local char = player.Character
	local d = Data.get(player)
	if not char or not d then
		return
	end
	local old = char:FindFirstChild("PowerObject")
	if old then
		old:Destroy()
	end
	local torso = (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")) :: BasePart?
	if not torso then
		return
	end
	local m = makeObject(d.Equipped, torso.CFrame * CFrame.new(torso.Size.X / 2 + 0.3, torso.Size.Y / 2 + 0.7, torso.Size.Z / 2 + 0.2), 0.32) -- above the shoulder, clear of the shirt number
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			p.Massless = true
			local w = Instance.new("WeldConstraint")
			w.Part0 = torso
			w.Part1 = p
			w.Parent = p
			p.Anchored = false
		end
	end
	m.Parent = char
end

---------------------------------------------------------------- the stands
local function update(player: Player)
	local mine = stands[player]
	local d = Data.get(player)
	local theme = Plots.themeOf(player)
	if not mine or not d or not theme then
		return
	end
	for id, st in mine do
		local def = Config.Powers[id]
		local level = d.Powers[id]
		local on = d.Equipped == id
		local line: string
		if not level then
			line = Format.cash(def.unlockCash)
			st.prompt.ActionText = `Buy ({Format.cash(def.unlockCash)})`
		elseif not on then
			line = `Yours · Lv {level}`
			st.prompt.ActionText = "Use this power"
		elseif level < def.maxLevel then
			local cost = Config.powerUpgradeCost(id, level)
			line = `ON · Lv {level} · next {Format.cash(cost)}`
			st.prompt.ActionText = `Upgrade ({Format.cash(cost)})`
		else
			line = "ON · MAX ⭐"
			st.prompt.ActionText = "Max level"
		end
		st.label.Text = `{def.icon} {def.name}\n{line}`
		st.label.TextColor3 = if on then C.Yellow elseif level then Color3.fromRGB(150, 255, 160) else C.White
		st.base.Color = if on then C.Yellow elseif level then theme.primary else C.Dark
		st.base.Material = if on then NEON else METAL
	end
end

local function use(player: Player, who: Player, id: string)
	if who ~= player then
		NotifyR:FireClient(who, { text = "These powers belong to another club. Visit your own!", kind = "error" })
		return
	end
	local d = Data.get(player)
	if not d then
		return
	end
	if not d.Powers[id] then
		Powers.act(player, "unlock", id)
	elseif d.Equipped ~= id then
		Powers.act(player, "equip", id)
	else
		Powers.act(player, "upgrade", id)
	end
end

local function build(player: Player)
	local slot = Plots.slotOf(player)
	if not slot then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "PowerStands"
	local mine: { [string]: Stand } = {}
	for i, id in ORDER do
		local x = STAND_X[i]
		if not x then
			warn("[PowerStands] no place for", id)
			break
		end
		local cf = slot.cf * CFrame.new(x, 0, STAND_Z)
		local up = CFrame.Angles(0, 0, math.rad(90))
		Build.part(folder, Vector3.new(0.5, 4.4, 4.4), cf * CFrame.new(0, 0.25, 0) * up, C.Concrete, { shape = CYL, material = Enum.Material.Marble })
		local base = Build.part(folder, Vector3.new(1.6, 3.2, 3.2), cf * CFrame.new(0, 1.3, 0) * up, C.Dark, { shape = CYL, material = METAL })
		local object = makeObject(id, cf * CFrame.new(0, 4.6, 0), 0.9)
		object.Parent = folder
		CollectionService:AddTag(object, "PowerObject") -- players' screens make it turn (PowersUI.luau)
		local label = Build.billboard(object.PrimaryPart :: BasePart, "", 3.3, nil, 22)
		-- sized in studs, so the names of the stands never run into each other
		local bb = label.Parent :: BillboardGui
		bb.Size = UDim2.fromScale(5.6, 1.7)
		bb.MaxDistance = 90
		local cap = label:FindFirstChildOfClass("UITextSizeConstraint")
		if cap then
			cap:Destroy()
		end
		local prompt = Instance.new("ProximityPrompt")
		prompt.ObjectText = Config.Powers[id].name
		prompt.HoldDuration = 0.3
		prompt.MaxActivationDistance = 7
		prompt.RequiresLineOfSight = false
		prompt.Parent = base
		prompt.Triggered:Connect(function(who)
			use(player, who, id)
		end)
		mine[id] = { base = base, label = label, prompt = prompt }
	end
	folder.Parent = slot.pads
	stands[player] = mine
	update(player)
end

function PowerStands.init()
	Powers.onChanged = function(player: Player)
		update(player)
		wear(player)
	end
	Data.Loaded:Connect(function(player: Player, _d: Data.PlayerData)
		local t0 = os.clock()
		while not Plots.slotOf(player) and player.Parent and os.clock() - t0 < 10 do
			task.wait(0.2)
		end
		if not player.Parent then
			return
		end
		build(player)
		player.CharacterAdded:Connect(function(char)
			char:WaitForChild("HumanoidRootPart", 10)
			task.wait(0.6)
			wear(player)
		end)
		wear(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		stands[player] = nil -- the parts go with the plot's Pads folder
	end)
end

PowerStands.update = update

return PowerStands
