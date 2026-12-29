--!strict
-- HUD built from code: cash, income, toasts, popups, match scoreboard, charge/stamina bars.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)

local player = Players.LocalPlayer

local UI = {}

local FONT = Enum.Font.FredokaOne
local gui: ScreenGui
local moneyPanel: Frame
local phone = false
local cashLabel: TextLabel
local incomeLabel: TextLabel
local safeLabel: TextLabel
local trophyLabel: TextLabel
local toastHolder: Frame
local popup: Frame
local popupText: TextLabel
local matchBar: Frame
local matchScore: TextLabel
local matchTime: TextLabel
local bigLabel: TextLabel
local chargeBar: Frame
local chargeFill: Frame
local staminaFill: Frame
local powerLabel: TextLabel

local function corner(parent: Instance, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 12)
	c.Parent = parent
end

local function stroke(parent: Instance, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness or 2
	s.Color = Color3.fromRGB(20, 20, 30)
	s.Parent = parent
end

local function label(parent: Instance, text: string, size: UDim2, pos: UDim2, color: Color3?): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = size
	t.Position = pos
	t.Font = FONT
	t.Text = text
	t.TextScaled = true
	t.TextColor3 = color or Color3.new(1, 1, 1)
	t.Parent = parent
	stroke(t, 1.5)
	return t
end

function UI.init()
	gui = Instance.new("ScreenGui")
	gui.Name = "HUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	-- money panel (top centre)
	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.Position = UDim2.new(0.5, 0, 0, 6)
	panel.Size = UDim2.fromOffset(260, 74)
	panel.BackgroundColor3 = Color3.fromRGB(30, 34, 48)
	panel.BackgroundTransparency = 0.15
	panel.Parent = gui
	corner(panel, 14)
	moneyPanel = panel
	cashLabel = label(panel, "$0", UDim2.new(1, -16, 0, 40), UDim2.fromOffset(8, 4), Color3.fromRGB(120, 255, 120))
	incomeLabel = label(panel, "+$0/s", UDim2.new(0.5, -8, 0, 22), UDim2.new(0, 8, 0, 46), Color3.fromRGB(200, 255, 200))
	safeLabel = label(panel, "Safe $0", UDim2.new(0.5, -8, 0, 22), UDim2.new(0.5, 0, 0, 46), Color3.fromRGB(255, 220, 90))

	trophyLabel = label(gui, "🏆 0", UDim2.fromOffset(110, 34), UDim2.new(1, -120, 0, 8), Color3.fromRGB(255, 220, 90))

	-- toasts
	toastHolder = Instance.new("Frame")
	toastHolder.BackgroundTransparency = 1
	toastHolder.AnchorPoint = Vector2.new(0.5, 1)
	toastHolder.Position = UDim2.new(0.5, 0, 1, -150)
	toastHolder.Size = UDim2.fromOffset(460, 200)
	toastHolder.Parent = gui
	local list = Instance.new("UIListLayout")
	list.VerticalAlignment = Enum.VerticalAlignment.Bottom
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Padding = UDim.new(0, 6)
	list.Parent = toastHolder

	-- popup
	popup = Instance.new("Frame")
	popup.AnchorPoint = Vector2.new(0.5, 0.5)
	popup.Position = UDim2.fromScale(0.5, 0.45)
	popup.Size = UDim2.fromOffset(420, 190)
	popup.BackgroundColor3 = Color3.fromRGB(35, 40, 60)
	popup.Visible = false
	popup.ZIndex = 20
	popup.Parent = gui
	corner(popup, 18)
	stroke(popup, 3)
	popupText = label(popup, "", UDim2.new(1, -30, 0, 110), UDim2.fromOffset(15, 12))
	popupText.ZIndex = 21
	local ok = Instance.new("TextButton")
	ok.AnchorPoint = Vector2.new(0.5, 1)
	ok.Position = UDim2.new(0.5, 0, 1, -14)
	ok.Size = UDim2.fromOffset(150, 46)
	ok.BackgroundColor3 = Color3.fromRGB(70, 210, 100)
	ok.Font = FONT
	ok.Text = "NICE!"
	ok.TextScaled = true
	ok.TextColor3 = Color3.new(1, 1, 1)
	ok.ZIndex = 21
	ok.Parent = popup
	corner(ok, 12)
	ok.Activated:Connect(function()
		popup.Visible = false
	end)

	-- match bar
	matchBar = Instance.new("Frame")
	matchBar.AnchorPoint = Vector2.new(0.5, 0)
	matchBar.Position = UDim2.new(0.5, 0, 0, 86)
	matchBar.Size = UDim2.fromOffset(420, 44)
	matchBar.BackgroundColor3 = Color3.fromRGB(20, 22, 32)
	matchBar.BackgroundTransparency = 0.1
	matchBar.Visible = false
	matchBar.Parent = gui
	corner(matchBar, 12)
	matchScore = label(matchBar, "", UDim2.new(0.78, -10, 1, -8), UDim2.fromOffset(10, 4))
	matchTime = label(matchBar, "3:00", UDim2.new(0.22, -10, 1, -8), UDim2.new(0.78, 0, 0, 4), Color3.fromRGB(255, 230, 120))

	bigLabel = label(gui, "", UDim2.fromOffset(600, 120), UDim2.new(0.5, -300, 0.3, 0), Color3.fromRGB(255, 230, 80))
	bigLabel.Visible = false
	bigLabel.ZIndex = 10

	-- charge bar (centre-bottom)
	chargeBar = Instance.new("Frame")
	chargeBar.AnchorPoint = Vector2.new(0.5, 0)
	chargeBar.Position = UDim2.new(0.5, 0, 0.62, 0)
	chargeBar.Size = UDim2.fromOffset(180, 14)
	chargeBar.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	chargeBar.Visible = false
	chargeBar.Parent = gui
	corner(chargeBar, 7)
	chargeFill = Instance.new("Frame")
	chargeFill.Size = UDim2.fromScale(0, 1)
	chargeFill.BackgroundColor3 = Color3.fromRGB(255, 180, 40)
	chargeFill.Parent = chargeBar
	corner(chargeFill, 7)

	-- stamina
	local stam = Instance.new("Frame")
	stam.AnchorPoint = Vector2.new(0.5, 1)
	stam.Position = UDim2.new(0.5, 0, 1, -24)
	stam.Size = UDim2.fromOffset(200, 8)
	stam.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	stam.BackgroundTransparency = 0.3
	stam.Parent = gui
	corner(stam, 4)
	staminaFill = Instance.new("Frame")
	staminaFill.Size = UDim2.fromScale(1, 1)
	staminaFill.BackgroundColor3 = Color3.fromRGB(90, 200, 255)
	staminaFill.Parent = stam
	corner(staminaFill, 4)

	powerLabel = label(gui, "", UDim2.fromOffset(260, 30), UDim2.new(1, -270, 1, -80), Color3.fromRGB(255, 160, 60))
	powerLabel.TextXAlignment = Enum.TextXAlignment.Right
	powerLabel.Visible = false

	local function refresh()
		cashLabel.Text = Format.cash(player:GetAttribute("Cash") or 0)
		incomeLabel.Text = "+" .. Format.cash(player:GetAttribute("IncomePerSecond") or 0) .. (if (player:GetAttribute("FriendsHere") or 0) > 0 then `/s x{Config.friendMult(player:GetAttribute("FriendsHere"))}` else "/s") .. (if (player:GetAttribute("FriendsHere") or 0) > 0 then " 👫" else "")
		safeLabel.Text = "Safe " .. Format.cash(player:GetAttribute("Safe") or 0)
		trophyLabel.Text = "🏆 " .. tostring(player:GetAttribute("Trophies") or 0)
	end
	for _, a in { "Cash", "IncomePerSecond", "Safe", "Trophies", "FriendsHere" } do
		player:GetAttributeChangedSignal(a):Connect(refresh)
	end
	refresh()
end

-- Smaller and out of the way of the thumbs. Called once, on phones only.
function UI.phoneLayout()
	phone = true
	local function shrink(f: GuiObject, k: number)
		local s = Instance.new("UIScale")
		s.Scale = k
		s.Parent = f
	end
	shrink(moneyPanel, 0.8)
	shrink(matchBar, 0.7)
	matchBar.Position = UDim2.new(0.5, 0, 0, 6)
	shrink(toastHolder, 0.7)
	toastHolder.Position = UDim2.new(0.5, 0, 1, -100)
	trophyLabel.Position = UDim2.new(1, -116, 0, 6)
	powerLabel.Size = UDim2.fromOffset(180, 24)
	powerLabel.Position = UDim2.new(1, -190, 0, 42)
	moneyPanel.Visible = not matchBar.Visible
end

function UI.toast(text: string, kind: string?)
	local colors = {
		error = Color3.fromRGB(230, 80, 80),
		cash = Color3.fromRGB(80, 200, 100),
		buy = Color3.fromRGB(70, 170, 255),
	}
	local f = Instance.new("TextLabel")
	f.Size = UDim2.fromOffset(440, 36)
	f.BackgroundColor3 = colors[kind or ""] or Color3.fromRGB(40, 45, 65)
	f.BackgroundTransparency = 0.1
	f.Font = FONT
	f.TextScaled = true
	f.TextColor3 = Color3.new(1, 1, 1)
	f.Text = text
	corner(f, 10)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.Parent = f
	f.Parent = toastHolder
	task.delay(3, function()
		local tw = TweenService:Create(f, TweenInfo.new(0.4), { BackgroundTransparency = 1, TextTransparency = 1 })
		tw:Play()
		tw.Completed:Wait()
		f:Destroy()
	end)
end

function UI.popup(text: string)
	popupText.Text = text
	popup.Visible = true
end

function UI.setMatch(st: any)
	if not st or not st.active then
		matchBar.Visible = false
		powerLabel.Visible = false
		moneyPanel.Visible = true
		return
	end
	matchBar.Visible = true
	powerLabel.Visible = true
	moneyPanel.Visible = not phone -- no room for both on a phone
	matchScore.Text = `{st.home}  {st.score[1]} - {st.score[2]}  {st.away}`
	matchTime.Text = Format.time(st.timeLeft)
end

function UI.bigText(text: string, color: Color3?, duration: number?)
	bigLabel.Text = text
	bigLabel.TextColor3 = color or Color3.fromRGB(255, 230, 80)
	bigLabel.Visible = true
	bigLabel.Size = UDim2.fromOffset(300, 60)
	bigLabel.Position = UDim2.new(0.5, -150, 0.3, 30)
	TweenService:Create(bigLabel, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = UDim2.fromOffset(600, 120),
		Position = UDim2.new(0.5, -300, 0.3, 0),
	}):Play()
	local token = {}
	bigLabel:SetAttribute("Token", tostring(token))
	task.delay(duration or 1.5, function()
		if bigLabel:GetAttribute("Token") == tostring(token) then
			bigLabel.Visible = false
		end
	end)
end

function UI.setCharge(p: number?)
	if p == nil then
		chargeBar.Visible = false
		return
	end
	chargeBar.Visible = true
	chargeFill.Size = UDim2.fromScale(p, 1)
	chargeFill.BackgroundColor3 = Color3.fromRGB(255, 220, 60):Lerp(Color3.fromRGB(255, 70, 40), p)
end

function UI.setStamina(x: number)
	staminaFill.Size = UDim2.fromScale(math.clamp(x, 0, 1), 1)
end

function UI.setPower(text: string, ready: boolean)
	powerLabel.Text = text
	powerLabel.TextColor3 = if ready then Color3.fromRGB(255, 160, 60) else Color3.fromRGB(160, 160, 170)
end

return UI
