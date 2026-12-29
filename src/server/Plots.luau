--!strict
-- Plot ownership, buy pads, income while you play, Club Safe, club reset.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Crest = require(ReplicatedStorage.Shared.Crest)
local Format = require(ReplicatedStorage.Shared.Format)
local Net = require(ReplicatedStorage.Shared.Net)
local Build = require(script.Parent.Build)
local Builders = require(script.Parent.Builders)
local Data = require(script.Parent.Data)
local Track = require(script.Parent.Track)
local World = require(script.Parent.World)
local Props = require(script.Parent.Props)
local RateLimit = require(script.Parent.RateLimit)

local C = Build.Colors
local Notify = Net.event("Notify")

local Plots = {}

type Owned = {
	slot: World.PlotSlot,
	theme: Builders.Theme,
	pads: { [string]: BasePart },
	safeLabel: TextLabel?,
	moneyLevel: number?,
}

local owners: { [Player]: Owned } = {}
local slotTaken: { [number]: Player } = {}

-- Hook set by init so the match pad can start a match without a require cycle.
Plots.onMatchPad = nil :: ((player: Player) -> ())?
-- Cash multiplier from the Robux shop (2x Cash pass / boost), set by init. Never changes match results.
Plots.cashMult = nil :: ((player: Player) -> number)?

local function themeFor(d: Data.PlayerData): Builders.Theme
	local cols = Config.ClubColors
	return {
		primary = cols[d.Club.Primary] or cols[1],
		secondary = cols[d.Club.Secondary] or cols[10],
		name = if d.Club.Name ~= "" then d.Club.Name else nil,
		crest = if d.Club.Name ~= ""
			then { Shape = d.Club.Shape, Pattern = d.Club.Pattern, Icon = d.Club.Icon, Primary = d.Club.Primary, Secondary = d.Club.Secondary }
			else nil,
	}
end

-- Draw the club crest at both ends of the entrance sign (nil = empty plot: no crest).
local function setSignCrest(texts: { TextLabel }, d: Data.PlayerData?)
	for _, t in texts do
		local sg = t.Parent
		if not sg then
			continue
		end
		for _, c in sg:GetChildren() do
			if c.Name == "CrestSlot" then
				c:Destroy()
			end
		end
		if d then
			t.Size = UDim2.new(1, -340, 1, 0)
			t.Position = UDim2.fromOffset(170, 0)
			for _, x in { 0, 1 } do
				local slot = Instance.new("Frame")
				slot.Name = "CrestSlot"
				slot.BackgroundTransparency = 1
				slot.AnchorPoint = Vector2.new(x, 0.5)
				slot.Position = UDim2.new(x, if x == 0 then 10 else -10, 0.5, 0)
				slot.Size = UDim2.fromScale(1, 0.9)
				local ar = Instance.new("UIAspectRatioConstraint")
				ar.AspectRatio = 1
				ar.Parent = slot
				slot.Parent = sg
				Crest.render(slot, d.Club)
			end
		else
			t.Size = UDim2.fromScale(1, 1)
			t.Position = UDim2.new()
		end
	end
end

local function clubTitle(player: Player, d: Data.PlayerData): string
	return if d.Club.Name ~= "" then d.Club.Name else `{player.DisplayName}'s Club`
end

local function atFn(slot: World.PlotSlot): Builders.At
	return function(x: number, y: number, z: number): CFrame
		return slot.cf * CFrame.new(x, y, z)
	end
end

local function ownedCount(d: Data.PlayerData): number
	local n = 0
	for _ in d.Owned do
		n += 1
	end
	return n
end

