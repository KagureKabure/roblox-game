-- Share = biscuits earned per minute, as a share of your shift pay.
local InternConfig = {
	DESKS = 3,
	DREAM_MULTIPLIER = 2,
	levels = {
		FreshGrad = { name = "Fresh Grad", share = 0.05 },
		Junior = { name = "Junior", share = 0.08 },
		Senior = { name = "Senior", share = 0.12 },
		Manager = { name = "Manager", share = 0.18 },
		Legend = { name = "Legend", share = 0.30 },
	},
}

-- `order` is the order they apply in when more than one is ready.
InternConfig.interns = {
	Nugget = {
		order = 1,
		name = "Nugget",
		animal = "hamster",
		dreamJob = "TrashPicker",
		line = "I once carried a grape.",
	},
	Waffle = {
		order = 2,
		name = "Waffle",
		animal = "corgi",
		dreamJob = "PupWalker",
		line = "I would like to walk the dogs. I am the dogs.",
	},
	SirWaddles = {
		order = 3,
		name = "Sir Waddles",
		animal = "duck",
		dreamJob = "Postie",
		line = "I have never been on time. I will not start now.",
	},
}

return InternConfig
