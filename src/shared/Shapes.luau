-- Soft building blocks. Nothing in Crumbton has a sharp corner.
local Shapes = {}

-- shape: "Ball" (any egg shape), "Block" or "Cylinder" (its length runs along X).
function Shapes.part(shape: string, size: Vector3, cf: CFrame, colour: Color3, parent: Instance?): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Color = colour
	part.Size = size
	part.CFrame = cf
	if shape == "Cylinder" then
		part.Shape = Enum.PartType.Cylinder
	elseif shape == "Ball" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	part.Parent = parent
	return part
end

local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)

-- A standing cylinder. `cf` is its middle.
function Shapes.pillar(height: number, width: number, cf: CFrame, colour: Color3, parent: Instance?): Part
	return Shapes.part("Cylinder", Vector3.new(height, width, width), cf * UPRIGHT, colour, parent)
end

-- A solid part: players bump into it.
function Shapes.solid(part: Part): Part
	part.CanCollide = true
	part.CanQuery = true
	return part
end

-- An invisible wall or collider.
function Shapes.collider(size: Vector3, cf: CFrame, parent: Instance?): Part
	local part = Shapes.solid(Shapes.part("Block", size, cf, Color3.new(1, 1, 1), parent))
	part.Transparency = 1
	part.CastShadow = false
	return part
end

-- A box with every edge and corner rounded off.
function Shapes.roundBox(size: Vector3, radius: number, cf: CFrame, colour: Color3, parent: Instance?): Model
	local model = Instance.new("Model")
	local d = radius * 2
	local inner = size - Vector3.new(d, d, d)
	local function add(shape, partSize, offset)
		return Shapes.part(shape, partSize, cf * offset, colour, model)
	end
	Shapes.solid(add("Block", Vector3.new(size.X, inner.Y, inner.Z), CFrame.new()))
	Shapes.solid(add("Block", Vector3.new(inner.X, size.Y, inner.Z), CFrame.new()))
	Shapes.solid(add("Block", Vector3.new(inner.X, inner.Y, size.Z), CFrame.new()))
	local hx, hy, hz = inner.X / 2, inner.Y / 2, inner.Z / 2
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			add("Cylinder", Vector3.new(inner.X, d, d), CFrame.new(0, a * hy, b * hz))
			add("Cylinder", Vector3.new(inner.Y, d, d), CFrame.new(a * hx, 0, b * hz) * UPRIGHT)
			add(
				"Cylinder",
				Vector3.new(inner.Z, d, d),
				CFrame.new(a * hx, b * hy, 0) * CFrame.Angles(0, math.pi / 2, 0)
			)
			for _, c in { -1, 1 } do
				add("Ball", Vector3.new(d, d, d), CFrame.new(a * hx, b * hy, c * hz))
			end
		end
	end
	model.Parent = parent
	return model
end

return Shapes
