--!strict

-- Asks the server to open one of the player's weekly boxes, or tells it the player looked at the Battle Pass. The server
-- decides what is in a box and gives it (see ProgressService); the screen only shows the answer.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local ProgressActions = {}

-- Waits for the answer (see Net.openBox). A failure to reach the server counts as "Failed".
function ProgressActions.openBox(): Net.BoxAnswer
	local ok, result = Net.openBox:request():await()
	if ok then
		return result
	end
	return { result = "Failed", item = "", coins = 0 }
end

function ProgressActions.passSeen()
	Net.passSeen:fire()
end

return ProgressActions
