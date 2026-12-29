--!strict
-- M5 Robux shop: game passes and developer products.
-- IDs live in Config.Robux (0 = not set up yet; the owner creates the passes and products in the
-- Creator Dashboard first). Developer products are granted in ProcessReceipt after the grant is
-- recorded in the player's profile (PurchaseIds), so a retried receipt never pays twice.
-- Honest shop: no fake discounts, Scout Tokens are never sold, and nothing here makes you
-- stronger in a match (it only speeds up the tycoon).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Net = require(ReplicatedStorage.Shared.Net)
local Progress = require(ReplicatedStorage.Shared.Progress)
local Data = require(script.Parent.Data)
local Plots = require(script.Parent.Plots)
local RateLimit = require(script.Parent.RateLimit)
local Friends = require(script.Parent.Friends)

local NotifyR = Net.event("Notify")
local ShopR = Net.event("RobuxShop")
local StateR = Net.event("RobuxState")
local FxR = Net.event("Fx")

local Robux = {}
Robux.onSeasonPass = nil :: ((player: Player) -> boolean)? -- set by Quests; false = already had it

type PassDef = { id: string, name: string, icon: string, robux: number, passId: number, desc: string, wip: boolean? }
type ProductDef = {
	id: string, name: string, icon: string, robux: number, productId: number, kind: string, desc: string,
	seconds: number?, minCash: number?, minutes: number?,
}

local function passDef(id: string): PassDef?
	for _, p in Config.Robux.Passes :: { PassDef } do
		if p.id == id then
			return p
		end
	end
	return nil
end

local function productDef(id: string): ProductDef?
	for _, p in Config.Robux.Products :: { ProductDef } do
		if p.id == id then
			return p
		end
	end
	return nil
end

local function productById(productId: number): ProductDef?
	for _, p in Config.Robux.Products :: { ProductDef } do
		if p.productId ~= 0 and p.productId == productId then
			return p
		end
	end
	return nil
end

---------------------------------------------------------------- passes
local function setPass(player: Player, id: string, owned: boolean)
	player:SetAttribute("Pass_" .. id, owned)
	local d = Data.get(player)
	if d then
		d.Passes[id] = if owned then true else nil
	end
end

function Robux.hasPass(player: Player, id: string): boolean
	return player:GetAttribute("Pass_" .. id) == true
end

-- Cash multiplier: the 2x Cash pass, the 2x boost, the paid season (x1.25) and the friend bonus (free) stack: max x10.
-- Only money from the tycoon and match rewards is multiplied; the match result never changes.
function Robux.cashMult(player: Player): number
	local m = if Robux.hasPass(player, "Cash2x") then 2 else 1
	local d = Data.get(player)
	if d and d.CashBoostUntil > os.time() then
		m *= 2
	end
	if d and d.Season.Paid and d.Season.Id == Progress.season(os.time(), Config.Season.days) then
		m *= Config.Season.paidCash
	end
	return m * Friends.mult(player)
end

local function refreshPass(player: Player, def: PassDef)
	if def.passId == 0 or def.wip then
		setPass(player, def.id, false)
		return
	end
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, def.passId)
	end)
	if ok and player.Parent then
		setPass(player, def.id, owns == true)
	end
end

---------------------------------------------------------------- pranks
-- One at a time for the whole server, with a gap, so a flash can never repeat quickly.
local prankQueue: { { id: string, name: string, userId: number } } = {}
local prankRunning = false
local function queuePrank(player: Player, def: ProductDef)
	table.insert(prankQueue, { id = def.id, name = player.DisplayName, userId = player.UserId })
	if prankRunning then
		NotifyR:FireClient(player, { text = `{def.icon} Your {def.name} is next in line!`, kind = "buy" })
		return
	end
	prankRunning = true
	task.spawn(function()
		while #prankQueue > 0 do
			local p = table.remove(prankQueue, 1) :: any
			FxR:FireAllClients({ kind = "Prank", id = p.id, name = p.name, userId = p.userId })
			task.wait(Config.Robux.PrankGap)
		end
		prankRunning = false
	end)
end

---------------------------------------------------------------- products
-- Returns false only when the grant could not be applied (Roblox will retry the receipt).
local function grantProduct(player: Player, d: Data.PlayerData, def: ProductDef): boolean
	if def.kind == "cash" then
		local amount = math.max(def.minCash or 0, math.floor(Plots.incomePerSecond(player) * (def.seconds or 0)))
		Data.addCash(player, amount)
		NotifyR:FireClient(player, { text = `{def.icon} {def.name}: +{Format.cash(amount)}!`, kind = "cash" })
		return true
	elseif def.kind == "boost" then
		local minutes = def.minutes or 15
		d.CashBoostUntil = math.max(d.CashBoostUntil, os.time()) + minutes * 60
		NotifyR:FireClient(player, { text = `⏫ 2x Cash boost active for {minutes} minutes!`, kind = "buy" })
		return true
	elseif def.kind == "prank" then
		queuePrank(player, def)
		return true
	elseif def.kind == "season" then
		if not Robux.onSeasonPass then
			return false
		end
		if not Robux.onSeasonPass(player) then
			-- bought twice in one season (two purchase windows at once): give coins instead of nothing
			local amount = math.floor(math.max(1000, Plots.incomePerSecond(player) * (def.seconds or 0)))
			Data.addCash(player, amount)
			NotifyR:FireClient(player, { text = `You already had the Season Pass, so here is +{Format.cash(amount)} instead.`, kind = "popup" })
		end
		return true
	elseif def.kind == "starter" then
		if d.StarterPack then
			return true -- already claimed earlier: mark the receipt as handled, grant nothing more
		end
		local amount = math.max(def.minCash or 0, math.floor(Plots.incomePerSecond(player) * (def.seconds or 0)))
		local minutes = def.minutes or 30
		Data.addCash(player, amount)
		d.CashBoostUntil = math.max(d.CashBoostUntil, os.time()) + minutes * 60
		d.StarterPack = true
		player:SetAttribute("StarterPack", true)
		NotifyR:FireClient(player, { text = `🎁 Starter Pack: +{Format.cash(amount)} and a {minutes}-minute 2x Cash boost!`, kind = "buy" })
		return true
	end
	return false
