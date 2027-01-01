-- Holds your character still, or carries it along, during the intro and the cannon.
-- It moves the real character, so everyone else sees you fly past too.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local State = require(script.Parent.State)

local Body = {}

local held: CFrame? = nil
local lastHeld: CFrame? = nil

RunService.PreSimulation:Connect(function(dt)
	local root = held and State.root()
	if not root then
		return
	end
	-- Give physics the speed as well as the place, so it looks smooth to other players.
	local velocity = if lastHeld
		then (held.Position - lastHeld.Position) / math.max(dt, 1 / 240)
		else Vector3.zero
	lastHeld = held
	root.CFrame = held
	root.AssemblyLinearVelocity = if velocity.Magnitude > 200 then Vector3.zero else velocity
	root.AssemblyAngularVelocity = Vector3.zero
end)

function Body.hold(cf: CFrame)
	held = cf
	local humanoid = State.humanoid()
	if humanoid and not humanoid.PlatformStand then
		humanoid.PlatformStand = true
	end
end

function Body.release(velocity: Vector3?)
	held, lastHeld = nil, nil
	local humanoid, root = State.humanoid(), State.root()
	if humanoid and root then
		humanoid.PlatformStand = false
		-- Back on your feet, whichever way up you landed. +X is forwards out of the cannon.
		local forwards = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		if forwards.Magnitude < 0.2 then
			forwards = Vector3.xAxis
		end
		root.CFrame = CFrame.lookAt(root.Position, root.Position + forwards)
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		root.AssemblyLinearVelocity = velocity or Vector3.zero
	end
end

-- Roblox's own camera script sometimes takes the camera back as you spawn.
local hasCamera = false
RunService.RenderStepped:Connect(function()
	if hasCamera and Workspace.CurrentCamera.CameraType ~= Enum.CameraType.Scriptable then
		Workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
	end
end)

-- Take the camera for a scene, and give it back.
function Body.takeCamera()
	State.cutscene = true
	hasCamera = true
	Workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
end
function Body.returnCamera()
	State.cutscene = false
	hasCamera = false
	Workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	Workspace.CurrentCamera.FieldOfView = 70
end

return Body
