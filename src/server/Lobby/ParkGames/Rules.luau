--!strict
local Rules = {}
function Rules.wave(elapsed: number): number
	return math.clamp(1 + math.floor(elapsed / 10), 1, 3)
end

function Rules.warningTime(wave: number): number
	return 1.05 - 0.22 * (math.clamp(wave, 1, 3) - 1)
end

function Rules.goldTarget(chain: number, elapsed: number): boolean
	return chain % 4 == 3 or (elapsed >= 15 and chain % 2 == 1)
end

function Rules.hearts(current: number, clash: boolean): number
	return math.clamp(current + (if clash then 1 else -1), 0, 3)
end

function Rules.comboPoints(combo: number, gold: boolean): number
	return (if gold then 25 else 10) * math.clamp(1 + math.floor((combo - 1) / 3), 1, 3)
end
function Rules.popWindow(elapsed: number): number
	return 1.95 - 0.72 * math.clamp(elapsed / 20, 0, 1)
end
function Rules.survivalScore(elapsed: number, completed: boolean): number
	return if completed then 50 else math.clamp(math.floor(elapsed), 0, 30)
end
function Rules.coins(mode: string, score: number, cap: number): number
	if mode ~= "PopUpPunch" and mode ~= "GloveSurvival" then
		return 0
	end
	local divisor = if mode == "PopUpPunch" then 50 else 10
	return math.clamp(math.floor(score / divisor), 0, cap)
end
return Rules
