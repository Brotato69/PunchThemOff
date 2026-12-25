--!strict

-- A product's picture on its backdrop with round corners: sand-coloured, like a photo studio, for a glove or a spring,
-- and the blue of the sea for an effect, whose colours are bright. On a card it stands still. In the preview it moves,
-- and only while it is looked at: nothing runs for a picture that is not on the screen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Vide = require(ReplicatedStorage.Packages.Vide)
local ItemScenes = require(script.Parent.ItemScenes)
local ShopStyle = require(script.Parent.ShopStyle)

local create = Vide.create

local ItemPicture = {}

local STUDIO = ColorSequence.new(ShopStyle.STUDIO:Lerp(ShopStyle.WHITE, 0.45), ShopStyle.STUDIO)
local SEA = ColorSequence.new(Color3.fromRGB(132, 210, 250), Color3.fromRGB(44, 148, 220))

local function backdrop(item: Catalogue.Item, picture: GuiObject, props: { [any]: any }): Instance
	props.Name = props.Name or "Picture"
	props.BackgroundColor3 = ShopStyle.WHITE
	props.BorderSizePixel = 0
	props.ClipsDescendants = true
	table.insert(props, ShopStyle.corner(ShopStyle.ROUND - 4))
	table.insert(
		props,
		create("UIGradient")({ Rotation = 90, Color = if ItemScenes.overSea(item) then SEA else STUDIO })
	)
	table.insert(props, picture)
	return create("Frame")(props)
end

-- A still picture of an item. Set where it goes with the props.
function ItemPicture.still(item: Catalogue.Item, props: { [any]: any }): Instance
	return backdrop(item, ItemScenes.still(item), props)
end

-- An item as a moving preview, shown with what the player wears. It stands still while `running` says no. Set where it
-- goes with the props. For use inside a Vide component, which stops it for good when it goes away.
function ItemPicture.moving(
	item: Catalogue.Item,
	worn: ItemScenes.Worn,
	running: () -> boolean,
	props: { [any]: any }
): Instance
	local holder = Instance.new("Frame")
	holder.Name = "Scene"
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundTransparency = 1
	local shown = 0
	local scene: ItemScenes.Scene? = nil
	-- Built again when the player puts on something else that shows in it.
	Vide.effect(function()
		local built = ItemScenes.moving(item, worn)
		built.pose(shown)
		built.view.Parent = holder
		scene = built
		Vide.cleanup(function()
			built.view:Destroy()
			if scene == built then
				scene = nil
			end
		end)
	end)
	Vide.effect(function()
		if not running() then
			return
		end
		local connection = RunService.PreRender:Connect(function(passed: number)
			shown += passed
			if scene ~= nil then
				scene.pose(shown)
			end
		end)
		Vide.cleanup(connection)
	end)
	return backdrop(item, holder, props)
end

return ItemPicture
