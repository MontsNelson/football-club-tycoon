--!strict
-- Builds the static world at server start: ground, central match arena, plot slots.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Build = require(script.Parent.Build)

local C = Build.Colors
local A = Config.Arena

local World = {}

export type PlotSlot = {
	index: number,
	cf: CFrame, -- plot origin; local +Z points toward the arena
	model: Model,
	facilities: Folder,
	pads: Folder,
	signTexts: { TextLabel },
}

World.plots = {} :: { PlotSlot }
World.arena = nil :: Model?
-- the two big screens behind the goals
local screens: { { top: TextLabel, main: TextLabel, low: TextLabel } } = {}

local function buildGround(root: Instance)
	local g = Build.part(root, Vector3.new(1200, 2, 1200), CFrame.new(0, -1, 0), C.GrassDark, { name = "Ground" })
	g.Material = Enum.Material.Grass
	g.CastShadow = false
	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = CFrame.new(Vector3.new(math.sin(math.rad(22.5)), 0, math.cos(math.rad(22.5))) * 170 + Vector3.new(0, 0.5, 0))
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Color = C.Path
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.Parent = root
end

-- The net: thin strings on the back, top and sides of the goal. The strings on the back are called
-- "NetString" and are moved by each player's client when a goal goes in (Effects.netRipple).
local function goalNet(gm: Model, gx: number, s: number, y: number)
	local W, H, D = A.GoalHalfWidth, A.GoalHeight, A.GoalDepth
	local STEP = 1.25
	local COLOR = Color3.fromRGB(235, 238, 245)
	local function string_(size: Vector3, pos: Vector3, name: string)
		local p = Build.part(gm, size, CFrame.new(pos), COLOR, { collide = false, transparency = 0.15, name = name })
		p.CanQuery = false
		p.CastShadow = false
	end
	local bx = gx + s * D
	for z = -W, W, STEP do
		string_(Vector3.new(0.08, H, 0.08), Vector3.new(bx, y + H / 2, z), "NetString")
		string_(Vector3.new(D, 0.08, 0.08), Vector3.new(gx + s * D / 2, y + H, z), "NetTop")
	end
	for h = STEP, H, STEP do
		-- short pieces, so the back of the net can bulge in the middle
		for z = -W, W - STEP * 2, STEP * 2 do
			string_(Vector3.new(0.08, 0.08, STEP * 2), Vector3.new(bx, y + h, z + STEP), "NetString")
		end
		for _, side in { -W, W } do
			string_(Vector3.new(D, 0.08, 0.08), Vector3.new(gx + s * D / 2, y + h, side), "NetSide")
		end
	end
	for d = STEP, D - 0.5, STEP do
		string_(Vector3.new(0.08, 0.08, 2 * W), Vector3.new(gx + s * d, y + H, 0), "NetTop")
		for _, side in { -W, W } do
			string_(Vector3.new(0.08, H, 0.08), Vector3.new(gx + s * d, y + H / 2, side), "NetSide")
		end
	end
end

-- Team dugout on the first step of the stand: four seats under a curved glass roof.
local function dugout(m: Model, x: number, z: number, y: number, color: Color3, title: string)
	local d = Build.model(m, "Dugout")
	Build.part(d, Vector3.new(16, 5, 0.4), CFrame.new(x, y + 2.5, z + 1.8), C.Glass, { material = Enum.Material.Glass, transparency = 0.45, collide = false })
	Build.part(d, Vector3.new(16, 0.4, 4.4), CFrame.new(x, y + 5.1, z) * CFrame.Angles(math.rad(-6), 0, 0), C.Glass, { material = Enum.Material.Glass, transparency = 0.35, collide = false })
	for _, sx in { -8, 8 } do
		Build.part(d, Vector3.new(0.4, 5.2, 4), CFrame.new(x + sx, y + 2.6, z), color, { collide = false })
	end
	for i = -2, 2 do
		Build.part(d, Vector3.new(2.2, 0.5, 1.8), CFrame.new(x + i * 3, y + 1.4, z + 0.4), color, { material = Enum.Material.Fabric, collide = false })
		Build.part(d, Vector3.new(2.2, 2.2, 0.4), CFrame.new(x + i * 3, y + 2.6, z + 1.3), color, { material = Enum.Material.Fabric, collide = false })
	end
	local sign = Build.part(d, Vector3.new(16.4, 1, 0.3), CFrame.new(x, y + 5.5, z - 2.2), C.Dark, { collide = false })
	Build.sign(sign, Enum.NormalId.Front, title, C.White)
