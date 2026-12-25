--!strict

-- The shop's photo studio: small 3D pictures of its products, made of plain parts under a soft light and drawn in a
-- ViewportFrame, so nothing is added to the world.

-- What a part of a product is shaped like. An oval is an egg shape (a ball part can only be round).
export type Shape = "Ball" | "Oval" | "Block" | "Cylinder" | "Wedge"

export type Picture = {
	-- What shows it. It fills its parent, and the product's parts go in it.
	view: ViewportFrame,
	-- Points the camera at `target` from `distance` studs away and `height` studs higher, seen from the side `turn`
	-- degrees round from the front (+Z), and leaning over by `roll` degrees. The light moves along with the camera, so
	-- something that turns stays as well lit.
	aim: (target: Vector3, distance: number, height: number, turn: number, roll: number?) -> (),
}

local AMBIENT = Color3.fromRGB(160, 160, 168)
local LIGHT = Color3.fromRGB(255, 249, 238)
-- Where the light goes, as the camera sees it: down, to the right and away from it.
local LIGHT_DIRECTION = Vector3.new(0.5, -0.9, -0.95)

local SHAPES: { [Shape]: Enum.PartType } = {
	Ball = Enum.PartType.Ball,
	Oval = Enum.PartType.Block,
	Block = Enum.PartType.Block,
	Cylinder = Enum.PartType.Cylinder,
	Wedge = Enum.PartType.Wedge,
}

local Studio = {
	-- Turns a cylinder (whose length runs along X) upright, and a glove or a spring (which run along -Z).
	FLAT = CFrame.Angles(0, 0, math.rad(90)),
	UPRIGHT = CFrame.Angles(math.rad(90), 0, 0),
}

-- A picture seen through a camera that shows `fieldOfView` degrees from top to bottom.
function Studio.new(fieldOfView: number): Picture
	local view = Instance.new("ViewportFrame")
	view.Name = "Picture"
	view.Size = UDim2.fromScale(1, 1)
	view.BackgroundTransparency = 1
	view.Ambient = AMBIENT
	view.LightColor = LIGHT
	local camera = Instance.new("Camera")
	camera.FieldOfView = fieldOfView
	camera.Parent = view
	view.CurrentCamera = camera
	return {
		view = view,
		aim = function(target: Vector3, distance: number, height: number, turn: number, roll: number?)
			local angle = math.rad(turn)
			local from = target + Vector3.new(math.sin(angle) * distance, height, math.cos(angle) * distance)
			local at = CFrame.lookAt(from, target) * CFrame.Angles(0, 0, math.rad(roll or 0))
			camera.CFrame = at
			view.LightDirection = at:VectorToWorldSpace(LIGHT_DIRECTION)
		end,
	}
end

-- One part of a product.
function Studio.piece(
	parent: Instance,
	shape: Shape,
	size: Vector3,
	at: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local part = Instance.new("Part")
	part.Name = shape
	part.Shape = SHAPES[shape]
	part.Size = size
	part.CFrame = at
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if shape == "Oval" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	part.Parent = parent
	return part
end

return Studio
