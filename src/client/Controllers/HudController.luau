-- Everything on the screen: biscuits, the shift bar, the one big button and the cards.
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local InternConfig = require(ReplicatedStorage.Shared.Config.InternConfig)
local JobConfig = require(ReplicatedStorage.Shared.Config.JobConfig)
local Palette = require(ReplicatedStorage.Shared.Config.Palette)
local ParkMap = require(ReplicatedStorage.Shared.Config.ParkMap)
local Sounds = require(script.Parent.Parent.Sounds)
local State = require(script.Parent.Parent.State)
local Ui = require(script.Parent.Parent.Ui)

local make = Ui.make
local HEART = "♥"
local BISCUIT = "🍪"

local Hud = {}

local screen = Ui.screen("Hud", 5)
local scales = {}

-- Groups shrink together on small screens.
local function group(props, children)
	local scale = make("UIScale", {})
	table.insert(scales, scale)
	props.BackgroundTransparency = 1
	props.Parent = screen
	local frame = make("Frame", props, children)
	scale.Parent = frame
	return frame
end

local function button(text, colour, props)
	local b = make("TextButton", {
		Text = text,
		TextSize = 26,
		BackgroundColor3 = colour,
	}, { Ui.round(18), Ui.outline(3) })
	for key, value in props do
		b[key] = value
	end
	return b
end

------------------------------------------------------------------ biscuits, top left
local biscuitLabel = make("TextLabel", {
	Size = UDim2.new(1, -62, 1, 0),
	Position = UDim2.fromOffset(52, 0),
	Text = "0",
	TextSize = 30,
	TextXAlignment = Enum.TextXAlignment.Left,
})
local biscuitPill = make("Frame", { Size = UDim2.fromOffset(160, 50), BackgroundColor3 = Palette.Butter }, {
	Ui.round(),
	Ui.outline(3),
	make(
		"TextLabel",
		{ Size = UDim2.fromOffset(44, 50), Position = UDim2.fromOffset(8, 0), Text = BISCUIT, TextSize = 28 }
	),
	biscuitLabel,
})
group(
	{ Name = "Biscuits", Position = UDim2.fromOffset(14, 12), Size = UDim2.fromOffset(160, 50) },
	{ biscuitPill }
)

------------------------------------------------------------------ the shift bar, top middle
local timerLabel = make(
	"TextLabel",
	{ Size = UDim2.fromOffset(74, 54), Position = UDim2.fromOffset(8, 0), Text = "45", TextSize = 36 }
)
local hearts = {}
local heartRow = make(
	"Frame",
	{ Size = UDim2.fromOffset(150, 54), Position = UDim2.fromOffset(88, 0), BackgroundTransparency = 1 }
)
for i = 1, 3 do
	local at = UDim2.fromOffset((i - 1) * 50, 0)
	make("TextLabel", {
		Parent = heartRow,
		Size = UDim2.fromOffset(48, 54),
		Position = at,
		Text = HEART,
		TextSize = 48,
		TextColor3 = Palette.Cocoa,
		TextTransparency = 0.8,
	})
	-- A window that opens left to right over a full heart.
	local window = make("Frame", {
		Parent = heartRow,
		Size = UDim2.fromOffset(0, 54),
		Position = at,
		BackgroundTransparency = 1,
		ClipsDescendants = true,
	}, {
		make("TextLabel", {
			Size = UDim2.fromOffset(48, 54),
			Text = HEART,
			TextSize = 48,
			TextColor3 = Palette.StrawberryDeep,
		}),
	})
	hearts[i] = window
end
local oopsies = {}
local oopsieRow = make(
	"Frame",
	{ Size = UDim2.fromOffset(110, 54), Position = UDim2.fromOffset(252, 0), BackgroundTransparency = 1 }
)
for i = 1, 3 do
	oopsies[i] = make("TextLabel", {
		Parent = oopsieRow,
		Size = UDim2.fromOffset(30, 30),
		Position = UDim2.fromOffset((i - 1) * 36, 12),
		BackgroundTransparency = 0,
		BackgroundColor3 = Palette.Cream,
		Text = "",
		TextSize = 20,
	}, { Ui.round(), Ui.outline(2.5) })
end
local shiftBar = group({
	Name = "ShiftBar",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 12),
	Size = UDim2.fromOffset(372, 54),
	Visible = false,
}, {
	make(
		"Frame",
		{ Name = "Back", Size = UDim2.fromScale(1, 1) },
		{ Ui.round(), Ui.outline(3), timerLabel, heartRow, oopsieRow }
	),
})
local comboLabel = make("TextLabel", {
	Size = UDim2.fromScale(1, 1),
	Text = "",
	TextSize = 30,
	TextColor3 = Palette.StrawberryDeep,
}, { Ui.make("UIStroke", { Color = Palette.Cream, Thickness = 3 }) })
group({
	Name = "Combo",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 74),
	Size = UDim2.fromOffset(300, 36),
}, { comboLabel })

