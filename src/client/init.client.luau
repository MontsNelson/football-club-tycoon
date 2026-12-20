--!strict
-- Client entry point.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Net = require(ReplicatedStorage.Shared.Net)
local UI = require(script.UI)
local Effects = require(script.Effects)
local Controls = require(script.Controls)
local ClubUI = require(script.ClubUI)
local Guide = require(script.Guide)
local SquadUI = require(script.SquadUI)
local PowersUI = require(script.PowersUI)
local PlayUI = require(script.PlayUI)
local MatchGuide = require(script.MatchGuide)

UI.init()
Effects.init()
Controls.init()
ClubUI.init()
Guide.init()
SquadUI.init()
PowersUI.init()
PlayUI.init()
MatchGuide.init()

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
		for _, name in { "Squad" } do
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

Net.event("Notify").OnClientEvent:Connect(function(msg)
	if type(msg) ~= "table" or type(msg.text) ~= "string" then
		return
	end
	if msg.kind == "popup" then
		UI.popup(msg.text)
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
