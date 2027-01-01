-- Listens to the server and hands each message to the right place. Then, once a frame,
-- lets everyone move and draws all the puppets.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

if not game:IsLoaded() then
	game.Loaded:Wait()
end
local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
local JobConfig = require(ReplicatedStorage.Shared.Config.JobConfig)
Workspace:WaitForChild("Park")

local Controllers = script.Parent.Controllers
local Cannon = require(Controllers.CannonController)
local Hud = require(Controllers.HudController)
local Interns = require(Controllers.InternController)
local Intro = require(Controllers.IntroController)
local Juice = require(script.Parent.Juice)
local Pups = require(Controllers.PupController)
local Puppet = require(script.Parent.Puppet)
local Sounds = require(script.Parent.Sounds)
local State = require(script.Parent.State)
local Trash = require(Controllers.TrashController)
local World = require(Controllers.WorldController)

-- Each job's mini-game needs: start(state), events(list), step(dt), stop().
local GAMES = { TrashPicker = Trash, PupWalker = Pups }
local current = nil

local function stopGame()
	if current then
		current.stop()
		current = nil
	end
	Hud.endShift()
end

local on = {}

function on.Data(data)
	local first = State.data == nil
	State.data = data
	Hud.setBiscuits(data.biscuits, first)
	World.setShifts(data.stats.shifts)
	World.updateSigns()
end

on["Welcome back"] = function()
	Hud.hideCover()
	Hud.toast("Welcome back! Binny saved you some trash.", 4)
end

function on.ShiftStart(info)
	State.jobId = info.jobId
	Hud.closeCard()
	Interns.dismissApplicant()
	if info.jobId == "Intro" then
		Intro.fall()
		current = Trash
		Trash.start(info.state, true)
		return
	end
	Pups.reset()
	current = GAMES[info.jobId]
	current.start(info.state)
	Hud.startShift(info.jobId, info.startsAt, info.seconds)
	Hud.toast(JobConfig.jobs[info.jobId].hint, 7)
end

function on.Shift(events)
	if current then
		current.events(events)
	end
end

function on.Hired()
	State.jobId = nil
	Hud.setPress(nil)
	Hud.hideToast()
	task.wait(0.8) -- let the last one land in Binny
	stopGame()
	Intro.hired()
end

function on.Fired(info)
	task.wait(0.7) -- long enough to see what went wrong
	stopGame()
	Cannon.run(info.jobId)
end

function on.ShiftEnd(result)
	State.jobId = nil
	State.reporting = true
	stopGame()
	if result.golden then
		Hud.big("Golden shift!", 1.6)
		Sounds.play("golden")
		Juice.shake(0.5, 0.3)
		Interns.goodJob()
	end
	while State.cutscene do
		task.wait()
	end
	task.wait(0.5)
	State.reporting = false
	if State.jobId == nil then
		Hud.showResult(result, function()
			Net.StartShift:FireServer(result.jobId)
		end)
	end
end

function on.ShiftCancelled()
	State.jobId = nil
	stopGame()
	Hud.toast("Oopsie. Want to go again?", 4)
end

on["Job bought"] = function(jobId)
	Sounds.play("golden")
	Hud.big("New job!", 1.4)
	Hud.toast(`You’re a {JobConfig.jobs[jobId].name} now. Use the sign to start!`, 6)
end

on["Interns earned"] = Interns.earned
on.Applicant = Interns.apply
on["Hired intern"] = Interns.hired

function on.Say(message)
	Hud.toast(message.text, 4)
	if message.sound then
		Sounds.play(message.sound)
	end
end

Net.ToClient.OnClientEvent:Connect(function(name, payload)
	on[name](payload)
end)

Hud.start()
Interns.start()
RunService.RenderStepped:Connect(function(dt)
	World.step(dt)
	if current then
		current.step(dt)
	end
	Interns.step(dt)
	Puppet.stepAll(dt)
	Juice.step()
end)

if not State.player.Character then
	State.player.CharacterAdded:Wait()
end
State.player.Character:WaitForChild("HumanoidRootPart")
Net.Ready:FireServer()
