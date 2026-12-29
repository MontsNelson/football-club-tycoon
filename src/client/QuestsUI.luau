--!strict
-- Quests window: today's 3 quests and the season pass (free track and paid track).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Net = require(ReplicatedStorage.Shared.Net)
local W = require(script.Parent.Widgets)

local QuestsR = Net.event("Quests")
local RobuxR = Net.event("RobuxShop")
local CodeR = Net.event("Code")
local S = Config.Season
local GOLD = Color3.fromRGB(255, 220, 80)
local SOFT = Color3.fromRGB(200, 205, 225)

local passProduct: any = nil
for _, p in Config.Robux.Products :: { any } do
	if p.id == "SeasonPass" then
		passProduct = p
	end
end

local QuestsUI = {}

local function bar(parent: Instance, size: UDim2, pos: UDim2, share: number, color: Color3)
	local back = Instance.new("Frame")
	back.Size = size
	back.Position = pos
	back.BackgroundColor3 = Color3.fromRGB(25, 28, 42)
	back.Parent = parent
	W.corner(back, 7)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
	fill.BackgroundColor3 = color
	fill.Parent = back
	W.corner(fill, 7)
end

function QuestsUI.init()
	local _, win = W.window("Quests", "📋 QUESTS, SEASON & CODES", 600, 460, 390)
	local questTab = W.button(win, "Today's quests", UDim2.fromOffset(180, 34), UDim2.new(0.5, -278, 0, 56), W.BLUE)
	local seasonTab = W.button(win, "Season pass", UDim2.fromOffset(180, 34), UDim2.new(0.5, -90, 0, 56), W.GREY)
	local codeTab = W.button(win, "🎁 Codes", UDim2.fromOffset(180, 34), UDim2.new(0.5, 98, 0, 56), W.GREY)

	local header = W.text(win, "", UDim2.new(1, -40, 0, 22), UDim2.fromOffset(20, 98), SOFT)
	local barHolder = Instance.new("Frame")
	barHolder.BackgroundTransparency = 1
	barHolder.Size = UDim2.new(1, -40, 0, 14)
	barHolder.Position = UDim2.fromOffset(20, 124)
	barHolder.Parent = win

	local list = Instance.new("ScrollingFrame")
	list.Size = UDim2.new(1, -24, 1, -158)
	list.Position = UDim2.fromOffset(12, 146)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 8
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = win
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	-- on the right under the trophies: the left column is already full
	local hud = win.Parent and win.Parent.Parent and win.Parent.Parent:WaitForChild("HUD")
	local open = W.button(hud :: Instance, "📋 Quests", UDim2.fromOffset(110, 36), UDim2.new(1, -120, 0, 48), Color3.fromRGB(120, 80, 200))
	W.stroke(open, 2)
	open:SetAttribute("HudMenu", true)
	local dot = W.text(open, "", UDim2.fromOffset(24, 24), UDim2.new(0, -12, 0, -8))
	dot.BackgroundTransparency = 0
	dot.BackgroundColor3 = Color3.fromRGB(230, 60, 60)
	dot.Visible = false
	W.corner(dot, 12)

	local tab = "quests"
	local state: any = nil
	local stateAt = 0

	local function row(order: number, height: number): Frame
		local f = Instance.new("Frame")
		f.Size = UDim2.new(1, -12, 0, height)
		f.BackgroundColor3 = W.PANEL
		f.LayoutOrder = order
		f.Parent = list
		W.corner(f, 12)
		return f
	end

	local function claimButton(parent: Instance, claimed: boolean, can: boolean, action: string, n: number, y: number?)
		local b = W.button(parent, if claimed then "✔ Claimed" elseif can then "CLAIM" else "Not yet", UDim2.fromOffset(130, 34), if y then UDim2.new(1, -142, 0, y - 17) else UDim2.new(1, -142, 0.5, -17), if can and not claimed then W.GREEN else W.GREY)
		if can and not claimed then
			b.Activated:Connect(function()
				QuestsR:FireServer({ action = action, n = n })
			end)
		else
			b.AutoButtonColor = false
		end
	end

	local function updateHeader()
		if not state then
			return
		end
		local passed = os.clock() - stateAt
		if tab == "codes" then
			header.Text = "New codes come out in our videos and with every update"
		elseif tab == "quests" then
			local left = math.max(0, state.resetIn - passed)
			header.Text = `New quests in {left // 3600}h {left % 3600 // 60}m  ·  do all 3 for a {Format.cash(state.bonusCash)} bonus`
		else
			local left = math.max(0, state.season.left - passed)
			header.Text = `Tier {state.season.tier}/{S.tiers}  ·  {left // 86400}d {left % 86400 // 3600}h left`
		end
	end

	local function render()
		if not state then
			return
		end
		questTab.BackgroundColor3 = if tab == "quests" then W.BLUE else W.GREY
		seasonTab.BackgroundColor3 = if tab == "season" then W.BLUE else W.GREY
		codeTab.BackgroundColor3 = if tab == "codes" then W.BLUE else W.GREY
		updateHeader()
		W.clear(list)
		W.clear(barHolder)
		if tab == "codes" then
			local f = row(1, 120)
			W.text(f, "Type a code to get free coins and Scout Tokens", UDim2.new(1, -24, 0, 24), UDim2.fromOffset(12, 10), Color3.new(1, 1, 1))
			local box = Instance.new("TextBox")
			box.Size = UDim2.new(1, -190, 0, 48)
			box.Position = UDim2.fromOffset(14, 52)
			box.BackgroundColor3 = Color3.fromRGB(25, 28, 42)
			box.TextColor3 = Color3.new(1, 1, 1)
			box.PlaceholderText = "CODE"
			box.Text = ""
			box.Font = W.FONT
			box.TextSize = 26
			box.ClearTextOnFocus = false
			box.Parent = f
			W.corner(box, 10)
			local use = W.button(f, "Use code", UDim2.fromOffset(150, 48), UDim2.new(1, -164, 0, 52), W.GREEN)
			local function send()
				if box.Text ~= "" then
					CodeR:FireServer(string.sub(box.Text, 1, 30))
					box.Text = ""
				end
			end
			use.Activated:Connect(send)
			box.FocusLost:Connect(function(enter)
				if enter then
					send()
				end
			end)
		elseif tab == "quests" then
			local done = 0
			for i, q in state.quests do
				if q.claimed then
					done += 1
				end
				local f = row(i, 84)
				W.text(f, q.icon, UDim2.fromOffset(52, 52), UDim2.fromOffset(8, 16))
				W.text(f, q.text, UDim2.new(1, -220, 0, 26), UDim2.fromOffset(70, 8), Color3.new(1, 1, 1), Enum.TextXAlignment.Left)
				bar(f, UDim2.new(1, -290, 0, 14), UDim2.fromOffset(70, 40), q.have / q.goal, W.GREEN)
				W.text(f, `{q.have}/{q.goal}`, UDim2.fromOffset(60, 18), UDim2.new(1, -212, 0, 38), SOFT)
				W.text(f, `Reward: {Format.cash(state.questCash)} + {Config.QuestReward.xp} season XP`, UDim2.new(1, -220, 0, 18), UDim2.fromOffset(70, 60), GOLD, Enum.TextXAlignment.Left)
				claimButton(f, q.claimed, q.have >= q.goal, "quest", q.n)
			end
			bar(barHolder, UDim2.fromScale(1, 1), UDim2.new(), done / math.max(1, #state.quests), GOLD)
		else
			local se = state.season
			local top = row(0, 62)
			top.BackgroundColor3 = Color3.fromRGB(92, 72, 30)
			W.text(top, "⭐ Paid track: extra coins, 2x Cash time and +25% club coins", UDim2.new(1, -190, 0, 24), UDim2.fromOffset(12, 7), GOLD, Enum.TextXAlignment.Left)
			W.text(top, "This season only. No extra power in matches.", UDim2.new(1, -190, 0, 18), UDim2.fromOffset(12, 36), SOFT, Enum.TextXAlignment.Left)
			local ready = passProduct ~= nil and passProduct.productId ~= 0
			local buy = W.button(top, if se.paid then "✔ Active" elseif ready then `Buy  R$ {passProduct.robux}` else "Coming soon", UDim2.fromOffset(150, 36), UDim2.new(1, -162, 0.5, -18), if ready and not se.paid then W.GREEN else W.GREY)
			if ready and not se.paid then
				buy.Activated:Connect(function()
					RobuxR:FireServer({ action = "buyProduct", id = "SeasonPass" })
				end)
			else
				buy.AutoButtonColor = false
			end
			for i, t in se.tiers do
				local f = row(i, 84)
				local reached = i <= se.tier
				if not reached then
					f.BackgroundTransparency = 0.45
				end
				W.text(f, tostring(i), UDim2.fromOffset(44, 34), UDim2.fromOffset(8, 25), if reached then GOLD else SOFT)
				W.text(f, "FREE  " .. t.text, UDim2.new(1, -220, 0, 26), UDim2.fromOffset(62, 9), Color3.new(1, 1, 1), Enum.TextXAlignment.Left)
				claimButton(f, t.claimed, reached, "tier", i, 22)
				W.text(f, "PAID  " .. t.paidText, UDim2.new(1, -220, 0, 26), UDim2.fromOffset(62, 49), if se.paid then GOLD else SOFT, Enum.TextXAlignment.Left)
				if se.paid then
					claimButton(f, t.paidClaimed, reached, "paidTier", i, 62)
				else
					W.text(f, "🔒", UDim2.fromOffset(130, 26), UDim2.new(1, -142, 0, 49))
				end
			end
			local share = if se.tier >= S.tiers then 1 else (se.xp % S.xpPerTier) / S.xpPerTier
			bar(barHolder, UDim2.fromScale(1, 1), UDim2.new(), share, GOLD)
		end
	end

	local function setTab(name: string)
		tab = name
		list.CanvasPosition = Vector2.zero
		render()
	end
	questTab.Activated:Connect(function()
		setTab("quests")
	end)
	seasonTab.Activated:Connect(function()
		setTab("season")
	end)
	codeTab.Activated:Connect(function()
		setTab("codes")
	end)
	open.Activated:Connect(function()
		win.Visible = not win.Visible
		if win.Visible then
			QuestsR:FireServer({ action = "state" })
			render()
		end
	end)

	Net.event("QuestsState").OnClientEvent:Connect(function(st)
		if type(st) ~= "table" or type(st.quests) ~= "table" or type(st.season) ~= "table" then
			return
		end
		state = st
		stateAt = os.clock()
		-- red dot: how many rewards are waiting
		local waiting = 0
		for _, q in st.quests do
			if not q.claimed and q.have >= q.goal then
				waiting += 1
			end
		end
		for i, t in st.season.tiers do
			if i <= st.season.tier and not t.claimed then
				waiting += 1
			end
			if st.season.paid and i <= st.season.tier and not t.paidClaimed then
				waiting += 1
			end
		end
		dot.Visible = waiting > 0
		dot.Text = tostring(waiting)
		if win.Visible and tab ~= "codes" then -- drawing it again would wipe what you are typing
			render()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(10)
			if win.Visible then
				updateHeader()
			end
		end
	end)
	QuestsR:FireServer({ action = "state" })
end

return QuestsUI