------------------------------------------------------------------ the one button
local actionButton = make("TextButton", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Palette.Strawberry,
	Text = "",
	TextSize = 27,
}, { Ui.round(), Ui.outline(4) })
local keyHint = make("TextLabel", {
	Parent = actionButton,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 1, -4),
	Size = UDim2.fromOffset(34, 30),
	BackgroundTransparency = 0,
	Text = "E",
	TextSize = 20,
}, { Ui.round(10), Ui.outline(2.5) })
local actionGroup = group(
	{ Name = "Action", AnchorPoint = Vector2.new(1, 1), Size = UDim2.fromOffset(124, 124), Visible = false },
	{ actionButton }
)

------------------------------------------------------------------ hints and big words
local toastLabel = make("TextLabel", {
	Size = UDim2.new(1, -32, 1, 0),
	Position = UDim2.fromOffset(16, 0),
	Text = "",
	TextSize = 24,
	TextWrapped = true,
})
local toast = group({
	Name = "Toast",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -26),
	Size = UDim2.fromOffset(540, 58),
	Visible = false,
}, {
	make(
		"Frame",
		{ Name = "Back", Size = UDim2.fromScale(1, 1) },
		{ Ui.round(22), Ui.outline(3), toastLabel }
	),
})
local bigLabel = make("TextLabel", {
	Size = UDim2.fromScale(1, 1),
	Text = "",
	TextSize = 84,
	TextColor3 = Palette.Cream,
}, { Ui.make("UIStroke", { Color = Palette.Cocoa, Thickness = 6 }) })
group({
	Name = "Big",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.36),
	Size = UDim2.fromOffset(900, 110),
}, { bigLabel })

------------------------------------------------------------------ cards
local card = group({
	Name = "Card",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(440, 330),
	Visible = false,
})
-- Its own screen, so it can reach up behind Roblox's top bar.
local coverScreen = Ui.screen("Cover", 50)
coverScreen.IgnoreGuiInset = true
local cover = make("Frame", {
	Name = "Cover",
	Parent = coverScreen,
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Palette.Cream,
}, {
	make("TextLabel", { Size = UDim2.fromScale(1, 1), Text = "Waking everyone up...", TextSize = 40 }),
})

-- side: 0.5 is the middle of the screen
local function openCard(width, height, side, children)
	card:ClearAllChildren()
	local scale = make("UIScale", { Scale = scales[1].Scale, Parent = card })
	scales.card = scale
	card.Size = UDim2.fromOffset(width, height)
	card.Position = UDim2.fromScale(side, 0.5)
	local back = make("Frame", { Name = "Back", Size = UDim2.fromScale(1, 1), Parent = card }, children)
	Ui.round(28).Parent = back
	Ui.outline(4).Parent = back
	card.Visible = true
	Ui.pop(back, 0.6)
	return back
end
function Hud.closeCard()
	card.Visible = false
	card:ClearAllChildren()
	scales.card = nil
end

------------------------------------------------------------------ things other scripts call
local shown = 0 -- the biscuit count on screen, which rolls up to the real one
function Hud.setBiscuits(amount: number, instantly: boolean?)
	if instantly then
		shown = amount
	elseif amount > shown then
		Sounds.play("crunch")
		Ui.pop(biscuitPill, 1.15)
	end
	Hud.biscuits = amount
end

