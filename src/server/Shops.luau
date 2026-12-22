--!strict
-- NPC shopkeepers on your plot: gym coach and burger chef sell match boosts, the fan-shop
-- keeper sells wearable club gear, and the ticket seller hands over ticket sales every
-- couple of minutes. NPCs stand on "NpcSpot" parts that the facility builders place.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Net = require(ReplicatedStorage.Shared.Net)
local Data = require(script.Parent.Data)
local Track = require(script.Parent.Track)
local Plots = require(script.Parent.Plots)
local Rigs = require(script.Parent.Rigs)
local Match = require(script.Parent.Match)
local RateLimit = require(script.Parent.RateLimit)
local Props = require(script.Parent.Props)
local Robux = require(script.Parent.Robux)
local TweenService = game:GetService("TweenService")

local NotifyR = Net.event("Notify")
local FxR = Net.event("Fx")
local ShopR = Net.event("Shop")
local ShopOpenR = Net.event("ShopOpen")

local Shops = {}

local function findItem(shop: string, id: string): Config.ShopItem?
	local s = Config.Shops[shop]
	if not s then
		return nil
	end
	for _, it in s.items do
		if it.id == id then
			return it
		end
	end
	return nil
end

local function priceOf(player: Player, it: Config.ShopItem): number
	local p = math.max(it.base, Plots.incomePerSecond(player) * it.incomeSecs)
	if it.kind == "boost" then
		-- snacks stay at normal prices: they grow a little with the club, but never past 500
		p = math.min(it.base + Plots.incomePerSecond(player) * 0.5, 500)
	end
	return math.floor(p / 5 + 0.5) * 5
end

-- Sum the active boosts into attributes the match code reads.
local function refreshBoosts(player: Player)
	local d = Data.get(player)
	if not d then
		return
	end
	local speed, shot, stamina = 0, 0, 0
	for id, left in d.ShopBoosts do
		if left > 0 then
			for _, s in Config.Shops do
				for _, it in s.items do
					if it.id == id then
						speed += it.speed or 0
						shot += it.shot or 0
						stamina += it.stamina or 0
					end
				end
			end
		end
	end
	player:SetAttribute("TrainSpeed", speed)
	player:SetAttribute("TrainShot", shot)
	player:SetAttribute("TrainStamina", stamina)
end

---------------------------------------------------------------- wearables
local function themeColors(player: Player): (Color3, Color3)
	local t = Plots.themeOf(player)
	if t then
		return t.primary, t.secondary
	end
	return Color3.fromRGB(220, 50, 50), Color3.new(1, 1, 1)
end

local function weld(char: Model, partName: string, p: BasePart, offset: CFrame)
	local base = char:FindFirstChild(partName) :: BasePart?
	if not base then
		p:Destroy()
		return
	end
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CFrame = base.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = base
	w.Part1 = p
	w.Parent = p
end

