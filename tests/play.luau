-- Plays the first few minutes of the real game with a pretend player: lune run tests/play
-- Needs `rojo` on the PATH, because it loads the project the way Rojo lays it out.
-- PLACE=PuddlePark.rbxl plays the built place file. SCREEN=844x390 is a phone.
local process = require("@lune/process")
local Runtime = require("./fake/Runtime")
local R = Runtime.roblox

local snapshot = process.env.SNAPSHOT_DIR and require("./preview/Snapshot")
local function shot(name, cam)
	if snapshot then
		snapshot(Runtime, `{process.env.SNAPSHOT_DIR}/{name}.json`, cam)
	end
end

local checks, failures = 0, 0
local function check(ok, what)
	checks += 1
	if ok then
		print(string.format("  ok    %5.1fs  %s", Runtime.now(), what))
	else
		failures += 1
		print(string.format("  FAIL  %5.1fs  %s", Runtime.now(), what))
	end
end

--------------------------------------------------------------------- what the player can see
local seen = {} -- latest payload of each message
local pieces, craving, carrying, ring, loose, tangled, oopsies = {}, nil, {}, nil, {}, false, 0
Runtime.onToClient = function(name, payload)
	seen[name] = payload or true
	if name == "ShiftStart" then
		pieces, carrying, loose, tangled, oopsies = {}, {}, {}, false, 0
		for _, piece in payload.state.pieces or {} do
			pieces[piece.id] = piece
		end
		craving, ring = payload.state.craving, payload.state.ring
	elseif name == "Shift" then
		for _, event in payload do
			oopsies = event.oopsies or oopsies
			if event.kind == "scooped" then
				table.insert(carrying, pieces[event.id])
				pieces[event.id] = nil
			elseif event.kind == "fed" then
				carrying = {}
				for _, piece in event.burped do
					pieces[piece.id] = piece
				end
			elseif event.kind == "spawned" then
				pieces[event.piece.id] = event.piece
			elseif event.kind == "dropped" then
				carrying = {}
				for _, piece in event.pieces do
					pieces[piece.id] = piece
				end
			elseif event.kind == "craving" then
				craving = event.colour
			elseif event.kind == "ring" then
				ring = event.ring
			elseif event.kind == "loose" then
				loose[event.pup] = Runtime.now()
			elseif event.kind == "heeled" then
				loose = {}
			elseif event.kind == "tangled" then
				loose, tangled = {}, true
			elseif event.kind == "untangling" then
				tangled = event.left > 0
			end
		end
	end
end

local function press()
	local act = Runtime.actions.Act
	if act then
		act("Act", R.Enum.UserInputState.Begin)
		return true
	end
	return false
end
local function root()
	return Runtime.player.Character.HumanoidRootPart
end
local function data()
	return seen.Data
end
local function findGui(class, text)
	for _, gui in Runtime.player.PlayerGui:GetDescendants() do
		if gui._class == class and gui.Text == text then
			return gui
		end
	end
	return nil
end
local function click(text)
	local button = findGui("TextButton", text)
	if button then
		button.Activated:Fire()
	end
	return button ~= nil
end
local function usePrompt(partName, promptName, prompts)
	for _, prompt in Runtime.service("Workspace").Park:GetDescendants() do
		if
			prompt._class == "ProximityPrompt"
			and prompt.Name == promptName
			and prompt.Parent.Name == partName
		then
			if Runtime.service("ProximityPromptService").Enabled ~= false then
				prompt.Triggered:Fire(Runtime.player)
			end
			return prompt
		end
	end
	error("no prompt " .. partName .. (prompts or ""))
end

--------------------------------------------------------------------- bots
local nextPress = 0
local function pressEvery(seconds)
	if Runtime.now() >= nextPress then
		nextPress = Runtime.now() + seconds
		return press()
	end
	return false
