-- Builds Puddle Park: everything that stays put. Anything with a face is drawn by the
-- client instead (client/Controllers/WorldController), so it can blink and wobble.
--
-- If a Park is already in Workspace this leaves it alone. `lune run tools/build` puts one
-- in the place file, so you can see it, and move trees about, without pressing Play.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local JobConfig = require(ReplicatedStorage.Shared.Config.JobConfig)
local Palette = require(ReplicatedStorage.Shared.Config.Palette)
local ParkMap = require(ReplicatedStorage.Shared.Config.ParkMap)
local Shapes = require(ReplicatedStorage.Shared.Shapes)

local ParkService = {}

local random = Random.new(7) -- the same flowers every time
local park

local function at(x, y, z)
	return CFrame.new(x, y, z)
end

local function group(name)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = park
	return model
end

-- A flat path with round ends.
local function path(x1, z1, x2, z2, width, parent)
	local a, b = Vector3.new(x1, 0.06, z1), Vector3.new(x2, 0.06, z2)
	Shapes.part(
		"Block",
		Vector3.new(width, 0.12, (b - a).Magnitude),
		CFrame.lookAt((a + b) / 2, b),
		Palette.Sand,
		parent
	)
	for _, point in { a, b } do
		Shapes.pillar(0.13, width, CFrame.new(point), Palette.Sand, parent)
	end
end

local function text(part, face, words, colour, name)
	local gui = Instance.new("SurfaceGui")
	gui.Name = name or "Words"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0.3
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(0.06, 0.08)
	label.Size = UDim2.fromScale(0.88, 0.84)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = colour
	label.Text = words
	label.Parent = gui
	return label
end

local function prompt(name, part, action, object, jobId)
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = 0
	p.MaxActivationDistance = 11
	p.RequiresLineOfSight = false
	p:SetAttribute("Job", jobId)
	p.Parent = part
	return p
end

local function ground()
	local model = group("Ground")
	local grass =
		Shapes.solid(Shapes.part("Block", Vector3.new(420, 4, 400), at(0, -2, 0), Palette.Mint, model))
	grass.Name = "Grass"
	grass.Material = Enum.Material.SmoothPlastic

	Shapes.pillar(0.2, 34, at(0, 0.1, 0), Palette.Sand, model)
	path(0, 0, 0, 62, 9, model)
	path(0, 30, -50, 36, 7, model)
	path(0, 30, 96, 30, 7, model)
	path(0, 0, -60, -50, 6, model)
	path(0, 0, 46, -50, 6, model)

	-- Softer patches so the lawn isn't one flat colour.
	for _ = 1, 16 do
		local width = random:NextNumber(14, 34)
		local x, z = random:NextNumber(-95, 95), random:NextNumber(-85, 85)
		local patch =
			Shapes.pillar(0.05, width, at(x, 0.02, z), Palette.Mint:Lerp(Palette.MintDeep, 0.28), model)
		patch.CastShadow = false
	end

	-- Hills behind the hedge, so the world doesn't stop dead.
	for _, hill in
		{
			{ -60, -150, 150, 46 },
			{ 50, -160, 180, 58 },
			{ 160, -60, 120, 40 },
			{ -165, 10, 130, 50 },
			{ -90, 155, 150, 40 },
			{ 70, 160, 170, 48 },
			{ 165, 90, 110, 36 },
			{ -150, -100, 110, 40 },
		}
	do
		Shapes.part(
			"Ball",
			Vector3.new(hill[3], hill[4], hill[3] * 0.7),
			at(hill[1], -2, hill[2]),
			Palette.Mint:Lerp(Palette.Sky, 0.35),
			model
		)
	end
end

local function hedge()
	local model = group("Hedge")
	local hx, hz = ParkMap.HALF_X, ParkMap.HALF_Z
	local function bush(x, z)
		local w = random:NextNumber(9, 12)
		local colour = Palette.MintDeep:Lerp(Palette.Mint, random:NextNumber(0, 0.45))
		Shapes.part("Ball", Vector3.new(w, random:NextNumber(7, 10), w), at(x, 2, z), colour, model)
	end
	for x = -hx, hx, 7 do
		bush(x, -hz)
		bush(x, hz)
	end
	for z = -hz, hz, 7 do
		bush(-hx, z)
		if math.abs(z - ParkMap.gate.z) > 10 then
			bush(hx, z)
		end
	end
	for _, wall in
		{
			{ 0, -hz, hx * 2, 2 },
			{ 0, hz, hx * 2, 2 },
			{ -hx, 0, 2, hz * 2 },
			{ hx, 0, 2, hz * 2 },
		}
	do
		Shapes.collider(Vector3.new(wall[3], 120, wall[4]), at(wall[1], 60, wall[2]), model)
	end
