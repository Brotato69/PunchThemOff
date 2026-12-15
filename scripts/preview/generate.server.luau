--!strict
-- Builds the arena preview (Arena.preview) and prints it as a Rojo model file, for scripts/preview.sh.

local HttpService = game:GetService("HttpService")
local ServerScriptService = game:GetService("ServerScriptService")

local Arena = require(ServerScriptService.Server.Arena.Arena) :: any

local function vector(value: Vector3): { number }
	return { value.X, value.Y, value.Z }
end

local function cframe(value: CFrame): { [string]: any }
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = value:GetComponents()
	return { position = { x, y, z }, orientation = { { r00, r01, r02 }, { r10, r11, r12 }, { r20, r21, r22 } } }
end

local function serialize(instance: Instance): { [string]: any }
	local properties: { [string]: any } = {}
	if instance:IsA("BasePart") then
		properties.Size = vector(instance.Size)
		properties.CFrame = { CFrame = cframe(instance.CFrame) }
		properties.Color = { instance.Color.R, instance.Color.G, instance.Color.B }
		properties.Material = instance.Material.Name
		properties.Transparency = instance.Transparency
		properties.Anchored = instance.Anchored
		properties.CanCollide = instance.CanCollide
		properties.CanQuery = instance.CanQuery
		properties.CanTouch = instance.CanTouch
		properties.Locked = true
		properties.TopSurface = instance.TopSurface.Name
		properties.BottomSurface = instance.BottomSurface.Name
		if instance:IsA("Part") then
			properties.Shape = instance.Shape.Name
		end
	end
	local children = {}
	for _, child in instance:GetChildren() do
		if child:IsA("BasePart") or child:IsA("Model") or child:IsA("Folder") then
			table.insert(children, serialize(child))
		end
	end
	return { name = instance.Name, className = instance.ClassName, properties = properties, children = children }
end

local tree = serialize(Arena.preview())
print("PREVIEW_JSON:" .. HttpService:JSONEncode(tree))
