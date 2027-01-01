-- Small helpers for building menus in the game's style.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Palette = require(ReplicatedStorage.Shared.Config.Palette)

local Ui = {}

Ui.FONT = Enum.Font.FredokaOne

-- Ui.make("Frame", { Size = ... }, { child, child })
function Ui.make(class: string, props, children)
	local object = Instance.new(class)
	if object:IsA("GuiObject") then
		object.BorderSizePixel = 0
		object.BackgroundColor3 = Palette.Cream
	end
	if object:IsA("TextLabel") or object:IsA("TextButton") then
		object.Font = Ui.FONT
		object.TextColor3 = Palette.Cocoa
		object.BackgroundTransparency = if object:IsA("TextLabel") then 1 else 0
	end
	if object:IsA("TextButton") then
		object.AutoButtonColor = false
	end
	local parent
	for key, value in props or {} do
		if key == "Parent" then
			parent = value
		else
			object[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = object
	end
	object.Parent = parent
	return object
end

function Ui.round(radius: number?)
	return Ui.make("UICorner", { CornerRadius = if radius then UDim.new(0, radius) else UDim.new(0.5, 0) })
end

function Ui.outline(thickness: number?, colour: Color3?)
	return Ui.make("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = colour or Palette.Cocoa,
		Thickness = thickness or 3,
	})
end

function Ui.tween(
	object: Instance,
	seconds: number,
	goals,
	style: Enum.EasingStyle?,
	direction: Enum.EasingDirection?
)
	local info = TweenInfo.new(seconds, style or Enum.EasingStyle.Back, direction or Enum.EasingDirection.Out)
	local tween = TweenService:Create(object, info, goals)
	tween:Play()
	return tween
end

-- Squash a piece of UI, the same way everything else squashes.
function Ui.pop(object: GuiObject, from: number?)
	local scale = object:FindFirstChildOfClass("UIScale") or Ui.make("UIScale", { Parent = object })
	scale.Scale = from or 1.25
	Ui.tween(scale, 0.25, { Scale = 1 })
end

-- How big to draw menus and speech bubbles on this screen: smaller on phones.
function Ui.scale(): number
	local size = Workspace.CurrentCamera.ViewportSize
	return math.clamp(math.min(size.X / 1000, size.Y / 640), 0.62, 1.15)
end

function Ui.screen(name: string, order: number)
	return Ui.make("ScreenGui", {
		Name = name,
		DisplayOrder = order,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
end

return Ui