end

local function trees()
	local model = group("Trees")
	for i, spot in ParkMap.trees do
		local tall = random:NextNumber(0.9, 1.25)
		local base = at(spot[1], 0, spot[2]) * CFrame.Angles(0, 0, math.rad(random:NextNumber(-4, 4)))
		Shapes.solid(Shapes.pillar(8 * tall, 2, base * at(0, 4 * tall, 0), Palette.CocoaSoft, model))
		local leaf = if i % 4 == 0 then Palette.Strawberry else Palette.MintDeep
		for _, puff in
			{ { 0, 11, 0, 11 }, { 3.2, 9.4, 1, 7.5 }, { -3.2, 9.2, -1, 7.5 }, { 0.4, 14, 0.3, 7.5 } }
		do
			local colour = leaf:Lerp(Palette.Cream, random:NextNumber(0, 0.18))
			Shapes.part(
				"Ball",
				Vector3.new(puff[4], puff[4] * 0.86, puff[4]),
				base * at(puff[1], puff[2] * tall, puff[3]),
				colour,
				model
			)
		end
	end
	-- Flowers grow in little groups, with a round bush now and then.
	for patch = 1, 46 do
		local cx, cz = random:NextNumber(-90, 90), random:NextNumber(-80, 80)
		if not ParkMap.isOpen(cx, cz) or math.abs(cx) < 9 or math.abs(cz - 32) < 7 then
			continue
		end
		if patch % 6 == 0 then
			for _, puff in { { 0, 0, 5 }, { 2.4, 0.8, 3.6 }, { -2.2, -0.6, 3.8 } } do
				local colour = Palette.MintDeep:Lerp(Palette.Mint, random:NextNumber(0, 0.5))
				Shapes.part(
					"Ball",
					Vector3.new(puff[3], puff[3] * 0.85, puff[3]),
					at(cx + puff[1], puff[3] * 0.25, cz + puff[2]),
					colour,
					model
				)
			end
			continue
		end
		local petal = ({ Palette.Strawberry, Palette.Cream, Palette.Sky, Palette.Butter })[random:NextInteger(
			1,
			4
		)]
		for _ = 1, random:NextInteger(3, 5) do
			local x, z = cx + random:NextNumber(-3, 3), cz + random:NextNumber(-3, 3)
			local size = random:NextNumber(1.3, 2)
			local stem = at(x, 0, z)
				* CFrame.Angles(math.rad(random:NextNumber(4, 24)), random:NextNumber(0, 6), 0)
			Shapes.pillar(size * 0.6, 0.22, stem * at(0, size * 0.3, 0), Palette.MintDeep, model)
			Shapes.part(
				"Ball",
				Vector3.new(size, size * 0.3, size),
				stem * at(0, size * 0.6, 0),
				petal,
				model
			)
			Shapes.part(
				"Ball",
				Vector3.new(size * 0.42, size * 0.4, size * 0.42),
				stem * at(0, size * 0.68, 0),
				Palette.Honey,
				model
			)
		end
	end
end

local function water()
	local model = group("Water")
	local pond = ParkMap.targets.Pond
	Shapes.pillar(0.5, pond.r * 2 + 5, at(pond.x, 0.15, pond.z), Palette.Sand, model)
	local surface = Shapes.pillar(0.56, pond.r * 2, at(pond.x, 0.16, pond.z), Palette.Sky, model)
	surface.Name = "PondSurface"
	surface.Transparency = 0.1
	for i = 1, 9 do
		local angle = i / 9 * math.pi * 2
		local size = random:NextNumber(2, 3.4)
		Shapes.part(
			"Ball",
			Vector3.new(size, size * 0.6, size),
			at(pond.x + math.cos(angle) * (pond.r + 1.6), 0.4, pond.z + math.sin(angle) * (pond.r + 1.6)),
			Palette.Cream,
			model
		)
	end
	for _, pad in { { 6, 5 }, { -7, 3 }, { -3, -8 } } do
		Shapes.pillar(0.12, 3, at(pond.x + pad[1], 0.5, pond.z + pad[2]), Palette.MintDeep, model)
	end
	for i, puddle in ParkMap.puddles do
		local part = Shapes.pillar(0.14, puddle[3] * 2, at(puddle[1], 0.1, puddle[2]), Palette.Sky, model)
		part.Name = "Puddle" .. i
	end
