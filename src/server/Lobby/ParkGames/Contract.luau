--!strict
-- The artist's named objects are the boundary between Studio and gameplay code.
local Contract = {}
function Contract.part(parent: Instance, name: string): BasePart
	local item = parent:FindFirstChild(name)
	assert(item and item:IsA("BasePart"), parent:GetFullName() .. "." .. name .. " must be a BasePart")
	assert(item.Anchored, item:GetFullName() .. " must be anchored")
	return item
end
function Contract.model(parent: Instance, name: string): Model
	local item = parent:FindFirstChild(name)
	assert(item and item:IsA("Model"), parent:GetFullName() .. "." .. name .. " must be a Model")
	return item
end
function Contract.folder(parent: Instance, name: string): Folder
	local item = parent:FindFirstChild(name)
	assert(item and item:IsA("Folder"), parent:GetFullName() .. "." .. name .. " must be a Folder")
	return item
end
function Contract.label(parent: Instance, name: string): TextLabel
	local item = parent:FindFirstChild(name, true)
	assert(item and item:IsA("TextLabel"), parent:GetFullName() .. " requires a TextLabel named " .. name)
	return item
end
function Contract.inside(zone: BasePart, position: Vector3): boolean
	local p = zone.CFrame:PointToObjectSpace(position)
	local h = zone.Size / 2
	return math.abs(p.X) <= h.X and math.abs(p.Y) <= h.Y and math.abs(p.Z) <= h.Z
end
function Contract.flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end
return Contract
