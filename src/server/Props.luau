--!strict
-- Decorations made from free Creator Store models (ServerStorage.Toolbox, scripts already removed).
-- Each entry is placed when its facility is owned and the club has reached its tier.
-- Club tier grows with the number of facilities owned, so decorations get nicer as the club grows.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Props = {}

export type Entry = {
	facility: string,
	model: string, -- "area/Name" inside ServerStorage.Toolbox
	child: string?, -- pick one child of a pack (by name)
	pos: { number }, -- plot-local x, y (ground under the model), z
	yaw: number?, -- degrees
	size: number, -- largest side of the model, in studs
	minTier: number?,
	maxTier: number?,
	collide: boolean?,
	boss: string?, -- a cup: only shown once this trophy boss is beaten (Config.Bosses)
}

-- Set by the server start-up: a player asks to play a trophy boss.
Props.onBoss = function(_player: Player, _id: string) end

-- Facilities owned -> club tier (1..3).
Props.TierAt = { 0, 12, 24 }

function Props.tier(owned: number): number
	local t = 1
	for i, need in Props.TierAt do
		if owned >= need then
			t = i
		end
	end
	return t
end

local F = 0.4 -- floor height inside walk-in rooms

Props.List = {
	-- tickets
	{ facility = "TicketBooth", model = "tickets/Turnstile1", pos = { 24, 0, 57 }, size = 5 },
	{ facility = "TicketBooth", model = "tickets/Turnstile1", pos = { 40, 0, 57 }, size = 5 },
	{ facility = "TicketGates", model = "tickets/Turnstile2", pos = { -14, 0, 104 }, size = 5 },
	{ facility = "TicketGates", model = "tickets/Turnstile2", pos = { 14, 0, 104 }, size = 5 },
	-- pitch
	{ facility = "GrassPitch", model = "pitch/CornerFlag", pos = { -24.5, 0, -44.5 }, size = 4 },
	{ facility = "GrassPitch", model = "pitch/CornerFlag", pos = { 24.5, 0, -44.5 }, size = 4 },
	{ facility = "GrassPitch", model = "pitch/CornerFlag", pos = { -24.5, 0, 24.5 }, size = 4 },
	{ facility = "GrassPitch", model = "pitch/CornerFlag", pos = { 24.5, 0, 24.5 }, size = 4 },
	{ facility = "Academy", model = "pitch/Goal1", pos = { 0, 0, -97 }, yaw = 180, size = 8, collide = true },
	-- training ground (Practice Goals): benches on the two sides, a ball in the middle, corner flags and small bleachers
	{ facility = "PracticeGoals", model = "locker/Bench", pos = { -55, 0, -72 }, yaw = 180, size = 8, collide = true },
	{ facility = "PracticeGoals", model = "locker/Bench", pos = { -55, 0, -102 }, yaw = 0, size = 8, collide = true },
	{ facility = "PracticeGoals", model = "pitch/SoccerBall", pos = { -54, 0, -87 }, size = 1.8 },
	{ facility = "PracticeGoals", model = "pitch/CornerFlag", pos = { -62, 0, -104 }, size = 4 },
	{ facility = "PracticeGoals", model = "pitch/CornerFlag", pos = { -62, 0, -70 }, size = 4 },
	{ facility = "PracticeGoals", model = "stands/Bleachers", pos = { -48, 0, -87 }, yaw = 0, size = 18, collide = true },
	-- snacks and drinks
	{ facility = "SnackKiosk", model = "drinks/VendingBloxy", pos = { 47, 0, 32 }, yaw = 90, size = 7, collide = true },
	{ facility = "SnackKiosk", model = "food/PopcornBox", pos = { 57, 6.25, 35 }, size = 1.6 },
	{ facility = "SnackKiosk", model = "drinks/SodaCupRed", pos = { 53, 6.25, 35 }, size = 1.4 },
	{ facility = "SnackKiosk", model = "food/Fries", pos = { 51, 6.25, 35 }, size = 1.3 },
	{ facility = "SnackKiosk", model = "drinks/SodaCupStriped", pos = { 59, 6.25, 35 }, size = 1.3 },
	{ facility = "SnackKiosk", model = "food/PopcornCart", pos = { 46, 0, 42 }, yaw = 90, size = 9, minTier = 2, collide = true },
	{ facility = "BurgerStand", model = "food/HotDogStand", pos = { 76, 0, 14 }, yaw = 180, size = 7, collide = true },
	{ facility = "BurgerStand", model = "drinks/VendingSoda", pos = { 53.5, 0, 12 }, yaw = 90, size = 8, minTier = 2, collide = true },
	{ facility = "Fountain", model = "food/PopcornCart", pos = { 28, 0, 68 }, yaw = 90, size = 8, collide = true },
	{ facility = "SmallStand", model = "drinks/VendingBloxy", pos = { -48, 0, 30 }, yaw = 180, size = 7, collide = true },
	{ facility = "EastStand", model = "drinks/VendingSoda", pos = { 60, 0, -8 }, yaw = -90, size = 8, minTier = 2, collide = true },
	-- fan shop and merch
	{ facility = "FanShop", model = "merch/Mannequins", pos = { -49, F, 90 }, yaw = 180, size = 6 },
	{ facility = "FanShop", model = "merch/ClothingRack", pos = { -61, F, 90 }, size = 5 },
	{ facility = "FanShop", model = "merch/Scarf", pos = { -52.5, 4, 79 }, size = 1.6 },
	{ facility = "FanShop", model = "fans/FoamFinger", pos = { -57.5, 4, 79 }, size = 2 },
	-- market (walk-in, back wall at z 56): food stands and merch
	{ facility = "MerchStall", model = "food/HotDogStand", pos = { -76, F, 59 }, size = 6, collide = true },
	{ facility = "MerchStall", model = "food/PopcornCart", pos = { -68, F, 59 }, size = 6, collide = true },
	{ facility = "MerchStall", model = "drinks/VendingSoda", pos = { -66.5, F, 67 }, yaw = -90, size = 6.5, collide = true },
	{ facility = "MerchStall", model = "merch/ClothingRack", pos = { -77, F, 67 }, yaw = 90, size = 5 },
	{ facility = "MerchStall", model = "merch/Scarf", pos = { -77, 5.5, 57 }, size = 1.6 },
	-- dorms chill area (walk-in, back wall at z -112)
	{ facility = "YouthDorms", model = "vip/Sofa", pos = { 75, F, -101 }, size = 9, maxTier = 2, collide = true },
	{ facility = "YouthDorms", model = "vip/SofaLuxury", pos = { 75, F, -101 }, size = 9, minTier = 3, collide = true },
	-- press conference corner
	{ facility = "PressBox", model = "press/PressDesk", pos = { 44, 0.4, 96 }, yaw = -90, size = 9, collide = true },
	{ facility = "PressBox", model = "press/TvCamera", pos = { 39, 0.4, 102 }, yaw = -90, size = 5 },
	{ facility = "PressBox", model = "press/TvCamera", pos = { 49, 0.4, 102 }, yaw = -90, size = 5 },
	{ facility = "YouthDorms", model = "drinks/VendingBloxy", pos = { 69, F, -82 }, yaw = 90, size = 6, collide = true },
	-- locker room (walk-in)
	{ facility = "LockerRoom", model = "locker/Locker", pos = { -63, F, 38.8 }, size = 9, collide = true },
	{ facility = "LockerRoom", model = "locker/Locker", pos = { -53, F, 38.8 }, size = 9, collide = true },
	{ facility = "LockerRoom", model = "locker/Bench", pos = { -58, F, 45 }, size = 9 },
	-- gym extras
	{ facility = "Gym", model = "gym/Equipment1", child = "Squat Rack", pos = { -63, F, -24 }, size = 6, collide = true },
	{ facility = "Gym", model = "gym/Equipment2", child = "Treadmill", pos = { -63, F, -7 }, size = 5, collide = true },
	{ facility = "Gym", model = "gym/Equipment1", child = "Dumbell Set", pos = { -75, F, -7 }, size = 5, minTier = 2 },
	-- medical room (walk-in)
	{ facility = "MedicalRoom", model = "medical/HospitalBed", pos = { -72, F, 13.5 }, size = 7, collide = true },
	{ facility = "MedicalRoom", model = "medical/HospitalBed", pos = { -64, F, 13.5 }, size = 7, minTier = 2, collide = true },
	{ facility = "MedicalRoom", model = "medical/HeartMonitor", pos = { -68, F, 11.8 }, size = 4 },
	{ facility = "MedicalRoom", model = "medical/FirstAidKit", pos = { -68, 4, 10.2 }, size = 1.6 },
	-- park
	{ facility = "Fountain", model = "park/FountainPark", pos = { 14, 0, 66 }, size = 11, maxTier = 1, collide = true },
	{ facility = "Fountain", model = "park/FountainLowPoly", pos = { 14, 0, 66 }, size = 14, minTier = 2, maxTier = 2, collide = true },
	{ facility = "Fountain", model = "park/Fountain", pos = { 14, 0, 66 }, size = 17, minTier = 3, collide = true },
	{ facility = "Fountain", model = "park/Bench", pos = { 14, 0, 55 }, yaw = 180, size = 7 },
	{ facility = "Flags", model = "park/StreetLamp", pos = { -28, 0, 108 }, size = 12 },
	{ facility = "Flags", model = "park/StreetLamp", pos = { 28, 0, 108 }, yaw = 180, size = 12 },
	{ facility = "Trees", model = "park/Bushes", child = "Bush01", pos = { -76, 0, -88 }, size = 5 },
	{ facility = "Trees", model = "park/Bushes", child = "Bush02", pos = { -76, 0, -38 }, size = 5 },
	{ facility = "Trees", model = "park/Bushes", child = "Bush03", pos = { -76, 0, 12 }, size = 4 },
	{ facility = "Trees", model = "park/Bushes", child = "Bush04", pos = { -76, 0, 62 }, size = 5 },
	{ facility = "Trees", model = "park/TreePack", child = "Oak1", pos = { -80, 0, 112 }, size = 14, minTier = 2 },
	{ facility = "Trees", model = "park/TreePack", child = "Birch1", pos = { 80, 0, 112 }, size = 14, minTier = 2 },
	{ facility = "Trees", model = "park/TreePack", child = "Pine1", pos = { -82, 0, -112 }, size = 18, minTier = 3 },
	-- statue: the figure on the plinth
	{ facility = "ClubStatue", model = "statue/SoccerStatue", pos = { -42, 4, 66 }, size = 9, collide = true },
	-- trophy room: the cups are won from the trophy bosses; the plinths start empty
	{ facility = "TrophyRoom", model = "trophies/ChallengeCup", pos = { 56, 3.4, 45.5 }, size = 2.6, boss = "Wall" },
	{ facility = "TrophyRoom", model = "trophies/ChampCup", pos = { 62, 3.4, 45.5 }, size = 3.2, boss = "Bolt" },
	{ facility = "TrophyRoom", model = "boots/GoldenBoot", pos = { 68, 3.4, 45.5 }, size = 2.6, boss = "Titan" },
	-- car park: cars get better as the club grows (spaces at x=64, z=-45/-35/-25)
	{ facility = "Parking", model = "cars/CarsPack1", child = "Red Hatchback", pos = { 64, 0.2, -45 }, yaw = 90, size = 9, maxTier = 1, collide = true },
	{ facility = "Parking", model = "cars/CarsPack1", child = "Blue Sedan", pos = { 64, 0.2, -35 }, yaw = 90, size = 9, maxTier = 2, collide = true },
	{ facility = "Parking", model = "cars/CarsPack1", child = "Green Station Wagon", pos = { 64, 0.2, -25 }, yaw = 90, size = 9, collide = true },
	{ facility = "Parking", model = "cars/MuscleCar", pos = { 64, 0.2, -45 }, yaw = 90, size = 9.5, minTier = 2, collide = true },
	{ facility = "Parking", model = "cars/CarsPack2", child = "Car", pos = { 64, 0.2, -35 }, yaw = 90, size = 10, minTier = 3, collide = true },
} :: { Entry }

