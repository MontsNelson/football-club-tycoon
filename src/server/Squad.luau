--!strict
-- Footballers: scouting (shown odds + pity), Transfer Market (specific players for Cash),
-- Academy (free youth player on a timer), selling, and the footballers that train on your plot.
-- Scout Tokens are earned only (matches, start bonus); they are never sold for Robux.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Net = require(ReplicatedStorage.Shared.Net)
local Data = require(script.Parent.Data)
local Track = require(script.Parent.Track)
local Plots = require(script.Parent.Plots)
local RateLimit = require(script.Parent.RateLimit)
local Rigs = require(script.Parent.Rigs)
local Build = require(script.Parent.Build)
local Match = require(script.Parent.Match)
local Training = require(script.Parent.Training)
local Pose = require(ReplicatedStorage.Shared.Pose)
local Lineup = require(ReplicatedStorage.Shared.Lineup)
local Look = require(ReplicatedStorage.Shared.Look)

local SquadR = Net.event("Squad")
local SquadStateR = Net.event("SquadState")
local Notify = Net.event("Notify")
local FxR = Net.event("Fx")

local Squad = {}

---------------------------------------------------------------- helpers
local function weightedPick(rng: Random, weights: { [string]: number }, order: { string }): string
	local total = 0
	for _, k in order do
		total += weights[k] or 0
	end
	local r = rng:NextNumber() * total
	for _, k in order do
		r -= weights[k] or 0
		if r <= 0 then
			return k
		end
	end
	return order[1]
end

