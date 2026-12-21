--!strict
-- Squad window: your footballers (sell), Scouting (odds + pity shown), Transfer Market, Academy timer.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Lineup = require(ReplicatedStorage.Shared.Lineup)
local Format = require(ReplicatedStorage.Shared.Format)
local Net = require(ReplicatedStorage.Shared.Net)
local UI = require(script.Parent.UI)
local Effects = require(script.Parent.Effects)

local player = Players.LocalPlayer
local SquadR = Net.event("Squad")

local SquadUI = {}

local FONT = Enum.Font.FredokaOne
local W, H = 600, 440

local window: Frame
local pages: { [string]: Frame } = {}
local tabButtons: { [string]: TextButton } = {}
local squadHeader: TextLabel
local formationButton: TextButton
local squadGrid: ScrollingFrame
local squadEmpty: TextLabel
local academyLabel: TextLabel
local tokenLabel: TextLabel
local pityLabel: TextLabel
local scoutButton: TextButton
local revealCard: Frame
local marketGrid: Frame
local marketTimer: TextLabel
local hudTokens: TextLabel

local state: any = nil

---------------------------------------------------------------- small UI helpers
local function corner(parent: Instance, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 12)
	c.Parent = parent
end

local function stroke(parent: Instance, thickness: number?, color: Color3?)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness or 2
	s.Color = color or Color3.fromRGB(20, 20, 30)
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

