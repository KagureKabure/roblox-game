-- Tests for the game's rules, with no Roblox needed: lune run tests/rules
local process = require("@lune/process")

local JobConfig = require("../src/shared/Config/JobConfig")
local InternConfig = require("../src/shared/Config/InternConfig")
local ParkMap = require("../src/shared/Config/ParkMap")
local ShiftRules = require("../src/shared/Rules/ShiftRules")
local InternRules = require("../src/shared/Rules/InternRules")
local TrashRules = require("../src/shared/Rules/TrashRules")
local PupRules = require("../src/shared/Rules/PupRules")
local CannonRules = require("../src/shared/Rules/CannonRules")

local passed, failed = 0, 0
local function test(name, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("  ok    " .. name)
	else
		failed += 1
		print("  FAIL  " .. name .. "\n        " .. tostring(err))
	end
end
local function eq(got, want, what)
	if got ~= want then
		error(`{what or "value"}: got {got}, wanted {want}`, 2)
	end
end
local function find(events, kind)
	for _, event in events do
		if event.kind == kind then
			return event
		end
	end
	return nil
end

local trash, pups = JobConfig.jobs.TrashPicker, JobConfig.jobs.PupWalker

print("pay")
test("shares match the design doc", function()
	local need = trash.hearts
	eq(ShiftRules.result(0, 0, need, false).share, 0.6, "1 heart")
	eq(ShiftRules.result(need.two, 1, need, false).share, 0.8, "2 hearts")
	eq(ShiftRules.result(need.three, 1, need, false).share, 1, "3 hearts")
	eq(ShiftRules.result(need.three, 0, need, false).share, 1.5, "golden")
	eq(ShiftRules.result(need.three, 0, need, false).golden, true, "golden flag")
	eq(ShiftRules.result(99, 3, need, true).share, 0.25, "fired")
end)
test("the best cannon landing pays the same as 2 hearts, never more", function()
	eq(ShiftRules.result(0, 3, trash.hearts, true, CannonRules.SHARE.bullseye).share, 0.8, "bullseye")
	eq(ShiftRules.result(0, 3, trash.hearts, true, 5).share, 0.8, "a cheated landing")
end)
test("pay is whole biscuits and tools add 50%", function()
	eq(ShiftRules.pay(trash, false, 1), 10)
	eq(ShiftRules.pay(trash, true, 1), 15)
	eq(ShiftRules.pay(trash, false, 0.25), 3)
	eq(ShiftRules.pay(pups, true, 1.5), 45)
end)
test("tools cost two shifts of their job", function()
	eq(JobConfig.toolPrice("TrashPicker"), 20)
	eq(JobConfig.toolPrice("PupWalker"), 40)
end)
test("the intro plus one good shift or two messy ones buys Pup Walker", function()
	assert(3 + ShiftRules.pay(trash, false, 1.5) >= pups.price, "golden first shift")
	assert(3 + 2 * ShiftRules.pay(trash, false, 0.6) >= pups.price, "two messy shifts")
end)

print("interns")
local function stats(over)
	local s = { shifts = 0, fired = 0, golden = 0, fed = 0, pond = 0, best = {} }
	for k, v in over do
		s[k] = v
	end
	return s
end
test("Nugget applies after the first firing, one at a time after that", function()
	eq(InternRules.nextApplicant({ interns = {}, stats = stats({}) }), nil)
	eq(InternRules.nextApplicant({ interns = {}, stats = stats({ fired = 1, pond = 1 }) }), "Nugget")
	local nugget = { id = "Nugget", level = "FreshGrad" }
	eq(InternRules.nextApplicant({ interns = { nugget }, stats = stats({ fired = 1 }) }), nil)
	eq(InternRules.nextApplicant({ interns = { nugget }, stats = stats({ pond = 1 }) }), "SirWaddles")
end)
test("someone who is never fired still meets all three", function()
	local data = { interns = {}, stats = stats({ shifts = 12 }) }
	for _, want in { "Nugget", "Waffle", "SirWaddles" } do
		eq(InternRules.nextApplicant(data), want)
		table.insert(data.interns, { id = want, level = "FreshGrad" })
	end
	eq(InternRules.nextApplicant(data), nil)
end)
test("a Fresh Grad earns 5% a minute, and double in its dream job", function()
	local nugget = { id = "Nugget", level = "FreshGrad" }
	eq(InternRules.perMinute(nugget, "PupWalker", 20), 1)
	eq(InternRules.perMinute(nugget, "TrashPicker", 10), 1)
end)
test("every intern has a way to apply", function()
	for id in InternConfig.interns do
		local others = {}
		for other in InternConfig.interns do
			if other ~= id then
				table.insert(others, { id = other })
			end
		end
		eq(InternRules.nextApplicant({ interns = others, stats = stats({ shifts = 99 }) }), id)
	end
end)

print("trash picker")
local function newTrash(over)
	local opts = {
		rng = math.random,
		spot = function()
			return ParkMap.openSpot(math.random, 0, 0, ParkMap.trashRing.min, ParkMap.trashRing.max)
		end,
		binX = 0,
		binZ = 0,
	}
	for k, v in over or {} do
		opts[k] = v
	end
	return TrashRules.new(opts)
end
local function scoopColour(rules, match)
	for id, piece in rules.ground do
		if match(piece.colour) then
			rules:act(1, "scoop", id, piece.x, piece.z)
			return piece
		end
	end
	error("no piece found")
end
test("the right colour scores, the wrong one is a single oopsie and comes back out", function()
	local rules = newTrash()
	local want = rules:craving(1)
	scoopColour(rules, function(c)
		return c == want
	end)
	scoopColour(rules, function(c)
		return c ~= want
	end)
	scoopColour(rules, function(c)
		return c ~= want
	end)
	local fed = find(rules:act(1, "feed", nil, 3, 3), "fed")
	eq(#fed.good, 1, "good")
	eq(#fed.burped, 2, "burped")
	eq(rules.oopsies, 1, "oopsies")
	eq(rules.score, 1, "score")
	eq(rules.combo, 0, "combo")
end)
test("can't scoop from across the park, over capacity, or something already taken", function()
	local rules = newTrash()
	local id, piece = next(rules.ground)
	eq(#rules:act(1, "scoop", id, piece.x + 60, piece.z), 0, "far away")
	eq(#rules:act(1, "scoop", "nonsense", 0, 0), 0, "bad id")
	eq(#rules:act(1, "scoop", id, piece.x, piece.z), 1, "close")
	eq(#rules:act(1, "scoop", id, piece.x, piece.z), 0, "twice")
	scoopColour(rules, function()
		return true
	end)
	scoopColour(rules, function()
		return true
	end)
	local _, extra = next(rules.ground)
	eq(#rules:act(1, "scoop", extra.id, extra.x, extra.z), 0, "over capacity")
end)
test("feeding needs to be near Binny", function()
	local rules = newTrash()
	scoopColour(rules, function()
		return true
	end)
	eq(#rules:act(1, "feed", nil, 50, 0), 0)
end)
test("feeding the old colour just after he changes his mind still counts", function()
	local rules = newTrash()
	local old, change = rules.cravings[1].colour, rules.cravings[2].at
	scoopColour(rules, function(c)
		return c == old
	end)
	rules:update(change + 0.1, 0, 0)
	rules:act(change + 0.2, "feed", nil, 0, 0)
	eq(rules.oopsies, 0, "within the grace")
	scoopColour(rules, function(c)
		return c == old
	end)
	rules:act(change + 2, "feed", nil, 0, 0)
	eq(rules.oopsies, 1, "after the grace")
end)
test("there is always enough of the colour he wants", function()
	for _ = 1, 200 do
		local rules = newTrash()
		for t = 0, 45, 0.5 do
			rules:update(t, 0, 0)
			assert(rules:_count(rules:craving(t)) >= 1, "ran out at " .. t)
		end
	end
end)
test("the intro accepts any colour and nothing grows back", function()
	local rules = newTrash({ calm = true, pieces = 3 })
	for _ = 1, 3 do
		scoopColour(rules, function()
			return true
		end)
	end
	rules:act(1, "feed", nil, 0, 0)
	eq(rules.fed, 3, "fed")
	eq(rules.oopsies, 0, "oopsies")
	eq(next(rules.ground), nil, "ground")
end)
test("nothing ever lands inside the pond, Binny or the cannon", function()
	for _ = 1, 3000 do
		local x, z = ParkMap.openSpot(math.random, 0, 0, ParkMap.trashRing.min, ParkMap.trashRing.max)
		assert(ParkMap.isOpen(x, z))
	end
end)

print("pup walker")
local function pupSpot(x, z)
	return ParkMap.openSpot(math.random, x, z, 22, 36)
end
local function newPups(over)
	local opts = { rng = math.random, spot = pupSpot, x = -42, z = 36, duration = 45 }
	for k, v in over or {} do
		opts[k] = v
	end
	return PupRules.new(opts)
end
test("ignoring the puppies tangles you three times inside one shift", function()
	for _ = 1, 100 do
		local rules = newPups()
		for t = 0, 45, 0.05 do
			rules:update(t, 999, 999)
			if rules.pressesLeft > 0 then
				rules:act(t, "heel", nil, 0, 0)
			end
		end
		assert(rules.oopsies >= 3, "only " .. rules.oopsies)
	end
end)
test("heel in time untangles nobody and scores", function()
	local rules = newPups()
	local t, loose = 0, nil
	while not loose do
		t += 0.05
		loose = find(rules:update(t, 999, 999), "loose")
	end
	local heeled = find(rules:act(t + 1, "heel", nil, 0, 0), "heeled")
	eq(heeled.pups[1], loose.pup)
	eq(rules.score, 1, "score")
	eq(rules.oopsies, 0, "oopsies")
end)
test("heel for no reason makes them sit and slows you down", function()
	local rules = newPups()
	eq(rules:act(1, "heel", nil, 0, 0)[1].kind, "sat")
	assert(rules:speed(1.5) < rules:speed(3), "slower while sitting")
end)
test("the sleepy puppy never runs off", function()
	local rules = newPups()
	for t = 0, 45, 0.05 do
		local loose = find(rules:update(t, 999, 999), "loose")
		assert(not loose or loose.pup ~= PupRules.SLEEPY)
		rules:act(t, "heel", nil, 0, 0)
	end
end)

print("cannon")
local function fly(aim)
	local s = CannonRules.launch(ParkMap.cannon.x + 4, ParkMap.cannon.mouthY, ParkMap.cannon.z)
	local t = 0
	while s.y > 3 do
		local ix, iz = aim(s)
		CannonRules.step(s, ix, iz, 1 / 60)
		t += 1 / 60
	end
	return s, t
end
test("doing nothing misses, so steering matters", function()
	local s, t = fly(function()
		return 0, 0
	end)
	eq(CannonRules.landing(ParkMap.targets, s.x, s.z).quality, "miss", `landed at {s.x}, {s.z}`)
	assert(t > 3.2 and t < 5.5, "flight time " .. t)
	assert(t > CannonRules.MIN_SECONDS - 0.01, "the server would call this cheating")
end)
for id, target in ParkMap.targets do
	test("steering can reach a bullseye on " .. target.name, function()
		local s = fly(function(state)
			-- Aim at where we'd land if we let go now.
			local fall = (state.vy + math.sqrt(state.vy ^ 2 + 2 * CannonRules.GRAVITY * (state.y - 3)))
				/ CannonRules.GRAVITY
			local ex = state.x + (state.vx + state.sx) * fall - target.x
			local ez = state.z + state.sz * fall - target.z
			return math.clamp(-ex / 4, -1, 1), math.clamp(-ez / 4, -1, 1)
		end)
		local landing = CannonRules.landing(ParkMap.targets, s.x, s.z)
		eq(landing.quality, "bullseye", `landed at {s.x}, {s.z}`)
		eq(landing.target, id)
	end)
end

-- Simulated players, to see whether the heart thresholds are fair.
-- `skill` is 0 (first go) to 1 (very practised).
local function playTrash(skill, hasTool)
	local rules = newTrash({ hasTool = hasTool })
	local x, z, t = 0, 13, 0
	local pause = 0.55 - 0.35 * skill
	local function walk(tx, tz, stopAt)
		while math.sqrt((tx - x) ^ 2 + (tz - z) ^ 2) > stopAt and t < 45 do
			local d = math.sqrt((tx - x) ^ 2 + (tz - z) ^ 2)
			x += (tx - x) / d * 16 * 0.05
			z += (tz - z) / d * 16 * 0.05
			t += 0.05
			rules:update(t, x, z)
		end
	end
	while t < 45 and rules.oopsies < 3 do
		local want = rules:craving(t)
		-- A new player sometimes misses that he has changed his mind.
		if math.random() < 0.1 * (1 - skill) then
			want = TrashRules.COLOURS[math.random(3)]
		end
		for _ = 1, if math.random() < 0.35 + 0.65 * skill then rules.capacity else 1 do
			local best, bestD
			for _, piece in rules.ground do
				local d = math.sqrt((piece.x - x) ^ 2 + (piece.z - z) ^ 2)
				if piece.colour == want and (not best or d < bestD) then
					best, bestD = piece, d
				end
			end
			if best then
				walk(best.x, best.z, rules.reach * 0.7)
				t += pause
				rules:act(t, "scoop", best.id, x, z)
			end
		end
		walk(0, 0, 10)
		t += pause
		local stale = #rules.carried > 0 and rules.carried[1].colour ~= rules:craving(t)
		if stale and math.random() < 0.5 + 0.5 * skill then
			rules:act(t, "drop", nil, x, z)
		elseif t < 45 then
			rules:act(t, "feed", nil, x, z)
		end
	end
	return rules
end
local function playPups(skill, hasTool)
	local rules = newPups({ hasTool = hasTool })
	local x, z = -42, 36
	local pressAt
	for t = 0, 45, 0.05 do
		local d = math.sqrt((rules.ring.x - x) ^ 2 + (rules.ring.z - z) ^ 2)
		if d > 1 then
			local step = 16 * rules:speed(t) * (0.8 + 0.18 * skill) * 0.05
			x += (rules.ring.x - x) / d * step
			z += (rules.ring.z - z) / d * step
		end
		for _, event in rules:update(t, x, z) do
			if event.kind == "loose" and math.random() < 0.72 + 0.27 * skill then
				pressAt = t + 0.6 + math.random() * (1.4 - skill)
			elseif event.kind == "sniff" and math.random() < 0.5 * (1 - skill) then
				pressAt = t + 0.8
			elseif event.kind == "tangled" then
				pressAt = nil
			end
		end
		if rules.pressesLeft > 0 then
			if math.random() < 0.25 then
				rules:act(t, "heel", nil, x, z)
			end
		elseif pressAt and t >= pressAt then
			rules:act(t, "heel", nil, x, z)
			pressAt = nil
		end
		if rules.oopsies >= 3 then
			break
		end
	end
	return rules
end
local function survey(play, job, skill, hasTool)
	local n, count, pay, score = 3000, { 0, 0, 0, golden = 0, fired = 0 }, 0, 0
	for _ = 1, n do
		local rules = play(skill, hasTool)
		local result = ShiftRules.result(rules.score, rules.oopsies, job.hearts, rules.oopsies >= 3, 0.3)
		local key = if result.fired then "fired" elseif result.golden then "golden" else result.hearts
		count[key] += 1
		pay += result.share
		score += rules.score
	end
	for key, value in count do
		count[key] = math.floor(value / n * 100 + 0.5)
	end
	print(
		string.format(
			"  %-13s skill %.1f %s  score %4.1f | 1h %2d%%  2h %2d%%  3h %2d%%  golden %2d%%  fired %2d%% | pays %.2fx",
			job.name,
			skill,
			if hasTool then "tool" else "    ",
			score / n,
			count[1],
			count[2],
			count[3],
			count.golden,
			count.fired,
			pay / n
		)
	)
	return count
end
print("how simulated players get on")
for _, skill in { 0, 0.5, 1 } do
	survey(playTrash, trash, skill, false)
end
survey(playTrash, trash, 0.5, true)
for _, skill in { 0, 0.5, 1 } do
	survey(playPups, pups, skill, false)
end
survey(playPups, pups, 0.5, true)

print(`\n{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
