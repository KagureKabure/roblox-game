-- Trash Picker on screen. Shows what the server says happened; decides nothing itself.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Motion = require(ReplicatedStorage.Shared.Motion)
local Net = require(ReplicatedStorage.Shared.Net)
local Palette = require(ReplicatedStorage.Shared.Config.Palette)
local Shapes = require(ReplicatedStorage.Shared.Shapes)
local TrashRules = require(ReplicatedStorage.Shared.Rules.TrashRules)
local Characters = require(script.Parent.Parent.Characters)
local Juice = require(script.Parent.Parent.Juice)
local Puppet = require(script.Parent.Parent.Puppet)
local Sounds = require(script.Parent.Parent.Sounds)
local State = require(script.Parent.Parent.State)
local Hud = require(script.Parent.HudController)
local World = require(script.Parent.WorldController)

local WORDS = {
	Strawberry = { text = "pink cans", colour = Palette.Strawberry },
	Butter = { text = "yellow peels", colour = Palette.Honey },
	Sky = { text = "blue paper", colour = Palette.Sky },
}

local Trash = {}

local running = false
local calm, reach, capacity, craving
local pieces = {} -- id -> { id, colour, puppet, place, state }
local carried = {} -- pieces on your head, bottom first
local choice = nil -- what the button would do: { kind, piece }
local bubble
local ring = Shapes.pillar(0.1, 3, CFrame.new(0, -50, 0), Palette.Cream, nil)
ring.Transparency = 0.25

local function setBubble(text: string?, colour: Color3?)
	if bubble then
		bubble:Destroy()
		bubble = nil
	end
	if text then
		bubble = Juice.sign(World.binny, text, nil, colour)
	end
end
local function wants()
	setBubble(WORDS[craving].text, WORDS[craving].colour)
end

local function addPiece(data, from: Vector3?)
	local piece = pieces[data.id]
	if not piece then
		piece = { id = data.id, colour = data.colour, puppet = Puppet.new(Characters.Trash[data.colour]) }
		pieces[data.id] = piece
	end
	piece.place = Vector3.new(data.x, 0, data.z)
	piece.puppet:setMood("worried")
	if from then
		-- Thrown out of Binny or off your head.
		piece.state = "flying"
		task.spawn(function()
			local age = 0
			while age < 0.6 and not piece.puppet.gone do
				age += RunService.RenderStepped:Wait()
				local t = math.min(age / 0.6, 1)
				piece.puppet.cf = CFrame.new(from:Lerp(piece.place, t) + Vector3.new(0, Motion.arc(t, 7), 0))
					* CFrame.Angles(0, t * 9, 0)
			end
			piece.state = "ground"
			piece.puppet.cf = CFrame.new(piece.place) * CFrame.Angles(0, math.random() * 6, 0)
			piece.puppet:squash()
		end)
	else
		piece.state = "ground"
		piece.puppet.cf = CFrame.new(piece.place) * CFrame.Angles(0, math.random() * 6, 0)
		piece.puppet:squash(1.5)
	end
end

local function removePiece(piece)
	pieces[piece.id] = nil
	piece.puppet:destroy()
end

local function press()
	if not choice then
		return
	end
	if choice.kind == "scoop" then
		choice.piece.askedAt = os.clock()
		Net.JobAction:FireServer("scoop", choice.piece.id)
	else
		Net.JobAction:FireServer(choice.kind)
	end
end

function Trash.start(state, isCalm: boolean?)
	Trash.stop()
	running, calm = true, isCalm or false
	reach, capacity, craving = state.reach, state.capacity, state.craving
	for _, data in state.pieces do
		addPiece(data)
	end
	if craving then
		wants()
	end
	ring.Parent = Workspace
	Hud.setPress(press)
end

function Trash.stop()
	running = false
	setBubble(nil)
	for _, piece in table.clone(pieces) do
		removePiece(piece)
	end
	table.clear(carried)
	choice = nil
	ring.Parent = nil
end

local function scooped(event)
	local piece = pieces[event.id]
	if piece then
		piece.state = "carried"
		table.insert(carried, piece)
		piece.puppet:setMood("shocked")
		piece.puppet:squash(1.3)
		Sounds.play("pop", 0.9 + 0.15 * event.carrying)
	end
end

