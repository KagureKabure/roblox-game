-- Who applies, and what they earn.
local InternConfig = require("../Config/InternConfig")

local InternRules = {}

-- 0.1 has no résumé mailbox, so each intern turns up after a moment in the game.
-- Every moment has a plain shift count as a back-up, so nobody can miss one.
local READY = {
	Nugget = function(stats)
		return stats.fired >= 1 or stats.shifts >= 3
	end,
	Waffle = function(stats)
		return (stats.best.PupWalker or 0) >= 2 or stats.shifts >= 8
	end,
	SirWaddles = function(stats)
		return stats.pond >= 1 or stats.shifts >= 12
	end,
}

function InternRules.nextApplicant(data): string?
	if #data.interns >= InternConfig.DESKS then
		return nil
	end
	local best
	for id, intern in InternConfig.interns do
		local hired = false
		for _, mine in data.interns do
			hired = hired or mine.id == id
		end
		if not hired and READY[id](data.stats) then
			if not best or intern.order < InternConfig.interns[best].order then
				best = id
			end
		end
	end
	return best
end

-- Biscuits per minute while copying a job that pays `fullPay` for a 3-heart shift.
function InternRules.perMinute(intern, jobId: string, fullPay: number): number
	local share = InternConfig.levels[intern.level].share
	local dream = InternConfig.interns[intern.id].dreamJob == jobId
	return fullPay * share * (if dream then InternConfig.DREAM_MULTIPLIER else 1)
end

return InternRules