end

local function onProcessReceipt(receiptInfo: { PlayerId: number, ProductId: number, PurchaseId: string }): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local d = Data.get(player)
	if not d then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local key = tostring(receiptInfo.PurchaseId)
	if d.PurchaseIds[key] then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local def = productById(receiptInfo.ProductId)
	if not def then
		warn("[Robux] unknown product", receiptInfo.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if not grantProduct(player, d, def) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	d.PurchaseIds[key] = true
	Data.save(player)
	Data.sync(player)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- On sale: the product exists, and a sound also needs its audio.
local function ready(p: ProductDef): boolean
	return p.productId ~= 0 and (p.kind ~= "prank" or (Config.Audio.Sfx :: any)[p.id] ~= "")
end

---------------------------------------------------------------- shop window
local function sendState(player: Player)
	local d = Data.get(player)
	if not d then
		return
	end
	local income = Plots.incomePerSecond(player)
	local passes = {}
	for _, p in Config.Robux.Passes :: { PassDef } do
		table.insert(passes, {
			id = p.id, name = p.name, icon = p.icon, desc = p.desc, robux = p.robux,
			owned = Robux.hasPass(player, p.id),
			ready = p.passId ~= 0 and not p.wip,
		})
	end
	local products = {}
	for _, p in Config.Robux.Products :: { ProductDef } do
		local amount: number? = nil
		if p.kind == "cash" or p.kind == "starter" then
			amount = math.max(p.minCash or 0, math.floor(income * (p.seconds or 0)))
		end
		table.insert(products, {
			id = p.id, name = p.name, icon = p.icon, desc = p.desc, robux = p.robux, kind = p.kind,
			ready = ready(p), amount = amount,
			claimed = (p.kind == "starter" and d.StarterPack) or (p.kind == "season" and d.Season.Paid) or false,
		})
	end
	StateR:FireClient(player, { passes = passes, products = products })
end

local function onRequest(player: Player, msg: any)
	if type(msg) ~= "table" or not RateLimit.allow(player, "RobuxShop", 4, 6) then
		return
	end
	if msg.action == "state" then
		sendState(player)
	elseif msg.action == "buyPass" and type(msg.id) == "string" then
		local def = passDef(msg.id)
		if def and def.passId ~= 0 and not def.wip then
			MarketplaceService:PromptGamePassPurchase(player, def.passId)
		end
	elseif msg.action == "buyProduct" and type(msg.id) == "string" then
		local def = productDef(msg.id)
		local d = Data.get(player)
		if def and def.kind == "season" and (not d or d.Season.Paid) then
			return -- one per season
		end
		if def and ready(def) then
			MarketplaceService:PromptProductPurchase(player, def.productId)
		end
	end
end

function Robux.init()
	MarketplaceService.ProcessReceipt = onProcessReceipt
	ShopR.OnServerEvent:Connect(onRequest)

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then
			return
		end
		for _, p in Config.Robux.Passes :: { PassDef } do
			if p.passId == passId and p.passId ~= 0 then
				setPass(player, p.id, true)
				if p.id == "Cash2x" then
					NotifyR:FireClient(player, { text = "💰 2x Cash is now active! Your club earns double.", kind = "buy" })
				elseif p.id == "AutoCollect" then
					NotifyR:FireClient(player, { text = "🧲 Auto-Collect is now active! Your Club Safe collects itself.", kind = "buy" })
				end
			end
		end
		task.delay(0.5, sendState, player)
	end)

	-- the receipt itself is granted in ProcessReceipt; refresh the window a moment later
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, _productId, purchased)
		if purchased then
			local plr = Players:GetPlayerByUserId(userId)
			if plr then
				task.delay(1.5, sendState, plr)
			end
		end
	end)

	Data.Loaded:Connect(function(player: Player, d: Data.PlayerData)
		player:SetAttribute("StarterPack", d.StarterPack == true)
		for _, p in Config.Robux.Passes :: { PassDef } do
			task.spawn(refreshPass, player, p)
		end
	end)

	-- Auto-Collect: pass owners get their Club Safe collected every few seconds
	task.spawn(function()
		while true do
			task.wait(Config.Robux.AutoCollectSeconds)
			for _, player in Players:GetPlayers() do
				if Robux.hasPass(player, "AutoCollect") and not player:GetAttribute("InMatch") then
					local got = Data.collectSafe(player)
					if got > 0 then
						NotifyR:FireClient(player, { text = `🧲 Auto-Collect: +{Format.cash(got)} from your Club Safe!`, kind = "cash" })
					end
				end
			end
		end
	end)
end

Robux.sendState = sendState

return Robux
