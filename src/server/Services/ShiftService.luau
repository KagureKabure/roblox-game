-- Runs the timer, counts oopsies, decides hearts and pays out. The player's device only
-- reports what they did; every score and biscuit is worked out here.
--
-- To add a job: give JOBS a function that makes its rules. Rules need:
--   score, oopsies, :update(t, x, z), :act(t, kind, arg, x, z), :speed(t), :snapshot()
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local CannonRules = require(Shared.Rules.CannonRules)
local JobConfig = require(Shared.Config.JobConfig)
local Net = require(Shared.Net)
local ParkMap = require(Shared.Config.ParkMap)
local PupRules = require(Shared.Rules.PupRules)
local ShiftRules = require(Shared.Rules.ShiftRules)
local TrashRules = require(Shared.Rules.TrashRules)
local InternService = require(script.Parent.InternService)
local SaveService = require(script.Parent.SaveService)

local WALK_SPEED = 16
local LANDING_TIMEOUT = 30
local MAX_ACTIONS_PER_SECOND = 15

local ShiftService = {}

local active = {} -- player -> shift
local random = Random.new()
local function rng()
	return random:NextNumber()
end

local JOBS = {
	TrashPicker = function(hasTool)
		return TrashRules.new({
			rng = rng,
			spot = function()
				return ParkMap.openSpot(
					rng,
					ParkMap.binny.x,
					ParkMap.binny.z,
					ParkMap.trashRing.min,
					ParkMap.trashRing.max
				)
			end,
			binX = ParkMap.binny.x,
			binZ = ParkMap.binny.z,
			hasTool = hasTool,
		})
	end,
	PupWalker = function(hasTool)
		local start = ParkMap.starts.PupWalker
		return PupRules.new({
			rng = rng,
			spot = function(x, z)
				return ParkMap.openSpot(rng, x, z, 22, 36)
			end,
			x = start.x,
			z = start.z,
			hasTool = hasTool,
			duration = JobConfig.SHIFT_SECONDS,
		})
	end,
}

-- The first three sad bits of trash. Any colour will do and there's no timer.
local function introRules()
	local spots, i = { { -6, 13 }, { 1, 16 }, { 8, 13 } }, 0
	return TrashRules.new({
		rng = rng,
		spot = function()
			i = i % #spots + 1
			return ParkMap.binny.x + spots[i][1], ParkMap.binny.z + spots[i][2]
		end,
		binX = ParkMap.binny.x,
		binZ = ParkMap.binny.z,
		pieces = #spots,
		calm = true,
	})
end

local function rootOf(player)
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function setSpeed(player, scale)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.WalkSpeed ~= WALK_SPEED * scale then
		humanoid.WalkSpeed = WALK_SPEED * scale
	end
end

local function clear(player)
	active[player] = nil
	player:SetAttribute("Job", nil)
	setSpeed(player, 1)
end

-- HIRED, stamped on your forehead where everyone can see it.
local function stamp(character)
	local head = character:WaitForChild("Head", 10)
	if not head or head:FindFirstChild("HiredStamp") then
		return
	end
	local part = Instance.new("Part")
	part.Name = "HiredStamp"
	part.Size = Vector3.new(1, 0.42, 0.05)
	part.Transparency = 1
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CFrame = head.CFrame
		* CFrame.new(0, head.Size.Y * 0.24, -head.Size.Z / 2 - 0.06)
		* CFrame.Angles(0, 0, math.rad(9))
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = head
	weld.Part1 = part
	weld.Parent = part
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 120
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = "HIRED"
	label.TextColor3 = Color3.fromHex("#F78FA9")
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = label.TextColor3
	stroke.Thickness = 5
	stroke.Parent = label
	part.Parent = head
end

local function finish(player, shift, landing)
	local data = SaveService.get(player)
	local job = JobConfig.jobs[shift.jobId]
	local fired = shift.state == "cannon"
	local hasTool = data.tools[shift.jobId] == true
	local result = ShiftRules.result(
		shift.rules.score,
		shift.rules.oopsies,
		job.hearts,
		fired,
		landing and landing.share
	)
	local pay = ShiftRules.pay(job, hasTool, result.share)

	local stats = data.stats
	stats.shifts += 1
	stats.fed += shift.rules.fed or 0
	stats.best[shift.jobId] = math.max(stats.best[shift.jobId] or 0, result.hearts)
	if result.golden then
		stats.golden += 1
	end
	local newStamp = false
	if fired then
		stats.fired += 1
		newStamp = not data.stamps[shift.jobId]
		data.stamps[shift.jobId] = true
		if landing and landing.target == "Pond" then
			stats.pond += 1
		end
	end
	data.biscuits += pay
	data.lastJob = shift.jobId

	clear(player)
	SaveService.changed(player)
	Net.ToClient:FireClient(player, "ShiftEnd", {
		jobId = shift.jobId,
		hearts = result.hearts,
		golden = result.golden,
		fired = result.fired,
		pay = pay,
		oopsies = shift.rules.oopsies,
		landing = landing,
		newStamp = newStamp,
	})
	InternService.offer(player)
end

local function begin(player, jobId, rules, seconds)
	local now = Workspace:GetServerTimeNow()
	local shift = {
		jobId = jobId,
		rules = rules,
		startsAt = now + (if seconds then JobConfig.COUNTDOWN_SECONDS else 0),
		seconds = seconds, -- nil: no timer
		state = "working",
		budget = MAX_ACTIONS_PER_SECOND,
	}
	active[player] = shift
	player:SetAttribute("Job", jobId)
	Net.ToClient:FireClient(player, "ShiftStart", {
		jobId = jobId,
		startsAt = shift.startsAt,
		seconds = seconds,
		state = rules:snapshot(),
	})