function Hud.hideCover()
	if cover.Parent then
		Ui.tween(cover, 0.5, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
		for _, label in cover:GetChildren() do
			label.Visible = false
		end
		task.delay(0.6, function()
			coverScreen:Destroy()
		end)
	end
end

local job, endsAt
function Hud.startShift(jobId: string, startsAt: number, seconds: number)
	job, endsAt = JobConfig.jobs[jobId], startsAt + seconds
	Hud.setScore(0, 0, 0)
	shiftBar.Visible = true
	Ui.pop(shiftBar.Back, 0.5)
	task.spawn(function()
		for i = math.ceil(startsAt - Workspace:GetServerTimeNow()), 1, -1 do
			Hud.big(tostring(i), 0.8)
			Sounds.play("note", 1)
			task.wait(1)
		end
		Hud.big("Go!", 0.7)
		Sounds.play("note", 2)
	end)
end

local lastOopsies, lastCombo = 0, 0
function Hud.setScore(score: number, oopsieCount: number, combo: number)
	local need = job.hearts
	-- Turning up is worth one heart, so the first is full from the start.
	local fill = { 1, score / need.two, (score - need.two) / (need.three - need.two) }
	for i, window in hearts do
		window.Size = UDim2.fromOffset(48 * math.clamp(fill[i], 0, 1), 54)
	end
	for i, dot in oopsies do
		dot.BackgroundColor3 = if i <= oopsieCount then Palette.StrawberryDeep else Palette.Cream
		dot.Text = if i <= oopsieCount then "!" else ""
	end
	if oopsieCount > lastOopsies then
		Ui.pop(oopsies[math.min(oopsieCount, 3)], 1.8)
	end
	comboLabel.Text = if combo >= 2 then `{combo} in a row!` else ""
	if combo > lastCombo then
		Ui.pop(comboLabel, 1.3)
	end
	lastOopsies, lastCombo = oopsieCount, combo
end

function Hud.endShift()
	job, endsAt = nil, nil
	shiftBar.Visible = false
	comboLabel.Text = ""
	Hud.setPress(nil)
end

-- The one button. `press` runs when it's pressed; nil puts the button away.
local press
local function onPress()
	if press and actionGroup.Visible then
		Ui.pop(actionButton, 0.85)
		press()
	end
end
function Hud.setPress(f)
	press = f
	if f then
		-- Bound only while there's something to do, so E still works on the signs.
		ContextActionService:BindAction("Act", function(_, inputState)
			if inputState == Enum.UserInputState.Begin then
				onPress()
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.KeyCode.E, Enum.KeyCode.ButtonX)
	else
		ContextActionService:UnbindAction("Act")
		actionGroup.Visible = false
	end
end
-- What pressing it would do right now. nil greys it out.
function Hud.setAction(text: string?, colour: Color3?)
	actionGroup.Visible = press ~= nil
	local label = text or "..."
	if actionButton.Text ~= label then
		actionButton.Text = label
		if text then
			Ui.pop(actionButton, 1.12)
		end
	end
	actionButton.BackgroundColor3 = if text then colour or Palette.Strawberry else Palette.Cream
	actionButton.TextTransparency = if text then 0 else 0.6
end

local toastToken
function Hud.toast(text: string, seconds: number?)
	local token = {}
	toastToken = token
	toastLabel.Text = text
	toast.Size = UDim2.fromOffset(540, if #text > 50 then 78 else 54)
	toast.Visible = true
	Ui.pop(toast.Back, 0.8)
	task.delay(seconds or 4, function()
		if toastToken == token then
			toast.Visible = false
		end
	end)
end

function Hud.hideToast()
	toastToken = nil
	toast.Visible = false
end

local bigToken
function Hud.big(text: string, seconds: number?)
	local token = {}
	bigToken = token
	bigLabel.Text = text
	Ui.pop(bigLabel, 1.6)
	task.delay(seconds or 1.2, function()
		if bigToken == token then
			bigLabel.Text = ""
		end
	end)
end

local TITLES = { "All done! A bit messy.", "Good work!", "Great work!" }

-- `again` runs if they want another go.
function Hud.showResult(result, again: () -> ())
	local title, detail
	if result.fired then
		title = "Oopsie. You’re fired!"
		local landing = result.landing
		if landing and landing.target then
			local where = ParkMap.targets[landing.target].name
			detail = if landing.quality == "bullseye"
				then `Bullseye! Right in the middle of {where}.`
				else `You landed on {where}!`
		else
			detail = "You landed on the grass. It was very brave."
		end
	else
		title = if result.golden then "Golden shift!" else TITLES[result.hearts]
		detail = if result.golden
			then "No oopsies at all. Boss Bun noticed you."
			elseif result.hearts == 3 then "Three hearts!"
			else "Every shift makes Crumbton a bit happier."
	end

	local row = make(
		"Frame",
		{ Size = UDim2.new(1, 0, 0, 66), Position = UDim2.fromOffset(0, 78), BackgroundTransparency = 1 }
	)
	for i = 1, 3 do
		local full = i <= result.hearts
		make("TextLabel", {
			Parent = row,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, (i - 2) * 74, 0, 0),
			Size = UDim2.fromOffset(70, 66),
			Text = if result.fired then "💥" else HEART,
			TextSize = if result.fired then 46 else 66,
			TextColor3 = if result.golden
				then Palette.Honey
				elseif full then Palette.StrawberryDeep
				else Palette.Cocoa,
			TextTransparency = if full or result.fired then 0 else 0.8,
		})
	end
	local goAgain = button(
		"Go again",
		Palette.Strawberry,
		{ Size = UDim2.fromOffset(200, 60), Position = UDim2.fromOffset(222, 248) }
	)
	local later = button(
		"Later",
		Palette.Cream,
		{ Size = UDim2.fromOffset(180, 60), Position = UDim2.fromOffset(24, 248) }
	)
	openCard(446, 330, 0.5, {
		make("TextLabel", {
			Size = UDim2.new(1, -40, 0, 50),
			Position = UDim2.fromOffset(20, 20),
			Text = title,
			TextSize = 36,
		}),
		row,
		make("TextLabel", {
			Size = UDim2.new(1, -40, 0, 46),
			Position = UDim2.fromOffset(20, 144),
			Text = detail,
			TextSize = 20,
			TextWrapped = true,
		}),
		make("TextLabel", {
			Size = UDim2.new(1, -40, 0, 44),
			Position = UDim2.fromOffset(20, 196),
			TextSize = 34,
			Text = `+{result.pay} {BISCUIT}` .. (if result.newStamp then "   + Fired Stamp" else ""),
		}),
		goAgain,
		later,
	})
	goAgain.Activated:Connect(function()
		Sounds.play("press")
		Hud.closeCard()
		again()
	end)
	later.Activated:Connect(function()
		Sounds.play("press")
		Hud.closeCard()
	end)
end

function Hud.cardIsOpen(): boolean
	return card.Visible
end

-- The résumé. Sits to one side, so you can see who's asking.
function Hud.showResume(internId: string, hire: () -> ())
	local intern = InternConfig.interns[internId]
	local dream = JobConfig.jobs[intern.dreamJob]
	local hireButton = button(
		"HIRE",
		Palette.Mint,
		{ Size = UDim2.new(1, -48, 0, 64), Position = UDim2.fromOffset(24, 246), TextSize = 32 }
	)
	local line = make("TextLabel", {
		Size = UDim2.new(1, -48, 0, 88),
		Position = UDim2.fromOffset(24, 106),
		Text = `“{intern.line}”`,
		TextSize = 27,
		TextWrapped = true,
		MaxVisibleGraphemes = 0,
	})
	local back = openCard(400, 330, 0.76, {
		make("TextLabel", {
			Size = UDim2.new(1, -48, 0, 24),
			Position = UDim2.fromOffset(24, 18),
			Text = "RÉSUMÉ",
			TextSize = 18,
			TextTransparency = 0.4,
		}),
		make("TextLabel", {
			Size = UDim2.new(1, -48, 0, 44),
			Position = UDim2.fromOffset(24, 42),
			Text = `{intern.name} the {intern.animal}`,
			TextSize = 32,
		}),
		line,
		make("TextLabel", {
			Size = UDim2.new(1, -48, 0, 28),
			Position = UDim2.fromOffset(24, 204),
			TextSize = 18,
			Text = `Fresh Grad.  Dream job: {if dream then dream.name else intern.dreamJob}`,
		}),
		hireButton,
	})
	task.spawn(function()
		-- It shakes first, like somebody is inside.
		for i = 1, 6 do
			back.Rotation = if i % 2 == 0 then 4 else -4
			Sounds.play("squeak", 1 + i * 0.06)
			task.wait(0.07)
		end
		back.Rotation = -1.5
		for i = 1, utf8.len(line.Text) do
			line.MaxVisibleGraphemes = i
			if i % 3 == 1 then
				Sounds.play("squeak", 1.1 + math.random() * 0.2)
			end
			task.wait(0.035)
		end
	end)
	hireButton.Activated:Connect(function()
		Sounds.play("stamp")
		Hud.closeCard()
		hire()
	end)
end

local function layout()
	local size = Workspace.CurrentCamera.ViewportSize
	local scale = Ui.scale()
	for _, s in scales do
		s.Scale = scale
	end
	-- Sit beside Roblox's own jump button on touch screens, and in the corner elsewhere.
	if UserInputService.TouchEnabled then
		local small = math.min(size.X, size.Y) <= 500
		actionGroup.Position = UDim2.new(1, if small then -106 else -190, 1, if small then -18 else -70)
	else
		actionGroup.Position = UDim2.new(1, -28, 1, -34)
	end
	keyHint.Visible = not UserInputService.TouchEnabled
end

function Hud.start()
	actionButton.MouseButton1Down:Connect(onPress)
	local playerGui = State.player:WaitForChild("PlayerGui")
	screen.Parent = playerGui
	coverScreen.Parent = playerGui
	layout()
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)
	RunService.RenderStepped:Connect(function(dt)
		if Hud.biscuits and shown ~= Hud.biscuits then
			local gap = Hud.biscuits - shown
			local move = math.max(1, math.abs(gap) * 8 * dt)
			shown = if math.abs(gap) <= move then Hud.biscuits else shown + math.sign(gap) * move
			biscuitLabel.Text = tostring(math.floor(shown))
		end
		if endsAt then
			local left = math.clamp(endsAt - Workspace:GetServerTimeNow(), 0, JobConfig.SHIFT_SECONDS)
			local text = tostring(math.ceil(left))
			if timerLabel.Text ~= text then
				timerLabel.Text = text
				if left <= 5 and left > 0 then
					Ui.pop(timerLabel, 1.5)
					Sounds.play("note", 0.75)
				end
			end
		end
	end)
end

return Hud
