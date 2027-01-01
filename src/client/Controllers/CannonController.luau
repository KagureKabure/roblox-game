-- Getting fired. A wind-up, a pause, a flight you can steer and a silly landing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CannonRules = require(ReplicatedStorage.Shared.Rules.CannonRules)
local Motion = require(ReplicatedStorage.Shared.Motion)
local Net = require(ReplicatedStorage.Shared.Net)
local Palette = require(ReplicatedStorage.Shared.Config.Palette)
local ParkMap = require(ReplicatedStorage.Shared.Config.ParkMap)
local Body = require(script.Parent.Parent.Body)
local Juice = require(script.Parent.Parent.Juice)
local Sounds = require(script.Parent.Parent.Sounds)
local State = require(script.Parent.Parent.State)
local Ui = require(script.Parent.Parent.Ui)
local Hud = require(script.Parent.HudController)
local World = require(script.Parent.WorldController)

local BASE = Vector3.new(ParkMap.cannon.x, 0, ParkMap.cannon.z)
local MOUTH = BASE + Vector3.new(4, ParkMap.cannon.mouthY, 0)
-- Snug in the barrel with your head sticking out.
local INSIDE = CFrame.new(MOUTH - Vector3.new(0.7, 0.5, 0))
	* CFrame.Angles(0, -math.pi / 2, 0)
	* CFrame.Angles(math.rad(-40), 0, 0)
local BOSS_SPOT = BASE + Vector3.new(3, 0, 11)

local SIGHS = {
	TrashPicker = "Oh dear. Binny says it’s not you, it’s his tummy.",
	PupWalker = "Oh dear. The puppies filled in a form about you.",
}

local Cannon = {}

-- Which way the player is pushing. We sit behind the cannon looking along +X, so
-- "up" on the stick is +X and "right" is +Z.
local controls
local function steering(): (number, number)
	if controls == nil then
		local ok, result = pcall(function()
			return require(State.player.PlayerScripts.PlayerModule):GetControls()
		end)
		controls = if ok then result else false
	end
	if controls then
		local move = controls:GetMoveVector()
		return -move.Z, move.X
	end
	local humanoid = State.humanoid()
	local move = if humanoid then humanoid.MoveDirection else Vector3.zero
	return move.X, move.Z
end

-- How high the character's middle is when it's standing on whatever is below.
local function floorAt(x: number, z: number): (number, string?)
	for id, target in ParkMap.targets do
		if (target.x - x) ^ 2 + (target.z - z) ^ 2 <= target.r ^ 2 then
			return ({ Trampoline = 6, Pudding = 10.6, Pond = 3.4 })[id], id
		end
	end
	return 3, nil
end

local function targetSigns()
	local signs = {}
	for _, target in ParkMap.targets do
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.Transparency = 1
		part.Size = Vector3.one
		-- The pond is furthest away, so its sign goes higher, clear of the others.
		part.CFrame = CFrame.new(target.x, if target == ParkMap.targets.Pond then 30 else 15, target.z)
		part.Parent = Workspace
		Ui.make("BillboardGui", {
			Size = UDim2.fromOffset(190, 74),
			AlwaysOnTop = true,
			LightInfluence = 0,
			Adornee = part,
			Parent = part,
		}, {
			Ui.make("TextLabel", {
				Size = UDim2.fromScale(1, 1),
				Text = string.gsub(target.name, "^the ", "") .. "\n▼",
				TextSize = 22 * Ui.scale(),
				TextColor3 = Palette.Cream,
			}, { Ui.make("UIStroke", { Color = Palette.Cocoa, Thickness = 3 }) }),
		})
		table.insert(signs, part)
	end
	return signs
end

local function windUp(jobId: string)
	local camera = Workspace.CurrentCamera
	Body.takeCamera()
	Body.hold(INSIDE)
	-- From the front corner, so you see its face, and yours.
	camera.FieldOfView = 60
	camera.CFrame = CFrame.lookAt(BASE + Vector3.new(27, 8, 13), BASE + Vector3.new(0, 6, 4))

	local cannon, boss = World.cannon, World.boss
	cannon:setMood("sleepy")
	boss.cf = CFrame.new(BOSS_SPOT + Vector3.new(0, 0, 12))
	boss:setMood("worried")
	task.spawn(function()
		boss:hopTo(BOSS_SPOT, 0.7, 3, 1.4)
		boss:lookAt(BASE + Vector3.new(10, 0, 20))
	end)
	task.wait(0.5)
	Juice.say(boss, SIGHS[jobId] or "Oh dear.", 0.9, 0.9)

	-- It wakes up, breathes in, holds it...
	cannon:setMood("shocked")
	cannon:squash()
	Sounds.play("squeak", 0.5)
	task.wait(0.35)
	cannon:setMood("proud")
	cannon.shrink = 1
	boss:setMood("sleepy") -- he can't look
	boss.shrink = 1
	task.wait(0.95)
end

