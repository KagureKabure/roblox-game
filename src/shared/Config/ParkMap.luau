-- Where everything in Puddle Park goes. Plain numbers in studs, ground at y = 0.
-- The server builds from this, the client animates from it and the rules place trash with it.
local ParkMap = {
	HALF_X = 100,
	HALF_Z = 90,

	spawn = { x = 0, z = 30 },
	binny = { x = 0, z = 0 },
	mailbox = { x = 15, z = -9 },
	bossDesk = { x = 10, z = -4 }, -- where Boss Bun stands

	-- Shots fly towards +x.
	cannon = { x = -78, z = -50, mouthY = 10 },
	targets = {
		Trampoline = { x = 46, z = -26, r = 8, name = "the trampoline" },
		Pudding = { x = 42, z = -74, r = 9, name = "the giant pudding" },
		Pond = { x = 66, z = -50, r = 15, name = "the duck pond" },
	},

	signs = {
		-- yaw turns the sign to face the path, in degrees
		TrashPicker = { x = -15, z = 13, yaw = 20, toolX = -23, toolZ = 13 },
		PupWalker = { x = -53, z = 26, yaw = 55, toolX = -46, toolZ = 17 },
	},
	starts = {
		TrashPicker = { x = 0, z = 13 },
		PupWalker = { x = -42, z = 36 },
	},
	kennel = { x = -69, z = 22, yaw = 235 },
	gate = { x = 92, z = 30 },

	trashRing = { min = 12, max = 36 },

	trees = {
		{ -88, 70 },
		{ -70, 76 },
		{ -30, 78 },
		{ 20, 80 },
		{ 58, 76 },
		{ 86, 72 },
		{ -90, 4 },
		{ -88, -20 },
		{ -84, -78 },
		{ -48, -80 },
		{ -8, -80 },
		{ 88, -80 },
		{ 88, -8 },
		{ -38, -26 },
		{ 72, 52 },
	},
	lampposts = { { 24, 26 }, { -28, 40 }, { 50, 18 }, { -34, 0 } },
	puddles = { { 30, 48, 4 }, { 38, 42, 3 }, { 46, 48, 5 }, { 54, 42, 3.5 }, { 62, 48, 4.5 } },
	benches = { { 12, 50 }, { -14, 54 } },
}

-- Circles that trash and paw prints must stay out of: { x, z, radius }.
local blocked = {}
local function block(x, z, r)
	table.insert(blocked, { x, z, r })
end
block(ParkMap.binny.x, ParkMap.binny.z, 9)
block(ParkMap.mailbox.x, ParkMap.mailbox.z, 5)
block(ParkMap.bossDesk.x, ParkMap.bossDesk.z, 4)
block(ParkMap.cannon.x, ParkMap.cannon.z, 14)
block(ParkMap.kennel.x, ParkMap.kennel.z, 11)
block(ParkMap.gate.x, ParkMap.gate.z, 14)
for _, target in ParkMap.targets do
	block(target.x, target.z, target.r + 4)
end
for _, sign in ParkMap.signs do
	block(sign.x, sign.z, 5)
	block(sign.toolX, sign.toolZ, 5)
end
for _, tree in ParkMap.trees do
	block(tree[1], tree[2], 6)
end
for _, post in ParkMap.lampposts do
	block(post[1], post[2], 3)
end
for _, bench in ParkMap.benches do
	block(bench[1], bench[2], 5)
end
ParkMap.blocked = blocked

function ParkMap.isOpen(x: number, z: number): boolean
	if math.abs(x) > ParkMap.HALF_X - 8 or math.abs(z) > ParkMap.HALF_Z - 8 then
		return false
	end
	for _, circle in blocked do
		if (x - circle[1]) ^ 2 + (z - circle[2]) ^ 2 < circle[3] ^ 2 then
			return false
		end
	end
	return true
end

-- A random open spot between `min` and `max` studs from a point. `rng` returns 0 to 1.
function ParkMap.openSpot(rng: () -> number, x: number, z: number, min: number, max: number): (number, number)
	for _ = 1, 60 do
		local angle = rng() * math.pi * 2
		local distance = min + rng() * (max - min)
		local sx, sz = x + math.cos(angle) * distance, z + math.sin(angle) * distance
		if ParkMap.isOpen(sx, sz) then
			return sx, sz
		end
	end
	return ParkMap.spawn.x, ParkMap.spawn.z
end

return ParkMap
