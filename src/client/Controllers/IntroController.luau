-- The first minute. No menus and no wall of text: you fall out of the sky into Binny.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Motion = require(ReplicatedStorage.Shared.Motion)
local Net = require(ReplicatedStorage.Shared.Net)
local Palette = require(ReplicatedStorage.Shared.Config.Palette)
local ParkMap = require(ReplicatedStorage.Shared.Config.ParkMap)
local Body = require(script.Parent.Parent.Body)
local Characters = require(script.Parent.Parent.Characters)
local Juice = require(script.Parent.Parent.Juice)
local Puppet = require(script.Parent.Parent.Puppet)
local Sounds = require(script.Parent.Parent.Sounds)
local State = require(script.Parent.Parent.State)
local Hud = require(script.Parent.HudController)
local World = require(script.Parent.WorldController)

local BINNY = Vector3.new(ParkMap.binny.x, 0, ParkMap.binny.z)

local Intro = {}

-- Runs `f(t)` every frame for some seconds, with t going from 0 to 1.
local function over(seconds: number, f: (number) -> ())
	local age = 0
	while age < seconds do
		age += RunService.RenderStepped:Wait()
		f(math.min(age / seconds, 1))
	end
end

function Intro.fall()
	local camera = Workspace.CurrentCamera
	Body.takeCamera()
	local box = Puppet.new(Characters.Box)
	box:setMood("shocked")
	World.openLid(20)

	local function place(y: number, turn: number)
		local cf = CFrame.new(BINNY + Vector3.new(0, y, 0))
			* CFrame.Angles(math.sin(turn) * 0.25, turn, math.cos(turn) * 0.2)
		box.cf = cf
		Body.hold(cf * CFrame.new(0, 3.2, 0)) -- your head sticks out of the top
	end
	local top = 120
	place(top, 0)
	camera.FieldOfView = 70
	Hud.hideCover()

	-- Down, slowly and then not slowly, with the camera dropping alongside.
	over(2.6, function(t)
		local y = top + (5 - top) * (0.35 * t + 0.65 * t * t)
		place(y, t * 5)
		local look = BINNY + Vector3.new(0, math.max(y, 4), 0)
		camera.CFrame = CFrame.lookAt(BINNY + Vector3.new(7 * (1 - t), math.max(y + 4, 7), 15 + 7 * t), look)
		if t > 0.8 then
			World.binny:setMood("shocked")
		end
	end)

	-- Gulp.
	box:destroy()
	Body.hold(CFrame.new(BINNY - Vector3.new(0, 12, 0)))
	World.openLid(0)
	World.binny:squash(1.6)
	Sounds.play("splosh", 0.7)
	Juice.shake(1, 0.35)
	Juice.burst(BINNY + Vector3.new(0, 5, 0), { Palette.Caramel, Palette.Butter }, 14, 24)
	camera.CFrame = CFrame.lookAt(BINNY + Vector3.new(0, 5.5, 17), BINNY + Vector3.new(0, 3, 0))
	task.wait(0.9)
	for _ = 1, 2 do -- hic. hic.
		World.openLid(0.12)
		World.binny:squash(0.8)
		Sounds.play("burp", 2)
		task.wait(0.55)
	end
	World.binny.shrink = 1
	task.wait(0.5)

	-- Burp.
	World.binny.shrink = 0
	World.binny:squash(1.6)
	World.openLid(0.9)
	Sounds.play("burp", 0.9)
	Hud.big("BUUURP", 1)
	Juice.shake(0.8, 0.4)
	local from, to = BINNY + Vector3.new(0, 5, 0), BINNY + Vector3.new(0, 3.2, 20)
	over(0.8, function(t)
		Body.hold(
			CFrame.new(from:Lerp(to, t) + Vector3.new(0, Motion.arc(t, 9), 0))
				* CFrame.Angles(t * math.pi * 2, 0, 0)
		)
	end)
	Juice.burst(to - Vector3.new(0, 2.5, 0), { Palette.Butter, Palette.Cream }, 8)
	Body.release()
	World.binny:setMood("happy")
	Juice.say(World.binny, "Hello. I’m Binny.", 0.8)
	Juice.say(World.binny, "I’m hungry.", 1)
	Body.returnCamera()
	Hud.toast("Those three look sad. They’re lost! Scoop them up and feed them to Binny.", 9)
end

-- Out of the mailbox, across the grass and straight onto your forehead.
function Intro.hired()
	local root = State.root()
	if not root then
		return
	end
	State.cutscene = true
	local boss, mailbox = World.boss, World.mailbox
	local inside = mailbox.cf.Position
	boss:setVisible(false)
	task.wait(0.8)
	for _ = 1, 3 do
		mailbox:squash(0.9)
		mailbox:setMood("shocked")
		Sounds.play("squeak", 0.7, mailbox.anchor)
		task.wait(0.28)
	end
	boss.cf = CFrame.new(inside + Vector3.new(0, 3, 0))
	boss:setVisible(true)
	Sounds.play("pop", 0.8)
	Juice.burst(inside + Vector3.new(0, 4, 0), { Palette.Cream, Palette.Strawberry }, 12, 20)
	mailbox:setMood("happy")

	local p = root.Position
	local away = Vector3.new(inside.X - p.X, 0, inside.Z - p.Z)
	local front = Vector3.new(p.X, 0, p.Z) + (if away.Magnitude > 1 then away.Unit else Vector3.xAxis) * 5
	boss:hopTo(front, 1.3, 4, 2.4)
	boss:lookAt(p)
	boss:setMood("proud")
	Juice.say(boss, "You! You have hands.", 0.7, 0.8)
	boss.shrink = 1
	task.wait(0.35)
	boss.shrink = 0
	boss:squash(1.3)
	Sounds.play("stamp")
	Juice.shake(0.9, 0.3)
	Hud.big("HIRED", 1.3)
	task.wait(0.9)
	Juice.say(boss, "Your first shift starts now. Good luck, Hands.", 0.9, 0.8)
	State.cutscene = false
	task.spawn(World.sendBossHome)
	Net.StartShift:FireServer("TrashPicker")
end

return Intro
