--!strict
-- Football boots: buy, upgrade and wear them. Your boots show on your feet everywhere and make
-- you faster and your shots stronger in matches. Special boots add an effect to strong shots.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Net = require(ReplicatedStorage.Shared.Net)
local Data = require(script.Parent.Data)
local Track = require(script.Parent.Track)
local RateLimit = require(script.Parent.RateLimit)

local NotifyR = Net.event("Notify")
local BootsR = Net.event("Boots")
local BootsStateR = Net.event("BootsState")

local Boots = {}

-- Current boots of a player: (def, level, speed %, shot %)
function Boots.of(player: Player): (Config.BootDef, number, number, number)
	local d = Data.get(player)
	local id = if d and Config.Boots[d.BootsOn] and d.Boots[d.BootsOn] then d.BootsOn else "Classic"
	local level = if d then d.Boots[id] or 1 else 1
	local speed, shot = Config.bootStats(id, level)
	return Config.Boots[id], level, speed, shot
end

local function sendState(player: Player)
	local d = Data.get(player)
	if not d then
		return
	end
	BootsStateR:FireClient(player, { owned = d.Boots, on = d.BootsOn, trophies = d.Trophies })
end

-- Boot models welded to the feet (R15 feet, or the bottom of R6 legs).
local function dress(player: Player)
	local char = player.Character
	if not char then
		return
	end
	local old = char:FindFirstChild("FP_Boots")
	if old then
		old:Destroy()
	end
	local def, _, speed = Boots.of(player)
	player:SetAttribute("BootSpeed", speed)
	local folder = Instance.new("Folder")
	folder.Name = "FP_Boots"
	for _, side in { "Left", "Right" } do
		local foot = char:FindFirstChild(side .. "Foot") :: BasePart?
		local leg = char:FindFirstChild(side .. " Leg") :: BasePart?
		local base = foot or leg
		if base then
			local size = if foot then foot.Size + Vector3.new(0.15, 0.1, 0.25) else Vector3.new(1.1, 0.5, 1.25)
			local offset = if foot then CFrame.new(0, 0.02, -0.08) else CFrame.new(0, -base.Size.Y / 2 + 0.25, -0.1)
			local boot = Instance.new("Part")
			boot.Name = side .. "Boot"
			boot.Size = size
			boot.Color = def.color
			boot.Material = def.material
			boot.CanCollide = false
			boot.CanQuery = false
			boot.CanTouch = false
			boot.Massless = true
			boot.CFrame = base.CFrame * offset
			local stripe = Instance.new("Part")
			stripe.Name = "Stripe"
			stripe.Size = Vector3.new(size.X + 0.02, 0.14, size.Z * 0.45)
			stripe.Color = def.accent
			stripe.Material = Enum.Material.SmoothPlastic
			stripe.CanCollide = false
			stripe.CanQuery = false
			stripe.CanTouch = false
			stripe.Massless = true
			stripe.CFrame = boot.CFrame * CFrame.new(0, 0.05, 0)
			-- studs sole in the accent colour
			local sole = stripe:Clone()
			sole.Name = "Sole"
			sole.Size = Vector3.new(size.X + 0.04, 0.12, size.Z + 0.04)
			sole.Color = if def.material == Enum.Material.Neon then Color3.fromRGB(25, 25, 30) else def.accent
			sole.CFrame = boot.CFrame * CFrame.new(0, -size.Y / 2, 0)
			for _, p in { boot, stripe, sole } do
				local w = Instance.new("WeldConstraint")
				w.Part0 = base
				w.Part1 = p
				w.Parent = p
				p.Parent = folder
			end
			if def.special == "Fire" then
				local f = Instance.new("Fire")
				f.Size = 2
				f.Heat = 3
				f.Parent = boot
			elseif def.special == "Lightning" or def.special == "Ice" then
				local sp = Instance.new("Sparkles")
				sp.SparkleColor = def.color
				sp.Parent = boot
			end
		end
	end
	folder.Parent = char
end
Boots.dress = dress

local function onRequest(player: Player, msg: any)
	if type(msg) ~= "table" or not RateLimit.allow(player, "Boots", 4, 6) then
		return
	end
	local d = Data.get(player)
	if not d then
		return
	end
	if msg.action == "state" then
		sendState(player)
		return
	end
	local id = msg.id
	local def = if type(id) == "string" then Config.Boots[id] else nil
	if not def then
		return
	end
	if player:GetAttribute("InMatch") then
		NotifyR:FireClient(player, { text = "Change boots after the match.", kind = "error" })
		return
	end
	local level = d.Boots[id]
	if msg.action == "buy" then
		if level then
			return
		end
		if d.Trophies < def.trophies then
			NotifyR:FireClient(player, { text = `You need {def.trophies} 🏆 to buy {def.name}. Win matches!`, kind = "error" })
			return
		end
		if not Data.spend(player, def.price) then
			NotifyR:FireClient(player, { text = `You need {Format.cash(def.price)} for {def.name}.`, kind = "error" })
			return
		end
		d.Boots[id] = 1
		d.BootsOn = id
		NotifyR:FireClient(player, { text = `{def.icon} You got {def.name}! They're on your feet.`, kind = "buy" })
	elseif msg.action == "upgrade" then
		if not level or level >= Config.BootMaxLevel then
			return
		end
		local cost = Config.bootUpgradeCost(id, level)
		if not Data.spend(player, cost) then
			NotifyR:FireClient(player, { text = `You need {Format.cash(cost)} to upgrade {def.name}.`, kind = "error" })
			return
		end
		d.Boots[id] = level + 1
		Track.add(player, "upgrades")
		NotifyR:FireClient(player, { text = `{def.icon} {def.name} level {level + 1}!`, kind = "buy" })
	elseif msg.action == "wear" then
		if not level then
			return
		end
		d.BootsOn = id
	end
	Data.sync(player)
	dress(player)
	sendState(player)
end

function Boots.init()
	BootsR.OnServerEvent:Connect(onRequest)
	local function hook(player: Player)
		player.CharacterAdded:Connect(function(char)
			char:WaitForChild("HumanoidRootPart", 10)
			task.wait(0.5)
			dress(player)
		end)
		if player.Character then
			task.defer(dress, player)
		end
	end
	Data.Loaded:Connect(function(player: Player)
		hook(player)
		sendState(player)
	end)
	local _ = Players
end

return Boots
