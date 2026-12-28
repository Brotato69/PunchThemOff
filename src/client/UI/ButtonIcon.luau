--!strict
-- Small, locally drawn menu symbols. The drawing is 32 units square and follows the HUD scale.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local create = Vide.create
local ink = Color3.fromRGB(28, 33, 75)
local white = Color3.fromRGB(255, 255, 255)
local yellow = Color3.fromRGB(255, 219, 66)

local function icon(name: string): Instance
	local pieces: { Instance } = {}
	local function mark(x: number, y: number, w: number, h: number, round: number, color: Color3, angle: number?)
		table.insert(
			pieces,
			create("Frame")({
				Name = "Detail",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(x, y),
				Size = UDim2.fromOffset(w, h),
				Rotation = angle or 0,
				BackgroundColor3 = color,
				BorderSizePixel = 0,
				ZIndex = #pieces + 1,
				create("UICorner")({ CornerRadius = UDim.new(0, round) }),
			})
		)
	end
	if name == "Locker" then
		mark(16, 16, 18, 24, 3, white)
		mark(16, 16, 14, 20, 2, Color3.fromRGB(200, 177, 255))
		for i = 0, 2 do
			mark(16, 9 + i * 3, 9, 1.6, 1, ink)
		end
		mark(12, 21, 2.4, 5, 1, ink)
	elseif name == "Shop" then
		mark(16, 19, 20, 15, 2, white)
		mark(11.5, 22, 6, 9, 1, ink)
		mark(20.5, 19, 6, 4, 1, Color3.fromRGB(36, 181, 125))
		mark(16, 12, 24, 7, 2, ink)
		for i = -2, 2 do
			mark(16 + 4.6 * i, 10, 4.7, 8, 2, if i % 2 == 0 then white else Color3.fromRGB(66, 232, 152))
		end
	elseif name == "Pass" then
		mark(16, 16, 23, 17, 3, yellow, -12)
		for _, x in { 4.5, 27.5 } do
			mark(x, 16 - (x - 16) * 0.21, 5, 5, 3, ink)
		end
		table.insert(
			pieces,
			create("TextLabel")({
				Name = "Star",
				Size = UDim2.fromOffset(32, 32),
				BackgroundTransparency = 1,
				Font = Enum.Font.GothamBold,
				Text = "★",
				TextColor3 = ink,
				TextSize = 16,
				Rotation = -12,
				ZIndex = 5,
			})
		)
	elseif name == "Rewards" then
		mark(16, 20, 21, 17, 3, yellow)
		mark(16, 12, 24, 6, 2, white)
		mark(16, 19, 4, 20, 1, Color3.fromRGB(235, 87, 100))
		mark(12, 8, 9, 4, 2, white, 35)
		mark(20, 8, 9, 4, 2, white, -35)
	elseif name == "Quests" then
		mark(16, 17, 19, 21, 3, white)
		mark(16, 7, 11, 7, 3, ink)
		mark(16, 6.5, 8, 4, 2, yellow)
		mark(13, 19, 8, 3.5, 1, ink, 44)
		mark(19, 17, 12, 3.5, 1, ink, -47)
	elseif name == "Afk" then
		mark(15, 17, 20, 20, 10, yellow)
		mark(20, 12, 18, 18, 9, ink)
		mark(23, 9, 8, 2.5, 2, white)
		mark(23, 9, 2.5, 8, 2, white)
	else
		for i = 0, 3 do
			mark(16, 16, 5.5, 24, 1.5, white, i * 45)
		end
		mark(16, 16, 19, 19, 10, white)
		mark(16, 16, 9, 9, 5, ink)
	end
	return create("Frame")({
		Name = "Icon",
		BackgroundColor3 = ink,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(32, 32),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 6, 0.5, 0),
		create("UICorner")({ CornerRadius = UDim.new(0, 9) }),
		pieces,
	})
end

return icon
