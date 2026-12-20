--!strict
-- Makes matches easy to read: "YOU" marker and outline on your player, green/red markers over
-- teammates and rivals, "SCORE HERE" over the goal you attack and "YOUR GOAL" over the one you
-- defend, a controls panel, and short tips during your first matches.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local W = require(script.Parent.Widgets)

local player = Players.LocalPlayer
local A = Config.Arena

local MatchGuide = {}

local ALLY = Color3.fromRGB(80, 200, 255)
local RIVAL = Color3.fromRGB(255, 80, 80)
local YOU = Color3.fromRGB(255, 225, 60)

local fx: Folder? = nil -- 3D bits in the world
local guis: Folder? = nil -- billboards must live in PlayerGui to draw
local youOutline: Highlight? = nil
local panel: Frame? = nil
local tipLabel: TextLabel? = nil
local matchesSeen = 0
local active = false

local function marker(adornee: Instance, text: string, color: Color3, size: number, offset: number): BillboardGui
	local bb = Instance.new("BillboardGui")
	bb.Adornee = adornee
	bb.AlwaysOnTop = true
	bb.Size = UDim2.fromOffset(size * 4, size)
	bb.StudsOffset = Vector3.new(0, offset, 0)
	bb.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextScaled = true
	t.Font = W.FONT
	t.TextColor3 = color
	t.TextStrokeTransparency = 0.2
	t.Parent = bb
	bb.Parent = guis
	return bb
end

