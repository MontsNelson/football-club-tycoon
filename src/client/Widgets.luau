--!strict
-- Small helpers to build the game's windows and buttons in one style.

local Players = game:GetService("Players")

local Widgets = {}

Widgets.FONT = Enum.Font.FredokaOne
Widgets.GREEN = Color3.fromRGB(70, 200, 100)
Widgets.RED = Color3.fromRGB(200, 90, 80)
Widgets.BLUE = Color3.fromRGB(90, 110, 200)
Widgets.GREY = Color3.fromRGB(100, 105, 125)
Widgets.PANEL = Color3.fromRGB(45, 50, 72)

function Widgets.corner(parent: Instance, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 12)
	c.Parent = parent
end

function Widgets.stroke(parent: Instance, thickness: number?, color: Color3?)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness or 2
	s.Color = color or Color3.fromRGB(20, 20, 30)
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

function Widgets.text(parent: Instance, t: string, size: UDim2, pos: UDim2, color: Color3?, align: Enum.TextXAlignment?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = pos
	l.Font = Widgets.FONT
	l.Text = t
	l.TextScaled = true
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.TextXAlignment = align or Enum.TextXAlignment.Center
	l.Parent = parent
	return l
end

function Widgets.button(parent: Instance, t: string, size: UDim2, pos: UDim2, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = color
	b.Font = Widgets.FONT
	b.Text = t
	b.TextScaled = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Parent = parent
	Widgets.corner(b, 10)
	return b
end

function Widgets.clear(parent: Instance)
	for _, c in parent:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

-- Keeps a centered window inside the usable screen (gui.AbsoluteSize already leaves out the top bar and notch).
function Widgets.fit(gui: ScreenGui, win: Frame, w: number, h: number, minH: number?)
	local scale = win:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = win
	local low = math.min(minH or h, h)
	local function apply()
		local v = gui.AbsoluteSize
		if v.X < 50 or v.Y < 50 then
			return
		end
		local room = v.Y - 14
		local k = math.min(1, (v.X - 20) / w, room / low)
		scale.Scale = k
		win.Size = UDim2.fromOffset(w, math.clamp(room / k, low, h))
	end
	apply()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(apply)
end

-- A centered window with a title and an X button that fits any screen size.
-- minH: the shortest the window can get. On a phone it gets shorter first and only then smaller, so text
-- and buttons stay big enough to read and tap (lists inside scroll).
function Widgets.window(name: string, title: string, w: number, h: number, minH: number?): (ScreenGui, Frame)
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 8
	gui.Parent = player:WaitForChild("PlayerGui")
	local win = Instance.new("Frame")
	win.AnchorPoint = Vector2.new(0.5, 0.5)
	win.Position = UDim2.fromScale(0.5, 0.5)
	win.Size = UDim2.fromOffset(w, h)
	win.BackgroundColor3 = Color3.fromRGB(32, 36, 54)
	win.Visible = false
	win.Parent = gui
	Widgets.corner(win, 18)
	Widgets.stroke(win, 3)
	Widgets.fit(gui, win, w, h, minH)
	Widgets.text(win, title, UDim2.new(1, -120, 0, 36), UDim2.fromOffset(60, 12), Color3.fromRGB(255, 220, 80))
	local closeB = Widgets.button(win, "X", UDim2.fromOffset(40, 40), UDim2.new(1, -50, 0, 10), Color3.fromRGB(200, 80, 80))
	closeB.Activated:Connect(function()
		win.Visible = false
	end)
	-- close automatically when a match starts
	player:GetAttributeChangedSignal("InMatch"):Connect(function()
		if player:GetAttribute("InMatch") then
			win.Visible = false
		end
	end)
	return gui, win
end

-- A button in the left-hand HUD column.
function Widgets.hudButton(t: string, row: number, color: Color3): TextButton
	local hud = Players.LocalPlayer.PlayerGui:WaitForChild("HUD")
	local b = Widgets.button(hud, t, UDim2.fromOffset(96, 36), UDim2.new(0, 10, 0.45, row * 44), color)
	Widgets.stroke(b, 2)
	b:SetAttribute("HudMenu", true)
	return b
end

return Widgets
