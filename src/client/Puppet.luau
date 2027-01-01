-- Everything with a face is a Puppet: it blinks, breathes, squashes when it lands,
-- waddles when it walks and has five moods. Looks come from Characters.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Motion = require(ReplicatedStorage.Shared.Motion)
local Palette = require(ReplicatedStorage.Shared.Config.Palette)
local Shapes = require(ReplicatedStorage.Shared.Shapes)

local Puppet = {}
Puppet.__index = Puppet

local MOUTH_BEADS = 5

-- eyes: width and height. curve: + is a smile. width: how wide the mouth is. o: a round "oh!"
local MOODS = {
	happy = { eyeW = 1, eyeH = 1, curve = 1, width = 1 },
	worried = { eyeW = 0.9, eyeH = 0.85, curve = -1, width = 0.8 },
	sleepy = { eyeW = 1.25, eyeH = 0.16, curve = 0.3, width = 0.45 },
	shocked = { eyeW = 1.3, eyeH = 1.35, curve = 0, width = 0, o = true },
	proud = { eyeW = 1.3, eyeH = 0.3, curve = 1.4, width = 1.35 },
}

local folder = Instance.new("Folder")
folder.Name = "Puppets"
folder.Parent = Workspace

local all = {}

-- Where the surface of the head is at x, y, so eyes sit on it and not in it.
local function surface(face, x, y)
	local c, r = face.centre, face.radius
	local inside = 1 - ((x - c.X) / r.X) ^ 2 - ((y - c.Y) / r.Y) ^ 2
	return c.Z - r.Z * math.sqrt(math.max(inside, 0.05))
end

function Puppet.new(def, scale: number?)
	local self = setmetatable({
		def = def,
		cf = CFrame.new(0, -60, 0), -- feet, facing -Z. Out of sight until placed.
		scale = scale or 1,
		mood = "happy",
		walking = false,
		hop = 0, -- extra height this frame
		shrink = 0, -- 0 to 1: the little crouch before something big
		pose = {}, -- tag -> CFrame, for lids, tails and bending lampposts
		bits = {},
		_phase = math.random() * 10,
		_walk = 0,
		_shrink = 0,
		_squashAge = math.huge,
		_squashStrength = 1,
		_nextBlink = math.random() * 5,
		_blinkUntil = 0,
		_time = 0,
	}, Puppet)

	local model = Instance.new("Model")
	model.Name = def.name or "Puppet"
	self.model = model

	local anchor = Shapes.part("Block", Vector3.one * 0.2, self.cf, Palette.Cream, model)
	anchor.Name = "Anchor"
	anchor.Transparency = 1
	self.anchor = anchor

	for _, bit in def.bits do
		self:_add(bit.shape, bit.size, bit.at, bit.colour, bit.turn, bit.tag, bit.pivot)
	end
	if def.face then
		self:_addFace(def.face)
	end
	model.Parent = folder
	all[self] = true
	return self
end

function Puppet:_add(shape, size, at, colour, turn, tag, pivot)
	local rotation = CFrame.new()
	if turn then
		rotation = CFrame.Angles(math.rad(turn.X), math.rad(turn.Y), math.rad(turn.Z))
	end
	if shape == "Pillar" then
		shape = "Cylinder"
		rotation *= CFrame.Angles(0, 0, math.pi / 2)
		size = Vector3.new(size.Y, size.X, size.Z)
	end
	local bit = {
		part = Shapes.part(shape, size, self.cf, colour, self.model),
		offset = CFrame.new(at) * rotation,
		size = size,
		tag = tag,
		pivot = pivot and CFrame.new(pivot),
		stretch = Vector3.one,
	}
	-- How much of each of the part's own axes points up, for squashing turned parts.
	local cf = bit.offset
	bit.up = Vector3.new(cf.RightVector.Y ^ 2, cf.UpVector.Y ^ 2, cf.LookVector.Y ^ 2)
	table.insert(self.bits, bit)
	return bit
end

function Puppet:_addFace(face)
	local eye = face.eye
	local depth = math.min(eye.X, eye.Y) * 0.5
	self.eyes, self.mouth = {}, {}
	local tag, pivot = face.tag, face.pivot
	for _, side in { -1, 1 } do
		local x = side * face.gap
		local at = Vector3.new(x, face.y, surface(face, x, face.y))
		table.insert(
			self.eyes,
			self:_add("Ball", Vector3.new(eye.X, eye.Y, depth), at, Palette.Cocoa, nil, tag, pivot)
		)
	end
	if face.mouthY then
		for i = 1, MOUTH_BEADS do
			local bead =
				self:_add("Ball", Vector3.one * eye.X * 0.42, Vector3.zero, Palette.Cocoa, nil, tag, pivot)
			bead.along = (i - 1) / (MOUTH_BEADS - 1) * 2 - 1
			table.insert(self.mouth, bead)
		end
	end
	self:setMood("happy")
end

function Puppet:setMood(name: string)
	self.mood = name
	local face = self.def.face
	if not face or not face.mouthY then
		return
	end
	local mood = MOODS[name]
	local eye = face.eye
	local half = (face.mouthW or eye.X * 1.1) * mood.width
	local bend = mood.curve * eye.X * 0.75
	local thick = eye.X * 0.36
	for _, bead in self.mouth do
		local middle = math.abs(bead.along) < 0.01
		local x = bead.along * half
		local y = face.mouthY + (bead.along ^ 2 - 0.5) * bend
		-- Long overlapping beads that follow the curve, so they read as one line.
		local slope = math.atan2(2 * bead.along * bend, math.max(half, 0.01))
		local size = Vector3.new(half / 2 * 1.55 + thick * 0.5, thick, thick)
		if mood.o then
			x, y, slope = 0, face.mouthY, 0
			size = if middle then Vector3.new(eye.X * 0.95, eye.X * 1.25, thick) else Vector3.one * 0.05
		end
		bead.offset = CFrame.new(x, y, face.mouthZ or surface(face, x, y)) * CFrame.Angles(0, 0, slope)
		bead.size = size
	end
	self._resize = true
