--!strict
-- What kind of screen the player has. Phones get their own layout.

local UserInputService = game:GetService("UserInputService")

local Device = {}

-- Touch screen with no keyboard: phones and tablets.
function Device.isTouch(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

-- Touch screen whose short side is small: a phone, in landscape or portrait.
function Device.isPhone(): boolean
	local cam = workspace.CurrentCamera
	if not cam or not Device.isTouch() then
		return false
	end
	local v = cam.ViewportSize
	return v.X > 1 and math.min(v.X, v.Y) <= 500
end

-- Runs fn once, as soon as the screen is known to be a phone (the size can arrive late on join).
function Device.onPhone(fn: () -> ())
	if Device.isPhone() then
		fn()
		return
	end
	if not Device.isTouch() then
		return
	end
	local conn: RBXScriptConnection
	conn = workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		if Device.isPhone() then
			conn:Disconnect()
			fn()
		end
	end)
end

return Device
