-- Pup Walker on screen: three puppies, three leads and a lot of paw prints.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net)
local Palette = require(ReplicatedStorage.Shared.Config.Palette)
local PupRules = require(ReplicatedStorage.Shared.Rules.PupRules)
local Shapes = require(ReplicatedStorage.Shared.Shapes)
local Characters = require(script.Parent.Parent.Characters)
local Follower = require(script.Parent.Parent.Follower)
local Juice = require(script.Parent.Parent.Juice)
local Puppet = require(script.Parent.Parent.Puppet)
local Sounds = require(script.Parent.Parent.Sounds)
local State = require(script.Parent.Parent.State)
local Hud = require(script.Parent.HudController)

local LEAD_COLOURS = { Palette.StrawberryDeep, Palette.Honey, Palette.SkyDeep }
-- Two trot ahead, where you can see what they're up to. The sleepy one gets dragged.
local SLOTS = { Vector3.new(-3.6, 0, -4.8), Vector3.new(3.6, 0, -4.8), Vector3.new(0.6, 0, 5.2) }
local TRAIL = 6

local Pups = {}

local running = false
local pups = {} -- { follower, puppet, lead, loose, sign }
local target: Vector3? = nil
local tangle = nil -- { left, spin } while tied up
local sitUntil = 0
local snoreAt = 0
local props -- leads, paw prints and the marker
local marker, beam, trail

-- A big friendly paw print on the ground.
local function paw(parent, size: number, colour: Color3)
	local parts = {}
	for _, pad in
		{
			{ 0, 0.25, 1 },
			{ -0.62, -0.42, 0.42 },
			{ -0.22, -0.75, 0.46 },
			{ 0.22, -0.75, 0.46 },
			{ 0.62, -0.42, 0.42 },
		}
	do
		table.insert(parts, {
			part = Shapes.pillar(0.1, pad[3] * size, CFrame.new(0, -50, 0), colour, parent),
			x = pad[1] * size,
			z = pad[2] * size,
		})
	end
	return parts
end
local function placePaw(parts, at: CFrame)
	for _, pad in parts do
		pad.part.CFrame = at * CFrame.new(pad.x, 0, pad.z) * CFrame.Angles(0, 0, math.pi / 2)
	end
end

local function press()
	Net.JobAction:FireServer("heel")
end

function Pups.start(state)
	Pups.stop()
	running = true
	props = Instance.new("Folder")
	props.Name = "PupWalk"
	props.Parent = Workspace
	local root = State.root()
	local from = if root then root.Position else Vector3.zero
	for i = 1, state.pups do
		local puppet = Puppet.new(Characters.Pups[i])
		puppet:setMood(if i == state.sleepy then "sleepy" else "happy")
		local lead =
			Shapes.part("Cylinder", Vector3.new(1, 0.16, 0.16), CFrame.new(0, -50, 0), LEAD_COLOURS[i], props)
		-- They come running at you.
		local follower = Follower.new(puppet, from + Vector3.new(-20 - i * 4, 0, -6 + i * 4))
		pups[i] = { follower = follower, puppet = puppet, lead = lead, sleepy = i == state.sleepy }
	end
	marker = paw(props, 5, Palette.Strawberry)
	beam = Shapes.pillar(26, 5, CFrame.new(0, -50, 0), Palette.Butter, props)
	beam.Transparency = 0.72
	beam.CastShadow = false
	trail = {}
	for i = 1, TRAIL do
		trail[i] = paw(props, 1.3, Palette.Cream)
	end
	target = Vector3.new(state.ring.x, 0, state.ring.z)
	Hud.setPress(press)
end

local function clearSign(pup)
	if pup.sign then
		pup.sign:Destroy()
		pup.sign = nil
	end
end

function Pups.stop()
	running = false
	for _, pup in pups do
		clearSign(pup)
		pup.puppet:destroy()
	end
	table.clear(pups)
	tangle, target, sitUntil = nil, nil, 0
	if props then
		props:Destroy()
		props = nil
	end
end

local function showSign(pup, text: string, seconds: number?, colour: Color3?)
	clearSign(pup)
	pup.sign = Juice.sign(pup.puppet, text, seconds, colour)
end

local function score(event)
	Hud.setScore(event.score, Pups.oopsies or 0, event.combo)
end

