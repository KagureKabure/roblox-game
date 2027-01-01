-- The handful of remotes the game uses. The server makes them, the client waits for them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NAMES = {
	"ToClient", -- server -> client: (name, payload)
	"Ready", -- client has loaded
	"StartShift", -- jobId
	"JobAction", -- kind, arg. What the player did; the server decides what it's worth.
	"Landed", -- x, z after the cannon
	"Hire", -- press HIRE on the résumé
}

local Net = {}

if RunService:IsServer() then
	local folder = Instance.new("Folder")
	folder.Name = "Remotes"
	for _, name in NAMES do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		Net[name] = remote
	end
	folder.Parent = ReplicatedStorage
else
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	for _, name in NAMES do
		Net[name] = folder:WaitForChild(name)
	end
end

return Net
