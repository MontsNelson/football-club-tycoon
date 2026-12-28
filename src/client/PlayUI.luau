--!strict
-- Play window: matches vs CPU (1v1/2v2/3v3), Quick Match queue vs players, and challenging
-- a player on the server, or teaming up with a mate. Also shows incoming challenges and team-ups.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local W = require(script.Parent.Widgets)
local Effects = require(script.Parent.Effects)
local Sky = require(script.Parent.Sky)
local Device = require(script.Parent.Device)

local player = Players.LocalPlayer
local LobbyR = Net.event("Lobby")

local PlayUI = {}

local lobby: any = {}
local challengeSize = 1
local difficulty = "Easy"

local function fmt(sec: number): string
	sec = math.max(0, math.floor(sec))
	return string.format("%d:%02d", sec // 60, sec % 60)
end

function PlayUI.init()
	local gui, win = W.window("Play", "⚽ PLAY A MATCH", 560, if Device.isPhone() then 420 else 600, if Device.isPhone() then 370 else nil)

	-- VS CPU: pick a level (harder pays more), then a size
	W.text(win, "VS CPU CLUB — your best footballers are your teammates", UDim2.new(1, -24, 0, 22), UDim2.fromOffset(12, 56), Color3.fromRGB(200, 205, 225))
	local LEVELS = {
		{ id = "Easy", label = "🟢 Easy", color = Color3.fromRGB(60, 170, 80) },
		{ id = "Medium", label = "🟡 Medium", color = Color3.fromRGB(215, 160, 30) },
		{ id = "Hard", label = "🔴 Hard", color = Color3.fromRGB(200, 60, 60) },
	}
	local levelButtons = {}
	local rewardText = W.text(win, "", UDim2.new(1, -24, 0, 20), UDim2.fromOffset(12, 122), Color3.fromRGB(255, 220, 90))
	local function pickLevel(id: string)
		difficulty = id
		for lid, b in levelButtons do
			b.BackgroundTransparency = if lid == id then 0 else 0.65
		end
		local d = Config.Match.Difficulty[id]
		rewardText.Text = `Win reward: x{d.cashMult} cash and {d.winTokens} 🎟️ Scout Tokens`
	end
	for i, lv in LEVELS do
		local b = W.button(win, lv.label, UDim2.fromOffset(160, 34), UDim2.fromOffset(20 + (i - 1) * 176, 84), lv.color)
		levelButtons[lv.id] = b
		b.Activated:Connect(function()
			pickLevel(lv.id)
		end)
	end
	pickLevel(difficulty)
	for i, size in Config.TeamSizes do
		local b = W.button(win, `{size}v{size}`, UDim2.fromOffset(120, 40), UDim2.fromOffset(20 + (i - 1) * 130, 148), W.BLUE)
		b.Activated:Connect(function()
			LobbyR:FireServer({ action = "cpu", size = size, difficulty = difficulty })
			win.Visible = false
		end)
	end

	-- QUICK MATCH
	W.text(win, "QUICK MATCH VS PLAYERS — CPU fills empty spots", UDim2.new(1, -24, 0, 22), UDim2.fromOffset(12, 200), Color3.fromRGB(200, 205, 225))
	for i, size in Config.TeamSizes do
		local b = W.button(win, `{size}v{size}`, UDim2.fromOffset(120, 40), UDim2.fromOffset(20 + (i - 1) * 130, 226), W.GREEN)
		b.Activated:Connect(function()
			LobbyR:FireServer({ action = "quick", size = size })
		end)
	end
	local status = W.text(win, "", UDim2.new(1, -150, 0, 26), UDim2.fromOffset(20, 274), Color3.fromRGB(255, 220, 90), Enum.TextXAlignment.Left)
	local cancel = W.button(win, "Cancel", UDim2.fromOffset(110, 30), UDim2.new(1, -130, 0, 272), W.RED)
	cancel.Visible = false
	cancel.Activated:Connect(function()
		LobbyR:FireServer({ action = "cancel" })
	end)

	-- CHALLENGE
	W.text(win, "TEAM UP OR CHALLENGE", UDim2.new(0.6, 0, 0, 22), UDim2.fromOffset(12, 314), Color3.fromRGB(200, 205, 225), Enum.TextXAlignment.Left)
	local sizeB = W.button(win, "Mode: 1v1", UDim2.fromOffset(130, 28), UDim2.new(1, -150, 0, 311), Color3.fromRGB(130, 80, 200))
	local plist = Instance.new("ScrollingFrame")
	plist.Size = UDim2.new(1, -24, 1, -452)
	plist.Position = UDim2.fromOffset(12, 382)
	plist.BackgroundTransparency = 1
	plist.ScrollBarThickness = 8
	plist.Parent = win
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.Parent = plist

	-- your mate, or how to get one
	local mateText = W.text(win, "", UDim2.new(1, -190, 0, 24), UDim2.fromOffset(20, 349), Color3.fromRGB(150, 230, 255), Enum.TextXAlignment.Left)
	local mateB = W.button(win, "", UDim2.fromOffset(140, 28), UDim2.new(1, -160, 0, 347), W.GREEN)
	local function hasMate(): Player?
		local id = player:GetAttribute("Mate")
		return if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
	end
	mateB.Activated:Connect(function()
		if hasMate() then
			LobbyR:FireServer({ action = "leaveTeam" })
			return
		end
		local ok, can = pcall(function()
			return SocialService:CanSendGameInviteAsync(player)
		end)
		if ok and can then
			SocialService:PromptGameInvite(player)
		else
			mateText.Text = "Roblox can't send invites from here right now."
		end
	end)

	local function renderPlayers()
		W.clear(plist)
		local mate = hasMate()
		mateText.Text = if mate
			then `👫 Your mate: {mate.DisplayName}. Pick 2v2 or bigger!`
			else `👫 Play with a friend: up to {Config.FriendCash[#Config.FriendCash]}x club coins`
		mateB.Text = if mate then "Leave team" else "Invite friends"
		mateB.BackgroundColor3 = if mate then W.RED else W.GREEN
		local n = 0
		for _, p in Players:GetPlayers() do
			if p ~= player then
				n += 1
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, -12, 0, 36)
				row.BackgroundColor3 = W.PANEL
				row.Parent = plist
				W.corner(row, 8)
				local club = p:GetAttribute("ClubName")
				local busy = p:GetAttribute("InMatch") == true
				W.text(row, `{p.DisplayName}  ·  {if type(club) == "string" then club else ""}`, UDim2.new(1, -270, 1, -8), UDim2.fromOffset(10, 4), Color3.new(1, 1, 1), Enum.TextXAlignment.Left)
				if p == mate then
					W.text(row, "👫 Your mate", UDim2.fromOffset(110, 28), UDim2.new(1, -244, 0, 4), Color3.fromRGB(150, 230, 255))
				else
					local free = not busy and mate == nil and p:GetAttribute("Mate") == nil
					local tb = W.button(row, "Team up", UDim2.fromOffset(110, 28), UDim2.new(1, -244, 0, 4), if free then W.GREEN else W.GREY)
					tb.AutoButtonColor = free
					if free then
						tb.Activated:Connect(function()
							LobbyR:FireServer({ action = "team", userId = p.UserId })
						end)
					end
				end
				local b = W.button(row, if busy then "In a match" else "Challenge", UDim2.fromOffset(120, 28), UDim2.new(1, -126, 0, 4), if busy then W.GREY else Color3.fromRGB(200, 120, 40))
				if not busy then
					b.Activated:Connect(function()
						LobbyR:FireServer({ action = "challenge", userId = p.UserId, size = challengeSize })
					end)
				end
			end
		end
		if n == 0 then
			W.text(plist, "No other players on this server yet.", UDim2.new(1, -12, 0, 30), UDim2.new(), Color3.fromRGB(170, 175, 195))
		end
		plist.CanvasSize = UDim2.fromOffset(0, layout.AbsoluteContentSize.Y + 6)
	end
	sizeB.Activated:Connect(function()
		challengeSize = challengeSize % #Config.TeamSizes + 1
		sizeB.Text = `Mode: {challengeSize}v{challengeSize}`
	end)
	player:GetAttributeChangedSignal("Mate"):Connect(function()
		if win.Visible then
			renderPlayers()
		end
	end)
	Players.PlayerAdded:Connect(function()
		if win.Visible then
			renderPlayers()
		end
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(function()
			if win.Visible then
				renderPlayers()
			end
		end)
	end)

	-- MATCH OPTIONS: only change what this player sees and does. Each button goes to the next choice.
	local function option(i: number, choices: { { id: string, label: string } }, pick: (id: string) -> ())
		local at = 1
		local b = W.button(win, choices[1].label, UDim2.fromOffset(168, 38), UDim2.new(0, 18 + (i - 1) * 178, 1, -50), Color3.fromRGB(75, 85, 130))
		b.Activated:Connect(function()
			at = at % #choices + 1
			b.Text = choices[at].label
			pick(choices[at].id)
		end)
	end
	option(1, { { id = "Day", label = "☀️ Day" }, { id = "Night", label = "🌙 Night" } }, function(id)
		Sky.time = id
	end)
	option(2, { { id = "Clear", label = "🌤️ No weather" }, { id = "Rain", label = "🌧️ Rain" }, { id = "Snow", label = "❄️ Snow" } }, function(id)
		Sky.weather = id
	end)
	option(3, { { id = "KneeSlide", label = "🎉 Knee slide" }, { id = "Airplane", label = "🎉 Airplane" }, { id = "None", label = "🎉 No party" } }, function(id)
		Effects.celebration = id
	end)

	-- Phones: two tabs instead of one tall window.
	if Device.isPhone() then
		local pages = {}
		for i, name in { "⚽ Match", "👫 Friends" } do
			local page = Instance.new("Frame")
			page.BackgroundTransparency = 1
			page.Size = if i == 1 then UDim2.fromScale(1, 1) else UDim2.new(1, 0, 1, 311)
			page.Position = if i == 1 then UDim2.new() else UDim2.fromOffset(0, -251)
			page.Visible = i == 1
			pages[i] = page
		end
		for _, c in win:GetChildren() do
			if c:IsA("GuiObject") then
				local y = c.Position.Y
				if y.Scale == 1 or (y.Offset >= 56 and y.Offset < 311) then
					c.Parent = pages[1]
				elseif y.Offset >= 311 then
					c.Parent = pages[2]
				elseif c:IsA("TextLabel") then
					c.Visible = false -- the tabs replace the title
				end
			end
		end
		local tabs = {}
		for i, name in { "⚽ Match", "👫 Friends" } do
			pages[i].Parent = win
			local b = W.button(win, name, UDim2.fromOffset(180, 40), UDim2.fromOffset(14 + (i - 1) * 190, 8), if i == 1 then W.BLUE else W.GREY)
			tabs[i] = b
			b.Activated:Connect(function()
				for k, p in pages do
					p.Visible = k == i
					tabs[k].BackgroundColor3 = if k == i then W.BLUE else W.GREY
				end
			end)
		end
	end

	-- HUD: play button + queue status next to it
	local open = W.hudButton("⚽ Play", -1, Color3.fromRGB(230, 70, 70))
	open.Name = "PlayButton"
	open.Activated:Connect(function()
		win.Visible = not win.Visible
		if win.Visible then
			renderPlayers()
		end
	end)
	local hud = player.PlayerGui:WaitForChild("HUD")
	local hudStatus = W.text(hud, "", UDim2.fromOffset(230, 30), UDim2.new(0, 112, 0.45, -41), Color3.fromRGB(255, 220, 90), Enum.TextXAlignment.Left)
	hudStatus.Name = "QueueStatus"
	W.stroke(hudStatus, 1)
	hudStatus.BackgroundColor3 = Color3.fromRGB(30, 32, 48)
	hudStatus.BackgroundTransparency = 0.25
	W.corner(hudStatus, 8)
	hudStatus.Visible = false

	-- incoming challenge popup
	local inviteF = Instance.new("Frame")
	inviteF.AnchorPoint = Vector2.new(0.5, 0)
	inviteF.Position = UDim2.new(0.5, 0, 0, 130)
	inviteF.Size = UDim2.fromOffset(380, 120)
	inviteF.BackgroundColor3 = Color3.fromRGB(32, 36, 54)
	inviteF.Visible = false
	inviteF.Parent = gui
	W.corner(inviteF, 14)
	W.stroke(inviteF, 3, Color3.fromRGB(200, 120, 40))
	local inviteText = W.text(inviteF, "", UDim2.new(1, -20, 0, 52), UDim2.fromOffset(10, 8))
	local acceptB = W.button(inviteF, "Accept", UDim2.fromOffset(160, 40), UDim2.fromOffset(20, 68), W.GREEN)
	local declineB = W.button(inviteF, "Decline", UDim2.fromOffset(160, 40), UDim2.new(1, -180, 0, 68), W.RED)
	local inviteFrom: number? = nil
	local inviteExpires = 0
	acceptB.Activated:Connect(function()
		inviteF.Visible = false
		LobbyR:FireServer({ action = "respond", accept = true })
	end)
	declineB.Activated:Connect(function()
		inviteF.Visible = false
		LobbyR:FireServer({ action = "respond", accept = false })
	end)

	Net.event("LobbyState").OnClientEvent:Connect(function(msg)
		if type(msg) ~= "table" then
			return
		end
		if type(msg.invite) == "table" then
			local inv = msg.invite
			inviteFrom = inv.fromId
			inviteExpires = inv.expires or 0
			local club = if type(inv.club) == "string" and inv.club ~= "" then ` ({inv.club})` else ""
			inviteText.Text = if inv.team
				then `👫 {inv.fromName}{club} wants to team up with you!`
				else `⚔️ {inv.fromName}{club} challenges you to a {inv.size}v{inv.size}!`
			inviteF.Visible = true
			return
		end
		if msg.inviteCancelled then
			inviteF.Visible = false
			inviteFrom = nil
			return
		end
		lobby = msg
	end)

	-- live status text
	task.spawn(function()
		while true do
			task.wait(0.25)
			local t = workspace:GetServerTimeNow()
			local text = ""
			if lobby.queued == "quick" then
				local left = (lobby.fillAt or t) - t
				text = if left > 0 then `🔎 Finding {lobby.size}v{lobby.size} players... {fmt(t - (lobby.since or t))}` else `🔎 {lobby.size}v{lobby.size}: starting with CPU help soon...`
			elseif lobby.queued == "arena" then
				text = `⏳ Waiting for the arena (#{lobby.position or 1})`
			end
			if player:GetAttribute("InMatch") then
				text = ""
			end
			status.Text = text
			cancel.Visible = text ~= ""
			hudStatus.Text = text
			hudStatus.Visible = text ~= ""
			if inviteF.Visible then
				local left = inviteExpires - t
				if left <= 0 or player:GetAttribute("InMatch") then
					inviteF.Visible = false
				else
					declineB.Text = `Decline ({math.ceil(left)})`
				end
			end
		end
	end)
	local _ = inviteFrom
end

return PlayUI
