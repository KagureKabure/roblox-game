-- Makes the place file, with the park already standing in it: lune run tools/build
-- Needs `rojo` on the PATH. Open build/GetAJobSimulator.rbxlx in Studio.
--
-- The game can build the park by itself when it starts, but then the editor looks empty
-- until you press Play. So this runs the same code here and saves what it made.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Runtime = require("../tests/fake/Runtime")

local OUT = "build/GetAJobSimulator.rbxlx"
-- Who to show in the editor. They're drawn by each player's own computer in the real
-- game, so the server clears these away when it starts.
local RESIDENTS = { "Binny", "Boss Bun", "Mailbox", "Cannon", "Pudding", "Lamppost", "Lonely duck" }

local copied = 0
local function copy(fake, parent)
	local real = roblox.Instance.new(fake.ClassName)
	real.Name = fake.Name
	for key, value in fake._set do
		if not Runtime.isFake(value) then
			real[key] = value
		end
	end
	for key, value in fake._attributes do
		real:SetAttribute(key, value)
	end
	for _, child in fake:GetChildren() do
		copy(child, real)
	end
	real.Parent = parent
	copied += 1
	return real
end

if not fs.isDir("build") then
	fs.writeDir("build")
end
local rojo = process.exec("rojo", { "build", "-o", OUT })
assert(rojo.ok, rojo.stderr)
local place = roblox.deserializePlace(fs.readFile(OUT))
local workspace = place:GetService("Workspace")

Runtime.loadProject()
Runtime.startServer()
Runtime.addPlayer("Builder", 1)
Runtime.startClient()
Runtime.play(0.2)
assert(#Runtime.errors == 0, "the game has a script error, see above")

local world = Runtime.service("Workspace")
copy(world.Park, workspace)
local preview = roblox.Instance.new("Folder")
preview.Name = "PreviewOnly"
preview.Parent = workspace
local shown = {}
for _, puppet in world.Puppets:GetChildren() do
	if table.find(RESIDENTS, puppet.Name) then
		copy(puppet, preview)
		shown[puppet.Name] = true
	end
end
for _, name in RESIDENTS do
	assert(shown[name], `{name} isn't in the park`)
end

-- Where the editor looks from when you open the file.
local camera = roblox.Instance.new("Camera")
camera.CFrame = roblox.CFrame.lookAt(roblox.Vector3.new(0, 34, 78), roblox.Vector3.new(0, 2, 0))
camera.Parent = workspace
workspace.CurrentCamera = camera

fs.writeFile(OUT, roblox.serializePlace(place, true))
print(`{OUT}: the scripts, and {copied} pieces of park`)
