-- Writes down everything on screen at one moment, for render.mjs to draw.
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local function numbers(value)
	local kind = typeof(value)
	if kind == "UDim2" then
		return { value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset }
	elseif kind == "Vector2" then
		return { value.X, value.Y }
	elseif kind == "Vector3" then
		return { value.X, value.Y, value.Z }
	elseif kind == "Color3" then
		return { value.R, value.G, value.B }
	elseif kind == "CFrame" then
		return { value:GetComponents() }
	elseif kind == "UDim" then
		return { value.Scale, value.Offset }
	elseif kind == "EnumItem" then
		return value.Name
	end
	return value
end

local GUI = {
	"Size",
	"Position",
	"AnchorPoint",
	"BackgroundColor3",
	"BackgroundTransparency",
	"Visible",
	"Rotation",
	"ClipsDescendants",
	"Text",
	"TextSize",
	"TextColor3",
	"TextTransparency",
	"TextWrapped",
	"TextScaled",
	"TextXAlignment",
	"MaxVisibleGraphemes",
	"CornerRadius",
	"Color",
	"Thickness",
	"ApplyStrokeMode",
	"Scale",
	"ZIndex",
}
local function guiTree(object)
	local out = { class = object.ClassName, children = {} }
	for _, key in GUI do
		-- Only what was actually set; the page knows Roblox's defaults.
		if object._set[key] ~= nil then
			out[key] = numbers(object._set[key])
		end
	end
	for _, child in object:GetChildren() do
		table.insert(out.children, guiTree(child))
	end
	return out
end

return function(Runtime, path, camera)
	local R = Runtime.roblox
	local workspace = Runtime.service("Workspace")
	local parts, signs, billboards, screens = {}, {}, {}, {}
	local function add(shape, cf, size, colour, transparency)
		table.insert(parts, {
			shape = shape,
			cf = numbers(cf),
			size = numbers(size),
			colour = numbers(colour),
			t = transparency or 0,
		})
	end

	local people = {}
	for _, player in Runtime.service("Players"):GetPlayers() do
		people[player.Character] = true
		-- A stand-in avatar.
		local root = player.Character.HumanoidRootPart.CFrame
		local skin, shirt, legs =
			R.Color3.fromHex("#F6D2B8"), R.Color3.fromHex("#8C7BD1"), R.Color3.fromHex("#5A6B9A")
		add("Block", root * R.CFrame.new(0, 0.1, 0), R.Vector3.new(2, 2, 1), shirt)
		add("Block", root * R.CFrame.new(-0.52, -1.95, 0), R.Vector3.new(0.96, 2.1, 1), legs)
		add("Block", root * R.CFrame.new(0.52, -1.95, 0), R.Vector3.new(0.96, 2.1, 1), legs)
		add("Block", root * R.CFrame.new(-1.5, 0.1, 0), R.Vector3.new(0.95, 2, 0.95), skin)
		add("Block", root * R.CFrame.new(1.5, 0.1, 0), R.Vector3.new(0.95, 2, 0.95), skin)
		add("Ball", root * R.CFrame.new(0, 1.75, 0), R.Vector3.new(1.35, 1.35, 1.35), skin)
	end

	for _, object in workspace:GetDescendants() do
		if object:IsA("BasePart") and object.Transparency < 1 and not people[object.Parent] then
			local shape = "Block"
			if object:FindFirstChildOfClass("SpecialMesh") then
				shape = "Ball"
			elseif object.ClassName == "Part" and object.Shape == R.Enum.PartType.Cylinder then
				shape = "Cylinder"
			end
			add(shape, object.CFrame, object.Size, object.Color, object.Transparency)
		elseif object.ClassName == "SurfaceGui" then
			local part = object.Parent
			table.insert(signs, {
				cf = numbers(part.CFrame),
				size = numbers(part.Size),
				face = object.Face.Name,
				gui = guiTree(object),
				perStud = object.PixelsPerStud,
			})
		elseif object.ClassName == "BillboardGui" then
			local offset = object._set.StudsOffsetWorldSpace or R.Vector3.zero
			table.insert(billboards, {
				at = numbers(object.Adornee.CFrame.Position + offset),
				size = numbers(object.Size),
				nudge = numbers(object._set.SizeOffset or R.Vector2.zero),
				gui = guiTree(object),
			})
		end
	end
	for _, screen in Runtime.player and Runtime.player.PlayerGui:GetChildren() or {} do
		table.insert(screens, guiTree(screen))
	end

	-- Where the player would be looking from.
	local view = workspace.CurrentCamera
	local cam = camera or { cf = numbers(view.CFrame), fov = view.FieldOfView }
	fs.writeFile(
		path,
		serde.encode(
			"json",
			{ parts = parts, signs = signs, billboards = billboards, screens = screens, cam = cam }
		)
	)
end
