--!strict

-- The friend bonus (as in Bombastic): a player with a friend in the same server gets a few percent more coins from a
-- match (Config.rewards.friendBonusPercent, see Payout).
local FriendBonus = {}

-- The server sets this player attribute to true while the player has a friend in the same server, so their screen can
-- show it, and false when they have none.
FriendBonus.ATTRIBUTE = "HasFriendBonus"

return FriendBonus
