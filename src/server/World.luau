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
	-- lines
	local function line(size: Vector3, pos: Vector3)
		Build.part(m, size, CFrame.new(pos + Vector3.new(0, y + 0.03, 0)), C.White, { collide = false })
	end
	line(Vector3.new(2 * L, 0.04, 0.5), Vector3.new(0, 0, W))
	line(Vector3.new(2 * L, 0.04, 0.5), Vector3.new(0, 0, -W))
	line(Vector3.new(0.5, 0.04, 2 * W), Vector3.new(L, 0, 0))
	line(Vector3.new(0.5, 0.04, 2 * W), Vector3.new(-L, 0, 0))
	line(Vector3.new(0.5, 0.04, 2 * W), Vector3.new(0, 0, 0))
	for _, s in { -1, 1 } do
		line(Vector3.new(0.5, 0.04, 36), Vector3.new(s * (L - 16), 0, 0))
		line(Vector3.new(16, 0.04, 0.5), Vector3.new(s * (L - 8), 0, 18))
		line(Vector3.new(16, 0.04, 0.5), Vector3.new(s * (L - 8), 0, -18))
	end
	local circle = Build.part(m, Vector3.new(0.05, 20, 20), CFrame.new(0, y + 0.02, 0) * CFrame.Angles(0, 0, math.rad(90)), C.White, { shape = Enum.PartType.Cylinder, collide = false })
	circle.Transparency = 0.15
	Build.part(m, Vector3.new(0.06, 18.6, 18.6), CFrame.new(0, y + 0.03, 0) * CFrame.Angles(0, 0, math.rad(90)), C.Grass, { shape = Enum.PartType.Cylinder, collide = false })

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
			Build.part(gm, Vector3.new(0.7, A.GoalHeight, 0.7), CFrame.new(gx, y + A.GoalHeight / 2, z), C.White)
		end
		Build.part(gm, Vector3.new(0.7, 0.7, 2 * A.GoalHalfWidth + 0.7), CFrame.new(gx, y + A.GoalHeight, 0), C.White)
		local bx = gx + s * A.GoalDepth
		Build.part(gm, Vector3.new(0.3, A.GoalHeight, 2 * A.GoalHalfWidth), CFrame.new(bx, y + A.GoalHeight / 2, 0), C.White, { transparency = 0.45, name = "Net", material = Enum.Material.Fabric })
		Build.part(gm, Vector3.new(A.GoalDepth, 0.3, 2 * A.GoalHalfWidth), CFrame.new(gx + s * A.GoalDepth / 2, y + A.GoalHeight, 0), C.White, { transparency = 0.45, name = "Net", material = Enum.Material.Fabric })
		for _, z in { -A.GoalHalfWidth, A.GoalHalfWidth } do
			Build.part(gm, Vector3.new(A.GoalDepth, A.GoalHeight, 0.3), CFrame.new(gx + s * A.GoalDepth / 2, y + A.GoalHeight / 2, z), C.White, { transparency = 0.45, name = "Net", material = Enum.Material.Fabric })
		end
	end

	-- decorative stands along the long sides, with a crowd (simple fans: shirt + head)
	local seatColors = { C.Red, C.Blue, C.Yellow, C.White }
	local crowd = Instance.new("Folder")
	crowd.Name = "Crowd"
	crowd.Parent = m
	local SHIRTS = { C.Red, C.Blue, C.Yellow, C.White, Color3.fromRGB(40, 170, 80), Color3.fromRGB(240, 130, 30), Color3.fromRGB(140, 70, 200), Color3.fromRGB(30, 30, 40) }
	local SKIN = { Color3.fromRGB(255, 220, 180), Color3.fromRGB(230, 180, 130), Color3.fromRGB(180, 120, 80), Color3.fromRGB(120, 80, 50) }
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
		f.PrimaryPart = body
	end
	for _, sz in { -1, 1 } do
		for tier = 0, 5 do
			local d = W + 6 + tier * 4
			Build.part(m, Vector3.new(2 * L + 20, 2 + tier * 2.2, 4), CFrame.new(0, y + 1 + tier * 1.1, sz * d), C.Concrete, { material = Enum.Material.Concrete })
			for i = -9, 9 do
				Build.part(m, Vector3.new(4, 1, 2), CFrame.new(i * 7, y + 2.4 + tier * 2.2, sz * (d - 0.5)), seatColors[(i + tier) % 4 + 1], { collide = false })
				fan(Vector3.new(i * 7 - 1, y + 2.9 + tier * 2.2, sz * (d - 0.5)))
				fan(Vector3.new(i * 7 + 1.5, y + 2.9 + tier * 2.2, sz * (d - 0.5)))
			end
		end
	end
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
			Build.part(m, Vector3.new(0.3, 5, 0.3), CFrame.new(sx * L, y + 2.5, sz * W), C.White, { collide = false })
			local flag = Build.part(m, Vector3.new(0.1, 1.2, 1.6), CFrame.new(sx * L, y + 4.4, sz * W - sz * 0.8), C.Yellow, { collide = false, material = Enum.Material.Fabric })
			flag.CastShadow = false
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
		end
	end
	-- LED advertising boards around the pitch
	local ads = { "FOOTBALL POWERS", "⚡ POWER UP!", "⚽ SCORE GOALS", "🏆 WIN TROPHIES", "BUILD YOUR CLUB" }
	local adColors = { C.Blue, C.Red, C.Dark, Color3.fromRGB(30, 140, 70) }
	local n = 0
	for _, sz in { -1, 1 } do
		for i = -2, 2 do
			n += 1
			local board = Build.part(m, Vector3.new(23, 2.6, 0.5), CFrame.new(i * 24, y + 1.3, sz * (W + 3.3)), adColors[n % #adColors + 1], { material = Enum.Material.Neon, collide = false })
			board.CastShadow = false
			Build.sign(board, if sz > 0 then Enum.NormalId.Front else Enum.NormalId.Back, ads[n % #ads + 1], Color3.new(1, 1, 1))
		end
	end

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