end

-- Players' tunnel in the middle of the stand at -Z. The players walk out of it before kick-off.
local TUNNEL_HALF = 6
local function tunnel(m: Model, y: number)
	local t = Build.model(m, "Tunnel")
	local z0 = -(A.HalfWidth + 4) -- front of the stand
	local depth = 24
	local mid = z0 - depth / 2
	Build.part(t, Vector3.new(TUNNEL_HALF * 2, 0.2, depth), CFrame.new(0, y + 0.05, mid), Color3.fromRGB(60, 64, 78), { material = Enum.Material.Pavement })
	for _, sx in { -1, 1 } do
		Build.part(t, Vector3.new(0.6, 9, depth), CFrame.new(sx * (TUNNEL_HALF - 0.3), y + 4.5, mid), C.Dark, { material = Enum.Material.Concrete })
		local strip = Build.part(t, Vector3.new(0.2, 0.4, depth - 2), CFrame.new(sx * (TUNNEL_HALF - 0.7), y + 7.5, mid), C.White, { material = Enum.Material.Neon, collide = false })
		strip.CastShadow = false
	end
	Build.part(t, Vector3.new(TUNNEL_HALF * 2, 0.6, depth), CFrame.new(0, y + 9.2, mid), C.Dark, { material = Enum.Material.Concrete })
	Build.part(t, Vector3.new(TUNNEL_HALF * 2, 9, 0.6), CFrame.new(0, y + 4.5, z0 - depth), Color3.fromRGB(20, 22, 30))
	local sign = Build.part(t, Vector3.new(TUNNEL_HALF * 2 + 1, 2, 0.5), CFrame.new(0, y + 10.4, z0), C.Blue, { collide = false })
	Build.sign(sign, Enum.NormalId.Back, "PLAYERS", C.White)
end