end

local function targets()
	local model = group("Targets")
	local tramp = ParkMap.targets.Trampoline
	for i = 1, 6 do
		local angle = i / 6 * math.pi * 2
		Shapes.pillar(
			2.4,
			0.9,
			at(tramp.x + math.cos(angle) * (tramp.r - 1), 1.2, tramp.z + math.sin(angle) * (tramp.r - 1)),
			Palette.Cream,
			model
		)
	end
	Shapes.pillar(1, tramp.r * 2, at(tramp.x, 2.3, tramp.z), Palette.StrawberryDeep, model)
	local mat =
		Shapes.solid(Shapes.pillar(1.1, tramp.r * 2 - 2.4, at(tramp.x, 2.34, tramp.z), Palette.Sky, model))
	mat.Name = "TrampolineMat"

	local pudding = ParkMap.targets.Pudding
	Shapes.solid(Shapes.pillar(0.8, pudding.r * 2 + 5, at(pudding.x, 0.4, pudding.z), Palette.Cream, model))
	Shapes.solid(Shapes.pillar(7, pudding.r * 2 - 2, at(pudding.x, 4, pudding.z), Palette.Honey, model)).Transparency =
		1
end

local function signs()
	local model = group("Signs")
	for jobId, spot in ParkMap.signs do
		local job = JobConfig.jobs[jobId]
		local lean = CFrame.Angles(0, 0, math.rad(if job.order % 2 == 0 then 3 else -3))
		local base = at(spot.x, 0, spot.z) * CFrame.Angles(0, math.rad(spot.yaw), 0) * lean
		Shapes.solid(Shapes.pillar(5, 0.8, base * at(-2.6, 2.5, 0), Palette.CocoaSoft, model))
		Shapes.solid(Shapes.pillar(5, 0.8, base * at(2.6, 2.5, 0), Palette.CocoaSoft, model))
		Shapes.roundBox(
			Vector3.new(8, 4, 1),
			0.45,
			base * at(0, 5.6, 0),
			if jobId == "PupWalker" then Palette.Strawberry else Palette.Butter,
			model
		)
		local board =
			Shapes.part("Block", Vector3.new(7.2, 3.3, 0.1), base * at(0, 5.6, 0.5), Palette.Cream, model)
		board.Name = "Sign" .. jobId
		board.Transparency = 1
		text(board, Enum.NormalId.Back, job.name, Palette.Cocoa)
		prompt("Sign", board, "Start shift", job.name, jobId)

		-- The tool, waiting on a little round table.
		local table_ = at(spot.toolX, 0, spot.toolZ)
		Shapes.solid(Shapes.pillar(2.4, 1, table_ * at(0, 1.2, 0), Palette.CocoaSoft, model))
		Shapes.solid(Shapes.pillar(0.5, 4, table_ * at(0, 2.5, 0), Palette.Cream, model))
		local top = Shapes.pillar(0.1, 3.4, table_ * at(0, 2.8, 0), Palette.Butter, model)
		top.Name = "Tool" .. jobId
		prompt("Tool", top, "Look", job.tool.name, jobId)
		if jobId == "TrashPicker" then
			for _, side in { -1, 1 } do
				local arm = table_ * at(side * 0.45, 4.3, 0) * CFrame.Angles(0, 0, math.rad(side * 10))
				Shapes.pillar(3, 0.35, arm, Palette.SkyDeep, model)
				Shapes.part(
					"Ball",
					Vector3.new(0.9, 0.6, 0.5),
					arm * at(-side * 0.2, 1.6, 0),
					Palette.StrawberryDeep,
					model
				)
			end
		else
			for i = 1, 3 do
				local colour = ({ Palette.StrawberryDeep, Palette.Honey, Palette.SkyDeep })[i]
				Shapes.pillar(0.35, 2.4 - i * 0.4, table_ * at(0, 2.75 + i * 0.35, 0), colour, model)
			end
		end
	end