local function fly()
	local camera = Workspace.CurrentCamera
	local flight = CannonRules.launch(MOUTH.X, MOUTH.Y, MOUTH.Z)
	World.cannon.shrink, World.boss.shrink = 0, 0
	World.cannon:squash(2)
	World.cannon:feel("shocked", 2, "sleepy")
	Sounds.play("boom")
	Juice.shake(1.6, 0.5)
	Juice.burst(MOUTH, { Palette.Butter, Palette.Strawberry, Palette.Cream }, 22, 40)
	Hud.big("FIRED!", 1.1)
	Hud.toast("Steer! Aim for something soft.", 3.5)

	local signs = targetSigns()
	local age, spin = 0, 0
	while true do
		local dt = math.min(RunService.RenderStepped:Wait(), 1 / 20)
		age += dt
		-- Slow motion for the first moment, and again over the top.
		local slow = if age < 0.45 then 0.35 elseif math.abs(flight.vy) < 5 then 0.6 else 1
		local ix, iz = steering()
		CannonRules.step(flight, ix, iz, dt * slow)
		spin += dt * slow * 3.4

		local position = Vector3.new(flight.x, flight.y, flight.z)
		Body.hold(
			CFrame.new(position)
				* CFrame.Angles(0, -math.pi / 2, 0)
				* CFrame.Angles(-spin, 0, math.sin(age * 5) * 0.3)
		)

		local behind = position + Vector3.new(-17, 8, 0)
		local goal = CFrame.lookAt(behind, position + Vector3.new(14, -5, 0))
		camera.CFrame = camera.CFrame:Lerp(goal, Motion.damp(if age < 0.5 then 5 else 9, dt))
		camera.FieldOfView += (82 - camera.FieldOfView) * Motion.damp(3, dt)

		-- Stay inside the hedge.
		flight.x = math.clamp(flight.x, -ParkMap.HALF_X + 6, ParkMap.HALF_X - 6)
		flight.z = math.clamp(flight.z, -ParkMap.HALF_Z + 6, ParkMap.HALF_Z - 6)
		if flight.vy < 0 and flight.y <= floorAt(flight.x, flight.z) then
			break
		end
		if State.jobId == nil then
			break -- the shift was cancelled
		end
	end
	for _, part in signs do
		part:Destroy()
	end
	return flight.x, flight.z
end

local function land(x: number, z: number)
	local floor, target = floorAt(x, z)
	local spot = Vector3.new(x, floor, z)
	local lying = CFrame.Angles(0, -math.pi / 2, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
	Juice.shake(0.9, 0.3)

	if target == "Pudding" then
		World.pudding:squash(1.5)
		World.pudding:feel("shocked", 2)
		Sounds.play("splosh", 0.7)
		Juice.burst(spot, { Palette.Honey, Palette.Caramel }, 16, 26)
		Hud.big("SPLODGE!", 1.1)
	elseif target == "Pond" then
		Sounds.play("splosh")
		Juice.burst(spot, { Palette.Sky, Palette.Cream }, 22, 34)
		Hud.big("SPLASH!", 1.1)
	elseif target == "Trampoline" then
		Sounds.play("boing")
		Juice.burst(spot, { Palette.Butter, Palette.Strawberry }, 14, 26)
		Hud.big("BOING!", 1.1)
	else
		Sounds.play("oops", 0.8)
		Juice.burst(spot, { Palette.Mint, Palette.Cream }, 12, 18)
		Hud.big("flop.", 1.1)
	end

	-- Little bounces that run out of puff. The trampoline's are not little.
	local bounces = if target == "Trampoline"
		then { 13, 6, 2 }
		elseif target == "Pudding" then { 2, 1 }
		else { 1.6, 0.5 }
	for i, height in bounces do
		local seconds, age = 0.32 + height * 0.045, 0
		while age < seconds do
			age += RunService.RenderStepped:Wait()
			local t = math.min(age / seconds, 1)
			local turn = if target == "Trampoline" then CFrame.Angles(t * math.pi * 2, 0, 0) else lying
			Body.hold(CFrame.new(spot + Vector3.new(0, Motion.arc(t, height), 0)) * turn)
		end
		if target == "Trampoline" and i < #bounces then
			Sounds.play("boing", 1 + i * 0.2)
		elseif target == "Pudding" then
			World.pudding:squash(0.7)
		end
	end
	return spot
end

-- The whole scene. Ends by telling the server where we came down.
function Cannon.run(jobId: string)
	local ok, err = pcall(function()
		windUp(jobId)
		local x, z = fly()
		local spot = land(x, z)
		Net.Landed:FireServer(spot.X, spot.Z)
	end)
	if not ok then
		-- Never leave a player stuck in a cannon.
		warn("[Cannon] " .. tostring(err))
		Net.Landed:FireServer(0, 0)
	end
	Body.release(Vector3.new(0, 22, 0))
	Body.returnCamera()
	World.cannon.shrink, World.boss.shrink = 0, 0
	task.spawn(World.sendBossHome)
end

return Cannon
