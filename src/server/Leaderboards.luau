--!strict
-- Physical leaderboards in the hub: top 10 by Trophies and by total money earned, across all
-- servers (OrderedDataStore). If the store is unavailable (e.g. Studio without API access),
-- the boards show the players on this server instead.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Build = require(script.Parent.Build)
local Data = require(script.Parent.Data)

local Leaderboards = {}

type Board = {
	title: string,
	key: string, -- field in player data
	store: OrderedDataStore?,
	fmt: (number) -> string,
	displays: { { rows: { TextLabel }, status: TextLabel } }, -- the same board stands in several places
}

local REFRESH = 60 -- seconds between reads
local WRITE_EVERY = 120 -- seconds between writes per player
local boards: { Board } = {}
local nameCache: { [number]: string } = {}

local function nameOf(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local p = Players:GetPlayerByUserId(userId)
	if p then
		nameCache[userId] = p.Name
		return p.Name
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local n = if ok and type(name) == "string" then name else "Player"
	nameCache[userId] = n
	return n
end

local function buildBoard(cf: CFrame, title: string, color: Color3): ({ TextLabel }, TextLabel)
	local root = workspace:FindFirstChild("World") or workspace
	local m = Build.model(root, "Leaderboard")
	-- posts
	for _, sx in { -1, 1 } do
		Build.part(m, Vector3.new(1.5, 30, 1.5), cf * CFrame.new(sx * 13, 15, 0.8), Build.Colors.Dark, { material = Enum.Material.Metal })
	end
	local panel = Build.part(m, Vector3.new(26, 28, 1), cf * CFrame.new(0, 17, 0), Color3.fromRGB(25, 28, 42))
	local trim = Build.part(m, Vector3.new(27, 4, 1.4), cf * CFrame.new(0, 31.5, 0), color, { material = Enum.Material.Neon })
	trim.CastShadow = false
	Build.sign(trim, Enum.NormalId.Front, title, Color3.new(1, 1, 1))

	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 25
	sg.LightInfluence = 0
	sg.Parent = panel
	local list = Instance.new("Frame")
	list.BackgroundTransparency = 1
	list.Position = UDim2.fromOffset(20, 20)
	list.Size = UDim2.new(1, -40, 1, -70)
	list.Parent = sg
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.Parent = list
	local rows = {}
	for i = 1, 10 do
		local t = Instance.new("TextLabel")
		t.Size = UDim2.new(1, 0, 0.1, -6)
		t.BackgroundColor3 = if i % 2 == 0 then Color3.fromRGB(38, 42, 62) else Color3.fromRGB(48, 52, 76)
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.TextColor3 = if i == 1 then Color3.fromRGB(255, 215, 60) elseif i == 2 then Color3.fromRGB(220, 225, 235) elseif i == 3 then Color3.fromRGB(230, 150, 80) else Color3.new(1, 1, 1)
		t.Text = `  {i}.  ---`
		t.Parent = list
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 8)
		c.Parent = t
		table.insert(rows, t)
	end
	local status = Instance.new("TextLabel")
	status.BackgroundTransparency = 1
	status.Position = UDim2.new(0, 20, 1, -44)
	status.Size = UDim2.new(1, -40, 0, 30)
	status.Font = Enum.Font.FredokaOne
	status.TextScaled = true
	status.TextColor3 = Color3.fromRGB(160, 165, 190)
	status.Text = "Loading..."
	status.Parent = sg
	return rows, status
end

local function show(b: Board, entries: { { userId: number, value: number } }, global: boolean)
	for _, disp in b.displays do
		for i, row in disp.rows do
			local e = entries[i]
			if e then
				row.Text = `  {i}.  {nameOf(e.userId)}   ·   {b.fmt(e.value)}`
			else
				row.Text = `  {i}.  ---`
			end
		end
		disp.status.Text = if global then "All servers · updates every minute" else "Players on this server"
	end
end

local function localEntries(b: Board): { { userId: number, value: number } }
	local out = {}
	for _, p in Players:GetPlayers() do
		local d = Data.get(p) :: any
		if d then
			table.insert(out, { userId = p.UserId, value = math.floor(tonumber(d[b.key]) or 0) })
		end
	end
	table.sort(out, function(a, c)
		return a.value > c.value
	end)
	return out
end

local function refresh(b: Board)
	local store = b.store
	if store then
		local ok, pages = pcall(function()
			return store:GetSortedAsync(false, 10)
		end)
		if ok and pages then
			local out = {}
			for _, item in (pages :: DataStorePages):GetCurrentPage() do
				local uid = tonumber(item.key)
				if uid then
					table.insert(out, { userId = uid, value = item.value })
				end
			end
			show(b, out, true)
			return
		end
	end
	show(b, localEntries(b), false)
end

local lastWrite: { [Player]: number } = {}

local function write(player: Player)
	local d = Data.get(player) :: any
	if not d then
		return
	end
	lastWrite[player] = os.clock()
	for _, b in boards do
		local store = b.store
		if store then
			local v = math.floor(math.clamp(tonumber(d[b.key]) or 0, 0, 2 ^ 53))
			pcall(function()
				store:SetAsync(tostring(player.UserId), v)
			end)
		end
	end
end

function Leaderboards.init()
	-- a pair of boards on 4 sides of the central stadium, facing out toward the plots
	local defs = {
		{ title = "🏆 MOST TROPHIES", key = "Trophies", store = "FP_LB_Trophies_v1", color = Color3.fromRGB(230, 170, 30), fmt = function(n: number)
			return `{n} 🏆`
		end, offset = -1 },
		{ title = "💰 RICHEST CLUBS", key = "TotalEarned", store = "FP_LB_Earned_v1", color = Color3.fromRGB(50, 180, 90), fmt = function(n: number)
			return Format.cash(n)
		end, offset = 1 },
	}
	for _, def in defs do
		local displays = {}
		for side = 0, 3 do
			local a = math.rad(22.5 + side * 90) + def.offset * math.rad(7)
			local pos = Vector3.new(math.sin(a), 0, math.cos(a)) * 140
			-- face outward: the front of the board looks away from the stadium
			local cf = CFrame.lookAt(pos, pos * 2)
			local rows, status = buildBoard(cf, def.title, def.color)
			table.insert(displays, { rows = rows, status = status })
		end
		local ok, store = pcall(function()
			return DataStoreService:GetOrderedDataStore(def.store)
		end)
		table.insert(boards, {
			title = def.title,
			key = def.key,
			store = if ok then store else nil,
			fmt = def.fmt,
			displays = displays,
		})
	end

	-- a player joining shows up quickly on the "this server" fallback
	local lastQuick = 0
	Data.Loaded:Connect(function()
		if os.clock() - lastQuick > 15 then
			lastQuick = os.clock()
			task.delay(3, function()
				for _, b in boards do
					refresh(b)
				end
			end)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		write(p)
		lastWrite[p] = nil
	end)
	task.spawn(function()
		while true do
			for _, p in Players:GetPlayers() do
				if os.clock() - (lastWrite[p] or 0) > WRITE_EVERY and Data.isLoaded(p) then
					write(p)
				end
			end
			for _, b in boards do
				refresh(b)
			end
			task.wait(REFRESH)
		end
	end)
	local _ = Config
end

return Leaderboards