end
local function trashBot(careful)
	local p = root().Position
	local wanted = craving
	if not careful then
		wanted = if craving == "Sky" then "Butter" else "Sky"
	end
	if careful and craving and #carrying > 0 and carrying[1].colour ~= craving then
		-- He changed his mind: step away from Binny and put them down.
		local away = math.sqrt(p.X ^ 2 + p.Z ^ 2)
		Runtime.goal = { x = p.X / away * 16, z = p.Z / away * 16 }
		if away > 13 then
			pressEvery(0.4)
		end
		return
	end
	if #carrying >= 3 or (#carrying > 0 and craving == nil) then
		Runtime.goal = { x = 0, z = 7 }
		if math.abs(p.X) < 8 and p.Z < 11 and p.Z > -8 then
			pressEvery(0.5)
		end
		return
	end
	local best, bestDistance
	for _, piece in pieces do
		local distance = math.sqrt((piece.x - p.X) ^ 2 + (piece.z - p.Z) ^ 2)
		if (craving == nil or piece.colour == wanted) and (not best or distance < bestDistance) then
			best, bestDistance = piece, distance
		end
	end
	if best then
		Runtime.goal = { x = best.x, z = best.z }
		if bestDistance < 2 then
			pressEvery(0.4)
		end
	end
end
local function pupBot(careful)
	Runtime.goal = ring
	if tangled then
		pressEvery(0.25)
	elseif careful then
		for _, at in loose do
			if Runtime.now() - at > 0.7 then
				pressEvery(0.4)
			end
		end
	end
end
local function until_(name, seconds, each)
	seen[name] = nil
	return Runtime.play(seconds, function()
		return seen[name] ~= nil
	end, each)
end

--------------------------------------------------------------------- a brand new player
print("a new player's first visit")
Runtime.loadProject()
if process.env.PLACE then
	-- PLACE=PuddlePark.rbxl plays a file fresh from `lune run tools/build`, the
	-- way you'd first open it: the park is already there, and saving isn't available.
	Runtime.loadPlace(process.env.PLACE)
	Runtime.storeWorks = false
	check(Runtime.service("Workspace"):FindFirstChild("PreviewOnly"), "the editor shows the characters")
	local view = R.CFrame.lookAt(R.Vector3.new(0, 34, 78), R.Vector3.new(0, 2, 0))
	shot("0-editor", { cf = { view:GetComponents() }, fov = 70 })
end
Runtime.startServer()
Runtime.play(0.2)
check(not Runtime.service("Workspace"):FindFirstChild("PreviewOnly"), "no stand-ins left in the game")
local started = Runtime.now()
Runtime.addPlayer("Hands", 101)
if process.env.SCREEN then
	-- SCREEN=844x390 plays on a phone.
	local width, height = string.match(process.env.SCREEN, "(%d+)x(%d+)")
	Runtime.service("Workspace").CurrentCamera.ViewportSize = R.Vector2.new(tonumber(width), tonumber(height))
	Runtime.service("UserInputService").TouchEnabled = true
end
Runtime.startClient()
check(until_("ShiftStart", 5) and seen.ShiftStart.jobId == "Intro", "the intro starts by itself")
Runtime.play(1.6)
check(root().Position.Y > 20, "falling out of the sky")
shot("1-falling")
Runtime.play(5.3)
shot("2-burp")
Runtime.play(3.5)
check(
	root().Position.Y < 4 and not Runtime.player.Character.Humanoid.PlatformStand,
	"burped out, standing up and free to move"
)
shot("3-binny-hungry")
check(
	until_("Hired", 40, function()
		trashBot(true)
	end),
	"fed three bits of trash and got hired"
)
check(data().biscuits == 3, "three biscuits for three bits of trash")
Runtime.goal = nil
Runtime.play(3.4)
shot("4-hired")
check(Runtime.player.Character.Head:FindFirstChild("HiredStamp") ~= nil, "HIRED is stamped on the forehead")
check(until_("ShiftStart", 15) and seen.ShiftStart.jobId == "TrashPicker", "Boss Bun starts the first shift")
check(
	Runtime.now() - started < 60,
	`first real shift inside a minute ({math.floor(Runtime.now() - started)}s)`
)
Runtime.play(2)
shot("5-countdown")
Runtime.play(14, nil, function()
	trashBot(true)
end)
shot("6-trash")
check(
	until_("ShiftEnd", 60, function()
		trashBot(true)
	end),
	"the shift ends by itself"
)
local first = seen.ShiftEnd
check(
	first.hearts >= 2 and not first.fired,
	`a careful player earns {first.hearts} hearts and {first.pay} biscuits`
)
Runtime.goal = nil
Runtime.play(1.5)
shot("7-result")
check(findGui("TextButton", "Go again") ~= nil, "the result card offers another go")
click("Later")

