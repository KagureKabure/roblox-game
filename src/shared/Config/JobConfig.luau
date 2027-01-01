-- Every job in one table. To add a job: add a row here, add its rules to
-- shared/Rules, and add its mini-game to client/Controllers.
local JobConfig = {
	SHIFT_SECONDS = 45,
	COUNTDOWN_SECONDS = 3,
	MAX_OOPSIES = 3,
}

JobConfig.jobs = {
	TrashPicker = {
		order = 1,
		name = "Trash Picker",
		price = 0,
		pay = 10, -- biscuits for a 3-heart shift with no tools
		hearts = { two = 11, three = 18 }, -- score needed
		hint = "Scoop the colour Binny wants, then feed him!",
		tool = { name = "Tongs", blurb = "Longer reach, and you carry 4.", shifts = 2, bonus = 0.5 },
	},
	PupWalker = {
		order = 2,
		name = "Pup Walker",
		price = 15,
		pay = 20,
		hearts = { two = 19, three = 28 },
		hint = "Follow the paw prints. See a “!”? Press HEEL!",
		tool = { name = "Stretchy Leads", blurb = "More time before a tangle.", shifts = 2, bonus = 0.5 },
	},
}

function JobConfig.toolPrice(jobId: string): number
	local job = JobConfig.jobs[jobId]
	return job.tool.shifts * job.pay
end

return JobConfig