local function buildArena(root: Instance): Model
	local m = Build.model(root, "Arena")
	local L, W = A.HalfLength, A.HalfWidth
	local y = A.GroundY
	-- pitch with mowing stripes
	local stripes = 12
	local sw = (2 * L + 12) / stripes
	for i = 0, stripes - 1 do
		local x = -L - 6 + sw * (i + 0.5)
		local p = Build.part(m, Vector3.new(sw, 0.2, 2 * W + 6), CFrame.new(x, y - 0.09, 0), if i % 2 == 0 then C.Grass else C.GrassDark, { material = Enum.Material.Grass })
		p.CastShadow = false
	end
	-- mown both ways: every second band across the pitch is a little lighter, like on TV
	local bands = 6
	local bw = (2 * W + 6) / bands
	for i = 0, stripes - 1 do
		for j = 0, bands - 1, 2 do
			local tone = (if i % 2 == 0 then C.Grass else C.GrassDark):Lerp(Color3.fromRGB(150, 215, 110), 0.22)
			local p = Build.part(m, Vector3.new(sw, 0.03, bw), CFrame.new(-L - 6 + sw * (i + 0.5), y + 0.02, -W - 3 + bw * (j + 0.5)), tone, { material = Enum.Material.Grass, collide = false, name = "Mow" })
			p.CanQuery = false
			p.CastShadow = false
		end
	end
	-- the grass is worn where the keepers stand and at the kick-off spot
	for _, spot in { Vector3.new(L - 3, 5, 13), Vector3.new(-L + 3, 5, 13), Vector3.new(0, 4, 4) } do
		local worn = Build.part(m, Vector3.new(0.03, spot.Y, spot.Z), CFrame.new(spot.X, y + 0.035, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(128, 150, 78), { material = Enum.Material.Grass, collide = false, shape = Enum.PartType.Cylinder, name = "Worn" })
		local mesh = Instance.new("SpecialMesh") -- a cylinder part is always round; the mesh lets it be oval
		mesh.MeshType = Enum.MeshType.Cylinder
		mesh.Parent = worn
		worn.CanQuery = false
		worn.CastShadow = false
	end
	-- lines
	local LINE = 0.55
	local function line(size: Vector3, pos: Vector3)
		local p = Build.part(m, size, CFrame.new(pos + Vector3.new(0, y + 0.06, 0)), C.White, { collide = false, name = "Line" })
		p.CanQuery = false
		p.CastShadow = false
	end
	-- part of a circle, made of short straight pieces (angles in degrees, 0 = +X)
	local function arc(cx: number, cz: number, radius: number, from: number, to: number)
		local pieces = math.max(4, math.ceil(math.rad(to - from) * radius / 1.6))
		local stepA = math.rad(to - from) / pieces
		for i = 0, pieces - 1 do
			local a = math.rad(from) + stepA * (i + 0.5)
			local cf = CFrame.new(cx + math.cos(a) * radius, y + 0.06, cz + math.sin(a) * radius) * CFrame.Angles(0, -a, 0)
			local p = Build.part(m, Vector3.new(LINE, 0.04, 2 * (radius + LINE / 2) * math.tan(stepA / 2)), cf, C.White, { collide = false, name = "Line" })
			p.CanQuery = false
			p.CastShadow = false
		end
	end
	local function spot(cx: number)
		local p = Build.part(m, Vector3.new(0.04, 1.3, 1.3), CFrame.new(cx, y + 0.06, 0) * CFrame.Angles(0, 0, math.rad(90)), C.White, { shape = Enum.PartType.Cylinder, collide = false, name = "Line" })
		p.CanQuery = false
		p.CastShadow = false
	end
	line(Vector3.new(2 * L + LINE, 0.04, LINE), Vector3.new(0, 0, W))
	line(Vector3.new(2 * L + LINE, 0.04, LINE), Vector3.new(0, 0, -W))
	line(Vector3.new(LINE, 0.04, 2 * W), Vector3.new(L, 0, 0))
	line(Vector3.new(LINE, 0.04, 2 * W), Vector3.new(-L, 0, 0))
	line(Vector3.new(LINE, 0.04, 2 * W), Vector3.new(0, 0, 0))
	arc(0, 0, 10, 0, 360)
	spot(0)
	for _, s in { -1, 1 } do
		-- penalty area and goal area
		for _, box in { { 16, 18 }, { 6, 13 } } do
			local depth, half = box[1], box[2]
			line(Vector3.new(LINE, 0.04, 2 * half + LINE), Vector3.new(s * (L - depth), 0, 0))
			line(Vector3.new(depth, 0.04, LINE), Vector3.new(s * (L - depth / 2), 0, half))
			line(Vector3.new(depth, 0.04, LINE), Vector3.new(s * (L - depth / 2), 0, -half))
		end
		-- penalty spot, and the arc: the part of its circle outside the area
		spot(s * (L - 11))
		local open = math.deg(math.acos(5 / 9))
		local mid = if s > 0 then 180 else 0
		arc(s * (L - 11), 0, 9, mid - open, mid + open)
		-- corners
		for _, sz in { -1, 1 } do
			local toField = math.deg(math.atan2(-sz, -s)) -- the way into the pitch from this corner
			arc(s * L, sz * W, 2.5, toField - 45, toField + 45)
		end
	end

	-- walls: short glass + tall invisible barrier
	local function wall(size: Vector3, pos: Vector3)
		Build.part(m, Vector3.new(size.X, 4, size.Z), CFrame.new(pos + Vector3.new(0, y + 2, 0)), C.Glass, { transparency = 0.55, material = Enum.Material.Glass })
		Build.part(m, Vector3.new(size.X, 30, size.Z), CFrame.new(pos + Vector3.new(0, y + 19, 0)), C.Glass, { transparency = 1 })
	end
	wall(Vector3.new(2 * L + 2 * A.GoalDepth + 4, 0, 1), Vector3.new(0, 0, W + 1.5))
	wall(Vector3.new(2 * L + 2 * A.GoalDepth + 4, 0, 1), Vector3.new(0, 0, -W - 1.5))
	local segLen = W - A.GoalHalfWidth
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			wall(Vector3.new(1, 0, segLen + 1), Vector3.new(sx * (L + 1.5), 0, sz * (A.GoalHalfWidth + segLen / 2 + 0.5)))
		end
		-- barrier behind the goal so the ball can't leave
		wall(Vector3.new(1, 0, 2 * A.GoalHalfWidth + 2), Vector3.new(sx * (L + A.GoalDepth + 1.5), 0, 0))
	end
	-- ceiling
	Build.part(m, Vector3.new(2 * L + 30, 1, 2 * W + 10), CFrame.new(0, y + 34, 0), C.Glass, { transparency = 1 })

	-- goals
	for _, s in { -1, 1 } do
		local gx = s * L
		local gm = Build.model(m, if s > 0 then "GoalEast" else "GoalWest")
		for _, z in { -A.GoalHalfWidth, A.GoalHalfWidth } do
			-- round posts, with thin bars going back to hold the net
			Build.part(gm, Vector3.new(A.GoalHeight + 0.4, 0.8, 0.8), CFrame.new(gx, y + A.GoalHeight / 2 + 0.2, z) * CFrame.Angles(0, 0, math.rad(90)), C.White, { shape = Enum.PartType.Cylinder, material = Enum.Material.Metal })
			local bar = Build.part(gm, Vector3.new(A.GoalDepth, 0.3, 0.3), CFrame.new(gx + s * A.GoalDepth / 2, y + A.GoalHeight, z), C.White, { shape = Enum.PartType.Cylinder, material = Enum.Material.Metal, collide = false })
			bar.CastShadow = false
			Build.part(gm, Vector3.new(A.GoalHeight, 0.3, 0.3), CFrame.new(gx + s * A.GoalDepth, y + A.GoalHeight / 2, z) * CFrame.Angles(0, 0, math.rad(90)), C.White, { shape = Enum.PartType.Cylinder, material = Enum.Material.Metal, collide = false })
		end
		Build.part(gm, Vector3.new(2 * A.GoalHalfWidth + 0.8, 0.8, 0.8), CFrame.new(gx, y + A.GoalHeight, 0) * CFrame.Angles(0, math.rad(90), 0), C.White, { shape = Enum.PartType.Cylinder, material = Enum.Material.Metal })
		goalNet(gm, gx, s, y)
		-- invisible walls behind the net keep the ball in the goal
		local bx = gx + s * A.GoalDepth
		Build.part(gm, Vector3.new(0.3, A.GoalHeight, 2 * A.GoalHalfWidth), CFrame.new(bx, y + A.GoalHeight / 2, 0), C.White, { transparency = 1, name = "Net" })
		Build.part(gm, Vector3.new(A.GoalDepth, 0.3, 2 * A.GoalHalfWidth), CFrame.new(gx + s * A.GoalDepth / 2, y + A.GoalHeight, 0), C.White, { transparency = 1, name = "Net" })
		for _, z in { -A.GoalHalfWidth, A.GoalHalfWidth } do
			Build.part(gm, Vector3.new(A.GoalDepth, A.GoalHeight, 0.3), CFrame.new(gx + s * A.GoalDepth / 2, y + A.GoalHeight / 2, z), C.White, { transparency = 1, name = "Net" })
		end
	end

	-- decorative stands along the long sides, with a crowd (simple fans: shirt + head)
	local seatColors = { C.Red, C.Blue, C.Yellow, C.White }
	local crowd = Instance.new("Folder")
	crowd.Name = "Crowd"
	crowd.Parent = m
	local SHIRTS = { C.Red, C.Blue, C.Yellow, C.White, Color3.fromRGB(40, 170, 80), Color3.fromRGB(240, 130, 30), Color3.fromRGB(140, 70, 200), Color3.fromRGB(30, 30, 40) }
	local SKIN = { Color3.fromRGB(255, 220, 180), Color3.fromRGB(230, 180, 130), Color3.fromRGB(180, 120, 80), Color3.fromRGB(120, 80, 50) }
	local HAIR = { Color3.fromRGB(35, 25, 20), Color3.fromRGB(90, 55, 30), Color3.fromRGB(225, 180, 90), Color3.fromRGB(165, 65, 30), C.Red, C.Blue }
	local rng = Random.new(7)
	local function fan(pos: Vector3)
		if rng:NextNumber() > 0.72 then
			return
		end
		local f = Build.model(crowd, "Fan")
		local body = Build.part(f, Vector3.new(1.6, 1.8, 1), CFrame.new(pos + Vector3.new(0, 1.4, 0)), SHIRTS[rng:NextInteger(1, #SHIRTS)], { collide = false })
		body.CastShadow = false
		local head = Build.part(f, Vector3.new(1.15, 1.15, 1.15), CFrame.new(pos + Vector3.new(0, 2.9, 0)), SKIN[rng:NextInteger(1, #SKIN)], { collide = false })
		head.Shape = Enum.PartType.Ball
		head.CastShadow = false
		if rng:NextNumber() < 0.7 then
			local hair = Build.part(f, Vector3.new(1.25, 0.75, 1.25), CFrame.new(pos + Vector3.new(0, 3.25, 0)), HAIR[rng:NextInteger(1, #HAIR)], { collide = false })
			local round = Instance.new("SpecialMesh")
			round.MeshType = Enum.MeshType.Sphere
			round.Parent = hair
			hair.CastShadow = false
		end
		if rng:NextNumber() < 0.4 then -- arms in the air
			for _, side in { -1, 1 } do
				local arm = Build.part(f, Vector3.new(0.45, 1.7, 0.45), CFrame.new(pos + Vector3.new(side * 1.05, 2.7, 0)) * CFrame.Angles(0, 0, math.rad(-18 * side)), body.Color, { collide = false })
				arm.CastShadow = false
			end
		end
		f.PrimaryPart = body
	end
	for _, sz in { -1, 1 } do
		for tier = 0, 5 do
			local d = W + 6 + tier * 4
			local len = 2 * L + 20
			if sz < 0 then
				-- a gap in the middle of this stand for the players' tunnel
				local part = len / 2 - TUNNEL_HALF
				for _, sx in { -1, 1 } do
					Build.part(m, Vector3.new(part, 2 + tier * 2.2, 4), CFrame.new(sx * (TUNNEL_HALF + part / 2), y + 1 + tier * 1.1, sz * d), C.Concrete, { material = Enum.Material.Concrete })
				end
			else
				Build.part(m, Vector3.new(len, 2 + tier * 2.2, 4), CFrame.new(0, y + 1 + tier * 1.1, sz * d), C.Concrete, { material = Enum.Material.Concrete })
			end
			for i = -9, 9 do
				if sz < 0 and math.abs(i) <= 1 then
					continue -- tunnel
				end
				if sz > 0 and tier <= 1 and math.abs(i) >= 1 and math.abs(i) <= 4 then
					continue -- dugouts
				end
				Build.part(m, Vector3.new(4, 1, 2), CFrame.new(i * 7, y + 2.4 + tier * 2.2, sz * (d - 0.5)), seatColors[(i + tier) % 4 + 1], { collide = false })
				fan(Vector3.new(i * 7 - 1, y + 2.9 + tier * 2.2, sz * (d - 0.5)))
				fan(Vector3.new(i * 7 + 1.5, y + 2.9 + tier * 2.2, sz * (d - 0.5)))
			end
		end
	end
	tunnel(m, y)
	dugout(m, -17, W + 6, y + 2, C.Red, "HOME")
	dugout(m, 17, W + 6, y + 2, C.Blue, "AWAY")
	-- stands behind both goals
	for _, sx in { -1, 1 } do
		for tier = 0, 4 do
			local d = L + A.GoalDepth + 6 + tier * 4
			Build.part(m, Vector3.new(4, 2 + tier * 2.2, 2 * W + 8), CFrame.new(sx * d, y + 1 + tier * 1.1, 0), C.Concrete, { material = Enum.Material.Concrete })
			for i = -5, 5 do
				Build.part(m, Vector3.new(2, 1, 4), CFrame.new(sx * (d - 0.5), y + 2.4 + tier * 2.2, i * 7), seatColors[(i + tier) % 4 + 1], { collide = false })
				fan(Vector3.new(sx * (d - 0.5), y + 2.9 + tier * 2.2, i * 7 - 1))
				fan(Vector3.new(sx * (d - 0.5), y + 2.9 + tier * 2.2, i * 7 + 1.5))
			end
		end
	end
	-- corner flags
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local base = Vector3.new(sx * L, y, sz * W)
			for k = 0, 4 do -- red and white striped pole
				Build.part(m, Vector3.new(1.1, 0.35, 0.35), CFrame.new(base + Vector3.new(0, 0.55 + k * 1.1, 0)) * CFrame.Angles(0, 0, math.rad(90)), if k % 2 == 0 then C.White else C.Red, { collide = false, shape = Enum.PartType.Cylinder })
			end
			local flag = Build.part(m, Vector3.new(0.12, 1.5, 2.2), CFrame.new(base + Vector3.new(0, 4.7, -sz * 1.2)), C.Yellow, { collide = false, material = Enum.Material.Fabric, name = "CornerFlag" })
			flag.CastShadow = false
			local stripe = Build.part(m, Vector3.new(0.14, 0.5, 2.2), CFrame.new(base + Vector3.new(0, 4.7, -sz * 1.2)), C.Red, { collide = false, material = Enum.Material.Fabric, name = "CornerFlag" })
			stripe.CastShadow = false
		end
	end
	-- roofs over the long stands, on steel pillars
	for _, sz in { -1, 1 } do
		local roof = Build.part(m, Vector3.new(2 * L + 26, 1, 28), CFrame.new(0, y + 24, sz * (W + 18)) * CFrame.Angles(math.rad(-6 * sz), 0, 0), C.White, { material = Enum.Material.Metal, collide = false })
		roof.CastShadow = true
		for i = -3, 3 do
			Build.part(m, Vector3.new(1.2, 24, 1.2), CFrame.new(i * 22, y + 12, sz * (W + 31)), C.Dark, { material = Enum.Material.Metal })
		end
	end
	-- floodlight towers in the corners
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local base = Vector3.new(sx * (L + 26), y, sz * (W + 34))
			Build.part(m, Vector3.new(2, 44, 2), CFrame.new(base + Vector3.new(0, 22, 0)), C.Dark, { material = Enum.Material.Metal })
			local head = Build.part(m, Vector3.new(10, 6, 1), CFrame.lookAt(base + Vector3.new(0, 45, 0), Vector3.new(0, 0, 0)), C.White, { material = Enum.Material.Neon, collide = false })
			head.CastShadow = false
			-- a wide beam onto the pitch; only on at night: by day it makes white kits glow
			local beam = Instance.new("SpotLight")
			beam.Name = "PitchLight"
			beam.Enabled = false -- each player's screen turns them on for a night match (Sky.luau)
			beam.Face = Enum.NormalId.Front
			beam.Angle = 75
			beam.Range = 60
			beam.Brightness = 3
			beam.Color = Color3.fromRGB(255, 250, 235)
			beam.Shadows = false
			beam.Parent = head
			for k = -1, 1 do
				Build.part(m, Vector3.new(10.4, 0.3, 1.4), head.CFrame * CFrame.new(0, k * 2, 0), C.Dark, { material = Enum.Material.Metal, collide = false })
			end
		end
	end
	-- lamps under the two long roofs light the middle of the pitch
	for _, sz in { -1, 1 } do
		for i = -2, 2 do
			local lamp = Build.part(m, Vector3.new(4, 0.5, 1.5), CFrame.lookAt(Vector3.new(i * 28, y + 22.5, sz * (W + 6)), Vector3.new(i * 28, y, sz * 12)), C.White, { material = Enum.Material.Neon, collide = false })
			lamp.CastShadow = false
			local beam = Instance.new("SpotLight")
			beam.Name = "PitchLight"
			beam.Enabled = false -- each player's screen turns them on for a night match (Sky.luau)
			beam.Face = Enum.NormalId.Front
			beam.Angle = 90
			beam.Range = 60
			beam.Brightness = 2.5
			beam.Color = Color3.fromRGB(255, 250, 235)
			beam.Shadows = false
			beam.Parent = lamp
		end
	end
	-- LED advertising boards around the pitch
	local ads = { "FOOTBALL POWERS", "⚡ POWER UP!", "⚽ SCORE GOALS", "🏆 WIN TROPHIES", "BUILD YOUR CLUB" }
	local adColors = { C.Blue, C.Red, C.Dark, Color3.fromRGB(30, 140, 70) }
	local n = 0
	for _, sz in { -1, 1 } do
		for i = -2, 2 do
			n += 1
			if sz < 0 and i == 0 then
				continue -- the tunnel opens here
			end
			local board = Build.part(m, Vector3.new(23, 2.6, 0.5), CFrame.new(i * 24, y + 1.3, sz * (W + 3.3)), adColors[n % #adColors + 1], { material = Enum.Material.Neon, collide = false })
			board.CastShadow = false
			Build.sign(board, if sz > 0 then Enum.NormalId.Front else Enum.NormalId.Back, ads[n % #ads + 1], Color3.new(1, 1, 1))
		end
	end

	-- big screens behind both goals: score and clock, also for players who are only watching
	for _, sx in { -1, 1 } do
		local scr = Build.model(m, "Screen")
		local pos = Vector3.new(sx * (L + 35), y + 25, 0)
		local cf = CFrame.lookAt(pos, Vector3.new(0, y + 8, 0))
		Build.part(scr, Vector3.new(38, 17, 1.6), cf * CFrame.new(0, 0, 0.9), C.Dark, { material = Enum.Material.Metal, collide = false })
		local face = Build.part(scr, Vector3.new(36, 15, 0.3), cf * CFrame.new(0, 0, -0.1), Color3.fromRGB(12, 16, 34), { collide = false })
		for _, z in { -14, 14 } do
			Build.part(scr, Vector3.new(1.6, 25, 1.6), CFrame.new(sx * (L + 37.5), y + 12.5, z), C.Dark, { material = Enum.Material.Metal })
		end
		local main = Build.sign(face, Enum.NormalId.Front, "", Color3.new(1, 1, 1))
		main.Size, main.Position = UDim2.fromScale(0.94, 0.5), UDim2.fromScale(0.03, 0.27)
		local function extra(text: string, yy: number, h: number, color: Color3): TextLabel
			local t = main:Clone()
			t.Text, t.TextColor3 = text, color
			t.Size, t.Position = UDim2.fromScale(0.94, h), UDim2.fromScale(0.03, yy)
			t.Parent = main.Parent
			return t
		end
		table.insert(screens, { top = extra("", 0.05, 0.19, C.Yellow), main = main, low = extra("", 0.79, 0.16, Color3.fromRGB(170, 200, 255)) })
	end
	World.setScreen("", "", { 0, 0 }, 0, "idle")

	-- arena sign
	local board = Build.part(m, Vector3.new(40, 8, 1), CFrame.new(0, y + 20, -(W + 30)), C.Dark)
	Build.sign(board, Enum.NormalId.Front, Config.GameName:upper() .. " ARENA", C.Yellow)
	board.CFrame = board.CFrame * CFrame.Angles(0, math.pi, 0)

	local ballSpawn = Instance.new("Attachment")
	ballSpawn.Name = "Center"
	ballSpawn.Parent = workspace.Terrain
	ballSpawn.WorldPosition = Vector3.new(0, y + A.BallRadius + 0.2, 0)
	return m
end

-- What the big screens show. Match calls this whenever the score or the clock changes.
local screenGame = 0
function World.setScreen(home: string, away: string, score: { number }, timeLeft: number, phase: string)
	screenGame += 1
	local now = screenGame
	local top, main, low = Config.GameName:upper(), "PLAY NOW", "Press ⚽ PLAY to use the pitch"
	if phase ~= "idle" then
		main = `{score[1]} - {score[2]}`
		low = `{home}  vs  {away}`
		if phase == "goal" then
			top = "⚽ GOOOAL! ⚽"
		elseif phase == "ended" then
			top = "FULL TIME"
		else
			local t = math.max(0, math.floor(timeLeft))
			top = `{t // 60}:{string.format("%02d", t % 60)}`
		end
	end
	for _, s in screens do
		s.top.Text, s.main.Text, s.low.Text = top, main, low
	end
	if phase == "ended" then
		task.delay(12, function()
			if screenGame == now then -- nobody started another match
				World.setScreen("", "", { 0, 0 }, 0, "idle")
			end
		end)
	end
end

local function buildPlot(root: Instance, index: number): PlotSlot
	local angle = (index - 1) * (2 * math.pi / Config.MaxPlots)
	local pos = Vector3.new(math.sin(angle), 0, math.cos(angle)) * Config.PlotRingRadius
	local cf = CFrame.lookAt(pos, Vector3.zero) * CFrame.Angles(0, math.pi, 0)
	local m = Build.model(root, "Plot" .. index)
	local function at(x: number, y: number, z: number): CFrame
		return cf * CFrame.new(x, y, z)
	end
	local base = Build.part(m, Vector3.new(170, 1, 230), at(0, -0.45, 0), C.Grass, { name = "Base" })
	base.Material = Enum.Material.Grass
	base.CastShadow = false
	-- fence (open at the front for the entrance)
	for _, sx in { -1, 1 } do
		Build.part(m, Vector3.new(1, 3, 230), at(sx * 85, 1.5, 0), C.White)
	end
	Build.part(m, Vector3.new(170, 3, 1), at(0, 1.5, -115), C.White)
	for _, sx in { -1, 1 } do
		Build.part(m, Vector3.new(60, 3, 1), at(sx * 55, 1.5, 115), C.White)
	end
	-- entrance arch + sign
	for _, sx in { -1, 1 } do
		Build.part(m, Vector3.new(2, 14, 2), at(sx * 25, 7, 115), C.Dark)
	end
	local signPart = Build.part(m, Vector3.new(52, 6, 1), at(0, 15, 115), C.Dark, { name = "Sign" })
	local signTexts = {
		Build.sign(signPart, Enum.NormalId.Back, "EMPTY PLOT", C.Yellow),
		Build.sign(signPart, Enum.NormalId.Front, "EMPTY PLOT", C.Yellow),
	}
	-- path to the arena
	local path = Build.part(m, Vector3.new(16, 0.2, 110), at(0, 0.02, 115 + 55), C.Path, { collide = true })
	path.CastShadow = false

	local facilities = Instance.new("Folder")
	facilities.Name = "Facilities"
	facilities.Parent = m
	local pads = Instance.new("Folder")
	pads.Name = "Pads"
	pads.Parent = m
	return { index = index, cf = cf, model = m, facilities = facilities, pads = pads, signTexts = signTexts }
end

function World.build()
	local root = Instance.new("Folder")
	root.Name = "World"
	root.Parent = workspace
	buildGround(root)
	World.arena = buildArena(root)
	local plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "Plots"
	plotsFolder.Parent = root
	for i = 1, Config.MaxPlots do
		World.plots[i] = buildPlot(plotsFolder, i)
	end
end

return World
