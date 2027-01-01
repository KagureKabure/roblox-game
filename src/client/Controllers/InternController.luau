-- Interns on screen, for every player in the server: they follow, nap, panic and bring leaves.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local InternConfig = require(ReplicatedStorage.Shared.Config.InternConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Palette = require(ReplicatedStorage.Shared.Config.Palette)
local PupRules = require(ReplicatedStorage.Shared.Rules.PupRules)
local Characters = require(script.Parent.Parent.Characters)
local Follower = require(script.Parent.Parent.Follower)
local Juice = require(script.Parent.Parent.Juice)
local Puppet = require(script.Parent.Parent.Puppet)
local Sounds = require(script.Parent.Parent.Sounds)
local State = require(script.Parent.Parent.State)
local Hud = require(script.Parent.HudController)
local World = require(script.Parent.WorldController)

local SLEEP_AFTER = 20
local SLOTS = { Vector3.new(-2.8, 0, 4.2), Vector3.new(2.8, 0, 4.2), Vector3.new(0, 0, 6) }
local ON_YOUR_SHOES = { Vector3.new(-1.1, 0, -1.3), Vector3.new(1.1, 0, -1.3), Vector3.new(0, 0, 1.6) }
local PUP_ROOM = Vector3.new(0, 0, 6.5) -- hang back while there are puppies about

local Interns = {}

local teams = {} -- player -> { interns = { id -> member }, pups, stillSince, lastSpot }
local applicant = nil -- { id, member }

local function member(id: string, position: Vector3)
	return {
		id = id,
		follower = Follower.new(Puppet.new(Characters[id]), position),
		leafAt = os.clock() + 40 + math.random() * 50,
		panicUntil = 0,
		calmUntil = 0,
	}
end

local function wake(m)
	if m.asleep then
		m.asleep = false
		m.follower.puppet:setMood("happy")
		if m.snore then
			m.snore:Destroy()
			m.snore = nil
		end
	end
end

local function dropTeam(player)
	local team = teams[player]
	if team then
		for _, m in team.interns do
			m.follower.puppet:destroy()
		end
		for _, pup in team.pups do
			pup.puppet:destroy()
		end
		teams[player] = nil
	end
end

-- Someone wants a job. They run up, and then the résumé appears.
function Interns.apply(id: string)
	while State.jobId or State.cutscene or State.reporting or Hud.cardIsOpen() do
		task.wait(0.2)
	end
	local root = State.root()
	if applicant or not root or (State.data and #State.data.interns >= InternConfig.DESKS) then
		return
	end
	-- Ahead and to the left as the camera sees it: clear of your own back, and of the résumé.
	local p = Vector3.new(root.Position.X, 0, root.Position.Z)
	local _, yaw = Workspace.CurrentCamera.CFrame:ToOrientation()
	local view = CFrame.new(p) * CFrame.Angles(0, yaw, 0)
	local mine = member(id, (view * CFrame.new(-7, 0, -18)).Position)
	applicant = mine
	local puppet = mine.follower.puppet
	puppet:hopTo((view * CFrame.new(-4.5, 0, -2.5)).Position, 1.2, 5, 1.2)
	mine.follower.position = puppet.cf.Position
	puppet:lookAt(p)
	puppet:setMood("worried")
	puppet:squash()
	if applicant ~= mine then
		return -- a shift started in the meantime; they'll ask again after
	end
	Hud.showResume(id, function()
		Net.Hire:FireServer()
	end)
end

function Interns.dismissApplicant()
	if applicant then
		applicant.follower.puppet:destroy()
		applicant = nil
	end
end

function Interns.hired(id: string)
	local team = teams[State.player]
	if applicant and applicant.id == id and team then
		if team.interns[id] then
			team.interns[id].follower.puppet:destroy()
		end
		team.interns[id] = applicant
		applicant = nil
	end
	local m = team and team.interns[id]
	if m then
		local puppet = m.follower.puppet
		puppet:feel("proud", 3)
		puppet:squash(1.3)
		Sounds.play("golden", 1.2)
		Juice.burst(
			puppet.cf.Position + Vector3.new(0, 2, 0),
			{ Palette.Strawberry, Palette.Butter, Palette.Sky },
			10
		)
		task.spawn(Juice.say, puppet, "I won’t let you down. Probably.", 2, 1.4)
	end
end

function Interns.earned(list)
	local team = teams[State.player]
	for _, pay in list do
		local m = team and team.interns[pay.id]
		if m then
			m.follower.puppet:squash(0.7)
			Juice.float(
				`+{pay.biscuits} 🍪`,
				m.follower.position + Vector3.new(0, 4, 0),
				Palette.Caramel,
				1.6
			)
		end
	end
end

-- A tiny sign each, after a golden shift.
function Interns.goodJob()
	local team = teams[State.player]
	for _, m in team and team.interns or {} do
		m.follower.puppet:feel("proud", 4)
		Juice.sign(m.follower.puppet, "good job", 4, Palette.Butter)
	end
end

local function stepTeam(player, team, root, dt: number)
	local now = os.clock()
	local p = root.Position
	local ground = Vector3.new(p.X, 0, p.Z)
	local _, yaw = root.CFrame:ToOrientation()
	local frame = CFrame.new(ground) * CFrame.Angles(0, yaw, 0)

	if not team.lastSpot or (team.lastSpot - ground).Magnitude > 1 then
		team.lastSpot, team.stillSince = ground, now
	end
	local job = player:GetAttribute("Job")
	local napping = job == nil and now - team.stillSince > SLEEP_AFTER
	local room = if job == "PupWalker" then PUP_ROOM else Vector3.zero

	local i = 0
	for _, m in team.interns do
		i += 1
		local puppet, position = m.follower.puppet, m.follower.position
		local slot = SLOTS[(i - 1) % #SLOTS + 1]
		local goal, rate = (frame * CFrame.new(slot + room)).Position, 4 - i * 0.4

		-- Boss Bun! Look busy! Run in a circle!
		local bossDistance = (position - World.boss.cf.Position).Magnitude
		if bossDistance < 8 and now > m.calmUntil then
			m.panicUntil, m.calmUntil = now + 2, now + 20
			puppet:feel("shocked", 2)
			Sounds.play("squeak", 1.6, puppet.anchor)
		end

		if now < m.panicUntil then
			wake(m)
			local angle = now * 9
			goal, rate = position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 2, 6
		elseif napping then
			goal = (frame * CFrame.new(ON_YOUR_SHOES[(i - 1) % #ON_YOUR_SHOES + 1])).Position
			if not m.asleep and (goal - position).Magnitude < 1 then
				m.asleep = true
				puppet:setMood("sleepy")
				m.snore = Juice.sign(puppet, "zzz", nil, Palette.Sky)
			end
		else
			wake(m)
			if now > m.leafAt then
				-- Very proudly.
				m.leafAt = now + 60 + math.random() * 60
				if job == nil then
					puppet:feel("proud", 4)
					puppet:squash()
					Juice.sign(puppet, "🍃", 4)
				end
			end
		end
		m.follower:step(dt, goal, p, rate)
		puppet.pose.tail = CFrame.Angles(0, math.sin(now * 12 + i) * 0.5, 0)
	end

	-- Other people's puppies. Your own are in PupController.
	local wantPups = player ~= State.player and job == "PupWalker"
	if wantPups and #team.pups == 0 then
		for n = 1, PupRules.PUPS do
			local puppet = Puppet.new(Characters.Pups[n])
			puppet:setMood(if n == PupRules.SLEEPY then "sleepy" else "happy")
			team.pups[n] = Follower.new(puppet, ground)
		end
	elseif not wantPups and #team.pups > 0 then
		for _, pup in team.pups do
			pup.puppet:destroy()
		end
		table.clear(team.pups)
	end
	for n, pup in team.pups do
		pup:step(dt, (frame * CFrame.new((n - 2) * 3.4, 0, 5)).Position, p)
	end
end

function Interns.step(dt: number)
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not root then
			continue
		end
		local team = teams[player]
		if not team then
			team = { interns = {}, pups = {}, stillSince = os.clock() }
			teams[player] = team
		end
		-- Hire anyone new on the server's list. The applicant joins in Interns.hired.
		local list = player:GetAttribute("Interns") or ""
		if list ~= team.list then
			team.list = list
			for _, id in string.split(list, ",") do
				local isApplicant = player == State.player and applicant ~= nil and applicant.id == id
				if id ~= "" and not team.interns[id] and not isApplicant then
					team.interns[id] = member(id, root.Position)
				end
			end
		end
		stepTeam(player, team, root, dt)
	end
end

function Interns.start()
	Players.PlayerRemoving:Connect(dropTeam)
end

return Interns
