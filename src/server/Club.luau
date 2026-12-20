--!strict
-- Club creator: name (filtered with TextService) and two club colours.
-- Shown on first join; can be reopened from the HUD to edit the club later.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Data = require(script.Parent.Data)
local Plots = require(script.Parent.Plots)
local RateLimit = require(script.Parent.RateLimit)

local OpenClub = Net.event("OpenClub")
local SetClub = Net.event("SetClub")
local Notify = Net.event("Notify")

local Club = {}

local function randomName(rng: Random): string
	local a = Config.ClubWordsA[rng:NextInteger(1, #Config.ClubWordsA)]
	local b = Config.ClubWordsB[rng:NextInteger(1, #Config.ClubWordsB)]
	return `{a} {b}`
end

-- Returns the filtered name, or nil + a reason to show the player.
local function filterName(player: Player, raw: string): (string?, string?)
	local name = raw:gsub("%s+", " "):match("^%s*(.-)%s*$") or ""
	if utf8.len(name) == nil then
		return nil, "That name has invalid characters."
	end
	local len = utf8.len(name) :: number
	if len < Config.ClubNameMin or len > Config.ClubNameMax then
		return nil, `Club names need {Config.ClubNameMin}-{Config.ClubNameMax} letters.`
	end
	if not name:match("^[%w%s%.%-']+$") then
		return nil, "Use only letters, numbers, spaces, . - and '"
	end
	local ok, result = pcall(function()
		local filtered = TextService:FilterStringAsync(name, player.UserId, Enum.TextFilterContext.PublicChat)
		return filtered:GetNonChatStringForBroadcastAsync()
	end)
	if not ok then
		-- Filtering is unavailable in an unpublished Studio place; never skip it in a live game.
		if RunService:IsStudio() then
			return name, nil
		end
		return nil, "Couldn't check that name right now. Please try again."
	end
	if typeof(result) ~= "string" or result ~= name or result:find("#") then
		return nil, "That name isn't allowed. Try another one!"
	end
	return name, nil
end

local function validColor(i: any): number?
	if type(i) == "number" and i == math.floor(i) and Config.ClubColors[i] then
		return i
	end
	return nil
end

local function validIndex(list: { any }, i: any): number?
	if type(i) == "number" and i == math.floor(i) and list[i] then
		return i
	end
	return nil
end

local function open(player: Player, first: boolean)
	local d = Data.get(player)
	if not d then
		return
	end
	OpenClub:FireClient(player, {
		name = d.Club.Name,
		suggestion = randomName(Random.new()),
		primary = d.Club.Primary,
		secondary = d.Club.Secondary,
		shape = d.Club.Shape,
		pattern = d.Club.Pattern,
		icon = d.Club.Icon,
		first = first,
	})
end

local function onSetClub(player: Player, msg: any)
	if type(msg) == "table" and msg.open == true then
		-- the HUD "Club" button asks to reopen the editor
		if RateLimit.allow(player, "OpenClub", 0.5, 2) then
			open(player, false)
		end
		return
	end
	if not RateLimit.allow(player, "SetClub", 0.5, 3) then
		return
	end
	local d = Data.get(player)
	if not d or type(msg) ~= "table" then
		return
	end
	local p1 = validColor(msg.primary) or d.Club.Primary
	local p2 = validColor(msg.secondary) or d.Club.Secondary
	local name: string
	if msg.random == true or msg.name == nil then
		-- built only from our own word lists: safe without filtering
		name = if d.Club.Name ~= "" and msg.random ~= true then d.Club.Name else randomName(Random.new())
	elseif type(msg.name) == "string" and #msg.name <= 100 then
		if msg.name == d.Club.Name then
			name = d.Club.Name
		else
			local filtered, reason = filterName(player, msg.name)
			if not filtered then
				Notify:FireClient(player, { text = reason or "That name isn't allowed.", kind = "error" })
				open(player, d.Club.Name == "")
				return
			end
			name = filtered
		end
	else
		return
	end
	d.Club.Name = name
	d.Club.Primary = p1
	d.Club.Secondary = p2
	d.Club.Shape = validIndex(Config.CrestShapes, msg.shape) or d.Club.Shape
	d.Club.Pattern = validIndex(Config.CrestPatterns, msg.pattern) or d.Club.Pattern
	d.Club.Icon = validIndex(Config.CrestIcons, msg.icon) or d.Club.Icon
	Plots.applyClub(player)
	Notify:FireClient(player, { text = `Welcome to {name}! ⚽`, kind = "buy" })
end

function Club.init()
	SetClub.OnServerEvent:Connect(onSetClub)
	Data.Loaded:Connect(function(player: Player, d: Data.PlayerData)
		if d.Club.Name == "" then
			task.delay(1.5, function()
				if player.Parent then
					open(player, true)
				end
			end)
		end
	end)
end

return Club
