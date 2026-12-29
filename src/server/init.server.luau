--!strict
-- Server entry point: build the world, then start every service.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local World = require(script.World)
local Data = require(script.Data)
local Plots = require(script.Plots)
local Props = require(script.Props)
local Match = require(script.Match)
local Club = require(script.Club)
local Squad = require(script.Squad)
local Powers = require(script.Powers)
local Leaderboards = require(script.Leaderboards)
local Rewards = require(script.Rewards)
local Boots = require(script.Boots)
local Shops = require(script.Shops)
local Kits = require(script.Kits)
local Robux = require(script.Robux)
local Quests = require(script.Quests)
local Friends = require(script.Friends)
local Codes = require(script.Codes)
local PowerStands = require(script.PowerStands)

local _ = Net -- creates the remotes

World.build()
Plots.init()
Match.init({
	getIncome = Plots.incomePerSecond,
	teleportHome = Plots.teleportToSafe,
})
Plots.onMatchPad = Match.request
Props.onBoss = Match.requestBoss
table.insert(Match.bossWon, Plots.refreshProps)
Club.init()
Squad.init()
Powers.init()
PowerStands.init()
Leaderboards.init()
Rewards.init()
Boots.init()
Shops.init()
Kits.init()
Quests.init()
Kits.onChanged = Shops.dress
Plots.onChanged = function(player: Player, rethemed: boolean)
	Squad.onPlotChanged(player, rethemed)
	if rethemed then
		PowerStands.update(player) -- the stands use the club colour
	end
end
Plots.cashMult = Robux.cashMult
Robux.init()
Friends.init()
Codes.init()
Data.init()

---------------------------------------------------------------- creator title
local function isCreator(player: Player): boolean
	if Config.Creators[player.UserId] then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User and game.CreatorId == player.UserId then
		return true
	end
	return false
end

local function addTitle(player: Player, char: Model)
	local head = char:WaitForChild("Head", 5) :: BasePart?
	if not head then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "CreatorTitle"
	bb.Size = UDim2.fromOffset(160, 30)
	bb.StudsOffset = Vector3.new(0, 3.2, 0)
	bb.MaxDistance = 80
	bb.LightInfluence = 0
	local tl = Instance.new("TextLabel")
	tl.BackgroundTransparency = 1
	tl.Size = UDim2.fromScale(1, 1)
	tl.Font = Enum.Font.FredokaOne
	tl.TextScaled = true
	tl.Text = "👑 CREATOR"
	tl.TextColor3 = Color3.fromRGB(255, 215, 60)
	tl.TextStrokeTransparency = 0.1
	tl.Parent = bb
	bb.Parent = head
end

local function onPlayer(player: Player)
	if not isCreator(player) then
		return
	end
	player:SetAttribute("Creator", true)
	if player.Character then
		addTitle(player, player.Character)
	end
	player.CharacterAdded:Connect(function(c)
		addTitle(player, c)
	end)
end
for _, p in Players:GetPlayers() do
	task.spawn(onPlayer, p)
end
Players.PlayerAdded:Connect(onPlayer)

print(`[{Config.GameName}] server ready`)