local function goalSign(x: number, text: string, color: Color3)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.one
	p.Position = Vector3.new(x, A.GroundY + A.GoalHeight + 5, 0)
	p.Parent = fx
	local bb = marker(p, text, color, 46, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 400
	-- a glowing line on the goal mouth
	local line = Instance.new("Part")
	line.Anchored = true
	line.CanCollide = false
	line.CanQuery = false
	line.CanTouch = false
	line.Material = Enum.Material.Neon
	line.Color = color
	line.Transparency = 0.35
	line.Size = Vector3.new(0.6, 0.15, A.GoalHalfWidth * 2)
	line.Position = Vector3.new(x, A.GroundY + 0.1, 0)
	line.Parent = fx
end

local function tagged(m: Instance): boolean
	return m:FindFirstChild("FP_Mark") ~= nil
end

-- markers over everyone else on the pitch (refreshed while the match runs: rigs can be swapped)
local function markOthers(myTeam: number)
	local f = fx
	if not f then
		return
	end
	local function mark(model: Model, team: number)
		local head = model:FindFirstChild("Head")
		if not head or tagged(model) then
			return
		end
		local tag = Instance.new("BoolValue")
		tag.Name = "FP_Mark"
		tag.Parent = model
		local ally = team == myTeam
		local bb = marker(head, "▼", if ally then ALLY else RIVAL, 14, 2.2)
		bb.Name = model.Name
		tag.Destroying:Connect(function()
			bb:Destroy()
		end)
		-- remove the tag (and marker) when the match ends
		f.Destroying:Connect(function()
			tag:Destroy()
		end)
	end
	for _, p in Players:GetPlayers() do
		local team = p:GetAttribute("MatchTeam")
		if p ~= player and type(team) == "number" and p.Character then
			mark(p.Character, team)
		end
	end
	local folder = workspace:FindFirstChild("MatchActors")
	if folder then
		for _, m in folder:GetChildren() do
			local team = m:GetAttribute("Team")
			if m:IsA("Model") and type(team) == "number" then
				mark(m, team)
			end
		end
	end
end

local function controlsText(): string
	local power = Config.Powers[player:GetAttribute("Equipped") :: any] or Config.Powers.FireShot
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return `FIRST TO {Config.Match.GoalsToWin} GOALS WINS\nKICK: shoot (hold = stronger)\nPASS: to a teammate\nTACKLE: steal the ball\nDRIBBLE: quick dodge\nPOWER: {power.icon} {power.name}`
	end
	return `FIRST TO {Config.Match.GoalsToWin} GOALS WINS\nClick: shoot (hold = stronger)\nR: pass   ·   Shift: sprint\nE: tackle (steal the ball)\nQ: dribble dodge\nF: {power.icon} {power.name}`
end

local TIPS = {
	"⚽ Run into the ball to take it. It sticks to your feet!",
	"🎯 Face the goal and click to shoot. Hold for a stronger shot.",
	"🦵 A rival has the ball? Get close and press E to steal it.",
	"🧤 The keeper comes out if you dribble too close. Shoot from further out!",
}

local function start(myTeam: number)
	if active then
		return
	end
	active = true
	matchesSeen += 1
	local f = Instance.new("Folder")
	f.Name = "FP_MatchGuide"
	f.Parent = workspace
	fx = f
	local g = Instance.new("Folder")
	g.Name = "FP_MatchGuideGuis"
	g.Parent = player:WaitForChild("PlayerGui")
	guis = g

	-- you: marker + outline, kept attached to your current character
	local youMarker: BillboardGui? = nil
	local function attachYou()
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not char or not root then
			return
		end
		if not youMarker or youMarker.Adornee ~= root then
			if youMarker then
				youMarker:Destroy()
			end
			youMarker = marker(root, "▼ YOU", YOU, 22, 3.8)
		end
		if not youOutline or youOutline.Parent ~= char then
			if youOutline then
				youOutline:Destroy()
			end
			local hl = Instance.new("Highlight")
			hl.FillTransparency = 1
			hl.OutlineColor = YOU
			hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			hl.Parent = char
			youOutline = hl
		end
	end
	attachYou()
	-- goals: team 1 attacks +X, team 2 attacks -X
	local attackX = if myTeam == 2 then -A.HalfLength else A.HalfLength
	goalSign(attackX, "⚽ SCORE HERE", Color3.fromRGB(110, 255, 120))
	goalSign(-attackX, "🛡 YOUR GOAL", ALLY)

	if panel then
		panel.Visible = true
		local t = panel:FindFirstChild("Text") :: TextLabel
		t.Text = controlsText()
	end

	task.spawn(function()
		local stillOn = f
		while fx == stillOn and stillOn.Parent do
			markOthers(myTeam)
			attachYou()
			task.wait(1)
		end
	end)

	-- tips in your first 3 matches of the session
	if matchesSeen <= 3 and tipLabel then
		local tl = tipLabel
		task.spawn(function()
			task.wait(3.5)
			for _, tip in TIPS do
				if fx ~= f then
					break
				end
				tl.Text = tip
				tl.Visible = true
				task.wait(6)
			end
			tl.Visible = false
		end)
	end
end

local function stop()
	active = false
	if fx then
		fx:Destroy()
		fx = nil
	end
	if guis then
		guis:Destroy()
		guis = nil
	end
	if youOutline then
		youOutline:Destroy()
		youOutline = nil
	end
	if panel then
		panel.Visible = false
	end
	if tipLabel then
		tipLabel.Visible = false
	end
end

function MatchGuide.setMatch(st: any)
	if st and st.active and type(st.team) == "number" then
		start(st.team)
	else
		stop()
	end
end

function MatchGuide.init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "MatchGuide"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 3
	gui.Parent = player:WaitForChild("PlayerGui")

	local p = Instance.new("Frame")
	p.AnchorPoint = Vector2.new(0, 1)
	p.Position = UDim2.new(0, 10, 1, -70)
	p.Size = UDim2.fromOffset(230, 128)
	p.BackgroundColor3 = Color3.fromRGB(25, 28, 42)
	p.BackgroundTransparency = 0.3
	p.Visible = false
	p.Parent = gui
	W.corner(p, 10)
	local t = W.text(p, "", UDim2.new(1, -16, 1, -12), UDim2.fromOffset(8, 6), Color3.new(1, 1, 1), Enum.TextXAlignment.Left)
	t.Name = "Text"
	t.TextYAlignment = Enum.TextYAlignment.Top
	t.TextScaled = false
	t.TextSize = 15
	t.TextWrapped = true
	panel = p

	local tip = W.text(gui, "", UDim2.fromOffset(560, 40), UDim2.new(0.5, -280, 0, 175), Color3.fromRGB(255, 235, 120))
	tip.BackgroundColor3 = Color3.fromRGB(25, 28, 42)
	tip.BackgroundTransparency = 0.25
	tip.Visible = false
	W.corner(tip, 10)
	tipLabel = tip

	player.CharacterRemoving:Connect(stop)
end

return MatchGuide
