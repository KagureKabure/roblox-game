-- Everyone who lives in the park: Binny, Boss Bun, the duck, and all the furniture with a face.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local JobConfig = require(ReplicatedStorage.Shared.Config.JobConfig)
local Motion = require(ReplicatedStorage.Shared.Motion)
local Palette = require(ReplicatedStorage.Shared.Config.Palette)
local ParkMap = require(ReplicatedStorage.Shared.Config.ParkMap)
local Characters = require(script.Parent.Parent.Characters)
local Juice = require(script.Parent.Parent.Juice)
local Puppet = require(script.Parent.Parent.Puppet)
local Sounds = require(script.Parent.Parent.Sounds)
local State = require(script.Parent.Parent.State)
local Ui = require(script.Parent.Parent.Ui)

local World = {}

local function spot(place): Vector3
	return Vector3.new(place.x, 0, place.z)
end
local function face(position: Vector3, towards: Vector3): CFrame
	return CFrame.lookAt(position, Vector3.new(towards.X, position.Y, towards.Z))
end

local HOME = spot(ParkMap.bossDesk)
local SOUTH = Vector3.new(0, 0, 500)

World.binny = Puppet.new(Characters.Binny, 0.85)
World.binny.cf = face(spot(ParkMap.binny), SOUTH)
World.boss = Puppet.new(Characters.BossBun)
World.boss.cf = face(HOME, spot(ParkMap.spawn))
World.mailbox = Puppet.new(Characters.Mailbox)
World.mailbox.cf = face(spot(ParkMap.mailbox), spot(ParkMap.spawn))
World.cannon = Puppet.new(Characters.Cannon)
World.cannon.cf = face(spot(ParkMap.cannon) + Vector3.new(0, 1.6, 0), spot(ParkMap.cannon) + Vector3.xAxis)
World.cannon:setMood("sleepy")
World.pudding = Puppet.new(Characters.Pudding)
World.pudding.cf = face(spot(ParkMap.targets.Pudding), spot(ParkMap.binny))
local duck = Puppet.new(Characters.LonelyDuck)

local lampposts = {}
for i, place in ParkMap.lampposts do
	local post = Puppet.new(Characters.Lamppost)
	post.cf = face(Vector3.new(place[1], 0, place[2]), SOUTH)
	lampposts[i] = { puppet = post, bend = 0 }
end

-- Binny opens up. He shuts again by himself.
local lidUntil = 0
function World.openLid(seconds: number)
	lidUntil = os.clock() + seconds
end
function World.binnyMouth(): Vector3
	return World.binny.cf.Position + Vector3.new(0, 4 * World.binny.scale, 0)
end

-- Bucket-sized when you're new, wheelie-bin-sized after about 40 shifts.
function World.setShifts(shifts: number)
	World.binny.scale = 0.85 + 0.65 * math.min(shifts / 40, 1)
end

function World.sendBossHome()
	if (World.boss.cf.Position - HOME).Magnitude > 2 then
		World.boss:hopTo(HOME, 1.2, 4, 1.5)
	end
	World.boss:lookAt(spot(ParkMap.spawn))
	World.boss:setMood("happy")
end

------------------------------------------------------------------ signs
local arrows = {}
-- Signs say what they'd do for you.
function World.updateSigns()
	local data = State.data
	local park = Workspace:FindFirstChild("Park")
	if not data or not park then
		return
	end
	for jobId, job in JobConfig.jobs do
		local sign = park:FindFirstChild("Sign" .. jobId, true)
		local tool = park:FindFirstChild("Tool" .. jobId, true)
		local owned, hasTool = data.jobs[jobId], data.tools[jobId]
		local toolPrice = JobConfig.toolPrice(jobId)
		local line = if owned
			then `{job.pay * (if hasTool then 1 + job.tool.bonus else 1)} biscuits a shift`
			else `New job! {job.price} biscuits`
		sign.Words.Label.Text = `{job.name}\n{line}`
		sign.Sign.ActionText = if owned then "Start shift" else `Get hired: {job.price} biscuits`
		tool.Tool.ActionText = if hasTool then "Admire" else `Buy: {toolPrice} biscuits`

		-- A bouncing arrow over anything new you can afford.
		for key, want in
			{
				[sign] = not owned and data.biscuits >= job.price,
				[tool] = owned and not hasTool and data.biscuits >= toolPrice,
			}
		do
			want = want and data.hired
			if want and not arrows[key] then
				arrows[key] = Ui.make("BillboardGui", {
					Size = UDim2.fromOffset(60, 60),
					AlwaysOnTop = true,
					LightInfluence = 0,
					Adornee = key,
					Parent = key,
				}, {
					Ui.make("TextLabel", {
						Size = UDim2.fromScale(1, 1),
						Text = "▼",
						TextSize = 50,
						TextColor3 = Palette.StrawberryDeep,
					}, {
						Ui.make("UIStroke", { Color = Palette.Cream, Thickness = 3 }),
					}),
				})
			elseif not want and arrows[key] then
				arrows[key]:Destroy()
				arrows[key] = nil
			end
		end
	end
