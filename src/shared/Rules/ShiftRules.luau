-- Hearts and pay. The same for every job.
local ShiftRules = {}

-- Share of a job's pay, from the design doc.
ShiftRules.SHARE = { [1] = 0.6, [2] = 0.8, [3] = 1, golden = 1.5, fired = 0.25 }

function ShiftRules.hearts(score: number, needed: { two: number, three: number }): number
	if score >= needed.three then
		return 3
	elseif score >= needed.two then
		return 2
	end
	return 1
end

-- `cannonShare` is what the landing earned, and only counts when fired.
function ShiftRules.result(score: number, oopsies: number, needed, fired: boolean, cannonShare: number?)
	if fired then
		-- A good landing pays as much as a 2-heart shift, never more.
		local share = math.min(ShiftRules.SHARE.fired + (cannonShare or 0), ShiftRules.SHARE[2])
		return { hearts = 0, golden = false, fired = true, share = share }
	end
	local hearts = ShiftRules.hearts(score, needed)
	local golden = hearts == 3 and oopsies == 0
	return {
		hearts = hearts,
		golden = golden,
		fired = false,
		share = if golden then ShiftRules.SHARE.golden else ShiftRules.SHARE[hearts],
	}
end

function ShiftRules.fullPay(job, hasTool: boolean): number
	return job.pay * (1 + (if hasTool then job.tool.bonus else 0))
end

-- Whole biscuits, and never zero: everyone who turns up gets something.
function ShiftRules.pay(job, hasTool: boolean, share: number): number
	return math.max(1, math.floor(ShiftRules.fullPay(job, hasTool) * share + 0.5))
end

return ShiftRules