end

-- Squash, as if it just landed.
function Puppet:squash(strength: number?)
	self._squashAge = 0
	self._squashStrength = strength or 1
end

-- The mood lasts for a bit, then goes back to `after`.
function Puppet:feel(mood: string, seconds: number, after: string?)
	self:setMood(mood)
	local token = {}
	self._feeling = token
	task.delay(seconds, function()
		if self._feeling == token and not self.gone then
			self:setMood(after or "happy")
		end
	end)
end

function Puppet:setVisible(visible: boolean)
	self.model.Parent = if visible then folder else nil
end

-- Turn to look at a point, smoothly if given dt.
function Puppet:lookAt(target: Vector3, dt: number?)
	local from = self.cf.Position
	local flat = Vector3.new(target.X, from.Y, target.Z)
	if (flat - from).Magnitude < 0.05 then
		return
	end
	local goal = CFrame.lookAt(from, flat)
	self.cf = if dt then self.cf:Lerp(goal, Motion.damp(8, dt)) else goal
end

-- Hop to a spot, looking where it's going. Waits until it gets there.
function Puppet:hopTo(target: Vector3, seconds: number, hops: number?, height: number?)
	local from, age = self.cf.Position, 0
	self:lookAt(target)
	local facing = self.cf.Rotation
	local landed = 0
	while age < seconds and not self.gone do
		age += RunService.RenderStepped:Wait()
		local t = math.min(age / seconds, 1)
		local hop = t * (hops or 1)
		self.cf = CFrame.new(from:Lerp(target, t) + Vector3.new(0, Motion.arc(hop % 1, height or 2), 0))
			* facing
		if math.floor(hop) > landed then
			landed = math.floor(hop)
			self:squash()
		end
	end
	self.cf = CFrame.new(target) * facing
end

function Puppet:height(): number
	return self.def.height * self.scale
end

function Puppet:destroy()
	self.gone = true
	all[self] = nil
	self.model:Destroy()
end

function Puppet:_step(dt, parts, cframes)
	self._time += dt
	self._squashAge += dt
	local now = self._time

	self._walk += ((if self.walking then 1 else 0) - self._walk) * Motion.damp(10, dt)
	self._shrink += (self.shrink - self._shrink) * Motion.damp(12, dt)

	local wide, tall = Motion.squash(self._squashAge, self._squashStrength)
	local breath = math.sin(now * 2.2 + self._phase) * 0.018
	wide *= 1 - breath * 0.5 + self._shrink * 0.16
	tall *= 1 + breath - self._shrink * 0.3

	-- Walking: tilt side to side and bounce twice per waddle.
	local stride = now * 11 + self._phase
	local tilt = math.sin(stride) * Motion.WADDLE * self._walk
	local bounce = math.abs(math.cos(stride)) * 0.22 * self._walk
	local base = self.cf
		* CFrame.new(0, (self.hop + bounce) * math.min(self.scale, 1.5), 0)
		* CFrame.Angles(0, 0, tilt)

	local blinking = now < self._blinkUntil
	if now >= self._nextBlink then
		self._blinkUntil = now + 0.12
		self._nextBlink = now + 3 + math.random() * 3
	end

	table.insert(parts, self.anchor)
	table.insert(cframes, self.cf)

	local changed = self._resize
		or blinking ~= self._wasBlinking
		or math.abs(wide - (self._lastWide or 0)) > 0.002
		or math.abs(tall - (self._lastTall or 0)) > 0.002
		or self.scale ~= self._lastScale
	local eyeMood = MOODS[self.mood]
	if changed and self.eyes then
		local eyeH = if blinking then 0.14 else eyeMood.eyeH
		for _, eye in self.eyes do
			eye.stretch = Vector3.new(eyeMood.eyeW, eyeH, 1)
		end
	end

	local scale = self.scale
	for _, bit in self.bits do
		local offset = bit.offset
		local pose = bit.tag and self.pose[bit.tag]
		if pose then
			local pivot = bit.pivot or CFrame.new(offset.Position)
			offset = pivot * pose * pivot:Inverse() * offset
		end
		local p = offset.Position
		table.insert(parts, bit.part)
		table.insert(
			cframes,
			base * (CFrame.new(p.X * wide * scale, p.Y * tall * scale, p.Z * wide * scale) * offset.Rotation)
		)
		if changed then
			local up, size = bit.up, bit.size * bit.stretch
			bit.part.Size = Vector3.new(
				size.X * (wide + (tall - wide) * up.X),
				size.Y * (wide + (tall - wide) * up.Y),
				size.Z * (wide + (tall - wide) * up.Z)
			) * scale
		end
	end
	if changed then
		self._resize = false
		self._wasBlinking = blinking
		self._lastWide, self._lastTall, self._lastScale = wide, tall, scale
	end
end

-- Move every puppet at once. Called once a frame, after everything has decided where to be.
function Puppet.stepAll(dt: number)
	local parts, cframes = {}, {}
	for puppet in all do
		if puppet.model.Parent then
			puppet:_step(dt, parts, cframes)
		end
	end
	Workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

return Puppet