local function source(path: string, child: string?): Instance?
	local root = ServerStorage:FindFirstChild("Toolbox")
	local node: Instance? = root
	for part in string.gmatch(path, "[^/]+") do
		node = node and node:FindFirstChild(part)
	end
	if node and child then
		node = node:FindFirstChild(child)
	end
	return node
end

-- Clone a stored model as a plain anchored Model, with nothing that runs code or can be picked up.
local function prepare(src: Instance, collide: boolean): Model?
	local m = Instance.new("Model")
	m.Name = src.Name
	local copy = src:Clone()
	if copy:IsA("Model") and not copy:IsA("Tool") then
		for _, c in copy:GetChildren() do
			c.Parent = m
		end
		copy:Destroy()
	elseif copy:IsA("BasePart") then
		copy.Parent = m
	else -- Folder, Tool, Accessory: keep only the contents
		for _, c in copy:GetChildren() do
			c.Parent = m
		end
		copy:Destroy()
	end
	local any = false
	for _, d in m:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") or d:IsA("Sound") or d:IsA("Camera") or d:IsA("TouchTransmitter") then
			d:Destroy()
		elseif d:IsA("JointInstance") or d:IsA("WeldConstraint") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			any = true
			d.Anchored = true
			d.CanCollide = collide and d.Size.Magnitude > 3
			d.CanTouch = false
			d.CanQuery = d.CanCollide
		end
	end
	if not any then
		m:Destroy()
		return nil
	end
	return m
