--!strict
-- Guide beam from the player to the next pad to buy (the pad the server marked "Next").
-- Green when affordable, yellow while saving up. Hidden during matches.

local Players = game:GetService("Players")

local player = Players.LocalPlayer

local Guide = {}

local beam: Beam
local a0: Attachment
local a1: Attachment
local arrow: BillboardGui

local function findNextPad(): BasePart?
	local idx = player:GetAttribute("PlotIndex")
	local world = workspace:FindFirstChild("World")
	local plots = world and world:FindFirstChild("Plots")
	local plot = plots and type(idx) == "number" and plots:FindFirstChild("Plot" .. idx)
	local pads = plot and plot:FindFirstChild("Pads")
	if not pads then
		return nil
	end
	for _, p in pads:GetChildren() do
		if p:IsA("BasePart") and p:GetAttribute("Next") then
			return p
		end
	end
	return nil
end

function Guide.init()
	a0 = Instance.new("Attachment")
	a0.Name = "GuideFrom"
	a1 = Instance.new("Attachment")
	a1.Name = "GuideTo"
	a1.Parent = workspace.Terrain

	beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Width0 = 1.2
	beam.Width1 = 1.2
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	beam.TextureMode = Enum.TextureMode.Wrap
	beam.TextureLength = 3
	beam.TextureSpeed = 2
	beam.Transparency = NumberSequence.new(0.3)
	beam.Enabled = false
	beam.Parent = workspace.Terrain

	arrow = Instance.new("BillboardGui")
	arrow.Size = UDim2.fromOffset(60, 60)
	arrow.StudsOffsetWorldSpace = Vector3.new(0, 8, 0)
	arrow.AlwaysOnTop = true
	arrow.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Text = "⬇"
	t.TextScaled = true
	t.Font = Enum.Font.FredokaOne
	t.TextColor3 = Color3.fromRGB(255, 230, 80)
	t.TextStrokeTransparency = 0
	t.Parent = arrow
	arrow.Parent = player:WaitForChild("PlayerGui")

	task.spawn(function()
		while true do
			task.wait(0.3)
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local pad = findNextPad()
			local show = root ~= nil and pad ~= nil and not player:GetAttribute("InMatch")
			if show and root and pad then
				if a0.Parent ~= root then
					a0.Parent = root
				end
				a1.WorldPosition = pad.Position + Vector3.new(0, 0.6, 0)
				local price = pad:GetAttribute("Price")
				local cash = player:GetAttribute("Cash")
				local canBuy = type(price) == "number" and type(cash) == "number" and cash >= price
				local col = if canBuy then Color3.fromRGB(90, 255, 120) else Color3.fromRGB(255, 220, 70)
				beam.Color = ColorSequence.new(col)
				-- hide the beam when standing on/next to the pad
				beam.Enabled = (root.Position - pad.Position).Magnitude > 9
				arrow.Adornee = pad
				arrow.Enabled = true
				arrow.StudsOffsetWorldSpace = Vector3.new(0, 7 + math.sin(os.clock() * 4) * 0.8, 0)
			else
				beam.Enabled = false
				arrow.Enabled = false
			end
		end
	end)
end

return Guide