print("buying Pup Walker")
while data().biscuits < 15 do
	usePrompt("SignTrashPicker", "Sign")
	until_("ShiftEnd", 60, function()
		trashBot(true)
	end)
	Runtime.goal = nil
	Runtime.play(1.5)
	click("Later")
end
Runtime.goal = { x = -44, z = 32 }
Runtime.play(5)
shot("8-pup-sign")
local before = data().biscuits
usePrompt("SignPupWalker", "Sign")
Runtime.play(0.5)
check(data().jobs.PupWalker and data().biscuits == before - 15, "Pup Walker costs 15")
Runtime.goal = nil

print("getting fired")
usePrompt("SignPupWalker", "Sign")
Runtime.play(6, nil, function()
	pupBot(false)
end)
shot("9-pups")
check(
	until_("Fired", 50, function()
		pupBot(false)
		seen.tangledAt = seen.tangledAt or (tangled and Runtime.now())
		if seen.tangledAt and not seen.tangledShot and Runtime.now() - seen.tangledAt > 0.3 then
			seen.tangledShot = true
			shot("10-tangled")
		end
	end),
	"three tangles and you're fired"
)
Runtime.goal = nil
Runtime.play(3.3)
shot("11-cannon")
local humanoid = Runtime.player.Character.Humanoid
local highest, lastPosition = 0, nil
local pond = { x = 66, z = -50 }
check(
	until_("ShiftEnd", 25, function()
		local p = root().Position
		highest = math.max(highest, p.Y)
		-- Steer for the pond, by guessing where we'd come down if we let go now.
		local v = if lastPosition then (p - lastPosition) * 30 else R.Vector3.zero
		lastPosition = p
		local fall = (v.Y + math.sqrt(math.max(0, v.Y ^ 2 + 34 * (p.Y - 3)))) / 17
		humanoid._extra.MoveDirection = R.Vector3.new(
			math.clamp((pond.x - (p.X + v.X * fall)) / 6, -1, 1),
			0,
			math.clamp((pond.z - (p.Z + v.Z * fall)) / 6, -1, 1)
		)
		if p.Y > 30 and not seen.flightShot then
			seen.flightShot = true
			shot("12-flying")
		end
	end),
	"landed"
)
humanoid._extra.MoveDirection = R.Vector3.zero
check(highest > 25, `flew {math.floor(highest)} studs up`)
local fired = seen.ShiftEnd
check(
	fired.fired and fired.newStamp and fired.landing ~= nil,
	"the server saw the landing and gave a Fired Stamp"
)
check(fired.pay <= 16, `getting fired pays {fired.pay}, never more than 2 hearts (16)`)
check(fired.landing.target == "Pond", `landed in: {fired.landing.target} ({fired.landing.quality})`)
Runtime.play(1.8)
shot("13-fired-card")
check(findGui("TextButton", "Go again") ~= nil, "the fired card stays up until you've read it")
check(
	Runtime.service("Workspace").CurrentCamera.CameraType == R.Enum.CameraType.Custom,
	"the camera is handed back"
)
Runtime.play(3)
check(findGui("TextButton", "HIRE") == nil, "nobody applies over the top of it")
click("Later")

print("the first intern")
check(
	Runtime.play(8, function()
		return findGui("TextButton", "HIRE") ~= nil
	end),
	"a résumé appears"
)
Runtime.play(2.5)
shot("14-resume")
-- Where Nugget is on screen: -1 is the left edge, 0 is you, 1 is the right edge.
local camera = Runtime.service("Workspace").CurrentCamera
local nugget = Runtime.service("Workspace").Puppets:FindFirstChild("Nugget")
local seenAt = nugget and camera.CFrame:PointToObjectSpace(nugget.Anchor.Position)
local size = camera.ViewportSize
local across = seenAt
	and seenAt.X / -seenAt.Z / (math.tan(math.rad(camera.FieldOfView / 2)) * size.X / size.Y)