end

-- Scale so the largest side is `size`, then stand it on the ground at cf (bounding box bottom-centre).
local function place(m: Model, cf: CFrame, size: number)
	local _, ext = m:GetBoundingBox()
	local big = math.max(ext.X, ext.Y, ext.Z)
	if big > 0 then
		m:ScaleTo(size / big)
	end
	local box, ext2 = m:GetBoundingBox()
	local rel = box:ToObjectSpace(m:GetPivot())
	m:PivotTo(cf * CFrame.new(0, ext2.Y / 2, 0) * rel)
end

-- The front of a trophy plinth: whose cup it is, and the button to play that boss.
local function bossPlinth(folder: Instance, cf: CFrame, id: string, won: boolean, bosses: { [string]: boolean })
	local boss = Config.Bosses[id]
	if not boss then
		return
	end
	local open = true
	for _, other in Config.Bosses do
		if other.order == boss.order - 1 and not bosses[other.id] then
			open = false
		end
	end
	local function block(size: Vector3, offset: Vector3, color: Color3): Part
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Size = size
		p.CFrame = cf * CFrame.new(offset)
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.Parent = folder
		return p
	end
	local plate = block(Vector3.new(3.4, 1.9, 0.2), Vector3.new(0, 2, 1.7), Color3.fromRGB(30, 32, 42))
	plate.Name = "BossPlate"
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Back
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 60
	sg.LightInfluence = 0
	local tl = Instance.new("TextLabel")
	tl.BackgroundTransparency = 1
	tl.Position = UDim2.fromScale(0.05, 0.06)
	tl.Size = UDim2.fromScale(0.9, 0.88)
	tl.Font = Enum.Font.FredokaOne
	tl.TextScaled = true
	tl.Text = if won then `🏆 {boss.cup}\nWon from {boss.boss}` elseif open then `{boss.cup}\nBeat {boss.boss}` else `🔒 {boss.cup}\n{boss.boss}`
	tl.TextColor3 = if won then Color3.fromRGB(255, 215, 80) elseif open then Color3.new(1, 1, 1) else Color3.fromRGB(170, 175, 195)
	tl.Parent = sg
	sg.Parent = plate
	if not won then
		-- an empty stand with a question mark where the cup will go
		local ghost = block(Vector3.new(1.7, 2.2, 0.15), Vector3.new(0, 4.9, 0), Color3.fromRGB(30, 32, 42))
		ghost.Transparency = 1
		local g2 = sg:Clone()
		local q = g2:FindFirstChildOfClass("TextLabel") :: TextLabel
		q.Text = if open then "❔" else "🔒"
		g2.Parent = ghost
	end
	if open then
		local prompt = Instance.new("ProximityPrompt")
		prompt.ObjectText = `👑 {boss.boss}`
		prompt.ActionText = if won then "Play again" else `Play for the {boss.cup}`
		prompt.HoldDuration = 0.4
		prompt.MaxActivationDistance = 7
		prompt.RequiresLineOfSight = false
		prompt.Parent = plate
		prompt.Triggered:Connect(function(player: Player)
			Props.onBoss(player, id)
		end)
	end
