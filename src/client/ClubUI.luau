--!strict
-- Club creator window (name + two colours) and the HUD "Club" button that reopens it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Crest = require(ReplicatedStorage.Shared.Crest)

local Device = require(script.Parent.Device)
local Widgets = require(script.Parent.Widgets)

local player = Players.LocalPlayer
local SetClub = Net.event("SetClub")

local ClubUI = {}

local FONT = Enum.Font.FredokaOne
local gui: ScreenGui
local window: Frame
local nameBox: TextBox
local preview: TextLabel
local previewStripe: Frame
local title: TextLabel
local skipButton: TextButton
local swatches: { { [number]: TextButton } } = { {}, {} }
local chosen = { 1, 10 }
local crest = { Shape = 2, Pattern = 1, Icon = 1 }
local crestHolder: Frame
local crestLabels: { [string]: TextLabel } = {}
local suggestion = ""
local isFirst = false

local function corner(parent: Instance, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 12)
	c.Parent = parent
end

local function stroke(parent: Instance, thickness: number?, color: Color3?)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness or 2
	s.Color = color or Color3.fromRGB(20, 20, 30)
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

local function text(parent: Instance, t: string, size: UDim2, pos: UDim2, color: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = pos
	l.Font = FONT
	l.Text = t
	l.TextScaled = true
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.Parent = parent
	return l
end

local function button(parent: Instance, t: string, size: UDim2, pos: UDim2, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = color
	b.Font = FONT
	b.Text = t
	b.TextScaled = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.AutoButtonColor = true
	b.Parent = parent
	corner(b, 10)
	return b
end

local function refresh()
	local c1 = Config.ClubColors[chosen[1]]
	local c2 = Config.ClubColors[chosen[2]]
	preview.Text = if nameBox.Text ~= "" then string.upper(nameBox.Text) else string.upper(suggestion)
	preview.TextColor3 = c2
	preview.Parent.BackgroundColor3 = c1
	previewStripe.BackgroundColor3 = c2
	if crestHolder then
		crestHolder:ClearAllChildren()
		Crest.render(crestHolder, { Shape = crest.Shape, Pattern = crest.Pattern, Icon = crest.Icon, Primary = chosen[1], Secondary = chosen[2] })
		crestLabels.Shape.Text = Config.CrestShapes[crest.Shape]
		crestLabels.Pattern.Text = Config.CrestPatterns[crest.Pattern]
		crestLabels.Icon.Text = Config.CrestIcons[crest.Icon]
	end
	for row = 1, 2 do
		for i, b in swatches[row] do
			local s = b:FindFirstChildOfClass("UIStroke") :: UIStroke
			s.Thickness = if i == chosen[row] then 4 else 1
			s.Color = if i == chosen[row] then Color3.fromRGB(255, 230, 80) else Color3.fromRGB(20, 20, 30)
		end
	end
end

local function swatchRow(y: number, row: number)
	text(window, if row == 1 then "Main colour" else "Second colour", UDim2.fromOffset(150, 24), UDim2.fromOffset(20, y), Color3.fromRGB(220, 225, 240)).TextXAlignment = Enum.TextXAlignment.Left
	for i, col in Config.ClubColors do
		local b = Instance.new("TextButton")
		b.Size = UDim2.fromOffset(30, 30)
		b.Position = UDim2.fromOffset(20 + (i - 1) * 36, y + 28)
		b.BackgroundColor3 = col
		b.Text = ""
		b.Parent = window
		corner(b, 15)
		stroke(b, 1)
		b.Activated:Connect(function()
			chosen[row] = i
			refresh()
		end)
		swatches[row][i] = b
	end
end

local function close()
	window.Visible = false
end

function ClubUI.init()
	gui = Instance.new("ScreenGui")
	gui.Name = "ClubCreator"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10
	gui.Parent = player:WaitForChild("PlayerGui")

	window = Instance.new("Frame")
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromOffset(470, 540)
	window.BackgroundColor3 = Color3.fromRGB(32, 36, 54)
	window.Visible = false
	window.Parent = gui
	corner(window, 18)
	stroke(window, 3)
	title = text(window, "CREATE YOUR CLUB", UDim2.new(1, -40, 0, 40), UDim2.fromOffset(20, 12), Color3.fromRGB(255, 220, 80))

	-- preview banner
	local banner = Instance.new("Frame")
	banner.Size = UDim2.new(1, -40, 0, 56)
	banner.Position = UDim2.fromOffset(20, 60)
	banner.Parent = window
	corner(banner, 10)
	previewStripe = Instance.new("Frame")
	previewStripe.Size = UDim2.new(1, 0, 0, 8)
	previewStripe.Position = UDim2.new(0, 0, 1, -8)
	previewStripe.BorderSizePixel = 0
	previewStripe.Parent = banner
	preview = text(banner, "", UDim2.new(1, -20, 1, -16), UDim2.fromOffset(10, 4))

	nameBox = Instance.new("TextBox")
	nameBox.Size = UDim2.new(1, -100, 0, 44)
	nameBox.Position = UDim2.fromOffset(20, 128)
	nameBox.BackgroundColor3 = Color3.fromRGB(240, 242, 250)
	nameBox.Font = FONT
	nameBox.PlaceholderText = "Club name"
	nameBox.Text = ""
	nameBox.TextScaled = true
	nameBox.TextColor3 = Color3.fromRGB(30, 30, 40)
	nameBox.ClearTextOnFocus = false
	nameBox.Parent = window
	corner(nameBox, 10)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.Parent = nameBox
	nameBox:GetPropertyChangedSignal("Text"):Connect(function()
		if #nameBox.Text > Config.ClubNameMax then
			nameBox.Text = nameBox.Text:sub(1, Config.ClubNameMax)
		end
		refresh()
	end)

	local dice = button(window, "🎲", UDim2.fromOffset(60, 44), UDim2.new(1, -78, 0, 128), Color3.fromRGB(90, 110, 200))
	dice.Activated:Connect(function()
		local a = Config.ClubWordsA[math.random(#Config.ClubWordsA)]
		local b = Config.ClubWordsB[math.random(#Config.ClubWordsB)]
		nameBox.Text = `{a} {b}`
		chosen[1] = math.random(#Config.ClubColors)
		crest.Shape = math.random(#Config.CrestShapes)
		crest.Pattern = math.random(#Config.CrestPatterns)
		crest.Icon = math.random(#Config.CrestIcons)
		repeat
			chosen[2] = math.random(#Config.ClubColors)
		until chosen[2] ~= chosen[1]
		refresh()
	end)

	swatchRow(186, 1)
	swatchRow(256, 2)

	-- club badge
	text(window, "Club badge", UDim2.fromOffset(150, 24), UDim2.fromOffset(20, 322), Color3.fromRGB(220, 225, 240)).TextXAlignment = Enum.TextXAlignment.Left
	crestHolder = Instance.new("Frame")
	crestHolder.BackgroundTransparency = 1
	crestHolder.Size = UDim2.fromOffset(104, 104)
	crestHolder.Position = UDim2.fromOffset(24, 350)
	crestHolder.Parent = window
	local lists = { Shape = Config.CrestShapes, Pattern = Config.CrestPatterns, Icon = Config.CrestIcons }
	for row, key in { "Shape", "Pattern", "Icon" } do
		local y = 350 + (row - 1) * 36
		local list = lists[key]
		text(window, key, UDim2.fromOffset(80, 30), UDim2.fromOffset(146, y), Color3.fromRGB(200, 205, 225)).TextXAlignment = Enum.TextXAlignment.Left
		local prev = button(window, "<", UDim2.fromOffset(36, 30), UDim2.fromOffset(230, y), Color3.fromRGB(90, 110, 200))
		local lbl = text(window, "", UDim2.fromOffset(120, 30), UDim2.fromOffset(270, y))
		local nxt = button(window, ">", UDim2.fromOffset(36, 30), UDim2.fromOffset(394, y), Color3.fromRGB(90, 110, 200))
		crestLabels[key] = lbl
		prev.Activated:Connect(function()
			crest[key] = (crest[key] - 2) % #list + 1
			refresh()
		end)
		nxt.Activated:Connect(function()
			crest[key] = crest[key] % #list + 1
			refresh()
		end)
	end

	local create = button(window, "CREATE CLUB ✔", UDim2.fromOffset(250, 50), UDim2.new(0.5, -125 + 60, 1, -66), Color3.fromRGB(70, 200, 100))
	create.Activated:Connect(function()
		local name = nameBox.Text
		if name == "" then
			name = suggestion
		end
		SetClub:FireServer({ name = name, primary = chosen[1], secondary = chosen[2], shape = crest.Shape, pattern = crest.Pattern, icon = crest.Icon })
		close()
	end)
	skipButton = button(window, "Skip", UDim2.fromOffset(100, 50), UDim2.new(0.5, -125 - 60, 1, -66), Color3.fromRGB(110, 115, 135))
	skipButton.Activated:Connect(function()
		if isFirst then
			SetClub:FireServer({ random = true, primary = chosen[1], secondary = chosen[2], shape = crest.Shape, pattern = crest.Pattern, icon = crest.Icon })
		end
		close()
	end)

	-- Phones: badge and buttons go to the right of the name and colours, so nothing is tiny.
	-- (window sizes: 470 x 540 normally, 900 x 330 on a phone in landscape)
	local phone = false
	local function arrange()
		local v = workspace.CurrentCamera.ViewportSize
		if not phone and Device.isPhone() and v.X > v.Y then
			phone = true
			for _, c in window:GetChildren() do
				if not c:IsA("GuiObject") then
					continue
				end
				local p, s = c.Position, c.Size
				if p.Y.Scale == 0 and p.Y.Offset >= 322 then
					c.Position = UDim2.fromOffset(p.X.Offset + 440, p.Y.Offset - 292)
				elseif s.X.Scale == 1 then
					c.Size = UDim2.fromOffset(470 + s.X.Offset, s.Y.Offset)
				end
			end
			dice.Position = UDim2.fromOffset(392, 128)
			skipButton.Position = UDim2.new(0, 460, 1, -76)
			create.Position = UDim2.new(0, 572, 1, -76)
		end
	end
	arrange()
	Widgets.fit(gui, window, if phone then 900 else 470, if phone then 330 else 540)

	-- HUD button to edit the club later
	local hud = player.PlayerGui:WaitForChild("HUD")
	local edit = button(hud, "🏟️ Club", UDim2.fromOffset(96, 36), UDim2.new(0, 10, 0.45, 0), Color3.fromRGB(90, 110, 200))
	edit:SetAttribute("HudMenu", true)
	stroke(edit, 2)
	edit.Activated:Connect(function()
		if player:GetAttribute("InMatch") then
			return
		end
		SetClub:FireServer({ open = true })
	end)

	Net.event("OpenClub").OnClientEvent:Connect(function(msg)
		if type(msg) ~= "table" then
			return
		end
		suggestion = if type(msg.suggestion) == "string" then msg.suggestion else "My Club"
		nameBox.Text = if type(msg.name) == "string" then msg.name else ""
		chosen[1] = if Config.ClubColors[msg.primary] then msg.primary else 1
		chosen[2] = if Config.ClubColors[msg.secondary] then msg.secondary else 10
		crest.Shape = if Config.CrestShapes[msg.shape] then msg.shape else 2
		crest.Pattern = if Config.CrestPatterns[msg.pattern] then msg.pattern else 1
		crest.Icon = if Config.CrestIcons[msg.icon] then msg.icon else 1
		isFirst = msg.first == true
		title.Text = if msg.first then "CREATE YOUR CLUB" else "EDIT YOUR CLUB"
		skipButton.Text = if msg.first then "Skip" else "Cancel"
		refresh()
		window.Visible = true
	end)
end

-- On first join "Skip" gives a random club name; when editing, "Cancel" just closes.
function ClubUI.isOpen(): boolean
	return window ~= nil and window.Visible
end

return ClubUI