function Pups.events(events)
	for _, event in events do
		local pup = event.pup and pups[event.pup]
		if event.kind == "ring" then
			score(event)
			Sounds.combo(event.combo)
			if target then
				Juice.burst(target + Vector3.new(0, 1, 0), { Palette.Strawberry, Palette.Butter }, 7)
				Juice.float("♥", target + Vector3.new(0, 4, 0))
			end
			target = Vector3.new(event.ring.x, 0, event.ring.z)
		elseif event.kind == "loose" then
			pup.loose = { at = os.clock(), window = event.window, turn = event.turn }
			pup.puppet:setMood("shocked")
			pup.puppet:squash()
			showSign(pup, "!", nil, Palette.Strawberry)
			Sounds.play("squeak", 1.5, pup.puppet.anchor)
		elseif event.kind == "sniff" then
			showSign(pup, "?", event.seconds, Palette.Sky)
			pup.puppet:feel("proud", event.seconds)
		elseif event.kind == "heeled" then
			score(event)
			Sounds.combo(event.combo)
			for _, id in event.pups do
				local good = pups[id]
				good.loose = nil
				clearSign(good)
				good.puppet:feel("proud", 1.2)
				good.puppet:squash()
				Juice.float("good dog!", good.puppet.cf.Position + Vector3.new(0, 4, 0), nil, 1.6)
			end
		elseif event.kind == "sat" then
			sitUntil = os.clock() + event.seconds
			for _, each in pups do
				each.puppet:squash(1.4)
				if not each.sleepy then
					each.puppet:feel("proud", event.seconds)
				end
			end
			Juice.float("sit!", pups[1].puppet.cf.Position + Vector3.new(0, 4, 0), Palette.SkyDeep, 1.6)
			Sounds.play("squeak", 0.8)
		elseif event.kind == "tangled" then
			Pups.oopsies = event.oopsies
			tangle = { left = event.presses, spin = 0 }
			for _, each in pups do
				each.loose = nil
				clearSign(each)
				each.puppet:setMood("shocked")
				each.puppet:squash(1.4)
			end
			Hud.setScore(Pups.lastScore or 0, event.oopsies, 0)
			Hud.big("Tangled!", 1)
			Juice.shake(0.6, 0.35)
			Sounds.play("oops")
		elseif event.kind == "untangling" and tangle then
			tangle.left = event.left
			Sounds.play("squeak", 1.2 + (4 - event.left) * 0.15)
			for _, each in pups do
				each.puppet:squash(0.8)
			end
			if event.left == 0 then
				tangle = nil
				for _, each in pups do
					each.puppet:setMood(if each.sleepy then "sleepy" else "happy")
				end
				Sounds.play("pop")
			end
		end
		if event.score then
			Pups.lastScore = event.score
		end
	end
end

function Pups.reset()
	Pups.oopsies, Pups.lastScore = 0, 0
end

function Pups.step(dt: number)
	local root = State.root()
	if not running or not root then
		return
	end
	local p = root.Position
	local ground = Vector3.new(p.X, 0, p.Z)
	local clock = os.clock()
	local _, yaw = root.CFrame:ToOrientation()
	local frame = CFrame.new(ground) * CFrame.Angles(0, yaw, 0)

	-- The button says what it will do.
	local anyLoose = false
	for _, pup in pups do
		anyLoose = anyLoose or pup.loose ~= nil
	end
	if tangle then
		Hud.setAction(`Untangle!\n{tangle.left}`, Palette.Butter)
	else
		Hud.setAction("Heel!", if anyLoose then Palette.Strawberry else Palette.Mint)
	end

	if tangle then
		-- All wrapped round you in one wriggling bundle. Each press spins it looser.
		tangle.spin += dt * (3 + (PupRules.UNTANGLE_PRESSES - tangle.left) * 2)
	end
	for i, pup in pups do
		local goal = (frame * CFrame.new(SLOTS[i])).Position
		local rate, look = 4.5, p
		if tangle then
			local angle = tangle.spin + i / #pups * math.pi * 2
			local radius = 1.9 + (PupRules.UNTANGLE_PRESSES - tangle.left) * 0.35
			goal, rate = ground + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius, 14
		elseif pup.loose then
			-- Running right round you. When it gets back to where it started, you're tied up.
			local t = math.clamp((clock - pup.loose.at) / pup.loose.window, 0, 1)
			local start = math.atan2(SLOTS[i].Z, SLOTS[i].X)
			local angle = start + pup.loose.turn * t * math.pi * 2
			goal, rate = (frame * CFrame.new(math.cos(angle) * 6, 0, math.sin(angle) * 6)).Position, 9
		elseif clock < sitUntil then
			goal = pup.follower.position
		end
		pup.follower:step(dt, goal, look, rate)
		pup.puppet.pose.tail = CFrame.Angles(0, math.sin(clock * (if pup.sleepy then 2 else 16) + i) * 0.6, 0)
		if pup.sleepy and not tangle then
			-- Dragged along on its tummy, dreaming.
			pup.puppet.walking = false
			pup.puppet.cf = CFrame.new(pup.follower.position - Vector3.new(0, 0.42, 0))
				* pup.puppet.cf.Rotation
			if clock > snoreAt then
				snoreAt = clock + 5
				Juice.float("z z z", pup.puppet.cf.Position + Vector3.new(0, 3.4, 0), Palette.SkyDeep, 1.5)
			end
		end

		-- The lead, from your hand to the collar.
		local hand = (root.CFrame * CFrame.new(1.2, -0.3, 0)).Position
		local collar = (pup.puppet.cf * CFrame.new(0, 1.3, -0.5)).Position
		local length = (collar - hand).Magnitude
		if length > 0.1 then
			pup.lead.Size = Vector3.new(length, 0.16, 0.16)
			pup.lead.CFrame = CFrame.lookAt((hand + collar) / 2, collar) * CFrame.Angles(0, math.pi / 2, 0)
		end
	end

	-- Where to go next, with a trail of little prints to follow.
	local bob = 1 + math.sin(clock * 5) * 0.06
	placePaw(marker, CFrame.new(target + Vector3.new(0, 0.2, 0)))
	beam.CFrame = CFrame.new(target + Vector3.new(0, 13, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	beam.Size = Vector3.new(26, 5 * bob, 5 * bob)
	local away = target - ground
	if away.Magnitude > 6 then
		local heading = CFrame.lookAt(ground, target)
		for i, prints in trail do
			local along = (i - 0.5 + (clock * 1.4) % 1) / TRAIL * (away.Magnitude - 4) + 2
			placePaw(prints, heading * CFrame.new(if i % 2 == 0 then 0.5 else -0.5, 0.19, -along))
		end
	else
		for _, prints in trail do
			placePaw(prints, CFrame.new(0, -50, 0))
		end
	end
end

return Pups
