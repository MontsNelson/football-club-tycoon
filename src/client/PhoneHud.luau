--!strict
-- On a phone the left column of menu buttons ran off the bottom of the screen and sat on the
-- thumbstick. Here they move into one MENU button; Play stays out on its own.

local Players = game:GetService("Players")

local Device = require(script.Parent.Device)
local UI = require(script.Parent.UI)
local W = require(script.Parent.Widgets)

local PhoneHud = {}

function PhoneHud.init()
	Device.onPhone(function()
		local player = Players.LocalPlayer
		local hud = player.PlayerGui:WaitForChild("HUD") :: ScreenGui
		UI.phoneLayout()

		local panel = Instance.new("Frame")
		panel.Name = "PhoneMenu"
		panel.AnchorPoint = Vector2.new(0, 0)
		panel.Position = UDim2.fromOffset(106, 6)
		panel.BackgroundColor3 = Color3.fromRGB(32, 36, 54)
		panel.Visible = false
		panel.ZIndex = 15
		panel.Parent = hud
		W.corner(panel, 14)
		W.stroke(panel, 3)
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)
		pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 10), UDim.new(0, 10)
		pad.Parent = panel
		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.fromOffset(112, 48)
		grid.CellPadding = UDim2.fromOffset(8, 8)
		grid.Parent = panel

		local menu = W.button(hud, "☰ Menu", UDim2.fromOffset(88, 42), UDim2.fromOffset(10, 6), W.BLUE)
		W.stroke(menu, 2)
		menu:SetAttribute("HudMenu", true)
		menu.Visible = player:GetAttribute("InMatch") ~= true
		menu.Activated:Connect(function()
			panel.Visible = not panel.Visible
		end)
		player:GetAttributeChangedSignal("InMatch"):Connect(function()
			panel.Visible = false
		end)

		local n = 0
		for _, b in hud:GetChildren() do
			if not b:IsA("GuiObject") or not b:GetAttribute("HudMenu") or b == menu then
				continue
			end
			if b.Name == "PlayButton" then
				b.Position = UDim2.fromOffset(10, 54)
				b.Size = UDim2.fromOffset(88, 42)
			elseif b.Name == "Tokens" then
				b.Position = UDim2.new(1, -106, 0, 46)
			elseif b:IsA("TextButton") then
				n += 1
				b.Parent = panel
				b.Visible = true
				b.ZIndex = 16
				b.Activated:Connect(function()
					panel.Visible = false
				end)
			end
		end
		local queue = hud:FindFirstChild("QueueStatus")
		if queue and queue:IsA("GuiObject") then
			queue.Position = UDim2.fromOffset(106, 60)
		end
		local rows = math.ceil(n / 3)
		panel.Size = UDim2.fromOffset(3 * 112 + 2 * 8 + 20, rows * 56 + 12)
	end)
end

return PhoneHud