check(
	across and seenAt.Z < 0 and across > -0.8 and across < -0.12,
	"Nugget is in view, not behind you or the résumé"
)
click("HIRE")
Runtime.play(1)
check(data().interns[1] and data().interns[1].id == "Nugget", "Nugget is hired")
check(Runtime.player:GetAttribute("Interns") == "Nugget", "everyone else can see Nugget too")
Runtime.goal = { x = 10, z = 40 }
Runtime.play(8)
shot("15-nugget")
Runtime.goal = nil
local rich = data().biscuits
Runtime.play(62)
check(data().biscuits == rich + 1, "Nugget earns one biscuit a minute copying a Pup Walker")
Runtime.play(1)
shot("16-nap")

print("a good walk")
usePrompt("SignPupWalker", "Sign")
Runtime.play(18, nil, function()
	pupBot(true)
end)
shot("17-good-walk")
until_("ShiftEnd", 60, function()
	pupBot(true)
end)
Runtime.goal = nil
check(
	seen.ShiftEnd.hearts >= 2,
	`a careful walker gets {seen.ShiftEnd.hearts} hearts{if seen.ShiftEnd.golden then ", golden" else ""}`
)
Runtime.play(1)
shot("18-golden")
click("Later")
check(
	Runtime.play(8, function()
		return findGui("TextButton", "HIRE") ~= nil
	end),
	"another résumé appears"
)
click("HIRE")
Runtime.play(0.5)
check(#data().interns == 2, "two interns now: " .. Runtime.player:GetAttribute("Interns"))

print("tools")
local purse = data().biscuits
usePrompt("ToolTrashPicker", "Tool")
Runtime.play(0.5)
if purse >= 20 then
	check(data().tools.TrashPicker and data().biscuits <= purse - 20 + 2, "Tongs cost 20")
else
	check(not data().tools.TrashPicker and data().biscuits == purse, "can't buy Tongs without 20 biscuits")
end

print("cheating")
local Net = Runtime.service("ReplicatedStorage").Remotes
local honest = data().biscuits
Net.Landed:FireServer(66, -50)
Net.JobAction:FireServer("feed")
Net.JobAction:FireServer({}, {})
Net.JobAction:FireServer()
Net.StartShift:FireServer("Mayor")
Net.StartShift:FireServer(nil)
Net.Hire:FireServer("Legend")
Runtime.play(0.5)
check(data().biscuits <= honest + 2 and #data().interns == 2, "made-up messages outside a shift do nothing")
Net.StartShift:FireServer("TrashPicker")
Runtime.play(4)
-- "drop" always gets an answer while you're carrying something, and never an oopsie.
local answers = 0
local listen = Runtime.onToClient
Runtime.onToClient = function(name, payload)
	if name == "Shift" then
		for _, event in payload do
			answers += if event.kind == "scooped" or event.kind == "dropped" then 1 else 0
		end
	end
	listen(name, payload)
end
for _ = 1, 400 do
	for id in pieces do
		Net.JobAction:FireServer("scoop", id)
	end
	Net.JobAction:FireServer("drop")
end
Net.Landed:FireServer(66, -50)
Runtime.play(0.5)
Runtime.onToClient = listen
check(answers <= 15, `a flood of messages is cut off ({answers} got through, of thousands)`)
check(Runtime.player:GetAttribute("Job") == "TrashPicker", "and the shift carries on")
Runtime.play(60)
click("Later")

print("leaving and coming back")
local Players = Runtime.service("Players")
local last = data()
check(last.biscuits >= honest, "biscuits never go missing")
Players.PlayerRemoving:Fire(Runtime.player)
Runtime.play(1)
local saved = Runtime.saved.player_101
if Runtime.storeWorks then
	check(
		saved and saved.biscuits == last.biscuits and #saved.interns == 2,
		`saved {saved and saved.biscuits} biscuits`
	)
	check(
		saved and saved.hired and saved.stamps.PupWalker,
		"saved the job, the stamp and the intro being done"
	)
else
	check(saved == nil, "nothing to save to, and nothing broke")
end

print("")
check(#Runtime.errors == 0, `no script errors ({#Runtime.errors})`)
print(`\n{checks - failures} passed, {failures} failed`)
process.exit(if failures == 0 then 0 else 1)
