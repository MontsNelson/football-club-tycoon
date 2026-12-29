--!strict
-- Free gift codes (Config.Codes). Everything is checked here; the client only sends the text.

local AnalyticsService = game:GetService("AnalyticsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Net = require(ReplicatedStorage.Shared.Net)
local Data = require(script.Parent.Data)
local Plots = require(script.Parent.Plots)
local RateLimit = require(script.Parent.RateLimit)

local NotifyR = Net.event("Notify")
local FxR = Net.event("Fx")

local Codes = {}

local function onCode(player: Player, raw: any)
	if type(raw) ~= "string" or #raw > 120 then
		return
	end
	if not RateLimit.allow(player, "code", 0.5, 4) then
		NotifyR:FireClient(player, { text = "Too many tries. Wait a few seconds.", kind = "error" })
		return
	end
	local d = Data.get(player)
	if not d then
		return
	end
	local code = string.upper((string.gsub(raw, "%s+", "")))
	local gift = Config.Codes[code]
	if not gift then
		NotifyR:FireClient(player, { text = "That code doesn't exist. Check the spelling.", kind = "error" })
		return
	end
	if gift.lastDay and os.date("!%Y-%m-%d") > gift.lastDay then
		NotifyR:FireClient(player, { text = "That code has ended. Look for the newest one!", kind = "error" })
		return
	end
	if d.Codes[code] then
		NotifyR:FireClient(player, { text = "You already used that code.", kind = "error" })
		return
	end
	d.Codes[code] = true
	local cash = math.floor(math.max(gift.cash, Plots.incomePerSecond(player) * gift.seconds))
	d.Tokens += gift.tokens
	Data.addCash(player, cash) -- also sends the new numbers to the player
	NotifyR:FireClient(player, { text = `🎁 {code}: +{Format.cash(cash)} and +{gift.tokens} 🎟️ Scout Tokens!`, kind = "buy" })
	FxR:FireClient(player, { kind = "Confetti" })
	-- shows in Creator Hub > Analytics > Custom events: one code per video channel tells which one works
	pcall(function()
		AnalyticsService:LogCustomEvent(player, "Code_" .. code)
	end)
end

function Codes.init()
	Net.event("Code").OnServerEvent:Connect(onCode)
end

return Codes