local function pickFrom(rng: Random, rarity: string): Config.FootballerDef
	local list = Config.FootballersByRarity[rarity]
	return list[rng:NextInteger(1, #list)]
end

local function hasRoom(player: Player, d: Data.PlayerData): boolean
	return #d.Squad < Plots.squadSlots(player)
end

local function addFootballer(d: Data.PlayerData, id: string): number
	local uid = d.NextUid
	d.NextUid += 1
	table.insert(d.Squad, { id = id, uid = uid })
	return uid
end

local function rotation(): number
	return os.time() // Config.MarketRotateSeconds
end

-- Same listings for everyone during a rotation (deterministic from the rotation number).
local function marketListings(rot: number): { Config.FootballerDef }
	local rng = Random.new(rot * 7919 + 13)
	local out: { Config.FootballerDef } = {}
	local seen: { [string]: boolean } = {}
	local order = { "Common", "Uncommon", "Rare", "Epic" }
	local tries = 0
	while #out < Config.MarketSize and tries < 50 do
		tries += 1
		local def = pickFrom(rng, weightedPick(rng, Config.MarketWeights, order))
		if not seen[def.id] then
			seen[def.id] = true
			table.insert(out, def)
		end
	end
	return out
end

local function marketPrice(player: Player, def: Config.FootballerDef): number
	local p = Config.MarketPrice[def.rarity]
	return math.max(p.min, math.floor(Plots.facilityIncome(player) * p.seconds))
end

local function sellValue(player: Player, def: Config.FootballerDef): number
	local info = Config.RarityInfo[def.rarity]
	return math.max(10, math.floor(Plots.facilityIncome(player) * info.sellSeconds * 0.25))
end

local function academySeconds(d: Data.PlayerData): number
	return if d.Owned.YouthDorms then Config.AcademyDormsSeconds else Config.AcademySeconds
end

---------------------------------------------------------------- state to client
local function sendState(player: Player, reveal: { id: string, uid: number, guaranteed: boolean }?)
	local d = Data.get(player)
	if not d then
		return
	end
	local rot = rotation()
	if d.MarketBought.Rotation ~= rot then
		d.MarketBought.Rotation = rot
		d.MarketBought.Ids = {}
	end
	local market = {}
	for i, def in marketListings(rot) do
		market[i] = {
			id = def.id,
			price = marketPrice(player, def),
			bought = d.MarketBought.Ids[def.id] == true,
		}
	end
	local squad = {}
	for i, f in d.Squad do
		local def = Config.FootballerById[f.id]
		squad[i] = { uid = f.uid, id = f.id, sell = if def then sellValue(player, def) else 0 }
	end
	local starters, _, spotIdx = Lineup.split(d.Squad, d.Starters, d.Formation)
	local spotOf = {}
	for i, e in starters do
		spotOf[e.uid] = spotIdx[i]
	end
	for _, row in squad do
		row.spot = spotOf[row.uid] -- nil = on the bench
	end
	SquadStateR:FireClient(player, {
		formation = d.Formation,
		tokens = d.Tokens,
		pity = d.Pity,
		slots = Plots.squadSlots(player),
		squad = squad,
		market = market,
		marketEndsAt = (rot + 1) * Config.MarketRotateSeconds,
		academyBuilt = d.Owned.Academy == true,
		academyAt = d.AcademyAt,
		reveal = reveal,
	})
end

---------------------------------------------------------------- walkers on the plot
type Walkers = { gen: number, folder: Folder?, rigs: { Model } }
local walkers: { [Player]: Walkers } = {}

local PITCH = { minX = -20, maxX = 20, minZ = -40, maxZ = 20 }

local function randomPoint(slotCf: CFrame, rng: Random): Vector3
	local x = rng:NextNumber(PITCH.minX, PITCH.maxX)
	local z = rng:NextNumber(PITCH.minZ, PITCH.maxZ)
	return (slotCf * CFrame.new(x, 3, z)).Position
end

local function rebuildWalkers(player: Player)
	local d = Data.get(player)
	local slot = Plots.slotOf(player)
	local theme = Plots.themeOf(player)
	local w = walkers[player] or { gen = 0, rigs = {} }
	walkers[player] = w
	w.gen += 1
	local gen = w.gen
	if w.folder then
		w.folder:Destroy()
		w.folder = nil
	end
	w.rigs = {}
	if not d or not slot or not theme then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Footballers"
	folder.Parent = slot.model
	w.folder = folder

	-- starting XI on their formation spots, then a few subs on the sideline
	local starters, bench, spotIdx = Lineup.split(d.Squad, d.Starters, d.Formation)
	local form = Lineup.Formations[d.Formation] or Lineup.Formations[1]
	local list = table.clone(starters)
	local home: { Vector3 } = {}
	for i, si in spotIdx do
		local sp = form.spots[si]
		home[i] = (slot.cf * CFrame.new(sp[1], 3, PITCH.maxZ - sp[2] * (PITCH.maxZ - PITCH.minZ))).Position
	end
	for i, e in bench do
		table.insert(list, e)
		home[#list] = (slot.cf * CFrame.new(PITCH.maxX + 3.5, 3, -16 + i * 3.2)).Position
	end
	local homeOf: { [Model]: Vector3 } = {}

	task.spawn(function()
		local rng = Random.new()
		for i, f in list do
			if i > Config.MaxWalkers or w.gen ~= gen then
				break
			end
			local def = Config.FootballerById[f.id]
			if def then
				local rig = Rigs.make(def.name, theme.primary, theme.secondary, Look.skin(def.name))
				if not rig or w.gen ~= gen or not folder.Parent then
					if rig then
						rig:Destroy()
					end
					break
				end
				-- the club's active kit, with the footballer's name and a squad number on the back
				pcall(Match.applyKit, rig, Match.clubInfo(player), string.upper(string.sub(def.name, 1, 12)), i)
				local hum = rig:FindFirstChildOfClass("Humanoid") :: Humanoid
				hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				hum.WalkSpeed = 8 + def.pace / 12
				local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
				local hp = home[i] or randomPoint(slot.cf, rng)
				homeOf[rig] = hp
				rig:PivotTo(CFrame.new(hp))
				local info = Config.RarityInfo[def.rarity]
				local head = rig:FindFirstChild("Head") :: BasePart?
				if head then
					local tl = Build.billboard(head, `{def.name}\n{def.rarity} · {def.pos}`, 2.6, info.color, 18)
					tl.Parent.Size = UDim2.fromOffset(180, 44)
					;(tl.Parent :: BillboardGui).MaxDistance = 70
				end
				if def.rarity == "Legendary" or def.rarity == "Epic" then
					local sp = Instance.new("Sparkles")
					sp.SparkleColor = info.color
					sp.Parent = root
				end
				rig.Parent = folder
				pcall(function()
					root:SetNetworkOwner(nil)
				end)
				table.insert(w.rigs, rig)
			end
		end
		-- a training match on the pitch: the starters pass the ball around and shoot at the far goal
		local ball = Training.ball(folder, slot.cf * CFrame.new(0, 0.9, -10))
		local holder: Model? = nil
		local passes = 0
		local function rootOf(rig: Model): BasePart?
			return rig:FindFirstChild("HumanoidRootPart") :: BasePart?
		end
		local function face(rig: Model, target: Vector3)
			local root = rootOf(rig)
			if root and (Vector3.new(target.X, root.Position.Y, target.Z) - root.Position).Magnitude > 1 then
				rig:PivotTo(CFrame.lookAt(root.Position, Vector3.new(target.X, root.Position.Y, target.Z)))
			end
		end
		while w.gen == gen and folder.Parent do
			task.wait(1.5)
			local count = math.min(#starters, #w.rigs)
			if count >= 2 then
				if holder and passes >= 4 and rng:NextNumber() < 0.5 then
					-- shot at goal, then a celebration
					passes = 0
					local shooter = holder :: Model
					local goal = (slot.cf * CFrame.new(rng:NextNumber(-4.5, 4.5), rng:NextNumber(1, 3.5), -46.5)).Position
					face(shooter, goal)
					Pose.play(shooter, "Kick")
					task.wait(0.2)
					Training.roll(ball, CFrame.new(goal) * CFrame.Angles(8, 0, 0), 0.55)
					task.wait(0.7)
					Pose.play(shooter, if rng:NextNumber() < 0.5 then "KneeSlide" else "Airplane")
					holder = nil
					task.wait(2)
				else
					local target = w.rigs[rng:NextInteger(1, count)]
					local troot = rootOf(target)
					if target ~= holder and troot then
						if holder then
							face(holder :: Model, troot.Position)
							Pose.play(holder :: Model, "Kick")
							task.wait(0.18)
						end
						face(target, ball:GetPivot().Position)
						local goal = CFrame.new(troot.Position + troot.CFrame.LookVector * 1.8 - Vector3.new(0, 2.2, 0))
						local dist = (goal.Position - ball:GetPivot().Position).Magnitude
						Training.roll(ball, goal * CFrame.Angles(math.rad(dist * 40), 0, 0), math.clamp(dist / 34, 0.3, 1.1))
						holder = target
						passes += 1
					elseif holder then
						Pose.play(holder :: Model, "Dribble")
					end
				end
			end
			-- everyone else moves with the ball but keeps the team's shape; subs warm up on the sideline
			local bp = ball:GetPivot().Position
			for i, rig in w.rigs do
				local hum = rig:FindFirstChildOfClass("Humanoid")
				local hp = homeOf[rig]
				if hum and hp and rig.Parent and rig ~= holder and rng:NextNumber() < 0.7 then
					local r = 3
					local pull = if i <= count then 0.22 else 0
					local spot = hp:Lerp(Vector3.new(bp.X, hp.Y, bp.Z), pull)
					hum:MoveTo(spot + Vector3.new(rng:NextNumber(-r, r), 0, rng:NextNumber(-r, r)))
					if rng:NextNumber() < 0.06 then
						hum.Jump = true
					end
				end
			end
		end
	end)
	Training.run(player, folder, slot.cf, theme.primary)
end

---------------------------------------------------------------- actions
local function doScout(player: Player, d: Data.PlayerData)
	if d.Tokens < Config.ScoutCost then
		Notify:FireClient(player, { text = "No Scout Tokens left. Play matches to earn more! 🎟️", kind = "error" })
		return
	end
	if not hasRoom(player, d) then
		Notify:FireClient(player, { text = "Squad full! Sell a player or build facilities for more slots.", kind = "error" })
		return
	end
	d.Tokens -= Config.ScoutCost
	d.ScoutCount += 1
	Track.add(player, "scouts")
	local rng = Random.new()
	local guaranteed = d.Pity >= Config.PityEvery - 1
	local rarity: string
	if guaranteed then
		local w = { Epic = Config.RarityInfo.Epic.odds, Legendary = Config.RarityInfo.Legendary.odds }
		rarity = weightedPick(rng, w, { "Epic", "Legendary" })
	else
		local w = {}
		for _, r in Config.Rarities do
			w[r] = Config.RarityInfo[r].odds
		end
		rarity = weightedPick(rng, w, Config.Rarities)
	end
	if rarity == "Epic" or rarity == "Legendary" then
		d.Pity = 0
	else
		d.Pity += 1
	end
	local def = pickFrom(rng, rarity)
	local uid = addFootballer(d, def.id)
	Data.sync(player)
	Plots.refreshIncome(player)
	rebuildWalkers(player)
	sendState(player, { id = def.id, uid = uid, guaranteed = guaranteed })
	if rarity == "Legendary" then
		Notify:FireAllClients({ text = `🌟 {player.DisplayName} scouted the LEGENDARY {def.name}!`, kind = "info" })
	end
end

local function doBuy(player: Player, d: Data.PlayerData, id: any)
	if type(id) ~= "string" then
		return
	end
	local rot = rotation()
	local def: Config.FootballerDef? = nil
	for _, l in marketListings(rot) do
		if l.id == id then
			def = l
		end
	end
	if not def then
		sendState(player)
		return
	end
	if d.MarketBought.Rotation ~= rot then
		d.MarketBought.Rotation = rot
		d.MarketBought.Ids = {}
	end
	if d.MarketBought.Ids[id] then
		return
	end
	if not hasRoom(player, d) then
		Notify:FireClient(player, { text = "Squad full! Sell a player or build facilities for more slots.", kind = "error" })
		return
	end
	local price = marketPrice(player, def)
	if not Data.spend(player, price) then
		Notify:FireClient(player, { text = `You need {Format.cash(price)} to sign {def.name}.`, kind = "error" })
		return
	end
	d.MarketBought.Ids[id] = true
	addFootballer(d, def.id)
	Plots.refreshIncome(player)
	rebuildWalkers(player)
	Notify:FireClient(player, { text = `✍️ Signed {def.name} ({def.rarity})!`, kind = "buy" })
	sendState(player)
end

local function doSell(player: Player, d: Data.PlayerData, uid: any)
	if type(uid) ~= "number" then
		return
	end
	for i, f in d.Squad do
		if f.uid == uid then
			local def = Config.FootballerById[f.id]
			local value = if def then sellValue(player, def) else 10
			d.Starters[tostring(d.Squad[i].uid)] = nil
			table.remove(d.Squad, i)
			Data.addCash(player, value)
			Plots.refreshIncome(player)
			rebuildWalkers(player)
			Notify:FireClient(player, { text = `Sold {if def then def.name else "player"} for {Format.cash(value)}`, kind = "cash" })
			sendState(player)
			return
		end
	end
end

local function onRequest(player: Player, msg: any)
	if type(msg) ~= "table" or not RateLimit.allow(player, "Squad", 4, 6) then
		return
	end
	local d = Data.get(player)
	if not d then
		return
	end
	local action = msg.action
	if action == "state" then
		sendState(player)
	elseif action == "scout" then
		doScout(player, d)
	elseif action == "buy" then
		doBuy(player, d, msg.id)
	elseif action == "sell" then
		doSell(player, d, msg.uid)
	elseif action == "place" then
		-- put a footballer on a spot of the formation; whoever was there takes the old place (or the bench)
		local uid, spot = tonumber(msg.uid), tonumber(msg.spot)
		local form = Lineup.Formations[d.Formation] or Lineup.Formations[1]
		if not uid or not spot or not form.spots[spot] then
			return
		end
		local owned = false
		for _, f in d.Squad do
			owned = owned or f.uid == uid
		end
		if not owned then
			return
		end
		-- from now on everybody keeps the spot they have on the screen
		local starters, _, spotIdx = Lineup.split(d.Squad, d.Starters, d.Formation)
		local at: { [number]: number } = {}
		local from: number? = nil
		for i, e in starters do
			at[spotIdx[i]] = e.uid
			if e.uid == uid then
				from = spotIdx[i]
			end
		end
		if from then
			at[from] = at[spot] -- nil when the new spot was empty
		end
		at[spot] = uid
		local marks: { [string]: boolean | number } = {}
		for si, u in at do
			marks[tostring(u)] = si
		end
		d.Starters = marks
		sendState(player)
		rebuildWalkers(player)
	elseif action == "auto" then
		-- best team, everyone where they play best
		d.Starters = {}
		sendState(player)
		rebuildWalkers(player)
	elseif action == "formation" then
		local i = tonumber(msg.index)
		if i and Lineup.Formations[i] then
			d.Formation = i
			for u in d.Starters do
				d.Starters[u] = true -- same players, each on a spot that suits them in the new shape
			end
			sendState(player)
			rebuildWalkers(player)
		end
	end
end

---------------------------------------------------------------- academy
local function academyTick(player: Player, d: Data.PlayerData)
	if not d.Owned.Academy then
		return
	end
	local now = os.time()
	if d.AcademyAt == 0 then
		d.AcademyAt = now + academySeconds(d)
		sendState(player)
		return
	end
	if now < d.AcademyAt then
		return
	end
	if not hasRoom(player, d) then
		return -- waits until a slot is free
	end
	local rng = Random.new()
	local rarity = weightedPick(rng, Config.AcademyOdds, { "Common", "Uncommon", "Rare" })
	local def = pickFrom(rng, rarity)
	addFootballer(d, def.id)
	d.AcademyAt = now + academySeconds(d)
	Plots.refreshIncome(player)
	rebuildWalkers(player)
	Notify:FireClient(player, { text = `🎓 Your Academy trained {def.name} ({def.rarity})! They joined your squad.`, kind = "buy" })
	FxR:FireClient(player, { kind = "Confetti" })
	sendState(player)
end

-- Give a footballer of this rarity (welcome pack) and show the reveal.
function Squad.give(player: Player, rarity: string): Config.FootballerDef?
	local d = Data.get(player)
	if not d then
		return nil
	end
	local def = pickFrom(Random.new(), rarity)
	local uid = addFootballer(d, def.id)
	Plots.refreshIncome(player)
	rebuildWalkers(player)
	sendState(player, { id = def.id, uid = uid, guaranteed = false, welcome = true })
	return def
end

Squad.weightedPick = weightedPick
Squad.hasRoom = hasRoom

function Squad.init()
	SquadR.OnServerEvent:Connect(onRequest)
	Data.Loaded:Connect(function(player: Player, _d: Data.PlayerData)
		-- wait for the plot to be claimed
		local t0 = os.clock()
		while not Plots.slotOf(player) and player.Parent and os.clock() - t0 < 10 do
			task.wait(0.2)
		end
		Plots.refreshIncome(player)
		rebuildWalkers(player)
		sendState(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		local w = walkers[player]
		if w then
			w.gen += 1
			if w.folder then
				w.folder:Destroy()
			end
		end
		walkers[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(5)
			for _, player in Players:GetPlayers() do
				local d = Data.get(player)
				if d then
					academyTick(player, d)
				end
			end
		end
	end)
end

-- Facilities changed (new slots, new colours, academy built): refresh everything.
function Squad.onPlotChanged(player: Player, rethemed: boolean)
	Plots.refreshIncome(player)
	if rethemed then
		rebuildWalkers(player)
	end
	sendState(player)
end

return Squad
