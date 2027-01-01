-- Pops, hearts, speech and camera wobble that any script can call.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Palette = require(ReplicatedStorage.Shared.Config.Palette)
local Shapes = require(ReplicatedStorage.Shared.Shapes)
local Sounds = require(script.Parent.Sounds)
local Ui = require(script.Parent.Ui)

local Juice = {}

local effects = Instance.new("Folder")
effects.Name = "Effects"
effects.Parent = Workspace

local function marker(position: Vector3): Part
	local part = Shapes.part("Block", Vector3.one * 0.2, CFrame.new(position), Palette.Cream, effects)
	part.Transparency = 1
	return part
end

-- Words that float up and fade.
function Juice.float(text: string, position: Vector3, colour: Color3?, size: number?)
	local part = marker(position)
	local label = Ui.make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		Text = text,
		TextScaled = true,
		TextColor3 = colour or Palette.StrawberryDeep,
	}, { Ui.make("UIStroke", { Color = Palette.Cream, Thickness = 2.5 }) })
	local height = size or 2
	local gui = Ui.make("BillboardGui", {
		Size = UDim2.fromScale(height * 5, height),
		LightInfluence = 0,
		AlwaysOnTop = true,
		Adornee = part,
		Parent = part,
	}, { label })
	Ui.pop(label, 0.3)
	Ui.tween(gui, 1, { StudsOffsetWorldSpace = Vector3.new(0, 4, 0) }, Enum.EasingStyle.Quad)
	Ui.tween(label, 1, { TextTransparency = 1 }, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
	Debris:AddItem(part, 1.1)
end

-- A puff of little coloured balls.
function Juice.burst(position: Vector3, colours, count: number?, speed: number?)
	local part = marker(position)
	for _, colour in colours do
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Color = ColorSequence.new(colour)
		emitter.LightEmission = 0.2
		emitter.Size =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1), NumberSequenceKeypoint.new(1, 0) })
		emitter.Lifetime = NumberRange.new(0.5, 1)
		emitter.Speed = NumberRange.new((speed or 14) * 0.5, speed or 14)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Acceleration = Vector3.new(0, -22, 0)
		emitter.Rate = 0
		emitter.Parent = part
		emitter:Emit(count or 8)
	end
	Debris:AddItem(part, 1.5)
end

-- A speech bubble. Typed out one letter at a time, with squeaks.
-- owner: a Puppet. Returns when the line has been read, so scenes can wait for it.
local talking = {}
function Juice.say(owner, text: string, seconds: number?, pitch: number?)
	if talking[owner] then
		talking[owner]:Destroy()
	end
	local scale = Ui.scale()
	local label = Ui.make("TextLabel", {
		Size = UDim2.new(1, -28, 1, -16),
		Position = UDim2.fromOffset(14, 8),
		Text = text,
		TextSize = 22 * scale,
		TextWrapped = true,
		MaxVisibleGraphemes = 0,
	})
	local length = utf8.len(text) or #text
	local width = math.clamp(length * 11.5 + 48, 110, 300)
	local lines = math.ceil((length * 12) / (width - 36))
	local gui = Ui.make("BillboardGui", {
		Size = UDim2.fromOffset(width * scale, lines * 25 * scale + 24),
		StudsOffsetWorldSpace = Vector3.new(0, owner:height() + 0.4, 0),
		SizeOffset = Vector2.new(0, 0.5), -- sits on top of their head, however tall it is
		AlwaysOnTop = true,
		LightInfluence = 0,
		MaxDistance = 130,
		Adornee = owner.anchor,
		Parent = owner.anchor,
	}, {
		Ui.make(
			"Frame",
			{ Name = "Bubble", Size = UDim2.new(1, -8, 1, -8), Position = UDim2.fromOffset(4, 4) },
			{
				Ui.round(18),
				Ui.outline(3),
				label,
			}
		),
	})
	talking[owner] = gui
	Ui.pop(gui.Bubble, 0.4)
	for i = 1, length do
		if not gui.Parent then
			return
		end
		label.MaxVisibleGraphemes = i
		if i % 3 == 1 then
			Sounds.play("squeak", (pitch or 1) * (0.9 + math.random() * 0.25), owner.anchor)
		end
		task.wait(0.03)
	end
	task.wait(seconds or 1.6)
	if talking[owner] == gui then
		talking[owner] = nil
	end
	gui:Destroy()
end

-- A little sign over a puppet's head: "!", "?", "zzz", "good job".
-- Returns the gui; destroy it when done, or give it some seconds to live.
function Juice.sign(owner, text: string, seconds: number?, background: Color3?)
	local scale = Ui.scale()
	local width = math.max(utf8.len(text) * 15 + 28, 44)
	local gui = Ui.make("BillboardGui", {
		Size = UDim2.fromOffset(width * scale, 48 * scale),
		StudsOffsetWorldSpace = Vector3.new(0, owner:height() + 0.3, 0),
		SizeOffset = Vector2.new(0, 0.5),
		AlwaysOnTop = true,
		LightInfluence = 0,
		MaxDistance = 110,
		Adornee = owner.anchor,
		Parent = owner.anchor,
	}, {
		Ui.make("TextLabel", {
			Name = "Words",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -8, 1, -8),
			BackgroundTransparency = 0,
			BackgroundColor3 = background or Palette.Cream,
			Text = text,
			TextSize = 26 * scale,
		}, { Ui.round(14), Ui.outline(3) }),
	})
	Ui.pop(gui.Words, 0.3)
	if seconds then
		Debris:AddItem(gui, seconds)
	end
	return gui
end

local shakeUntil, shakeSize = 0, 0
function Juice.shake(size: number, seconds: number)
	shakeSize, shakeUntil = size, os.clock() + seconds
end

-- Called last thing every frame, after whoever owns the camera has moved it.
function Juice.step()
	local left = shakeUntil - os.clock()
	if left > 0 then
		local camera = Workspace.CurrentCamera
		local s = shakeSize * math.min(left * 3, 1)
		camera.CFrame *= CFrame.new((math.random() - 0.5) * s, (math.random() - 0.5) * s, 0)
	end
end

return Juice