end

function ShiftService.isBusy(player): boolean
	return active[player] ~= nil
end

function ShiftService.startShift(player, jobId)
	local data = SaveService.get(player)
	local root = rootOf(player)
	if type(jobId) ~= "string" or not JOBS[jobId] then
		return
	end
	if not data or not root or active[player] or not data.hired or not data.jobs[jobId] then
		return
	end
	local start = ParkMap.starts[jobId]
	if (root.Position - Vector3.new(start.x, root.Position.Y, start.z)).Magnitude > 20 then
		player.Character:PivotTo(CFrame.new(start.x, 4, start.z))
	end
	begin(player, jobId, JOBS[jobId](data.tools[jobId] == true), JobConfig.SHIFT_SECONDS)
end

local function hired(player)
	local data = SaveService.get(player)
	data.hired = true
	clear(player)
	SaveService.changed(player)
	if player.Character then
		task.spawn(stamp, player.Character)
	end
	Net.ToClient:FireClient(player, "Hired")
end

-- Pass on what happened, then see whether it ended the shift.
local function after(player, shift, events)
	if #events > 0 then
		Net.ToClient:FireClient(player, "Shift", events)
	end
	if shift.jobId == "Intro" then
		for _, event in events do
			if event.kind == "fed" then
				SaveService.get(player).biscuits += #event.good
				SaveService.changed(player)
			end
		end
		if shift.rules.fed >= 3 then
			hired(player)
		end
	elseif shift.rules.oopsies >= JobConfig.MAX_OOPSIES then
		shift.state = "cannon"
		shift.firedAt = Workspace:GetServerTimeNow()
		setSpeed(player, 1)
		Net.ToClient:FireClient(player, "Fired", { jobId = shift.jobId })
	end
end

local function onAction(player, kind, arg)
	local shift = active[player]
	local root = rootOf(player)
	if not shift or shift.state ~= "working" or not root or type(kind) ~= "string" then
		return
	end
	if shift.budget < 1 then
		return
	end
	shift.budget -= 1
	local t = Workspace:GetServerTimeNow() - shift.startsAt
	if t < 0 or (shift.seconds and t > shift.seconds) then
		return
	end
	if type(arg) ~= "number" then
		arg = nil
	end
	after(player, shift, shift.rules:act(t, kind, arg, root.Position.X, root.Position.Z))
end

local function onLanded(player, x, z)
	local shift = active[player]
	local root = rootOf(player)
	if not shift or shift.state ~= "cannon" or not root then
		return
	end
	if type(x) ~= "number" or type(z) ~= "number" or x ~= x or z ~= z then
		return
	end
	if Workspace:GetServerTimeNow() - shift.firedAt < CannonRules.MIN_SECONDS then
		return
	end
	local seen = root.Position
	local landing
	if math.sqrt((seen.X - x) ^ 2 + (seen.Z - z) ^ 2) <= CannonRules.SERVER_SLACK then
		landing = CannonRules.landing(ParkMap.targets, x, z)
	end
	finish(player, shift, landing)
end

local function step(dt)
	local now = Workspace:GetServerTimeNow()
	for player, shift in table.clone(active) do
		shift.budget = math.min(shift.budget + MAX_ACTIONS_PER_SECOND * dt, MAX_ACTIONS_PER_SECOND)
		if shift.state == "cannon" then
			if now - shift.firedAt > LANDING_TIMEOUT then
				finish(player, shift, nil)
			end
			continue
		end
		local root = rootOf(player)
		local t = now - shift.startsAt
		if not root or t < 0 then
			continue
		end
		if shift.seconds and t >= shift.seconds then
			finish(player, shift, nil)
		else
			setSpeed(player, shift.rules:speed(t))
			after(player, shift, shift.rules:update(t, root.Position.X, root.Position.Z))
		end
	end
end

-- The player's screen is ready. New players get the intro; everyone else gets to work.
local function onReady(player)
	local data = SaveService.get(player)
	while not data and player.Parent do
		task.wait(0.1)
		data = SaveService.get(player)
	end
	if not data or active[player] then
		return
	end
	SaveService.changed(player)
	if data.hired then
		Net.ToClient:FireClient(player, "Welcome back")
		InternService.offer(player)
	else
		begin(player, "Intro", introRules(), nil)
	end
end

function ShiftService.playerAdded(player)
	local function onCharacter(character)
		local data = SaveService.get(player)
		if data and data.hired then
			stamp(character)
		end
		character:WaitForChild("Humanoid").Died:Connect(function()
			-- Falling over ends the shift. No pay, no fuss. The intro carries on.
			local shift = active[player]
			if shift and shift.jobId ~= "Intro" then
				clear(player)
				Net.ToClient:FireClient(player, "ShiftCancelled")
			end
		end)
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end

function ShiftService.start()
	Net.Ready.OnServerEvent:Connect(onReady)
	Net.StartShift.OnServerEvent:Connect(ShiftService.startShift)
	Net.JobAction.OnServerEvent:Connect(onAction)
	Net.Landed.OnServerEvent:Connect(onLanded)
	Players.PlayerRemoving:Connect(function(player)
		active[player] = nil
	end)
	RunService.Heartbeat:Connect(step)
end

return ShiftService
