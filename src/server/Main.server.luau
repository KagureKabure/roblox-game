local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Services = script.Parent.Services
local InternService = require(Services.InternService)
local ParkService = require(Services.ParkService)
local SaveService = require(Services.SaveService)
local ShiftService = require(Services.ShiftService)
local ShopService = require(Services.ShopService)

-- The characters you see in the editor are stand-ins. The real ones blink.
local preview = Workspace:FindFirstChild("PreviewOnly")
if preview then
	preview:Destroy()
end

local park = ParkService.build()
SaveService.start()
InternService.start()
ShiftService.start()
ShopService.start(park)

local function onPlayer(player)
	if SaveService.load(player) then
		ShiftService.playerAdded(player)
	end
end
Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end
