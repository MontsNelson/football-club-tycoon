--!strict
-- Tiny helpers for building low-poly cartoon geometry from code.

local Build = {}

export type PartProps = {
	shape: Enum.PartType?,
	material: Enum.Material?,
	transparency: number?,
	collide: boolean?,
	name: string?,
	class: string?, -- "Part" (default) or "WedgePart"
	touch: boolean?,
}

function Build.part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, props: PartProps?): BasePart
	local p = props or {}
	local part: BasePart
	if p.class == "WedgePart" then
		part = Instance.new("WedgePart")
	else
		local pp = Instance.new("Part")
		if p.shape then
			pp.Shape = p.shape
		end
		part = pp
	end
	part.Anchored = true
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = p.material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Transparency = p.transparency or 0
	part.CanCollide = if p.collide == nil then true else p.collide
	part.CanTouch = p.touch or false
	part.CastShadow = size.Magnitude > 4
	if p.name then
		part.Name = p.name
	end
	part.Parent = parent
	return part
end

function Build.model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- Floating text above a part.
function Build.billboard(adornee: BasePart, text: string, height: number, color: Color3?, size: number?): TextLabel
	local bb = Instance.new("BillboardGui")
	bb.Name = "Label"
	bb.Size = UDim2.fromOffset(240, 60)
	bb.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 140
	bb.LightInfluence = 0
	bb.Adornee = adornee
	local tl = Instance.new("TextLabel")
	tl.BackgroundTransparency = 1
	tl.Size = UDim2.fromScale(1, 1)
	tl.Font = Enum.Font.FredokaOne
	tl.Text = text
	tl.TextScaled = true
	tl.TextColor3 = color or Color3.new(1, 1, 1)
	tl.TextStrokeTransparency = 0.2
	tl.Parent = bb
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = size or 30
	c.Parent = tl
	bb.Parent = adornee
	return tl
end

-- Text painted on a face of a part (signs, scoreboards).
function Build.sign(part: BasePart, face: Enum.NormalId, text: string, textColor: Color3?): TextLabel
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 25
	sg.LightInfluence = 0
	local tl = Instance.new("TextLabel")
	tl.BackgroundTransparency = 1
	tl.Size = UDim2.fromScale(1, 1)
	tl.Font = Enum.Font.FredokaOne
	tl.TextScaled = true
	tl.Text = text
	tl.TextColor3 = textColor or Color3.new(1, 1, 1)
	tl.Parent = sg
	sg.Parent = part
	return tl
end

function Build.light(part: BasePart, color: Color3, range: number, brightness: number, spot: boolean?)
	local l: Light
	if spot then
		local s = Instance.new("SpotLight")
		s.Face = Enum.NormalId.Bottom
		s.Angle = 70
		l = s
	else
		l = Instance.new("PointLight")
	end
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = part
end

Build.Colors = {
	Grass = Color3.fromRGB(96, 190, 82),
	GrassDark = Color3.fromRGB(80, 168, 70),
	Dirt = Color3.fromRGB(150, 105, 70),
	Wood = Color3.fromRGB(160, 110, 65),
	White = Color3.fromRGB(245, 245, 245),
	Concrete = Color3.fromRGB(190, 190, 200),
	Dark = Color3.fromRGB(45, 48, 60),
	Path = Color3.fromRGB(215, 205, 185),
	Orange = Color3.fromRGB(255, 140, 40),
	Red = Color3.fromRGB(230, 70, 70),
	Yellow = Color3.fromRGB(255, 210, 60),
	Blue = Color3.fromRGB(60, 140, 240),
	Glass = Color3.fromRGB(170, 220, 255),
}

return Build
