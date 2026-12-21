-- Builds build/Showroom.rbxlx: every model in assets/toolbox laid out in rows (one row per area) with a name sign over each.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame, Color3, UDim2 = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3, roblox.UDim2
local game = Instance.new("DataModel")
local ws = game:GetService("Workspace")
local floor = Instance.new("Part")
floor.Name = "Floor"; floor.Anchored = true; floor.Size = Vector3.new(2048, 1, 1700); floor.CFrame = CFrame.new(900, -0.5, 750)
floor.Color = Color3.fromRGB(90, 160, 80); floor.Parent = ws
local function bounds(m)
	local lo, hi
	local list = m:IsA("BasePart") and { m } or {}
	for _, d in m:GetDescendants() do if d:IsA("BasePart") then table.insert(list, d) end end
	for _, p in list do
		local h = p.Size / 2
		local c = p.CFrame.Position
		local a, b = c - h, c + h
		lo = lo and Vector3.new(math.min(lo.X, a.X), math.min(lo.Y, a.Y), math.min(lo.Z, a.Z)) or a
		hi = hi and Vector3.new(math.max(hi.X, b.X), math.max(hi.Y, b.Y), math.max(hi.Z, b.Z)) or b
	end
	return lo, hi, list
end
local function label(text, pos)
	local p = Instance.new("Part")
	p.Anchored = true; p.Transparency = 1; p.CanCollide = false; p.Size = Vector3.new(1, 1, 1); p.CFrame = CFrame.new(pos); p.Name = "Label"
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 220, 0, 40); bb.AlwaysOnTop = true; bb.MaxDistance = 250; bb.Parent = p
	local t = Instance.new("TextLabel")
	t.Size = UDim2.new(1, 0, 1, 0); t.BackgroundColor3 = Color3.fromRGB(20, 20, 30); t.BackgroundTransparency = 0.2
	t.TextColor3 = Color3.new(1, 1, 1); t.TextScaled = true; t.Text = text; t.Parent = bb
	return p
end
local z = 0
local areas = fs.readDir("assets/toolbox"); table.sort(areas)
for _, area in areas do
	local x, depth = 0, 10
	local files = fs.readDir("assets/toolbox/" .. area); table.sort(files)
	local row = Instance.new("Folder"); row.Name = area; row.Parent = ws
	for _, f in files do
		local m = roblox.deserializeModel(fs.readFile("assets/toolbox/" .. area .. "/" .. f))[1]
		local lo, hi, parts = bounds(m)
		if lo then
			local size = hi - lo
			local shift = Vector3.new(x - lo.X, -lo.Y, z - lo.Z)
			for _, p in parts do p.CFrame = p.CFrame + shift; p.Anchored = true end
			m.Parent = row
			local name = f:gsub("%.rbxm$", "")
			label(area .. " / " .. name, Vector3.new(x + size.X / 2, size.Y + 4, z + size.Z / 2)).Parent = row
			x += math.max(size.X, 6) + 12
			depth = math.max(depth, size.Z)
		end
	end
	label("== " .. string.upper(area) .. " ==", Vector3.new(-15, 6, z)).Parent = row
	z += math.min(depth, 200) + 25
end
local sp = Instance.new("SpawnLocation"); sp.Anchored = true; sp.Size = Vector3.new(8, 1, 8); sp.CFrame = CFrame.new(-30, 0.5, -20); sp.Parent = ws
fs.writeFile("build/Showroom.rbxlx", roblox.serializePlace(game))
print("rows", #areas, "depth", z)
