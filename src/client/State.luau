-- What the client knows right now. Filled in by Main as messages arrive.
local Players = game:GetService("Players")

local State = {
	data = nil, -- the save file, as the server last sent it
	jobId = nil, -- the shift being worked, or nil
	cutscene = false, -- something else has the camera
	reporting = false, -- a shift just ended and its result card is on the way
	player = Players.LocalPlayer,
}

function State.root(): BasePart?
	local character = State.player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

function State.humanoid(): Humanoid?
	local character = State.player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

return State
