--!strict
-- Friend bonus: while a Roblox friend is on the same server, both of you earn more club coins (up to 3 friends count).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local NotifyR = Net.event("Notify")

local Friends = {}

local known: { [Player]: { [Player]: boolean } } = {}

local function count(player: Player)
	local n = 0
	for other in known[player] or {} do
		if other.Parent then
			n += 1
		end
	end
	local before = player:GetAttribute("FriendsHere") or 0
	if n == before then
		return
	end
	player:SetAttribute("FriendsHere", n)
	local mult = Config.friendMult(n)
	if n > before and mult > Config.friendMult(before) then
		NotifyR:FireClient(player, { text = `👫 {n} friend{if n == 1 then " is" else "s are"} here: you earn {mult}x club coins!`, kind = "buy" })
	elseif n == 0 then
		NotifyR:FireClient(player, { text = "👫 Your friend left, so the friend bonus has stopped.", kind = "info" })
	end
end

local function check(a: Player, b: Player)
	if known[a] and known[a][b] then
		return
	end
	local ok, yes = pcall(function()
		return a:IsFriendsWithAsync(b.UserId)
	end)
	-- both may have left while Roblox answered
	if ok and yes and known[a] and known[b] then
		known[a][b] = true
		known[b][a] = true
		count(a)
		count(b)
	end
end

function Friends.mult(player: Player): number
	return Config.friendMult(player:GetAttribute("FriendsHere"))
end

function Friends.init()
	local function join(player: Player)
		if known[player] then
			return
		end
		known[player] = {}
		for _, other in Players:GetPlayers() do
			if other ~= player and known[other] then
				task.spawn(check, player, other)
			end
		end
	end
	Players.PlayerAdded:Connect(join)
	for _, p in Players:GetPlayers() do
		join(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		known[player] = nil
		for other, list in known do
			if list[player] then
				list[player] = nil
				count(other)
			end
		end
	end)
	-- people also become friends while they play
	task.spawn(function()
		while true do
			task.wait(120)
			local list = Players:GetPlayers()
			for i, a in list do
				for j = i + 1, #list do
					if known[a] and known[list[j]] then
						check(a, list[j])
					end
				end
			end
		end
	end)
end

return Friends
