local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3
local function bounds(m)
	local lo, hi
	local list = m:IsA("BasePart") and { m } or {}
	for _, d in m:GetDescendants() do if d:IsA("BasePart") then table.insert(list, d) end end
	for _, p in list do
		local h = p.Size / 2; local c = p.CFrame.Position
		local a, b = c - h, c + h
		lo = lo and Vector3.new(math.min(lo.X, a.X), math.min(lo.Y, a.Y), math.min(lo.Z, a.Z)) or a
		hi = hi and Vector3.new(math.max(hi.X, b.X), math.max(hi.Y, b.Y), math.max(hi.Z, b.Z)) or b
	end
	if not lo then return "-" end
	local s = hi - lo
	return string.format("%.1fx%.1fx%.1f", s.X, s.Y, s.Z)
end
for _, area in fs.readDir("assets/toolbox") do
	for _, f in fs.readDir("assets/toolbox/" .. area) do
		local m = roblox.deserializeModel(fs.readFile("assets/toolbox/" .. area .. "/" .. f))[1]
		print(area .. "/" .. f, m.ClassName, bounds(m), "children=" .. #m:GetChildren())
		local kids = m:GetChildren()
		if #kids > 1 and #kids <= 30 and (f:find("Pack") or f:find("Gym") or f:find("Equipment") or f:find("Cars") or f:find("Bushes") or f:find("Money") or f:find("Turnstile")) then
			for i, k in kids do print("    ", i, k.Name, k.ClassName, bounds(k)) end
		end
	end
end