end

------------------------------------------------------------------ every frame
local time_ = 0
local inPuddle, wasLow, wasSitting
local lastQuack = 0

local function nearestPlayer(to: Vector3): (Vector3?, number)
	local best, bestDistance = nil, math.huge
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			local distance = (root.Position - to).Magnitude
			if distance < bestDistance then
				best, bestDistance = root.Position, distance
			end
		end
	end
	return best, bestDistance
end

function World.step(dt: number)
	time_ += dt
	ProximityPromptService.Enabled = State.jobId == nil and not State.cutscene
	for _, arrow in arrows do
		arrow.StudsOffsetWorldSpace = Vector3.new(0, 5 + math.abs(math.sin(time_ * 4)) * 1.2, 0)
	end

	-- Binny's lid.
	local open = if os.clock() < lidUntil then 1 else 0
	World._lid = (World._lid or 0) + (open - (World._lid or 0)) * Motion.damp(16, dt)
	World.binny.pose.lid = CFrame.Angles(math.rad(62) * World._lid, 0, 0)

	-- Ears flick, the pudding never quite keeps still.
	local flick = math.max(0, math.sin(time_ * 0.9) - 0.96) * 12
	World.boss.pose.earL = CFrame.Angles(0, 0, flick)
	World.mailbox.pose.flag = CFrame.Angles(0, 0, math.sin(time_ * 2) * 0.05)

	-- The duck goes round and round, on its own.
	local pond = ParkMap.targets.Pond
	local angle = time_ * 0.16
	local at = Vector3.new(
		pond.x + math.cos(angle) * 9,
		0.2 + math.sin(time_ * 2) * 0.08,
		pond.z + math.sin(angle) * 9
	)
	duck.cf = CFrame.lookAt(at, at + Vector3.new(-math.sin(angle), 0, math.cos(angle)))

	-- Lampposts bend down to look at you.
	for _, post in lampposts do
		local base = post.puppet.cf.Position
		local who, distance = nearestPlayer(base)
		local near = who ~= nil and distance < 14
		post.bend += ((if near then 1 else 0) - post.bend) * Motion.damp(5, dt)
		if near then
			post.puppet:lookAt(who, dt)
		end
		post.puppet.pose.top = CFrame.Angles(-math.rad(48) * post.bend, 0, 0)
	end

	local root = State.root()
	if not root then
		return
	end
	local p = root.Position

	-- Mailboxes open their mouths and hope.
	local hoping = (p - World.mailbox.cf.Position).Magnitude < 9
	if hoping ~= World._hoping then
		World._hoping = hoping
		World.mailbox:setMood(if hoping then "shocked" else "happy")
	end
	if (p - duck.cf.Position).Magnitude < 10 and time_ - lastQuack > 6 then
		lastQuack = time_
		duck:squash()
		task.spawn(Juice.say, duck, "Quack?", 1.2, 1.3)
	end

	-- Each puddle has its own note, so friends can play a tune.
	local low = p.Y < 4.2
	local puddleNow
	for i, puddle in ParkMap.puddles do
		if low and (p.X - puddle[1]) ^ 2 + (p.Z - puddle[2]) ^ 2 < puddle[3] ^ 2 then
			puddleNow = i
		end
	end
	if puddleNow and (puddleNow ~= inPuddle or not wasLow) then
		Sounds.combo(puddleNow)
		Juice.burst(Vector3.new(p.X, 0.5, p.Z), { Palette.Sky }, 6, 10)
	end
	inPuddle, wasLow = puddleNow, low

	local humanoid = State.humanoid()
	local sitting = humanoid ~= nil and humanoid.Sit
	if sitting and not wasSitting then
		Juice.float("ahhh", p + Vector3.new(0, 3, 0), Palette.Cream, 1.6)
		Sounds.play("squeak", 0.5)
	end
	wasSitting = sitting

	-- The trampoline is always a trampoline.
	local tramp = ParkMap.targets.Trampoline
	if
		not State.cutscene
		and (p.X - tramp.x) ^ 2 + (p.Z - tramp.z) ^ 2 < (tramp.r - 1) ^ 2
		and p.Y < 6.6
		and p.Y > 4
	then
		if root.AssemblyLinearVelocity.Y < 2 then
			root.AssemblyLinearVelocity =
				Vector3.new(root.AssemblyLinearVelocity.X, 85, root.AssemblyLinearVelocity.Z)
			Sounds.play("boing")
			Juice.burst(Vector3.new(p.X, 3, p.Z), { Palette.Butter, Palette.Strawberry }, 5, 12)
		end
	end
end

return World
