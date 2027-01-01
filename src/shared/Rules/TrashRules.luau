-- Trash Picker. Runs on the server; the client only says "scoop this", "feed" or "drop".
-- Binny fancies one colour at a time. Feeding him the wrong colour is an oopsie.
local TrashRules = {}
TrashRules.__index = TrashRules

TrashRules.COLOURS = { "Strawberry", "Butter", "Sky" }
TrashRules.REACH = 8
TrashRules.TOOL_REACH = 12
TrashRules.FEED_REACH = 12
TrashRules.LAG_REACH = 8 -- extra reach the server allows, because its view of players is a bit late
TrashRules.WARNING = 2 -- Binny hiccups this long before he changes his mind
TrashRules.GRACE = 0.5 -- feeding the old colour just after he changes his mind still counts
TrashRules.BONUS_EVERY = 5

-- opts: rng() 0-1, spot() -> x, z, binX, binZ, hasTool, pieces,
-- calm (the intro: Binny eats anything and nothing grows back)
function TrashRules.new(opts)
	local self = setmetatable({
		rng = opts.rng,
		spot = opts.spot,
		binX = opts.binX,
		binZ = opts.binZ,
		calm = opts.calm or false,
		reach = if opts.hasTool then TrashRules.TOOL_REACH else TrashRules.REACH,
		capacity = if opts.hasTool then 4 else 3,
		score = 0,
		combo = 0,
		oopsies = 0,
		fed = 0,
		nextId = 1,
		ground = {}, -- id -> piece
		carried = {}, -- pieces, in the order they were scooped
		cravings = {}, -- { at, colour }
		cravingIndex = 1,
		warned = false,
	}, TrashRules)

	if not self.calm then
		local at, last = 0, nil
		while at < 120 do
			local colour
			repeat
				colour = TrashRules.COLOURS[math.floor(self.rng() * #TrashRules.COLOURS) + 1]
			until colour ~= last
			table.insert(self.cravings, { at = at, colour = colour })
			last = colour
			at += 9 + self.rng() * 3
		end
	end
	for _ = 1, opts.pieces or 14 do
		self:_spawn()
	end
	return self
end

function TrashRules:craving(t: number): string?
	local colour
	for _, craving in self.cravings do
		if craving.at <= t then
			colour = craving.colour
		end
	end
	return colour
end

function TrashRules:_count(colour: string): number
	local count = 0
	for _, piece in self.ground do
		if piece.colour == colour then
			count += 1
		end
	end
	return count
end

function TrashRules:_spawn(wanted: string?)
	local colour = wanted
	if not colour then
		-- Keep plenty of what he wants now and next, so nobody is ever stuck looking.
		local now = self.cravings[self.cravingIndex]
		local later = self.cravings[self.cravingIndex + 1]
		if now and self:_count(now.colour) < 5 then
			colour = now.colour
		elseif later and self:_count(later.colour) < 4 then
			colour = later.colour
		else
			colour = TrashRules.COLOURS[(self.nextId - 1) % #TrashRules.COLOURS + 1]
		end
	end
	local x, z = self.spot()
	local piece = { id = self.nextId, colour = colour, x = x, z = z }
	self.nextId += 1
	self.ground[piece.id] = piece
	return piece
end

function TrashRules:snapshot()
	local pieces = {}
	for _, piece in self.ground do
		table.insert(pieces, piece)
	end
	return {
		pieces = pieces,
		craving = if self.cravings[1] then self.cravings[1].colour else nil,
		reach = self.reach,
		capacity = self.capacity,
	}
end

function TrashRules:speed(_t: number): number
	return 1
end

function TrashRules:update(t: number, _x: number, _z: number)
	local events = {}
	local later = self.cravings[self.cravingIndex + 1]
	if later then
		if t >= later.at then
			self.cravingIndex += 1
			self.warned = false
			table.insert(events, { kind = "craving", colour = later.colour })
			while self:_count(later.colour) < 4 do
				table.insert(events, { kind = "spawned", piece = self:_spawn(later.colour) })
			end
		elseif not self.warned and t >= later.at - TrashRules.WARNING then
			self.warned = true
			table.insert(events, { kind = "hiccup", colour = later.colour })
		end
	end
	return events
end

function TrashRules:act(t: number, kind: string, arg: any, x: number, z: number)
	if kind == "scoop" then
		return self:_scoop(arg, x, z)
	elseif kind == "feed" then
		return self:_feed(t, x, z)
	elseif kind == "drop" then
		return self:_drop(x, z)
	end
	return {}
end

function TrashRules:_scoop(id: any, x: number, z: number)
	local piece = self.ground[id]
	if not piece or #self.carried >= self.capacity then
		return {}
	end
	if math.sqrt((piece.x - x) ^ 2 + (piece.z - z) ^ 2) > self.reach + TrashRules.LAG_REACH then
		return {}
	end
	self.ground[id] = nil
	table.insert(self.carried, piece)
	return { { kind = "scooped", id = id, carrying = #self.carried } }
end

function TrashRules:_feed(t: number, x: number, z: number)
	if #self.carried == 0 then
		return {}
	end
	if
		math.sqrt((self.binX - x) ^ 2 + (self.binZ - z) ^ 2)
		> TrashRules.FEED_REACH + TrashRules.LAG_REACH
	then
		return {}
	end

	-- Judge against what he wanted a moment ago too, and use whichever is kinder.
	local want = self:craving(t)
	local before = self:craving(t - TrashRules.GRACE)
	local function matches(colour)
		local n = 0
		for _, piece in self.carried do
			if colour == nil or piece.colour == colour then
				n += 1
			end
		end
		return n
	end
	if before and matches(before) > matches(want) then
		want = before
	end

	local events, good, bad = {}, {}, {}
	for _, piece in self.carried do
		if want == nil or piece.colour == want then
			table.insert(good, piece.id)
			self.fed += 1
			self.combo += 1
			self.score += 1
			if self.combo % TrashRules.BONUS_EVERY == 0 then
				self.score += 1
			end
		else
			table.insert(bad, piece.id)
		end
	end
	local burped = {}
	for _, piece in self.carried do
		if table.find(bad, piece.id) then
			piece.x, piece.z = self.spot()
			self.ground[piece.id] = piece
			table.insert(burped, piece)
		end
	end
	table.clear(self.carried)
	-- However many were wrong, one feed is only ever one oopsie.
	if #bad > 0 then
		self.combo = 0
		self.oopsies += 1
	end
	table.insert(events, {
		kind = "fed",
		good = good,
		burped = burped,
		oopsie = #bad > 0,
		combo = self.combo,
		score = self.score,
		oopsies = self.oopsies,
	})
	if not self.calm then
		for _ = 1, #good do
			table.insert(events, { kind = "spawned", piece = self:_spawn() })
		end
	end
	return events
end

function TrashRules:_drop(x: number, z: number)
	if #self.carried == 0 then
		return {}
	end
	local dropped = {}
	for i, piece in self.carried do
		local angle = i / #self.carried * math.pi * 2
		piece.x, piece.z = x + math.cos(angle) * 5, z + math.sin(angle) * 5
		self.ground[piece.id] = piece
		table.insert(dropped, piece)
	end
	table.clear(self.carried)
	return { { kind = "dropped", pieces = dropped } }
end

return TrashRules
