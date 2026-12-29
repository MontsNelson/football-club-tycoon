--!strict
-- Client entry point.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Net = require(ReplicatedStorage.Shared.Net)
local UI = require(script.UI)
local Audio = require(script.Audio)
local Effects = require(script.Effects)
local Sky = require(script.Sky)
local Icons = require(script.Icons)
local Controls = require(script.Controls)
local ClubUI = require(script.ClubUI)
local Guide = require(script.Guide)
local SquadUI = require(script.SquadUI)
local PowersUI = require(script.PowersUI)
local PlayUI = require(script.PlayUI)
local MatchGuide = require(script.MatchGuide)
local BootsUI = require(script.BootsUI)
local ShopUI = require(script.ShopUI)
local KitsUI = require(script.KitsUI)
local RobuxUI = require(script.RobuxUI)
local QuestsUI = require(script.QuestsUI)
local RebirthUI = require(script.RebirthUI)
local NpcAnim = require(script.NpcAnim)
local Device = require(script.Device)
local PhoneHud = require(script.PhoneHud)

-- phones: wait for the real screen size, the windows are laid out for it
while Device.isTouch() and workspace.CurrentCamera.ViewportSize.X <= 1 do
	task.wait()
end

UI.init()
Audio.init()
Effects.init()
Sky.init()
Controls.init()
ClubUI.init()
Guide.init()
SquadUI.init()
PowersUI.init()
PlayUI.init()
MatchGuide.init()
BootsUI.init()
ShopUI.init()
KitsUI.init()
RobuxUI.init()
QuestsUI.init()
RebirthUI.init()
NpcAnim.init()
PhoneHud.init() -- last: it rearranges the buttons made above
Icons.init() -- the game's own icons in place of the emoji

-- Hide the menu buttons on the left while playing a match.
local function updateHudMenu()
	local inMatch = Players.LocalPlayer:GetAttribute("InMatch") == true
	local hud = Players.LocalPlayer.PlayerGui:FindFirstChild("HUD")
	if hud then
		for _, c in hud:GetChildren() do
			if c:IsA("GuiObject") and c:GetAttribute("HudMenu") then
				c.Visible = not inMatch
			end
		end
	end
	if inMatch then
		-- close the Squad window too
		for _, name in { "Squad", "Boots", "Powers", "Kits" } do
			local g = Players.LocalPlayer.PlayerGui:FindFirstChild(name)
			if g then
				for _, c in g:GetChildren() do
					if c:IsA("Frame") then
						c.Visible = false
					end
				end
			end
		end
	end
end
Players.LocalPlayer:GetAttributeChangedSignal("InMatch"):Connect(updateHudMenu)
updateHudMenu()

-- "Next gift" timer during your first minutes (the server sets GiftIn every few seconds)
do
	local lp = Players.LocalPlayer
	local gg = Instance.new("ScreenGui")
	gg.Name = "GiftTimer"
	gg.ResetOnSpawn = false
	gg.Parent = lp:WaitForChild("PlayerGui")
	local lbl = Instance.new("TextLabel")
	lbl.AnchorPoint = Vector2.new(0.5, 0)
	lbl.Position = UDim2.new(0.5, 0, 0, 96)
	lbl.Size = UDim2.fromOffset(210, 30)
	lbl.BackgroundColor3 = Color3.fromRGB(32, 36, 54)
	lbl.BackgroundTransparency = 0.2
	lbl.TextColor3 = Color3.fromRGB(255, 220, 90)
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextScaled = true
	lbl.Visible = false
	lbl.Parent = gg
	Device.onPhone(function()
		lbl.Position = UDim2.new(0.5, 0, 0, 70)
		lbl.Size = UDim2.fromOffset(170, 24)
	end)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = lbl
	local left, setAt = 0, 0
	local function read()
		local v = lp:GetAttribute("GiftIn")
		left, setAt = if type(v) == "number" then v else -1, os.clock()
	end
	lp:GetAttributeChangedSignal("GiftIn"):Connect(read)
	read()
	task.spawn(function()
		while true do
			local t = math.max(0, math.ceil(left - (os.clock() - setAt)))
			lbl.Visible = left >= 0 and lp:GetAttribute("InMatch") ~= true
			lbl.Text = `🎁 Next gift in {t // 60}:{string.format("%02d", t % 60)}`
			task.wait(0.5)
		end
	end)
end

Net.event("Notify").OnClientEvent:Connect(function(msg)
	if type(msg) ~= "table" or type(msg.text) ~= "string" then
		return
	end
	if msg.kind == "popup" then
		-- wait while the club creator is open, and during a match, so popups don't cover them
		task.spawn(function()
			local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
			for _ = 1, 600 do
				local cc = pg:FindFirstChild("ClubCreator")
				local open = false
				if cc then
					for _, ch in cc:GetChildren() do
						if ch:IsA("GuiObject") and ch.Visible then
							open = true
						end
					end
				end
				if not open and Players.LocalPlayer:GetAttribute("InMatch") ~= true then
					break
				end
				task.wait(0.5)
			end
			UI.popup(msg.text)
		end)
	else
		UI.toast(msg.text, msg.kind)
	end
end)

Net.event("MatchState").OnClientEvent:Connect(function(st)
	UI.setMatch(st)
	MatchGuide.setMatch(st)
end)

Net.event("Fx").OnClientEvent:Connect(Effects.onFx)

-- [Creator] chat tag
TextChatService.OnIncomingMessage = function(message: TextChatMessage)
	local props = Instance.new("TextChatMessageProperties")
	local src = message.TextSource
	if src then
		local p = Players:GetPlayerByUserId(src.UserId)
		if p and p:GetAttribute("Creator") then
			props.PrefixText = "<font color='#FFD73C'>[Creator]</font> " .. message.PrefixText
		end
	end
	return props
end