local function newPart(parent: Instance, size: Vector3, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.Fabric
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

-- hats taken off while the club cap is worn (put back when it comes off)
local hiddenHats: { [Model]: { Instance } } = {}

local function dress(player: Player)
	local char = player.Character
	local d = Data.get(player)
	if not char or not d or player:GetAttribute("InMatch") then
		return
	end
	local old = char:FindFirstChild("FP_Gear")
	if old then
		old:Destroy()
	end
	local primary, secondary = themeColors(player)
	local hats = hiddenHats[char]
	if hats then
		for _, h in hats do
			h.Parent = char
		end
		hiddenHats[char] = nil
	end
	if d.Wearables.ClubCap then
		local list = {}
		for _, inst in char:GetChildren() do
			if inst:IsA("Accessory") and inst.AccessoryType == Enum.AccessoryType.Hat then
				table.insert(list, inst)
				inst.Parent = nil
			end
		end
		hiddenHats[char] = list
		char.Destroying:Once(function()
			hiddenHats[char] = nil
		end)
	end
	if d.Wearables.ClubKit then
		Match.removeKit(char)
		Match.applyKit(char, Match.clubInfo(player))
	else
		Match.removeKit(char)
	end
	local gear = Instance.new("Folder")
	gear.Name = "FP_Gear"
	gear.Parent = char
	local torso = if char:FindFirstChild("UpperTorso") then "UpperTorso" else "Torso"
	if d.Wearables.ClubScarf then
		local ring = newPart(gear, Vector3.new(0.6, 2.15, 2.15), primary, Enum.PartType.Cylinder)
		weld(char, torso, ring, CFrame.new(0, 0.95, 0) * CFrame.Angles(0, 0, math.pi / 2))
		local tail = newPart(gear, Vector3.new(0.5, 1.6, 0.2), secondary)
		weld(char, torso, tail, CFrame.new(0.45, 0.1, -0.62))
		local tail2 = newPart(gear, Vector3.new(0.5, 1.3, 0.2), primary)
		weld(char, torso, tail2, CFrame.new(-0.2, 0.2, -0.64))
	end
	if d.Wearables.ClubCap then
		local cap = newPart(gear, Vector3.new(1.35, 0.55, 1.35), primary)
		weld(char, "Head", cap, CFrame.new(0, 0.62, 0.05))
		local brim = newPart(gear, Vector3.new(1.2, 0.12, 0.8), secondary)
		weld(char, "Head", brim, CFrame.new(0, 0.42, -0.85))
	end
end

---------------------------------------------------------------- snacks in hand
-- Bought snacks appear in the player's right hand (free Toolbox models), get eaten in a few bites, then vanish.
local SNACK_MODELS: { [string]: { path: string, size: number, bites: number?, gap: number? } } = {
	Burger = { path = "food/BurgerHand", size = 1.3 },
	HotDog = { path = "food/HotDog", size = 1.6 },
	EnergyDrink = { path = "drinks/EnergyCan", size = 1.3 },
	Popcorn = { path = "food/PopcornBox", size = 1.7, bites = 6, gap = 1.0 },
}

local function yum(char: Model, text: string)
	local head = char:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "FP_Yum"
	bb.Size = UDim2.fromOffset(120, 36)
	bb.StudsOffset = Vector3.new(1.6, 1.6, 0)
	bb.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = Color3.fromRGB(255, 230, 90)
	t.TextStrokeTransparency = 0.2
	t.Parent = bb
	bb.Parent = head
	TweenService:Create(bb, TweenInfo.new(1.2), { StudsOffset = Vector3.new(1.6, 3, 0) }):Play()
	task.delay(1.2, function()
		bb:Destroy()
	end)
end

local function holdSnack(player: Player, id: string)
	local spec = SNACK_MODELS[id]
	local char = player.Character
	if not spec or not char then
		return
	end
	local hand = (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")) :: BasePart?
	if not hand then
		return
	end
	local old = char:FindFirstChild("FP_Snack")
	if old then
		old:Destroy()
	end
	local m = Props.make(spec.path, hand.CFrame, spec.size)
	if not m then
		return
	end
	m.Name = "FP_Snack"
	-- centre the model in the hand, a little in front of it
	local r6 = hand.Name == "Right Arm"
	local grip = hand.CFrame * CFrame.new(0, if r6 then -1.1 else -0.35, -0.45)
	local box = m:GetBoundingBox()
	m:PivotTo(grip * box:ToObjectSpace(m:GetPivot()))
	local main: BasePart? = nil
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			if not main or p.Size.Magnitude > main.Size.Magnitude then
				main = p
			end
		end
	end
	if not main then
		m:Destroy()
		return
	end
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.Massless = true
			if p ~= main then
				local wc = Instance.new("WeldConstraint")
				wc.Part0 = main
				wc.Part1 = p
				wc.Parent = p
			end
		end
	end
	local weld = Instance.new("Weld")
	weld.Part0 = hand
	weld.Part1 = main
	weld.C0 = hand.CFrame:Inverse() * main.CFrame
	weld.Parent = main
	m.Parent = char
	-- a few bites: lift towards the mouth and back (popcorn lasts a bit longer: great while sitting in the stands)
	task.spawn(function()
		local rest = weld.C0
		local up = CFrame.new(0, if r6 then 1.6 else 1.2, -0.3) * rest
		local bites = spec.bites or 3
		local gap = spec.gap or 0.9
		for bite = 1, bites do
			task.wait(gap)
			if not m.Parent then
				return
			end
			TweenService:Create(weld, TweenInfo.new(0.25), { C0 = up }):Play()
			task.wait(0.35)
			yum(char, if id == "EnergyDrink" then "🥤 Gulp!" elseif bite == bites then "😋 Yum!" else "Nom!")
			TweenService:Create(weld, TweenInfo.new(0.25), { C0 = rest }):Play()
		end
		task.wait(0.8)
		if m.Parent then
			m:Destroy()
		end
	end)
end

---------------------------------------------------------------- NPCs
local function ownerOf(inst: Instance): Player?
	for _, p in Players:GetPlayers() do
		local slot = Plots.slotOf(p)
		if slot and slot.facilities:IsAncestorOf(inst) then
			return p
		end
	end
	return nil
end

local lastNpcPos: { [Player]: Vector3 } = {}

local function openShop(player: Player, shop: string)
	local s = Config.Shops[shop]
	local d = Data.get(player)
	if not s or not d then
		return
	end
	local items = {}
	for _, it in s.items do
		table.insert(items, {
			id = it.id, name = it.name, icon = it.icon, desc = it.desc, kind = it.kind,
			price = priceOf(player, it),
			left = d.ShopBoosts[it.id] or 0,
			owned = d.Wearables[it.id] ~= nil,
			worn = d.Wearables[it.id] == true,
		})
	end
	ShopOpenR:FireClient(player, { shop = shop, title = s.title, greeting = s.greeting, items = items, pos = lastNpcPos[player] })
end

local function ticketSales(player: Player)
	local d = Data.get(player)
	if not d then
		return
	end
	local now = os.time()
	if now < d.TicketAt then
		NotifyR:FireClient(player, { text = `🎟️ Ticket Seller: Come back in {d.TicketAt - now}s, fans are still buying tickets!`, kind = "info" })
		return
	end
	local cash = math.max(Config.TicketSales.min, Plots.incomePerSecond(player) * Config.TicketSales.incomeSecs) * Robux.cashMult(player)
	d.TicketAt = now + Config.TicketSales.cooldown
	Track.add(player, "tickets")
	Data.addCash(player, cash)
	Data.sync(player)
	NotifyR:FireClient(player, { text = `🎟️ Ticket Seller: Here are today's ticket sales! +{Format.cash(cash)}`, kind = "buy" })
	FxR:FireClient(player, { kind = "Confetti" })
end

-- Work clothes: the chef wears a white hat and an apron; the other staff wear the club kit
-- with "STAFF" on the back and a cap in the club colour.
local function npcPart(rig: Model, size: Vector3, color: Color3, cf: CFrame, shape: Enum.PartType?, material: Enum.Material?)
	local p = Instance.new("Part")
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.Fabric
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.CFrame = cf
	p.Parent = rig
	return p
end

local function dressNpc(rig: Model, shop: string, owner: Player?, primary: Color3, secondary: Color3)
	local head = rig:FindFirstChild("Head") :: BasePart?
	local torso = (rig:FindFirstChild("UpperTorso") or rig:FindFirstChild("Torso")) :: BasePart?
	if not head or not torso then
		return
	end
	local top = head.CFrame * CFrame.new(0, head.Size.Y / 2, 0)
	if shop == "Snacks" then
		-- chef: tall white hat and a red apron
		npcPart(rig, Vector3.new(1.3, 0.9, 1.3), Color3.new(1, 1, 1), top * CFrame.new(0, 0.4, 0) * CFrame.Angles(0, 0, math.pi / 2), Enum.PartType.Cylinder)
		npcPart(rig, Vector3.new(1.7, 1.7, 1.7), Color3.new(1, 1, 1), top * CFrame.new(0, 1.1, 0), Enum.PartType.Ball)
		npcPart(rig, Vector3.new(torso.Size.X * 0.8, torso.Size.Y * 0.95, 0.1), Color3.fromRGB(200, 40, 40), torso.CFrame * CFrame.new(0, -0.1, -torso.Size.Z / 2 - 0.05))
		return
	end
	if owner then
		pcall(Match.applyKit, rig, Match.clubInfo(owner), "STAFF", if shop == "Tickets" then 1 else 7)
	end
	-- cap with a peak
	npcPart(rig, Vector3.new(0.5, 1.25, 1.25), primary, top * CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.pi / 2), Enum.PartType.Cylinder)
	npcPart(rig, Vector3.new(1.1, 0.12, 0.7), secondary, top * CFrame.new(0, -0.05, -0.75))
	-- name badge on the chest
	local badge = npcPart(rig, Vector3.new(0.7, 0.35, 0.05), Color3.new(1, 1, 1), torso.CFrame * CFrame.new(-torso.Size.X / 4, torso.Size.Y / 4, -torso.Size.Z / 2 - 0.04), nil, Enum.Material.SmoothPlastic)
	badge.Name = "Badge"
end

local function spawnNpc(spot: BasePart)
	task.wait(1) -- let the build animation finish
	if not spot.Parent then
		return
	end
	local owner = ownerOf(spot)
	local shop = spot:GetAttribute("Shop")
	local npcName = spot:GetAttribute("NpcName")
	if type(shop) ~= "string" or type(npcName) ~= "string" then
		return
	end
	local primary, secondary = Color3.fromRGB(60, 120, 220), Color3.new(1, 1, 1)
	if owner then
		primary, secondary = themeColors(owner)
	end
	local rig = Rigs.make(npcName, if shop == "Snacks" then Color3.new(1, 1, 1) else primary, secondary, Color3.fromRGB(234, 184, 146))
	if not rig or not spot.Parent then
		return
	end
	for _, p in rig:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = false
		end
	end
	rig:PivotTo(spot.CFrame * CFrame.Angles(0, math.pi, 0))
	dressNpc(rig, shop, owner, primary, secondary)
	rig.Parent = spot.Parent
	local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = npcName
	prompt.ActionText = if shop == "Tickets" then "Collect ticket sales" else "Shop"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = root
	prompt.Triggered:Connect(function(player)
		if ownerOf(spot) ~= player then
			NotifyR:FireClient(player, { text = "This is another club's shop. Visit your own club!", kind = "error" })
			return
		end
		if shop == "Tickets" then
			ticketSales(player)
		else
			lastNpcPos[player] = root.Position
			openShop(player, shop)
		end
	end)
	-- idle: look around now and then
	task.spawn(function()
		local base = rig:GetPivot()
		while rig.Parent do
			task.wait(math.random(3, 6))
			if rig.Parent then
				rig:PivotTo(base * CFrame.Angles(0, math.rad(math.random(-25, 25)), 0))
			end
		end
	end)
end

local function onRequest(player: Player, msg: any)
	if type(msg) ~= "table" or not RateLimit.allow(player, "Shop", 4, 6) then
		return
	end
	local d = Data.get(player)
	local it = if type(msg.shop) == "string" and type(msg.id) == "string" then findItem(msg.shop, msg.id) else nil
	if not d or not it then
		return
	end
	if player:GetAttribute("InMatch") then
		return
	end
	if msg.action == "buy" then
		if it.kind == "wear" and d.Wearables[it.id] ~= nil then
			return
		end
		local price = priceOf(player, it)
		if not Data.spend(player, price) then
			NotifyR:FireClient(player, { text = `You need {Format.cash(price)} for {it.name}.`, kind = "error" })
			return
		end
		if it.kind == "boost" then
			d.ShopBoosts[it.id] = (d.ShopBoosts[it.id] or 0) + (it.matches or 1)
			refreshBoosts(player)
			NotifyR:FireClient(player, { text = `{it.icon} {it.name}! Active for your next {d.ShopBoosts[it.id]} match(es).`, kind = "buy" })
			holdSnack(player, it.id)
			Track.add(player, "shop")
		else
			d.Wearables[it.id] = true
			dress(player)
			NotifyR:FireClient(player, { text = `{it.icon} You bought the {it.name}. Looking good!`, kind = "buy" })
		end
		FxR:FireClient(player, { kind = "Confetti" })
	elseif msg.action == "wear" and it.kind == "wear" and d.Wearables[it.id] ~= nil then
		d.Wearables[it.id] = not d.Wearables[it.id]
		dress(player)
	else
		return
	end
	Data.sync(player)
	openShop(player, msg.shop)
end

function Shops.init()
	ShopR.OnServerEvent:Connect(onRequest)
	-- NPCs appear wherever a facility builder placed an NpcSpot
	workspace.DescendantAdded:Connect(function(inst)
		if inst:IsA("BasePart") and inst.Name == "NpcSpot" then
			task.spawn(spawnNpc, inst)
		end
	end)
	for _, inst in workspace:GetDescendants() do
		if inst:IsA("BasePart") and inst.Name == "NpcSpot" then
			task.spawn(spawnNpc, inst)
		end
	end
	-- boosts count down after each finished match
	table.insert(Match.played, function(player: Player)
		local d = Data.get(player)
		if not d then
			return
		end
		local ended = {}
		for id, left in d.ShopBoosts do
			if left <= 1 then
				d.ShopBoosts[id] = nil
				table.insert(ended, id)
			else
				d.ShopBoosts[id] = left - 1
			end
		end
		refreshBoosts(player)
		if #ended > 0 then
			NotifyR:FireClient(player, { text = "Some boosts ran out. Visit the Gym or the Burger Stand for more!", kind = "info" })
		end
	end)
	-- put club gear back on after a match or a respawn
	table.insert(Match.released, function(player: Player)
		task.wait(0.2)
		dress(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastNpcPos[player] = nil
	end)
	Data.Loaded:Connect(function(player: Player)
		refreshBoosts(player)
		player.CharacterAdded:Connect(function(char)
			char:WaitForChild("HumanoidRootPart", 10)
			task.wait(1)
			dress(player)
		end)
		if player.Character then
			task.delay(1, dress, player)
		end
	end)
end

Shops.dress = dress

return Shops