-- Money piles next to the Club Safe: one more pile for every x10 in the safe (up to 6).
local MONEY_SPOTS = { { -27.5, 61 }, { -16.5, 61 }, { -27.5, 66 }, { -16.5, 66 }, { -29.5, 63.5 }, { -14.5, 63.5 } }
local function updateMoney(player: Player)
	local o = owners[player]
	local d = Data.get(player)
	if not o or not d then
		return
	end
	local level = if d.Safe >= 100 then math.clamp(math.floor(math.log10(d.Safe)) - 1, 0, #MONEY_SPOTS) else 0
	if level == o.moneyLevel then
		return
	end
	o.moneyLevel = level
	local old = o.slot.pads:FindFirstChild("SafeMoney")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "SafeMoney"
	local at = atFn(o.slot)
	for i = 1, level do
		local spot = MONEY_SPOTS[i]
		local path = if i % 2 == 1 then "money/MoneyStack" else "money/GoldPile"
		local m = Props.make(path, at(spot[1], 0, spot[2]) * CFrame.Angles(0, math.rad(i * 37), 0), if i % 2 == 1 then 2.6 else 3.6)
		if m then
			m.Parent = folder
		end
	end
	folder.Parent = o.slot.pads
end

-- Decorations from the Toolbox, plus the safe's vault (bigger once the club reaches the top tier).
local function refreshProps(player: Player)
	local o = owners[player]
	local d = Data.get(player)
	if not o or not d then
		return
	end
	local at = atFn(o.slot)
	local count = ownedCount(d)
	Props.build(o.slot.facilities, at, d.Owned, count, d.Bosses)
	local folder = o.slot.facilities:FindFirstChild("Props")
	if folder then
		local vault = if Props.tier(count) >= 3
			then Props.make("safe/BankVault", at(-22, 0, 64) * CFrame.Angles(0, math.rad(90), 0), 9, true)
			else Props.make("safe/VaultSmall", at(-22, 0, 64), 7, true)
		if vault then
			vault.Name = "SafeVault"
			vault.Parent = folder
		end
	end
	player:SetAttribute("ClubTier", Props.tier(count))
end
Plots.refreshProps = refreshProps

-- Income from facilities only (used for market prices, so footballers don't feed back into them).
function Plots.facilityIncome(player: Player): number
	local d = Data.get(player)
	if not d then
		return 0
	end
	local total = 0
	for id in d.Owned do
		local def = Config.PadById[id]
		if def then
			total += def.income
		end
	end
	return total * Config.rebirthMult(d.Rebirths)
end

-- Total income: facilities x (1 + footballer bonus %) + footballer flat $/s.
function Plots.incomePerSecond(player: Player): number
	local d = Data.get(player)
	if not d then
		return 0
	end
	local bonus, flat = 0, 0
	for _, f in d.Squad do
		local def = Config.FootballerById[f.id]
		local info = def and Config.RarityInfo[def.rarity]
		if info then
			bonus += info.bonus
			flat += info.flat
		end
	end
	return math.floor(Plots.facilityIncome(player) * (1 + bonus / 100) + flat)
end

function Plots.squadSlots(player: Player): number
	local d = Data.get(player)
	local n = Config.BaseSquadSlots
	if d then
		for id, k in Config.SquadSlotsFrom do
			if d.Owned[id] then
				n += k
			end
		end
	end
	return n
end

function Plots.slotOf(player: Player): World.PlotSlot?
	local o = owners[player]
	return o and o.slot
end

function Plots.themeOf(player: Player): Builders.Theme?
	local o = owners[player]
	return o and o.theme
end

function Plots.refreshIncome(player: Player)
	player:SetAttribute("IncomePerSecond", Plots.incomePerSecond(player))
end

-- Called after a facility is bought or the club is re-themed (set by init).
Plots.onChanged = nil :: ((player: Player, rethemed: boolean) -> ())?

function Plots.spawnCFrame(player: Player): CFrame?
	local o = owners[player]
	if not o then
		return nil
	end
	return o.slot.cf * CFrame.new(0, 4, 100)
end

-- After a match: back next to the Club Safe, where the money is collected.
function Plots.teleportToSafe(player: Player)
	local o = owners[player]
	local char = player.Character
	if o and char then
		char:PivotTo(o.slot.cf * CFrame.new(-13, 4, 82) * CFrame.Angles(0, math.rad(90), 0))
	end
end

function Plots.teleportHome(player: Player)
	local cf = Plots.spawnCFrame(player)
	local char = player.Character
	if cf and char then
		char:PivotTo(cf)
	end
end

local function syncLevels(player: Player, d: Data.PlayerData)
	player:SetAttribute("StadiumLevel", Config.stadiumLevel(d.Owned))
	player:SetAttribute("Rebirths", d.Rebirths)
	player:SetAttribute("CanRebirth", d.Owned[Config.FinalPad] == true)
end

local function buildFacility(player: Player, id: string, animate: boolean)
	local o = owners[player]
	local builder = Builders[id]
	if not o or not builder then
		return
	end
	local m = Build.model(o.slot.facilities, id)
	builder(m, atFn(o.slot), o.theme)
	if animate then
		local pivot = m:GetPivot()
		m:ScaleTo(0.05)
		m:PivotTo(pivot)
		local v = Instance.new("NumberValue")
		v.Value = 0.05
		v.Changed:Connect(function(s)
			if m.Parent then
				m:ScaleTo(math.max(0.05, s))
				m:PivotTo(pivot)
			end
		end)
		local tw = TweenService:Create(v, TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Value = 1 })
		tw.Completed:Connect(function()
			v:Destroy()
			if m.Parent then
				m:ScaleTo(1)
				m:PivotTo(pivot)
			end
		end)
		tw:Play()
	end
end

local function isAvailable(d: Data.PlayerData, def: Config.PadDef): boolean
	if d.Owned[def.id] then
		return false
	end
	return def.requires == nil or d.Owned[def.requires] == true
end

local refreshPads: (player: Player) -> ()

local function tryBuy(player: Player, id: string)
	local o = owners[player]
	local d = Data.get(player)
	local def = Config.PadById[id]
	if not o or not d or not def or not isAvailable(d, def) then
		return
	end
	if not Data.spend(player, def.price) then
		return
	end
	d.Owned[id] = true
	Track.add(player, "builds")
	buildFacility(player, id, true)
	refreshProps(player)
	player:SetAttribute("IncomePerSecond", Plots.incomePerSecond(player))
	Notify:FireClient(player, { text = `Built {def.name}! +{Format.cash(def.income)}/s`, kind = "buy" })
	if id == Config.FinalPad then
		Notify:FireClient(player, {
			text = "🏟️ STADIUM COMPLETE! Your club is the pride of Division 5. Promotion to Division 4 is coming soon!",
			kind = "popup",
		})
		Notify:FireAllClients({ text = `{clubTitle(player, d)} finished their stadium! 🎉`, kind = "info" })
	elseif id == "StadiumLv" .. Config.StadiumMaxLevel then
		Notify:FireClient(player, { text = "👑 LEGEND STADIUM! Your stadium is at the top level. Amazing!", kind = "popup" })
		Notify:FireAllClients({ text = `{clubTitle(player, d)} built a LEGEND STADIUM! 👑`, kind = "info" })
	elseif string.match(id, "^StadiumLv") then
		Notify:FireAllClients({ text = `{clubTitle(player, d)}'s stadium reached level {Config.stadiumLevel(d.Owned)}! 🏟️`, kind = "info" })
	end
	syncLevels(player, d)
	refreshPads(player)
	if Plots.onChanged then
		Plots.onChanged(player, false)
	end
end

-- Where each pad appears: on the spot where that facility will be built (plot-local x, z).
-- Facilities high up (roof, VIP boxes...) get a spot on the ground nearby.
local PAD_SPOTS: { [string]: { number } } = {
	DirtPitch = { 0, -10 }, TicketBooth = { 32, 52 }, Benches = { 29, -10 }, Flags = { 24, 108 },
	GrassPitch = { 0, -10 }, Trees = { 76, 84 }, Cones = { -35, -95 }, Fountain = { 14, 66 },
	SnackKiosk = { 55, 30 }, LockerRoom = { -58, 45 }, PracticeGoals = { -64, -87 }, BurgerStand = { 64, 10 },
	Floodlights = { 32, 36 }, Gym = { -68, -15 }, SmallStand = { -42, -10 }, Parking = { 71, -40 },
	MedicalRoom = { -68, 16 }, ClubStatue = { -42, 66 }, Academy = { 45, -82 }, EastStand = { 42, -10 },
	ClubBus = { 78, -40 }, FanShop = { -55, 85 }, NorthStand = { 0, -58 }, YouthDorms = { 75, -88 },
	Scoreboard = { 0, -80 }, PressBox = { 58, -14 }, SouthStand = { 0, 38 }, MerchStall = { -72, 66 },
	TicketGates = { -30, 100 }, BigScreen = { 0, 57 }, TrophyRoom = { 62, 50 }, Roof = { -40, 36 },
	VIPBoxes = { -60, -40 }, StadiumFinish = { 40, 38 },
}
-- Stadium levels: walk to the side of the stadium that the level builds, so upgrades are all around the ground.
local STADIUM_LEVEL_SPOTS: { [number]: { number } } = {
	[2] = { -60, -40 }, -- west stand
	[3] = { 58, -18 }, -- east stand
	[4] = { -14, -80 }, -- behind the north end
	[5] = { 40, 29.5 }, -- south-east corner
	[6] = { -40, 32 }, -- south-west corner
	[7] = { -57, -64 }, -- north-west corner tower
	[8] = { -60, -40 }, -- west stand
	[9] = { 0, 62 }, -- behind the south end
	[10] = { 58, -2 }, -- foot of the arch
	[11] = { 42, 60 }, -- south-east corner tower
	[12] = { -40, 52 }, -- south-west corner tower
	[13] = { 58, -18 }, -- east stand
	[14] = { -14, -80 }, -- behind the north end
	[15] = { 0, 82 }, -- in front of the main entrance
}

local function makePad(player: Player, def: Config.PadDef, slotIndex: number): BasePart
	local o = owners[player] :: Owned
	local spot = PAD_SPOTS[def.id] or STADIUM_LEVEL_SPOTS[tonumber(string.match(def.id, "^StadiumLv(%d+)$")) or 0]
	local cf: CFrame
	if spot then
		cf = o.slot.cf * CFrame.new(spot[1], 0.25, spot[2])
	else
		-- fallback: a row in front of the spawn
		local k = slotIndex - 1
		local x = (if k % 2 == 1 then 1 else -1) * math.ceil(k / 2) * 11
		cf = o.slot.cf * CFrame.new(x, 0.25, 86)
	end
	local pad = Build.part(o.slot.pads, Vector3.new(8, 0.5, 8), cf, C.Red, { name = def.id, touch = true, material = Enum.Material.Neon })
	pad:SetAttribute("Price", def.price)
	local bbLabel = Build.billboard(pad, `{def.name}\n{if def.price == 0 then "FREE" else Format.cash(def.price)}  (+{Format.cash(def.income)}/s)`, 4, nil, 26)
	local bb = bbLabel.Parent :: BillboardGui
	bb.MaxDistance = 220
	-- press E (or tap) to build, as well as stepping on the pad
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = if def.price == 0 then "Build" else `Build ({Format.cash(def.price)})`
	prompt.ObjectText = def.name
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = pad
	prompt.Triggered:Connect(function(who)
		if who ~= player then
			Notify:FireClient(who, { text = "This is another club's pad.", kind = "error" })
			return
		end
		local d = Data.get(player)
		if d and d.Cash >= def.price then
			tryBuy(player, def.id)
		else
			Notify:FireClient(player, { text = `Need {Format.cash(def.price)} for {def.name}`, kind = "error" })
		end
	end)
	local debounce = true
	task.delay(1.5, function()
		debounce = false
	end)
	pad.Touched:Connect(function(hit)
		if debounce then
			return
		end
		local char = hit:FindFirstAncestorOfClass("Model")
		if not char or Players:GetPlayerFromCharacter(char) ~= player then
			return
		end
		debounce = true
		local d = Data.get(player)
		if d and d.Cash >= def.price then
			tryBuy(player, def.id)
		else
			Notify:FireClient(player, { text = `Need {Format.cash(def.price)} for {def.name}`, kind = "error" })
		end
		task.delay(1, function()
			debounce = false
		end)
	end)
	return pad
end

refreshPads = function(player: Player)
	local o = owners[player]
	local d = Data.get(player)
	if not o or not d then
		return
	end
	for _, pad in o.pads do
		pad:Destroy()
	end
	o.pads = {}
	local list = {}
	for _, def in Config.Pads do
		if isAvailable(d, def) then
			table.insert(list, def)
		end
	end
	table.sort(list, function(a, b)
		return a.price < b.price
	end)
	-- every pad sits on its own facility's spot, so all available ones are shown
	for i, def in list do
		o.pads[def.id] = makePad(player, def, i)
	end
	-- the cheapest pad is marked; the client draws a guide beam to it
	if list[1] then
		o.pads[list[1].id]:SetAttribute("Next", true)
	end
end

local function buildSafeAndMatchPad(player: Player)
	local o = owners[player] :: Owned
	local at = atFn(o.slot)
	-- Club Safe
	-- invisible holder for the label; the vault model (Props) is the visible safe
	local safe = Build.part(o.slot.pads, Vector3.new(6, 5, 6), at(-22, 2.5, 64), C.Dark, { name = "Safe", transparency = 1, collide = false })
	local collect = Build.part(o.slot.pads, Vector3.new(10, 0.5, 10), at(-22, 0.25, 73), C.Yellow, { name = "CollectPad", touch = true, material = Enum.Material.Neon })
	o.safeLabel = Build.billboard(safe, "CLUB SAFE\n$0", 6, C.Yellow, 28)
	local cd = false
	collect.Touched:Connect(function(hit)
		if cd then
			return
		end
		local char = hit:FindFirstAncestorOfClass("Model")
		if not char or Players:GetPlayerFromCharacter(char) ~= player then
			return
		end
		cd = true
		local got = Data.collectSafe(player)
		if got > 0 then
			Notify:FireClient(player, { text = `Collected {Format.cash(got)}!`, kind = "cash" })
		end
		task.delay(0.5, function()
			cd = false
		end)
	end)
	-- Play match pad
	local mp = Build.part(o.slot.pads, Vector3.new(12, 0.5, 12), at(58, 0.25, 80), C.Blue, { name = "MatchPad", touch = true, material = Enum.Material.Neon })
	Build.billboard(mp, "⚽ PLAY MATCH\nvs CPU", 5, Color3.fromRGB(180, 220, 255), 28)
	-- Position check instead of Touched: reliable even when the player stands still on the pad.
	local mcd = false
	task.spawn(function()
		while mp.Parent and player.Parent do
			task.wait(0.25)
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root and not mcd and not player:GetAttribute("InMatch") then
				local rel = mp.CFrame:PointToObjectSpace(root.Position)
				if math.abs(rel.X) < 6.5 and math.abs(rel.Z) < 6.5 and rel.Y < 8 and rel.Y > -2 then
					mcd = true
					if Plots.onMatchPad then
						Plots.onMatchPad(player)
					end
					task.delay(4, function()
						mcd = false
					end)
				end
			end
		end
	end)
end

local function claim(player: Player, d: Data.PlayerData)
	local slot: World.PlotSlot? = nil
	for _, s in World.plots do
		if not slotTaken[s.index] then
			slot = s
			break
		end
	end
	if not slot then
		player:Kick("This server is full of clubs. Please join another server.")
		return
	end
	slotTaken[slot.index] = player
	if Config.DebugOwnAllInStudio and RunService:IsStudio() then
		for _, def in Config.Pads do
			local lv = tonumber(string.match(def.id, "^StadiumLv(%d+)$"))
			if lv then
				if lv <= Config.DebugStadiumLevel then
					d.Owned[def.id] = true
				end
			elseif def.id ~= Config.FinalPad or Config.DebugStadiumLevel > 1 then
				d.Owned[def.id] = true
			end
		end
		d.Cash = math.max(d.Cash, 400000)
		d.Trophies = math.max(d.Trophies, 40)
		d.Tokens = math.max(d.Tokens, 30)
		Data.sync(player)
	end
	owners[player] = { slot = slot, theme = themeFor(d), pads = {} }
	player:SetAttribute("PlotIndex", slot.index)
	syncLevels(player, d)
	player:SetAttribute("ClubName", clubTitle(player, d))
	for _, t in slot.signTexts do
		t.Text = string.upper(clubTitle(player, d))
	end
	setSignCrest(slot.signTexts, d)
	for _, def in Config.Pads do
		if d.Owned[def.id] then
			buildFacility(player, def.id, false)
		end
	end
	buildSafeAndMatchPad(player)
	refreshProps(player)
	updateMoney(player)
	refreshPads(player)
	player:SetAttribute("IncomePerSecond", Plots.incomePerSecond(player))

	d.LastOnline = os.time()

	if player.Character then
		Plots.teleportHome(player)
	end
	player.CharacterAdded:Connect(function(char)
		if player:GetAttribute("InMatch") then
			return
		end
		task.defer(function()
			char:WaitForChild("HumanoidRootPart", 5)
			Plots.teleportHome(player)
		end)
	end)
end

local function release(player: Player)
	local o = owners[player]
	if not o then
		return
	end
	o.slot.facilities:ClearAllChildren()
	o.slot.pads:ClearAllChildren()
	for _, t in o.slot.signTexts do
		t.Text = "EMPTY PLOT"
	end
	setSignCrest(o.slot.signTexts, nil)
	slotTaken[o.slot.index] = nil
	owners[player] = nil
end

-- Re-theme the whole plot after the club creator changed name or colours.
function Plots.applyClub(player: Player)
	local o = owners[player]
	local d = Data.get(player)
	if not o or not d then
		return
	end
	o.theme = themeFor(d)
	player:SetAttribute("ClubName", clubTitle(player, d))
	for _, t in o.slot.signTexts do
		t.Text = string.upper(clubTitle(player, d))
	end
	setSignCrest(o.slot.signTexts, d)
	o.slot.facilities:ClearAllChildren()
	for _, def in Config.Pads do
		if d.Owned[def.id] then
			buildFacility(player, def.id, false)
		end
	end
	refreshProps(player)
	if Plots.onChanged then
		Plots.onChanged(player, true)
	end
end

-- Start the club again: buildings, coins and the safe go; everything else stays, and income grows for good.
function Plots.rebirth(player: Player)
	local o = owners[player]
	local d = Data.get(player)
	if not o or not d or player:GetAttribute("InMatch") then
		return
	end
	if not d.Owned[Config.FinalPad] or d.Rebirths >= Config.Rebirth.max then
		return
	end
	d.Rebirths += 1
	table.clear(d.Owned)
	d.Owned.DirtPitch = true
	d.Cash = Config.StartCash
	d.Safe = 0
	d.AcademyAt = 0
	Plots.teleportHome(player) -- off the stands before they disappear
	Data.sync(player)
	Plots.applyClub(player)
	updateMoney(player)
	syncLevels(player, d)
	refreshPads(player)
	Plots.refreshIncome(player)
	Data.save(player)
	Notify:FireClient(player, { text = `🔁 New start! Your club now earns x{Config.rebirthMult(d.Rebirths)} forever.`, kind = "popup" })
	Notify:FireAllClients({ text = `{clubTitle(player, d)} reset their club and now earns x{Config.rebirthMult(d.Rebirths)}! 🔁`, kind = "info" })
end

function Plots.init()
	Net.event("Rebirth").OnServerEvent:Connect(function(player)
		if RateLimit.allow(player, "Rebirth", 0.5, 1) then
			Plots.rebirth(player)
		end
	end)
	Data.Loaded:Connect(claim)
	Players.PlayerRemoving:Connect(release)

	-- income tick + pad colours
	task.spawn(function()
		while true do
			task.wait(1)
			for player, o in owners do
				local d = Data.get(player)
				if d then
					local inc = Plots.incomePerSecond(player)
					local mult = if Plots.cashMult then Plots.cashMult(player) else 1
					Data.addSafe(player, inc * mult)
					if o.safeLabel then
						o.safeLabel.Text = "CLUB SAFE\n" .. Format.cash(d.Safe)
					end
					updateMoney(player)
					for id, pad in o.pads do
						local def = Config.PadById[id]
						pad.Color = if d.Cash >= def.price then Color3.fromRGB(70, 220, 90) else Color3.fromRGB(220, 70, 70)
					end
				end
			end
		end
	end)
end

return Plots