local function text(parent: Instance, t: string, size: UDim2, pos: UDim2, color: Color3?, align: Enum.TextXAlignment?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = pos
	l.Font = FONT
	l.Text = t
	l.TextScaled = true
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.TextXAlignment = align or Enum.TextXAlignment.Center
	l.Parent = parent
	return l
end

local function button(parent: Instance, t: string, size: UDim2, pos: UDim2, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = color
	b.Font = FONT
	b.Text = t
	b.TextScaled = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Parent = parent
	corner(b, 10)
	return b
end

local function clear(parent: Instance)
	for _, c in parent:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local function timeLeft(at: number): string
	local s = math.max(0, math.floor(at - workspace:GetServerTimeNow()))
	return string.format("%d:%02d", s // 60, s % 60)
end

-- A footballer card used by squad, market and the scout reveal.
local function card(parent: Instance, def: Config.FootballerDef, size: UDim2): Frame
	local info = Config.RarityInfo[def.rarity]
	local f = Instance.new("Frame")
	f.Size = size
	f.BackgroundColor3 = Color3.fromRGB(45, 50, 72)
	f.Parent = parent
	corner(f, 12)
	stroke(f, 3, info.color)
	local band = Instance.new("Frame")
	band.Size = UDim2.new(1, 0, 0, 22)
	band.BackgroundColor3 = info.color
	band.Parent = f
	corner(band, 10)
	text(band, string.upper(def.rarity) .. " · " .. def.pos, UDim2.new(1, -10, 1, -4), UDim2.fromOffset(5, 2), Color3.fromRGB(25, 25, 35))
	text(f, def.name, UDim2.new(1, -10, 0, 26), UDim2.fromOffset(5, 26))
	text(f, `PAC {def.pace}  SHO {def.shot}  DEF {def.defense}`, UDim2.new(1, -10, 0, 16), UDim2.fromOffset(5, 54), Color3.fromRGB(200, 205, 225))
	text(f, `+{info.bonus}% income  +{Format.cash(info.flat)}/s`, UDim2.new(1, -10, 0, 16), UDim2.fromOffset(5, 72), Color3.fromRGB(140, 255, 150))
	return f
end

---------------------------------------------------------------- pages
local function renderSquad()
	if not state then
		return
	end
	local bonus, flat = 0, 0
	for _, f in state.squad do
		local def = Config.FootballerById[f.id]
		if def then
			bonus += Config.RarityInfo[def.rarity].bonus
			flat += Config.RarityInfo[def.rarity].flat
		end
	end
	squadHeader.Text = `Squad {#state.squad}/{state.slots}  ·  +{bonus}% income  +{Format.cash(flat)}/s`
	local form = Lineup.Formations[state.formation or 1] or Lineup.Formations[1]
	formationButton.Text = `⚽ Formation: {form.name}`
	clear(squadGrid)
	local grid = squadGrid:FindFirstChildOfClass("UIGridLayout")
	squadEmpty.Visible = #state.squad == 0
	for i, f in state.squad do
		local def = Config.FootballerById[f.id]
		if def then
			local c = card(squadGrid, def, UDim2.fromOffset(170, 126))
			c.LayoutOrder = if f.starter then i else 100 + i
			-- starter toggle: ★ = in your starting XI (gold = picked by you, white = filled in automatically)
			local star = button(c, if f.starter then "★" else "☆", UDim2.fromOffset(34, 30), UDim2.new(1, -36, 0, 22), if f.picked then Color3.fromRGB(230, 170, 30) elseif f.starter then Color3.fromRGB(90, 110, 200) else Color3.fromRGB(70, 75, 95))
			star.ZIndex = 5
			star.Activated:Connect(function()
				SquadR:FireServer({ action = "starter", uid = f.uid })
			end)
			local sell = button(c, `Sell {Format.cash(f.sell)}`, UDim2.new(1, -20, 0, 26), UDim2.new(0, 10, 1, -32), Color3.fromRGB(200, 90, 80))
			local armed = false
			sell.Activated:Connect(function()
				if not armed then
					armed = true
					sell.Text = "Sure? Tap again"
					task.delay(2.5, function()
						if sell.Parent then
							armed = false
							sell.Text = `Sell {Format.cash(f.sell)}`
						end
					end)
				else
					SquadR:FireServer({ action = "sell", uid = f.uid })
				end
			end)
		end
	end
	if grid then
		squadGrid.CanvasSize = UDim2.fromOffset(0, grid.AbsoluteContentSize.Y + 10)
	end
end

local function renderScout()
	if not state then
		return
	end
	tokenLabel.Text = `You have {state.tokens} 🎟️ Scout Tokens`
	local left = Config.PityEvery - state.pity
	pityLabel.Text = if left <= 1 then "⭐ Next scout: EPIC or better guaranteed!" else `Epic or better guaranteed within {left} scouts`
	scoutButton.Text = `SCOUT  ({Config.ScoutCost} 🎟️)`
	scoutButton.BackgroundColor3 = if state.tokens >= Config.ScoutCost then Color3.fromRGB(70, 200, 100) else Color3.fromRGB(110, 115, 135)
end

local function renderMarket()
	if not state then
		return
	end
	clear(marketGrid)
	for i, l in state.market do
		local def = Config.FootballerById[l.id]
		if def then
			local c = card(marketGrid, def, UDim2.fromOffset(132, 150))
			c.LayoutOrder = i
			text(c, Format.cash(l.price), UDim2.new(1, -10, 0, 20), UDim2.fromOffset(5, 92), Color3.fromRGB(255, 220, 90))
			if l.bought then
				button(c, "SIGNED ✔", UDim2.new(1, -16, 0, 28), UDim2.new(0, 8, 1, -34), Color3.fromRGB(90, 95, 115)).AutoButtonColor = false
			else
				local cash = player:GetAttribute("Cash")
				local can = type(cash) == "number" and cash >= l.price
				local b = button(c, "SIGN", UDim2.new(1, -16, 0, 28), UDim2.new(0, 8, 1, -34), if can then Color3.fromRGB(70, 200, 100) else Color3.fromRGB(200, 90, 80))
				b.Activated:Connect(function()
					SquadR:FireServer({ action = "buy", id = l.id })
				end)
			end
		end
	end
end

local function renderAll()
	renderSquad()
	renderScout()
	renderMarket()
end

local function showReveal(reveal: any)
	local def = Config.FootballerById[reveal.id]
	if not def then
		return
	end
	clear(revealCard)
	local c = card(revealCard, def, UDim2.fromScale(1, 1))
	c.Size = UDim2.fromScale(0.1, 0.1)
	c.AnchorPoint = Vector2.new(0.5, 0.5)
	c.Position = UDim2.fromScale(0.5, 0.5)
	TweenService:Create(c, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromScale(1, 1) }):Play()
	local info = Config.RarityInfo[def.rarity]
	if def.rarity == "Epic" or def.rarity == "Legendary" then
		UI.bigText(string.upper(def.rarity) .. "!", info.color, 1.6)
		Effects.celebrate()
	end
	if reveal.guaranteed then
		UI.toast("⭐ Guaranteed Epic+ scout!", "info")
	end
end

local function showPage(name: string)
	for n, p in pages do
		p.Visible = n == name
		tabButtons[n].BackgroundColor3 = if n == name then Color3.fromRGB(90, 110, 200) else Color3.fromRGB(60, 65, 90)
	end
end

---------------------------------------------------------------- build
function SquadUI.init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Squad"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 8
	gui.Parent = player:WaitForChild("PlayerGui")

	window = Instance.new("Frame")
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.52)
	window.Size = UDim2.fromOffset(W, H)
	window.BackgroundColor3 = Color3.fromRGB(32, 36, 54)
	window.Visible = false
	window.Parent = gui
	corner(window, 18)
	stroke(window, 3)
	local scale = Instance.new("UIScale")
	scale.Parent = window
	local function fit()
		local v = workspace.CurrentCamera.ViewportSize
		scale.Scale = math.min(1, (v.X - 20) / W, (v.Y - 60) / H)
	end
	fit()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

	local closeB = button(window, "X", UDim2.fromOffset(40, 40), UDim2.new(1, -50, 0, 10), Color3.fromRGB(200, 80, 80))
	closeB.Activated:Connect(function()
		window.Visible = false
	end)

	for i, name in { "SQUAD", "SCOUT", "MARKET" } do
		local b = button(window, name, UDim2.fromOffset(140, 40), UDim2.fromOffset(14 + (i - 1) * 150, 10), Color3.fromRGB(60, 65, 90))
		tabButtons[name] = b
		local page = Instance.new("Frame")
		page.BackgroundTransparency = 1
		page.Size = UDim2.new(1, -28, 1, -66)
		page.Position = UDim2.fromOffset(14, 58)
		page.Visible = false
		page.Parent = window
		pages[name] = page
		b.Activated:Connect(function()
			showPage(name)
			SquadR:FireServer({ action = "state" })
		end)
	end

	-- SQUAD page
	local sp = pages.SQUAD
	squadHeader = text(sp, "Squad", UDim2.new(1, -200, 0, 28), UDim2.fromOffset(0, 0), Color3.fromRGB(255, 220, 80))
	formationButton = button(sp, "⚽ Formation: 4-4-2", UDim2.fromOffset(190, 28), UDim2.new(1, -190, 0, 0), Color3.fromRGB(60, 140, 90))
	formationButton.Activated:Connect(function()
		local cur = if state then state.formation or 1 else 1
		SquadR:FireServer({ action = "formation", index = cur % #Lineup.Formations + 1 })
	end)
	text(sp, "★ = starting XI (tap to pick). Your starters train on your pitch and play with you.", UDim2.new(1, 0, 0, 16), UDim2.new(0, 0, 1, -64), Color3.fromRGB(170, 175, 195))
	squadGrid = Instance.new("ScrollingFrame")
	squadGrid.Size = UDim2.new(1, 0, 1, -100)
	squadGrid.Position = UDim2.fromOffset(0, 32)
	squadGrid.BackgroundTransparency = 1
	squadGrid.ScrollBarThickness = 8
	squadGrid.CanvasSize = UDim2.new()
	squadGrid.Parent = sp
	local g = Instance.new("UIGridLayout")
	g.CellSize = UDim2.fromOffset(176, 130)
	g.CellPadding = UDim2.fromOffset(6, 6)
	g.SortOrder = Enum.SortOrder.LayoutOrder
	g.Parent = squadGrid
	squadEmpty = text(sp, "No footballers yet! Scout one with your 🎟️ tokens or sign one in the Market.", UDim2.new(1, -40, 0, 60), UDim2.fromOffset(20, 60), Color3.fromRGB(220, 225, 240))
	squadEmpty.Visible = false
	academyLabel = text(sp, "", UDim2.new(1, 0, 0, 26), UDim2.new(0, 0, 1, -28), Color3.fromRGB(180, 220, 255))

	-- SCOUT page
	local sc = pages.SCOUT
	tokenLabel = text(sc, "", UDim2.new(0.5, -10, 0, 30), UDim2.fromOffset(0, 0), Color3.fromRGB(255, 220, 80))
	scoutButton = button(sc, "SCOUT", UDim2.new(0.5, -10, 0, 60), UDim2.fromOffset(0, 40), Color3.fromRGB(70, 200, 100))
	stroke(scoutButton, 2)
	scoutButton.Activated:Connect(function()
		SquadR:FireServer({ action = "scout" })
	end)
	pityLabel = text(sc, "", UDim2.new(0.5, -10, 0, 22), UDim2.fromOffset(0, 108), Color3.fromRGB(255, 200, 120))
	text(sc, "ODDS", UDim2.new(0.5, -10, 0, 24), UDim2.fromOffset(0, 140), Color3.fromRGB(220, 225, 240))
	for i, r in Config.Rarities do
		local info = Config.RarityInfo[r]
		local row = text(sc, `{r}  —  {info.odds}%`, UDim2.new(0.5, -10, 0, 24), UDim2.fromOffset(0, 140 + i * 28), info.color)
		row.TextXAlignment = Enum.TextXAlignment.Center
	end
	text(sc, "Tokens are earned by playing matches (win 3, draw 2, loss 1).", UDim2.new(1, 0, 0, 20), UDim2.new(0, 0, 1, -22), Color3.fromRGB(170, 175, 195))
	revealCard = Instance.new("Frame")
	revealCard.BackgroundTransparency = 1
	revealCard.Size = UDim2.fromOffset(220, 170)
	revealCard.Position = UDim2.new(0.5, 30, 0, 40)
	revealCard.Parent = sc

	-- MARKET page
	local mk = pages.MARKET
	marketTimer = text(mk, "", UDim2.new(1, 0, 0, 26), UDim2.fromOffset(0, 0), Color3.fromRGB(255, 220, 80))
	marketGrid = Instance.new("Frame")
	marketGrid.BackgroundTransparency = 1
	marketGrid.Size = UDim2.new(1, 0, 1, -60)
	marketGrid.Position = UDim2.fromOffset(0, 36)
	marketGrid.Parent = mk
	local mg = Instance.new("UIGridLayout")
	mg.CellSize = UDim2.fromOffset(136, 190)
	mg.CellPadding = UDim2.fromOffset(6, 6)
	mg.SortOrder = Enum.SortOrder.LayoutOrder
	mg.HorizontalAlignment = Enum.HorizontalAlignment.Center
	mg.Parent = marketGrid
	text(mk, "Buy exactly the player you see — no luck involved. New players every 10 minutes.", UDim2.new(1, 0, 0, 20), UDim2.new(0, 0, 1, -22), Color3.fromRGB(170, 175, 195))

	-- HUD: squad button + token counter
	local hud = player.PlayerGui:WaitForChild("HUD")
	local open = button(hud, "⚽ Squad", UDim2.fromOffset(96, 36), UDim2.new(0, 10, 0.45, 44), Color3.fromRGB(70, 170, 90))
	stroke(open, 2)
	open:SetAttribute("HudMenu", true)
	open.Activated:Connect(function()
		if window.Visible then
			window.Visible = false
			return
		end
		window.Visible = true
		showPage("SQUAD")
		SquadR:FireServer({ action = "state" })
	end)
	hudTokens = text(hud, "🎟️ 0", UDim2.fromOffset(96, 28), UDim2.new(0, 10, 0.45, 86), Color3.fromRGB(255, 220, 90))
	hudTokens.BackgroundTransparency = 0.25
	hudTokens:SetAttribute("HudMenu", true)
	hudTokens.BackgroundColor3 = Color3.fromRGB(30, 32, 48)
	corner(hudTokens, 8)
	stroke(hudTokens, 1.5)
	-- token count comes straight from the synced attribute (updates after matches too)
	local function onTokens()
		local t = player:GetAttribute("Tokens")
		hudTokens.Text = `🎟️ {if type(t) == "number" then t else 0}`
		if window.Visible then
			SquadR:FireServer({ action = "state" })
		end
	end
	player:GetAttributeChangedSignal("Tokens"):Connect(onTokens)
	onTokens()

	Net.event("SquadState").OnClientEvent:Connect(function(st)
		if type(st) ~= "table" then
			return
		end
		state = st
		renderAll()
		if type(st.reveal) == "table" then
			if st.reveal.welcome then
				-- welcome pack: open the squad window on the reveal once the club creator is closed
				task.spawn(function()
					local pg = player:WaitForChild("PlayerGui")
					for _ = 1, 600 do
						local cc = pg:FindFirstChild("ClubCreator")
						local busy = false
						if cc then
							for _, ch in cc:GetChildren() do
								if ch:IsA("GuiObject") and ch.Visible then
									busy = true
								end
							end
						end
						if not busy then
							break
						end
						task.wait(0.5)
					end
					window.Visible = true
					showPage("SCOUT")
					showReveal(st.reveal)
				end)
			else
				showReveal(st.reveal)
			end
		end
	end)

	-- timers
	task.spawn(function()
		while true do
			task.wait(1)
			if state then
				marketTimer.Text = `🔁 New players in {timeLeft(state.marketEndsAt)}`
				if not state.academyBuilt then
					academyLabel.Text = "🎓 Build the Youth Academy to train a free player every 10 minutes"
				elseif state.academyAt == 0 then
					academyLabel.Text = "🎓 Academy is starting..."
				elseif #state.squad >= state.slots and workspace:GetServerTimeNow() >= state.academyAt then
					academyLabel.Text = "🎓 Academy player ready — free a squad slot to welcome them!"
				else
					academyLabel.Text = `🎓 Next Academy player in {timeLeft(state.academyAt)}`
				end
				if workspace:GetServerTimeNow() >= state.marketEndsAt + 1 then
					state.marketEndsAt += 99999 -- ask once
					SquadR:FireServer({ action = "state" })
				end
			end
		end
	end)
	SquadR:FireServer({ action = "state" })
end

return SquadUI