end

local function kennel()
	local model = group("Kennel")
	local base = at(ParkMap.kennel.x, 0, ParkMap.kennel.z) * CFrame.Angles(0, math.rad(ParkMap.kennel.yaw), 0)
	Shapes.roundBox(Vector3.new(11, 8, 9), 1.2, base * at(0, 4, 0), Palette.Cream, model)
	Shapes.part("Ball", Vector3.new(15, 8, 12.5), base * at(0, 8.4, 0), Palette.Strawberry, model)
	Shapes.part("Ball", Vector3.new(1.6, 1.6, 1.6), base * at(0, 12.6, 0), Palette.Butter, model)
	-- Front is towards -z.
	Shapes.part("Ball", Vector3.new(4.6, 6, 1), base * at(0, 2.9, -4.4), Palette.Cocoa, model)
	local plate =
		Shapes.part("Ball", Vector3.new(4, 1.5, 0.6), base * at(0, 6.6, -4.9), Palette.Butter, model)
	plate.Name = "KennelPlate"
end

local function cannonBase()
	local model = group("CannonBase")
	local spot = ParkMap.cannon
	Shapes.pillar(0.4, 20, at(spot.x, 0.1, spot.z), Palette.Sand, model)
	Shapes.solid(Shapes.pillar(1.2, 9, at(spot.x, 0.6, spot.z), Palette.Cream, model))
	Shapes.solid(Shapes.pillar(1, 7, at(spot.x, 1.5, spot.z), Palette.StrawberryDeep, model))
end

local function benchesAndPosts()
	local model = group("Benches")
	for _, spot in ParkMap.benches do
		local base = at(spot[1], 0, spot[2])
		Shapes.roundBox(Vector3.new(7, 0.8, 2.4), 0.35, base * at(0, 1.9, 0), Palette.Strawberry, model)
		Shapes.roundBox(Vector3.new(7, 2, 0.8), 0.35, base * at(0, 3.5, 1.2), Palette.Strawberry, model)
		for _, x in { -2.6, 2.6 } do
			Shapes.pillar(1.8, 0.8, base * at(x, 0.9, 0), Palette.CocoaSoft, model)
			local seat = Instance.new("Seat")
			seat.Anchored = true
			seat.Transparency = 1
			seat.Size = Vector3.new(2, 0.4, 2)
			seat.CFrame = base * at(x * 0.6, 2.3, -0.2)
			seat.Parent = model
		end
	end
	-- Things the client draws still need something solid underneath.
	local solids = group("Solids")
	Shapes.collider(Vector3.new(5, 5, 5), at(ParkMap.binny.x, 2.5, ParkMap.binny.z), solids).Name =
		"BinnySolid"
	Shapes.collider(Vector3.new(2, 4, 2), at(ParkMap.mailbox.x, 2, ParkMap.mailbox.z), solids)
	for _, post in ParkMap.lampposts do
		Shapes.collider(Vector3.new(1.2, 9, 1.2), at(post[1], 4.5, post[2]), solids)
	end
end