end

-- Rebuild all decorations for a plot.
function Props.build(parent: Instance, at: (x: number, y: number, z: number) -> CFrame, owned: { [string]: boolean }, ownedCount: number, bosses: { [string]: boolean }?)
	local old = parent:FindFirstChild("Props")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Props"
	local tier = Props.tier(ownedCount)
	for _, e in Props.List do
		if not owned[e.facility] then
			continue
		end
		if (e.minTier and tier < e.minTier) or (e.maxTier and tier > e.maxTier) then
			continue
		end
		if e.boss then
			local won = bosses ~= nil and bosses[e.boss] == true
			bossPlinth(folder, at(e.pos[1], 0, e.pos[3]), e.boss, won, bosses or {})
			if not won then
				continue
			end
		end
		local src = source(e.model, e.child)
		if not src then
			warn("[Props] missing model", e.model, e.child)
			continue
		end
		local m = prepare(src, e.collide == true)
		if m then
			m.Parent = folder
			place(m, at(e.pos[1], e.pos[2], e.pos[3]) * CFrame.Angles(0, math.rad(e.yaw or 0), 0), e.size)
		end
	end
	folder.Parent = parent
end

-- A ready-to-place copy of a stored model (used for the Club Safe money piles and vault).
function Props.make(path: string, cf: CFrame, size: number, collide: boolean?, child: string?): Model?
	local src = source(path, child)
	if not src then
		return nil
	end
	local m = prepare(src, collide == true)
	if m then
		place(m, cf, size)
	end
	return m
end

return Props
