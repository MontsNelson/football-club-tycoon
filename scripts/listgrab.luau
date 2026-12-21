local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local process = require("@lune/process")
local game = roblox.deserializePlace(fs.readFile(process.args[1]))
local ws = game:GetService("Workspace")
for i, c in ws:GetChildren() do
	if c.ClassName ~= "Camera" and c.ClassName ~= "Terrain" and c.Name ~= "Baseplate" then
		local parts, scripts, meshes = 0, 0, 0
		for _, d in c:GetDescendants() do
			if d:IsA("BasePart") then parts += 1 end
			if d:IsA("LuaSourceContainer") then scripts += 1 end
			if d.ClassName == "MeshPart" or d.ClassName == "SpecialMesh" then meshes += 1 end
		end
		local size = ""
		if c:IsA("Model") then
			local ok, cf, s = pcall(function() return c:GetBoundingBox() end)
			if ok and s then size = string.format("%.0fx%.0fx%.0f", s.X, s.Y, s.Z) end
		elseif c:IsA("BasePart") then size = string.format("%.0fx%.0fx%.0f", c.Size.X, c.Size.Y, c.Size.Z) end
		print(string.format("%d\t%s\t%s\tparts=%d meshes=%d scripts=%d\t%s", i, c.Name, c.ClassName, parts, meshes, scripts, size))
	end
end
