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

UI.init()
Effects.init()
Controls.init()
ClubUI.init()
Guide.init()
SquadUI.init()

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
