--!strict
-- On-screen match buttons for phones and tablets, placed around Roblox's jump button so none overlap.
-- KICK is the big one next to jump; SPRINT is a switch, so a thumb stays free to kick.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local W = require(script.Parent.Widgets)

local TouchPad = {}

export type Handler = (name: string, state: Enum.UserInputState) -> any

-- Centre from the bottom-right corner and size, for Roblox's small (70 px) jump button.
local SPOTS: { [string]: { number } } = {
	KICK = { 146, 58, 76 },
	PASS = { 222, 58, 56 },
	SPRINT = { 54, 128, 56 },
	TACKLE = { 122, 134, 56 },
	DRIBBLE = { 190, 134, 56 },
	POWER = { 54, 194, 56 },
}
local COLORS: { [string]: Color3 } = {
	KICK = Color3.fromRGB(230, 70, 70),
	PASS = Color3.fromRGB(60, 140, 240),
	SPRINT = Color3.fromRGB(70, 75, 95),
	TACKLE = Color3.fromRGB(200, 120, 40),
	DRIBBLE = Color3.fromRGB(130, 80, 200),
	POWER = Color3.fromRGB(235, 160, 40),
}

local buttons: { [string]: TextButton } = {}

local function layout()
	-- Roblox uses a bigger, higher jump button when the short side is over 500 px (tablets)
	local v = workspace.CurrentCamera.ViewportSize
	local big = math.min(v.X, v.Y) > 500
	local k, dx, dy = if big then 1.5 else 1, if big then 20 else 0, if big then 68 else 0
	for name, b in buttons do
		local s = SPOTS[name]
		b.Size = UDim2.fromOffset(s[3] * k, s[3] * k)
		b.Position = UDim2.new(1, -(s[1] * k + dx), 1, -(s[2] * k + dy))
	end
end

function TouchPad.init(handlers: { [string]: Handler })
	local gui = Instance.new("ScreenGui")
	gui.Name = "TouchPad"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 2
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	for name, fn in handlers do
		local b = Instance.new("TextButton")
		b.Name = name
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.BackgroundColor3 = COLORS[name]
		b.BackgroundTransparency = 0.25
		b.AutoButtonColor = false
		b.Font = W.FONT
		b.Text = name
		b.TextScaled = true
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Visible = false
		b.Parent = gui
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = b
		W.stroke(b, 2)
		local pad = Instance.new("UIPadding")
		for _, side in { "PaddingLeft", "PaddingRight" } do
			(pad :: any)[side] = UDim.new(0.12, 0)
		end
		for _, side in { "PaddingTop", "PaddingBottom" } do
			(pad :: any)[side] = UDim.new(if name == "POWER" then 0.2 else 0.3, 0)
		end
		pad.Parent = b
		buttons[name] = b
		-- follow the finger that pressed, so letting go outside the button still counts
		local held: InputObject? = nil
		b.InputBegan:Connect(function(input)
			if held or input.UserInputType ~= Enum.UserInputType.Touch or input.UserInputState ~= Enum.UserInputState.Begin then
				return
			end
			held = input
			b.BackgroundTransparency = 0
			fn(name, Enum.UserInputState.Begin)
		end)
		local function release(state: Enum.UserInputState)
			held = nil
			b.BackgroundTransparency = 0.25
			fn(name, state)
		end
		UserInputService.InputEnded:Connect(function(input)
			if held == input then
				release(Enum.UserInputState.End)
			end
		end)
		b:GetPropertyChangedSignal("Visible"):Connect(function()
			if not b.Visible and held then
				release(Enum.UserInputState.Cancel)
			end
		end)
	end
	layout()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)
end

function TouchPad.show(name: string, on: boolean)
	local b = buttons[name]
	if b then
		b.Visible = on
	end
end

function TouchPad.setText(name: string, text: string)
	local b = buttons[name]
	if b then
		b.Text = text
	end
end

function TouchPad.setOn(name: string, on: boolean)
	local b = buttons[name]
	if b then
		b.BackgroundColor3 = if on then Color3.fromRGB(70, 200, 100) else COLORS[name]
	end
end

return TouchPad
