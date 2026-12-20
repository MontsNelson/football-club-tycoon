--!strict
-- Draws a club crest (badge) as GUI: used in the club editor (client) and on plot signs (server).
-- A crest is a shape, a pattern and an icon, in the club's two colours.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local Crest = {}

export type CrestData = { Shape: number, Pattern: number, Icon: number, Primary: number, Secondary: number }

local function pick<T>(list: { T }, i: any, default: number): T
	return list[if type(i) == "number" and list[i] then i else default]
end

local function block(parent: Instance, size: UDim2, pos: UDim2, color: Color3)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.Size = size
	f.Position = pos
	f.BackgroundColor3 = color
	f.Parent = parent
end

-- Builds the crest inside `parent` (a square area). Returns the root so it can be destroyed.
function Crest.render(parent: Instance, c: CrestData): GuiObject
	local c1 = pick(Config.ClubColors, c.Primary, 1)
	local c2 = pick(Config.ClubColors, c.Secondary, 10)
	local shape = pick(Config.CrestShapes, c.Shape, 2)
	local pattern = pick(Config.CrestPatterns, c.Pattern, 1)
	local icon = pick(Config.CrestIcons, c.Icon, 1)

	local root = Instance.new("Frame")
	root.Name = "Crest"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = parent

	-- the body clips the pattern to the shape (CanvasGroup respects its UICorner)
	local body = Instance.new("CanvasGroup")
	body.Name = "Body"
	body.AnchorPoint = Vector2.new(0.5, 0.5)
	body.Position = UDim2.fromScale(0.5, 0.5)
	body.Size = UDim2.fromScale(0.9, 0.9)
	body.BackgroundColor3 = c1
	body.BorderSizePixel = 0
	body.ZIndex = 3
	body.Parent = root
	local corner = Instance.new("UICorner")
	corner.Parent = body
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = c2
	stroke.Parent = body

	if shape == "Circle" then
		corner.CornerRadius = UDim.new(0.5, 0)
	elseif shape == "Diamond" then
		body.Size = UDim2.fromScale(0.66, 0.66)
		body.Rotation = 45
		corner.CornerRadius = UDim.new(0.12, 0)
	elseif shape == "Square" then
		corner.CornerRadius = UDim.new(0.12, 0)
	else -- Shield: rounded square with a pointed bottom
		body.Size = UDim2.fromScale(0.8, 0.62)
		body.Position = UDim2.fromScale(0.5, 0.38)
		corner.CornerRadius = UDim.new(0.18, 0)
		local tip = Instance.new("Frame")
		tip.AnchorPoint = Vector2.new(0.5, 0.5)
		tip.Size = UDim2.fromScale(0.57, 0.57)
		tip.Position = UDim2.fromScale(0.5, 0.6)
		tip.Rotation = 45
		tip.BackgroundColor3 = c1
		tip.BorderSizePixel = 0
		tip.ZIndex = 2
		tip.Parent = root
		local ts = Instance.new("UIStroke")
		ts.Thickness = 3
		ts.Color = c2
		ts.Parent = tip
		local tc = Instance.new("UICorner")
		tc.CornerRadius = UDim.new(0.12, 0)
		tc.Parent = tip
	end

	if pattern == "Stripes" then
		for i = 0, 2 do
			block(body, UDim2.fromScale(0.14, 1), UDim2.fromScale(0.15 + i * 0.28, 0), c2)
		end
	elseif pattern == "Halves" then
		block(body, UDim2.fromScale(0.5, 1), UDim2.fromScale(0, 0), c2)
	elseif pattern == "Band" then
		block(body, UDim2.fromScale(1, 0.26), UDim2.fromScale(0, 0.37), c2)
	elseif pattern == "Ring" then
		local ring = Instance.new("Frame")
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.5)
		ring.Size = UDim2.fromScale(0.72, 0.72)
		ring.BackgroundTransparency = 1
		ring.Parent = body
		local rc = Instance.new("UICorner")
		rc.CornerRadius = UDim.new(0.5, 0)
		rc.Parent = ring
		local rs = Instance.new("UIStroke")
		rs.Thickness = 4
		rs.Color = c2
		rs.Parent = ring
	end

	-- icon on top, never rotated, with a dark outline so it reads on any colour
	local t = Instance.new("TextLabel")
	t.Name = "Icon"
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, if shape == "Shield" then 0.45 else 0.5)
	t.Size = UDim2.fromScale(0.5, 0.5)
	t.BackgroundTransparency = 1
	t.Text = icon
	t.TextScaled = true
	t.Font = Enum.Font.FredokaOne
	t.TextColor3 = Color3.new(1, 1, 1)
	t.ZIndex = 6
	t.Parent = root
	return root
end

return Crest