-- The way to Snack Street. You can smell waffles but you can't get in yet.
local function ribbonGate()
	local model = group("RibbonGate")
	local gate = at(ParkMap.gate.x, 0, ParkMap.gate.z) * CFrame.Angles(0, math.rad(90), 0) -- faces the park (-x)
	for _, side in { -1, 1 } do
		Shapes.solid(Shapes.pillar(12, 2.4, gate * at(side * 8, 6, 0), Palette.Cream, model))
		for stripe = 1, 3 do
			Shapes.pillar(1.1, 2.5, gate * at(side * 8, stripe * 3 - 0.6, 0), Palette.Strawberry, model)
		end
		Shapes.part("Ball", Vector3.new(3.4, 3.4, 3.4), gate * at(side * 8, 12.6, 0), Palette.Butter, model)
	end
	Shapes.roundBox(Vector3.new(18, 4, 1.4), 0.6, gate * at(0, 14.4, 0), Palette.Strawberry, model)
	local board =
		Shapes.part("Block", Vector3.new(16.6, 3.2, 0.1), gate * at(0, 14.4, -0.72), Palette.Cream, model)
	board.Transparency = 1
	text(board, Enum.NormalId.Front, "Snack Street", Palette.Cream)

	local ribbon =
		Shapes.part("Block", Vector3.new(15, 1.6, 0.3), gate * at(0, 4, 0), Palette.StrawberryDeep, model)
	prompt("Ribbon", ribbon, "Sniff", "Snack Street", nil)
	for _, side in { -1, 1 } do
		Shapes.part(
			"Ball",
			Vector3.new(3.4, 2.2, 0.9),
			gate * at(side * 1.7, 4.5, -0.3) * CFrame.Angles(0, 0, math.rad(side * 20)),
			Palette.StrawberryDeep,
			model
		)
		Shapes.part(
			"Ball",
			Vector3.new(1, 3.4, 0.5),
			gate * at(side * 0.9, 2.4, -0.3) * CFrame.Angles(0, 0, math.rad(side * 16)),
			Palette.StrawberryDeep,
			model
		)
	end
	Shapes.part("Ball", Vector3.new(1.4, 1.4, 1.2), gate * at(0, 4.3, -0.5), Palette.Strawberry, model)
	Shapes.collider(Vector3.new(16, 40, 1), gate * at(0, 20, 0.5), model)

	-- What's behind it: shutters down, and one giant waffle giving the game away.
	path(100, 30, 150, 30, 9, model)
	for i, shop in
		{
			{ 118, 8, 13, Palette.Butter },
			{ 122, 54, 16, Palette.Sky },
			{ 142, 6, 18, Palette.Strawberry },
			{ 146, 56, 14, Palette.Mint },
		}
	do
		local lean = CFrame.Angles(0, 0, math.rad(if i % 2 == 0 then 2.5 else -2.5))
		local base = at(shop[1], 0, shop[2]) * lean
		Shapes.roundBox(
			Vector3.new(16, shop[3], 14),
			2,
			base * at(0, shop[3] / 2, 0),
			shop[4]:Lerp(Palette.Cream, 0.3),
			model
		)
		Shapes.part("Ball", Vector3.new(19, 6, 17), base * at(0, shop[3], 0), shop[4], model)
	end
	local waffle = at(132, 15, 32) * CFrame.Angles(0, math.rad(90), 0)
	Shapes.part(
		"Cylinder",
		Vector3.new(2, 15, 15),
		waffle * CFrame.Angles(0, math.rad(90), 0),
		Palette.Caramel,
		model
	)
	for i = -2, 2 do
		local length = math.sqrt(7.2 ^ 2 - (i * 2.6) ^ 2) * 2
		Shapes.part("Block", Vector3.new(0.7, length, 2.5), waffle * at(i * 2.6, 0, 0), Palette.Honey, model)
		Shapes.part("Block", Vector3.new(length, 0.7, 2.5), waffle * at(0, i * 2.6, 0), Palette.Honey, model)
	end
	Shapes.pillar(9, 2, at(132, 4, 32), Palette.CocoaSoft, model)

	local steam = Instance.new("ParticleEmitter")
	steam.Texture = "rbxasset://textures/particles/smoke_main.dds"
	steam.Color = ColorSequence.new(Palette.Cream)
	steam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.75),
		NumberSequenceKeypoint.new(1, 1),
	})
	steam.Size = NumberSequence.new(2, 6)
	steam.Lifetime = NumberRange.new(4, 6)
	steam.Rate = 3
	steam.Speed = NumberRange.new(2, 3)
	steam.Acceleration = Vector3.new(-1.5, 0.6, 0) -- drifts into the park
	steam.Parent = ribbon
end

local function spawnPoint()
	local pad = Instance.new("SpawnLocation")
	pad.Anchored = true
	pad.Size = Vector3.new(8, 0.2, 8)
	pad.CFrame = at(ParkMap.spawn.x, 0.1, ParkMap.spawn.z) -- facing Binny
	pad.Transparency = 1
	pad.CanCollide = false
	pad.Neutral = true
	pad.Duration = 0
	pad.Parent = park
end

function ParkService.build()
	local existing = Workspace:FindFirstChild("Park")
	if existing then
		return existing
	end
	park = Instance.new("Model")
	park.Name = "Park"
	ground()
	hedge()
	trees()
	water()
	targets()
	signs()
	kennel()
	cannonBase()
	benchesAndPosts()
	ribbonGate()
	spawnPoint()
	park.Parent = Workspace
	return park
end

return ParkService