local function fed(event)
	local good, burped = {}, {}
	for _, id in event.good do
		good[id] = true
	end
	for _, data in event.burped do
		burped[data.id] = data
	end
	local batch = table.clone(carried)
	table.clear(carried)
	World.openLid(0.4 + #batch * 0.08)
	World.binny:squash(0.4)

	local combo = event.combo - #event.good
	for i, piece in batch do
		piece.state = "flying"
		local from = piece.puppet.cf.Position
		task.delay((i - 1) * 0.09, function()
			local age = 0
			while age < 0.34 and not piece.puppet.gone do
				age += RunService.RenderStepped:Wait()
				local t = math.min(age / 0.34, 1)
				piece.puppet.cf = CFrame.new(
					from:Lerp(World.binnyMouth(), t) + Vector3.new(0, Motion.arc(t, 4), 0)
				) * CFrame.Angles(t * 7, 0, 0)
			end
			if piece.puppet.gone then
				return
			end
			if good[piece.id] then
				-- It's home. It beams, and pops into a heart.
				removePiece(piece)
				World.binny:squash(0.8)
				World.binny:feel("proud", 0.9)
				Juice.float("♥", World.binnyMouth() + Vector3.new(math.random() * 3 - 1.5, 2, 0))
				Juice.burst(World.binnyMouth(), { Palette.Strawberry, Palette.Butter }, 5)
				combo += 1
				Sounds.combo(if event.oopsie then 1 else combo)
			elseif burped[piece.id] then
				World.openLid(0.7)
				World.binny:feel("shocked", 1.2)
				World.binny:squash(1.2)
				Sounds.play("burp", 1 / World.binny.scale)
				addPiece(burped[piece.id], World.binnyMouth())
			end
		end)
	end
	if event.oopsie then
		Juice.shake(0.5, 0.3)
		Hud.big("Oopsie!", 0.8)
		Sounds.play("oops")
	end
	if not calm then
		Hud.setScore(event.score, event.oopsies, event.combo)
	end
end

function Trash.events(events)
	for _, event in events do
		if event.kind == "scooped" then
			scooped(event)
		elseif event.kind == "fed" then
			fed(event)
		elseif event.kind == "spawned" then
			addPiece(event.piece)
		elseif event.kind == "dropped" then
			table.clear(carried)
			for _, data in event.pieces do
				local piece = pieces[data.id]
				addPiece(data, piece and piece.puppet.cf.Position)
			end
			Sounds.play("pop", 0.7)
		elseif event.kind == "hiccup" then
			setBubble("hic!")
			World.binny:feel("worried", TrashRules.WARNING)
			World.binny:squash(0.7)
			Sounds.play("burp", 1.8)
		elseif event.kind == "craving" then
			craving = event.colour
			wants()
			World.binny:squash(1)
			World.binny:setMood("happy")
			Sounds.play("burp", 1.5)
		end
	end
end

-- Work out what the one button should do here.
local function choose(p: Vector3)
	local nearBinny = (Vector3.new(p.X, 0, p.Z) - World.binny.cf.Position).Magnitude <= TrashRules.FEED_REACH
	if #carried > 0 and nearBinny then
		return { kind = "feed" }
	end
	local wrong = false
	for _, piece in carried do
		wrong = wrong or (craving ~= nil and piece.colour ~= craving)
	end
	if wrong then
		-- He changed his mind. Put these down before picking up anything else, because a
		-- mixed stack is always an oopsie.
		return { kind = "drop" }
	elseif #carried < capacity then
		local best, bestDistance
		for _, piece in pieces do
			local fresh = not piece.askedAt or os.clock() - piece.askedAt > 0.5
			if piece.state == "ground" and fresh then
				local distance = (Vector3.new(p.X, 0, p.Z) - piece.place).Magnitude
				-- Prefer the colour he wants, even if another is a bit closer.
				if craving and piece.colour == craving then
					distance -= 3
				end
				if distance <= reach and (not best or distance < bestDistance) then
					best, bestDistance = piece, distance
				end
			end
		end
		if best then
			return { kind = "scoop", piece = best }
		end
	end
	return nil
end

function Trash.step(_dt: number)
	if not running then
		return
	end
	local root = State.root()
	local character = State.player.Character
	local head = character and character:FindFirstChild("Head")
	if not root or not head then
		return
	end

	choice = choose(root.Position)
	local target = choice and choice.piece
	ring.CFrame = CFrame.new(
		if target then target.place + Vector3.new(0, 0.16, 0) else Vector3.new(0, -50, 0)
	) * CFrame.Angles(0, 0, math.pi / 2)
	if not choice then
		Hud.setAction(nil)
	elseif choice.kind == "scoop" then
		Hud.setAction("Scoop", WORDS[choice.piece.colour].colour)
	elseif choice.kind == "feed" then
		Hud.setAction("Feed!", Palette.Strawberry)
	else
		Hud.setAction("Drop", Palette.Butter)
	end

	local clock = os.clock()
	for _, piece in pieces do
		if piece.state == "ground" then
			piece.puppet.hop = if piece == target then math.abs(math.sin(clock * 8)) * 0.6 else 0
			if piece == target then
				piece.puppet:lookAt(root.Position)
			end
		end
	end
	-- A wobbling stack on your head.
	local height = head.Size.Y / 2 + 0.1
	for i, piece in carried do
		local sway = math.sin(clock * 7 + i * 0.7) * 0.12 * i
		piece.puppet.hop = 0
		piece.puppet.cf = CFrame.new(head.Position + Vector3.new(0, height, 0))
			* root.CFrame.Rotation
			* CFrame.new(sway, 0, 0)
			* CFrame.Angles(0, 0, -sway * 0.5)
		height += piece.puppet:height() * 0.85
	end
end

return Trash
