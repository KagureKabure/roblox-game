-- Pup Walker. Runs on the server. Walking through a paw print scores. Now and then a puppy
-- spots something ("!") and starts running round you; press HEEL before the leads tangle.
-- Sometimes it was only sniffing ("?"): press HEEL then and they all sit down, very obediently.
local PupRules = {}
PupRules.__index = PupRules

PupRules.PUPS = 3
PupRules.SLEEPY = 3 -- this one is always asleep and never runs off
PupRules.RING_REACH = 7
PupRules.GRACE = 0.35 -- presses arrive a little late; the server waits this much longer
PupRules.SIT_SECONDS = 1.2
PupRules.UNTANGLE_PRESSES = 4
PupRules.SNIFF_SECONDS = 1.6
PupRules.TOOL_SLACK = 0.7

-- opts: rng() 0-1, spot(x, z) -> x, z for the next paw print, x, z (start), hasTool, duration
function PupRules.new(opts)
	local self = setmetatable({
		rng = opts.rng,
		spot = opts.spot,
		duration = opts.duration,
		slack = if opts.hasTool then PupRules.TOOL_SLACK else 0,
		score = 0,
		combo = 0,
		oopsies = 0,
		loose = {}, -- pup -> { at, window }
		pressesLeft = 0,
		sitUntil = 0,
		nextFuss = 4,
		ring = nil,
	}, PupRules)
	self:_nextRing(opts.x, opts.z)
	return self
end

function PupRules:_nextRing(x: number, z: number)
	local rx, rz = self.spot(x, z)
	self.ring = { x = rx, z = rz }
end

function PupRules:snapshot()
	return { ring = self.ring, pups = PupRules.PUPS, sleepy = PupRules.SLEEPY }
end

-- How long you have to press HEEL. Shrinks from 2.4 to 1.5 seconds over the shift.
function PupRules:window(t: number): number
	return 2.4 - 0.9 * math.clamp(t / self.duration, 0, 1) + self.slack
end

-- Walking speed: the sleepy one is heavy, sitting is slow and tangled is stuck.
function PupRules:speed(t: number): number
	if self.pressesLeft > 0 then
		return 0
	elseif t < self.sitUntil then
		return 0.3
	end
	return 0.9
end

function PupRules:_scheduleFuss(t: number)
	local gap = 4.6 - 2 * math.clamp(t / self.duration, 0, 1)
	self.nextFuss = t + gap * (0.8 + self.rng() * 0.4)
end

function PupRules:update(t: number, x: number, z: number)
	local events = {}
	if self.pressesLeft > 0 then
		return events
	end

	for pup, run in self.loose do
		if t >= run.at + run.window + PupRules.GRACE then
			self.loose = {}
			self.oopsies += 1
			self.combo = 0
			self.pressesLeft = PupRules.UNTANGLE_PRESSES
			table.insert(
				events,
				{ kind = "tangled", pup = pup, presses = self.pressesLeft, oopsies = self.oopsies, combo = 0 }
			)
			return events
		end
	end

	if t >= self.sitUntil and (self.ring.x - x) ^ 2 + (self.ring.z - z) ^ 2 <= PupRules.RING_REACH ^ 2 then
		self.score += 1
		self.combo += 1
		self:_nextRing(x, z)
		table.insert(events, { kind = "ring", ring = self.ring, score = self.score, combo = self.combo })
	end

	if t >= self.nextFuss then
		local awake = {}
		for pup = 1, PupRules.PUPS do
			if pup ~= PupRules.SLEEPY and not self.loose[pup] then
				table.insert(awake, pup)
			end
		end
		local pup = awake[math.floor(self.rng() * #awake) + 1]
		if pup then
			if t > 12 and next(self.loose) == nil and self.rng() < 0.3 then
				table.insert(events, { kind = "sniff", pup = pup, seconds = PupRules.SNIFF_SECONDS })
			else
				local window = self:window(t)
				self.loose[pup] = { at = t, window = window }
				local turn = if self.rng() < 0.5 then 1 else -1
				table.insert(events, { kind = "loose", pup = pup, window = window, turn = turn })
			end
		end
		self:_scheduleFuss(t)
	end
	return events
end

function PupRules:act(t: number, kind: string, _arg: any, _x: number, _z: number)
	if kind ~= "heel" then
		return {}
	end
	if self.pressesLeft > 0 then
		self.pressesLeft -= 1
		if self.pressesLeft == 0 then
			self:_scheduleFuss(t)
		end
		return { { kind = "untangling", left = self.pressesLeft } }
	end
	local pups = {}
	for pup in self.loose do
		table.insert(pups, pup)
	end
	if #pups > 0 then
		self.loose = {}
		self.score += #pups
		self.combo += #pups
		return { { kind = "heeled", pups = pups, score = self.score, combo = self.combo } }
	elseif t >= self.sitUntil then
		self.sitUntil = t + PupRules.SIT_SECONDS
		return { { kind = "sat", seconds = PupRules.SIT_SECONDS } }
	end
	return {}
end

return PupRules
