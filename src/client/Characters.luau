-- What everyone looks like. Sizes in studs, feet at y = 0, facing -Z.
-- Rules for anything new: two low, wide, dark oval eyes and one tiny mouth; no nose,
-- no eyebrows, no teeth; no sharp corners; wears one thing that's too big for it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local P = require(ReplicatedStorage.Shared.Config.Palette)

local v = Vector3.new

local function ball(size, at, colour, turn, tag, pivot)
	return { shape = "Ball", size = size, at = at, colour = colour, turn = turn, tag = tag, pivot = pivot }
end
-- width, height, depth, standing up
local function pillar(size, at, colour, turn, tag, pivot)
	return { shape = "Pillar", size = size, at = at, colour = colour, turn = turn, tag = tag, pivot = pivot }
end
local function join(...)
	local out = {}
	for _, list in { ... } do
		for _, bit in list do
			table.insert(out, bit)
		end
	end
	return out
end

local function bowTie(at, size, colour)
	return {
		ball(v(size, size * 0.72, size * 0.35), at + v(-size * 0.5, 0, 0), colour, v(0, 0, -14)),
		ball(v(size, size * 0.72, size * 0.35), at + v(size * 0.5, 0, 0), colour, v(0, 0, 14)),
		ball(v(size * 0.42, size * 0.42, size * 0.45), at + v(0, 0, -size * 0.06), P.Cream),
	}
end
local function longTie(at, size, colour)
	return {
		ball(v(size * 0.5, size * 0.42, size * 0.35), at, colour),
		ball(v(size * 0.62, size * 1.5, size * 0.3), at + v(0, -size * 0.85, -size * 0.04), colour),
	}
end

local Characters = {}

-- A bin with a big appetite.
Characters.Binny = {
	name = "Binny",
	height = 5.4,
	bits = join({
		ball(v(4.1, 1.5, 4.1), v(0, 0.62, 0), P.SkyDeep),
		pillar(v(4.1, 2.9, 4.1), v(0, 2.05, 0), P.SkyDeep),
		pillar(v(4.6, 0.55, 4.6), v(0, 3.6, 0), P.Cream),
		pillar(v(3.7, 0.1, 3.7), v(0, 3.86, 0), P.Cocoa),
		ball(v(4.7, 2, 4.7), v(0, 3.95, 0), P.Sky, nil, "lid", v(0, 3.9, 2.1)),
		ball(v(0.95, 0.8, 0.95), v(0, 5.05, 0), P.Butter, nil, "lid", v(0, 3.9, 2.1)),
		ball(v(0.7, 1.2, 0.8), v(-2.2, 1.8, -0.3), P.SkyDeep, v(0, 0, -24), "armL", v(-2, 2.2, 0)),
		ball(v(0.7, 1.2, 0.8), v(2.2, 1.8, -0.3), P.SkyDeep, v(0, 0, 24), "armR", v(2, 2.2, 0)),
	}, bowTie(v(0, 0.95, -2.15), 1.3, P.StrawberryDeep)),
	face = {
		centre = v(0, 2, 0),
		radius = v(2.05, 50, 2.05),
		y = 2.45,
		gap = 0.98,
		eye = v(0.46, 0.66),
		mouthY = 2.05,
	},
}

-- The size of a shoe, in an enormous suit.
Characters.BossBun = {
	name = "Boss Bun",
	height = 4.4,
	bits = join({
		ball(v(0.75, 0.4, 1.05), v(-0.5, 0.18, -0.35), P.Cream),
		ball(v(0.75, 0.4, 1.05), v(0.5, 0.18, -0.35), P.Cream),
		ball(v(2.7, 2.1, 2.1), v(0, 1.15, 0), P.Cocoa),
		ball(v(2.3, 1.1, 1.6), v(0, 1.75, 0), P.Cocoa),
		ball(v(0.95, 2.1, 0.95), v(-1.3, 0.98, -0.25), P.Cocoa, v(-12, 0, -16), "armL", v(-1, 1.8, 0)),
		ball(v(0.95, 2.1, 0.95), v(1.3, 0.98, -0.25), P.Cocoa, v(-12, 0, 16), "armR", v(1, 1.8, 0)),
		ball(v(1.05, 1.5, 0.6), v(0, 1.45, -0.82), P.Cream),
		ball(v(1.9, 1.65, 1.65), v(0, 2.72, 0), P.Cream),
		ball(v(0.5, 1.9, 0.36), v(-0.46, 4.1, 0.12), P.Cream, v(0, 0, 9), "earL", v(-0.4, 3.3, 0.1)),
		ball(v(0.5, 1.9, 0.36), v(0.46, 4.1, 0.12), P.Cream, v(0, 0, -9), "earR", v(0.4, 3.3, 0.1)),
		ball(v(0.26, 1.35, 0.2), v(-0.46, 4.1, -0.05), P.Strawberry, v(0, 0, 9), "earL", v(-0.4, 3.3, 0.1)),
		ball(v(0.26, 1.35, 0.2), v(0.46, 4.1, -0.05), P.Strawberry, v(0, 0, -9), "earR", v(0.4, 3.3, 0.1)),
		ball(v(0.7, 0.7, 0.7), v(0, 0.95, 1.1), P.Cream),
	}, longTie(v(0, 1.9, -1.05), 0.72, P.StrawberryDeep)),
	face = {
		centre = v(0, 2.72, 0),
		radius = v(0.95, 0.82, 0.82),
		y = 2.66,
		gap = 0.47,
		eye = v(0.21, 0.32),
		mouthY = 2.42,
	},
}

Characters.Nugget = {
	name = "Nugget",
	height = 2.5,
	bits = join({
		ball(v(0.5, 0.26, 0.7), v(-0.36, 0.12, -0.25), P.Strawberry),
		ball(v(0.5, 0.26, 0.7), v(0.36, 0.12, -0.25), P.Strawberry),
		ball(v(1.5, 1.25, 1.35), v(0, 0.72, 0), P.Honey),
		ball(v(1.02, 0.95, 0.5), v(0, 0.68, -0.48), P.Cream),
		ball(v(1.8, 1.45, 1.5), v(0, 1.68, 0), P.Honey),
		ball(v(0.85, 0.62, 0.62), v(-0.42, 1.4, -0.5), P.Cream),
		ball(v(0.85, 0.62, 0.62), v(0.42, 1.4, -0.5), P.Cream),
		ball(v(0.52, 0.52, 0.26), v(-0.64, 2.34, 0.05), P.Honey, v(0, 0, 20)),
		ball(v(0.52, 0.52, 0.26), v(0.64, 2.34, 0.05), P.Honey, v(0, 0, -20)),
		ball(v(0.3, 0.3, 0.2), v(-0.64, 2.34, -0.06), P.Strawberry),
		ball(v(0.3, 0.3, 0.2), v(0.64, 2.34, -0.06), P.Strawberry),
		ball(v(0.34, 0.5, 0.34), v(-0.62, 0.9, -0.42), P.Honey, v(-40, 0, 0)),
		ball(v(0.34, 0.5, 0.34), v(0.62, 0.9, -0.42), P.Honey, v(-40, 0, 0)),
	}, longTie(v(0, 1.05, -0.78), 0.62, P.StrawberryDeep)),
	face = {
		centre = v(0, 1.68, 0),
		radius = v(0.9, 0.72, 0.75),
		y = 1.72,
		gap = 0.47,
		eye = v(0.2, 0.3),
		mouthY = 1.42,
		mouthZ = -0.83,
		mouthW = 0.16,
	},
}

-- Puppies and corgis share a shape.
local function dog(name, coat, ears, flop, extra)
	local ear = if flop then v(0.5, 1.02, 0.36) else v(0.58, 1, 0.3)
	local earAt = if flop then v(0.8, 1.72, -0.55) else v(0.56, 2.66, -0.5)
	local earTilt = if flop then 16 else -14
	return {
		name = name,
		height = 2.8,
		bits = join({
			ball(v(0.46, 0.75, 0.5), v(-0.42, 0.36, -0.45), P.Cream),
			ball(v(0.46, 0.75, 0.5), v(0.42, 0.36, -0.45), P.Cream),
			ball(v(0.46, 0.75, 0.5), v(-0.42, 0.36, 0.85), P.Cream),
			ball(v(0.46, 0.75, 0.5), v(0.42, 0.36, 0.85), P.Cream),
			ball(v(1.5, 1.25, 2.1), v(0, 0.92, 0.25), coat),
			ball(v(1.15, 1.05, 0.9), v(0, 0.88, -0.5), P.Cream),
			ball(v(0.42, 0.5, 0.8), v(0, 1.3, 1.35), coat, v(40, 0, 0), "tail", v(0, 1.1, 1.1)),
			ball(v(1.75, 1.5, 1.5), v(0, 1.9, -0.55), coat),
			ball(v(0.95, 0.66, 0.6), v(0, 1.58, -1.12), P.Cream),
			ball(ear, v(-earAt.X, earAt.Y, earAt.Z), ears, v(0, 0, -earTilt), "earL", v(-0.6, 2.2, -0.5)),
			ball(ear, earAt, ears, v(0, 0, earTilt), "earR", v(0.6, 2.2, -0.5)),
		}, extra or {}),
		face = {
			centre = v(0, 1.9, -0.55),
			radius = v(0.875, 0.75, 0.75),
			y = 1.9,
			gap = 0.48,
			eye = v(0.2, 0.3),
			mouthY = 1.58,
			mouthZ = -1.42,
			mouthW = 0.19,
		},
	}
end

Characters.Waffle = dog("Waffle", P.Caramel, P.Caramel, false, bowTie(v(0, 1.02, -1.08), 0.62, P.SkyDeep))

Characters.Pups = {
	dog("Biscuit", P.Cream:Lerp(P.Butter, 0.5), P.Caramel, true, {
		ball(v(1.5, 0.34, 1.35), v(0, 1.22, -0.5), P.StrawberryDeep),
		ball(v(0.52, 0.52, 0.3), v(0, 1, -1.1), P.Honey),
	}),
	dog("Button", P.CocoaSoft, P.Cocoa, true, {
		ball(v(1.5, 0.34, 1.35), v(0, 1.22, -0.5), P.Honey),
		ball(v(0.52, 0.52, 0.3), v(0, 1, -1.1), P.StrawberryDeep),
	}),
	-- Always asleep, in somebody's enormous nightcap.
	dog("Dozy", P.Caramel, P.CocoaSoft, true, {
		pillar(v(1.75, 0.4, 1.65), v(0, 2.48, -0.5), P.Cream, v(-6, 0, 0)),
		ball(v(1.45, 1.3, 1.35), v(0.05, 2.75, -0.45), P.SkyDeep),
		ball(v(0.8, 1.3, 0.8), v(0.62, 2.95, -0.2), P.SkyDeep, v(0, 0, -62)),
		ball(v(0.6, 0.6, 0.6), v(1.2, 2.55, -0.15), P.Cream),
	}),
}

local function duck(name, coat, extra)
	return {
		name = name,
		height = 2.5,
		bits = join({
			ball(v(0.5, 0.18, 0.75), v(-0.34, 0.09, -0.2), P.Honey),
			ball(v(0.5, 0.18, 0.75), v(0.34, 0.09, -0.2), P.Honey),
			ball(v(1.55, 1.25, 1.85), v(0, 0.78, 0.15), coat),
			ball(v(0.6, 0.5, 0.75), v(0, 1.15, 1.02), coat, v(38, 0, 0), "tail", v(0, 0.9, 0.9)),
			ball(v(0.34, 0.75, 1.15), v(-0.78, 0.85, 0.2), coat, v(0, 0, -10), "armL", v(-0.7, 1.1, 0)),
			ball(v(0.34, 0.75, 1.15), v(0.78, 0.85, 0.2), coat, v(0, 0, 10), "armR", v(0.7, 1.1, 0)),
			ball(v(1.5, 1.35, 1.35), v(0, 1.82, -0.25), coat),
			ball(v(0.78, 0.26, 0.62), v(0, 1.6, -0.98), P.Honey),
			ball(v(0.6, 0.18, 0.46), v(0, 1.47, -0.92), P.Caramel),
		}, extra or {}),
		face = {
			centre = v(0, 1.82, -0.25),
			radius = v(0.75, 0.68, 0.68),
			y = 1.84,
			gap = 0.44,
			eye = v(0.19, 0.29),
		},
	}
end

Characters.SirWaddles = duck(
	"Sir Waddles",
	P.Cream,
	join({
		pillar(v(1.9, 0.14, 1.9), v(0.05, 2.42, -0.2), P.Cocoa, v(0, 0, -7)),
		pillar(v(1.3, 1.25, 1.3), v(0.12, 3.05, -0.2), P.Cocoa, v(0, 0, -7)),
		pillar(v(1.36, 0.28, 1.36), v(0.07, 2.62, -0.2), P.StrawberryDeep, v(0, 0, -7)),
	}, bowTie(v(0, 1.05, -0.86), 0.5, P.StrawberryDeep))
)
Characters.SirWaddles.height = 3.8

Characters.LonelyDuck = duck("Lonely duck", P.Butter, {
	ball(v(1.1, 0.5, 1.1), v(0, 2.5, -0.2), P.Mint),
	ball(v(0.3, 0.3, 0.3), v(0, 2.8, -0.2), P.StrawberryDeep),
})

-- Trash is sad because it's lost. Each colour is its own shape too, so you never
-- need to tell the colours apart to play.
Characters.Trash = {
	Strawberry = {
		name = "Can",
		height = 1.9,
		bits = {
			pillar(v(1.25, 1.5, 1.25), v(0, 0.85, 0), P.StrawberryDeep),
			ball(v(1.25, 0.36, 1.25), v(0, 0.14, 0), P.Cream),
			ball(v(1.25, 0.36, 1.25), v(0, 1.6, 0), P.Cream),
			ball(v(0.5, 0.14, 0.36), v(0.1, 1.8, -0.08), P.SkyDeep, v(0, 30, 10)),
		},
		face = {
			centre = v(0, 0.85, 0),
			radius = v(0.625, 50, 0.625),
			y = 0.9,
			gap = 0.3,
			eye = v(0.17, 0.25),
			mouthY = 0.58,
		},
	},
	Butter = {
		name = "Peel",
		height = 1.9,
		bits = {
			ball(v(0.95, 1.35, 0.95), v(0, 0.98, 0), P.Honey),
			ball(v(0.34, 0.5, 0.34), v(0, 1.72, 0.02), P.CocoaSoft),
			ball(v(0.62, 1.25, 0.34), v(-0.62, 0.42, 0), P.Honey, v(0, 0, -58)),
			ball(v(0.62, 1.25, 0.34), v(0.62, 0.42, 0), P.Honey, v(0, 0, 58)),
			ball(v(0.62, 1.25, 0.34), v(0, 0.38, 0.6), P.Honey, v(-62, 0, 0)),
			ball(v(0.4, 0.9, 0.2), v(-0.66, 0.5, -0.05), P.Cream, v(0, 0, -58)),
			ball(v(0.4, 0.9, 0.2), v(0.66, 0.5, -0.05), P.Cream, v(0, 0, 58)),
		},
		face = {
			centre = v(0, 0.98, 0),
			radius = v(0.475, 0.675, 0.475),
			y = 1.0,
			gap = 0.24,
			eye = v(0.16, 0.24),
			mouthY = 0.72,
		},
	},
	Sky = {
		name = "Paper",
		height = 1.6,
		bits = {
			ball(v(1.5, 1.3, 1.4), v(0, 0.68, 0), P.SkyDeep),
			ball(v(0.85, 0.75, 0.8), v(-0.45, 1.0, 0.25), P.SkyDeep, v(0, 20, 30)),
			ball(v(0.8, 0.7, 0.8), v(0.5, 0.9, 0.28), P.Sky, v(10, 0, 20)),
			ball(v(0.75, 0.6, 0.7), v(0.35, 0.3, 0.4), P.Sky),
			ball(v(0.75, 0.55, 0.6), v(-0.4, 0.3, 0.42), P.Cream),
			ball(v(0.5, 0.45, 0.4), v(0.05, 1.3, 0.1), P.Cream),
		},
		face = {
			centre = v(0, 0.68, 0),
			radius = v(0.75, 0.65, 0.7),
			y = 0.7,
			gap = 0.34,
			eye = v(0.18, 0.26),
			mouthY = 0.42,
		},
	},
}

Characters.Mailbox = {
	name = "Mailbox",
	height = 5,
	bits = {
		pillar(v(0.7, 2.6, 0.7), v(0, 1.2, 0), P.Cream),
		pillar(v(2.7, 2.6, 2.7), v(0, 3.5, 0), P.StrawberryDeep, v(90, 0, 0)),
		ball(v(2.7, 2.7, 1.1), v(0, 3.5, 1.3), P.StrawberryDeep),
		ball(v(2.7, 2.7, 1.1), v(0, 3.5, -1.3), P.Strawberry),
		ball(v(2.3, 0.5, 0.5), v(0, 4.62, -1.25), P.Cream),
		ball(v(2.9, 0.7, 3.1), v(0, 2.2, 0), P.Cream),
		pillar(v(0.22, 1.5, 0.22), v(1.45, 4.3, 0.3), P.Cocoa, nil, "flag", v(1.45, 3.6, 0.3)),
		ball(v(0.25, 0.7, 1.1), v(1.45, 4.9, -0.1), P.Honey, nil, "flag", v(1.45, 3.6, 0.3)),
	},
	face = {
		centre = v(0, 3.5, -1.3),
		radius = v(1.35, 1.35, 0.55),
		y = 3.5,
		gap = 0.6,
		eye = v(0.28, 0.42),
		mouthY = 3.12,
	},
}

Characters.Lamppost = {
	name = "Lamppost",
	height = 10.6,
	bits = {
		ball(v(2, 0.9, 2), v(0, 0.3, 0), P.Cream),
		pillar(v(0.7, 5.6, 0.7), v(0, 2.9, 0), P.CocoaSoft),
		pillar(v(0.62, 2.7, 0.62), v(0, 6.9, 0), P.CocoaSoft, nil, "top", v(0, 5.6, 0)),
		ball(v(2.5, 2.3, 2.3), v(0, 8.9, 0), P.Butter, nil, "top", v(0, 5.6, 0)),
		pillar(v(3.1, 0.3, 3.1), v(0.08, 9.95, 0), P.SkyDeep, v(0, 0, -6), "top", v(0, 5.6, 0)),
		ball(v(2.2, 1.5, 2.2), v(0.1, 10.1, 0), P.SkyDeep, v(0, 0, -6), "top", v(0, 5.6, 0)),
	},
	face = {
		centre = v(0, 8.9, 0),
		radius = v(1.25, 1.15, 1.15),
		y = 8.8,
		gap = 0.6,
		eye = v(0.27, 0.42),
		mouthY = 8.35,
		tag = "top",
		pivot = v(0, 5.6, 0),
	},
}

-- Points up at 50 degrees, towards -Z. Its face is on the front of the drum.
Characters.Cannon = {
	name = "Cannon",
	height = 9,
	bits = {
		ball(v(5.4, 5.4, 5.4), v(0, 4, 1), P.SkyDeep),
		pillar(v(4.4, 6.4, 4.4), v(0, 6, -1.4), P.SkyDeep, v(-40, 0, 0)),
		pillar(v(5.2, 1.1, 5.2), v(0, 8.3, -3.35), P.Cream, v(-40, 0, 0)),
		pillar(v(3.9, 0.3, 3.9), v(0, 8.75, -3.72), P.Cocoa, v(-40, 0, 0)),
		pillar(v(4.7, 0.7, 4.7), v(0, 5.1, -0.65), P.Butter, v(-40, 0, 0)),
		ball(v(1.1, 3.4, 3.4), v(-2.9, 2.5, 1.9), P.StrawberryDeep),
		ball(v(1.1, 3.4, 3.4), v(2.9, 2.5, 1.9), P.StrawberryDeep),
		ball(v(1.4, 1.1, 1.1), v(-3.1, 2.5, 1.9), P.Cream),
		ball(v(1.4, 1.1, 1.1), v(3.1, 2.5, 1.9), P.Cream),
	},
	face = {
		centre = v(0, 4, 1),
		radius = v(2.7, 2.7, 2.7),
		y = 3.2,
		gap = 1.1,
		eye = v(0.5, 0.75),
		mouthY = 2.4,
	},
}

Characters.Pudding = {
	name = "Pudding",
	height = 13,
	bits = {
		pillar(v(18, 3, 18), v(0, 2.4, 0), P.Honey),
		ball(v(18.2, 9, 18.2), v(0, 3.8, 0), P.Honey),
		ball(v(15.2, 9, 15.2), v(0, 5.6, 0), P.Honey),
		ball(v(14, 4, 14), v(0, 8.9, 0), P.Caramel),
		ball(v(3, 4.4, 2.2), v(-4.6, 7.2, -4), P.Caramel, v(18, 0, -14)),
		ball(v(3, 3.6, 2.2), v(4.9, 7.5, -3.4), P.Caramel, v(16, 0, 16)),
		ball(v(3, 3.4, 2.2), v(5.6, 7.4, 2.4), P.Caramel, v(0, 0, 20)),
		ball(v(2.6, 2.6, 2.6), v(0, 11.6, 0), P.StrawberryDeep),
		pillar(v(0.3, 1.6, 0.3), v(0.3, 13.2, 0), P.MintDeep, v(0, 0, -16)),
	},
	face = {
		centre = v(0, 3.8, 0),
		radius = v(9.1, 4.5, 9.1),
		y = 4.4,
		gap = 3,
		eye = v(1.1, 1.6),
		mouthY = 3,
		mouthW = 1.2,
	},
}

-- The cardboard box you arrive in.
Characters.Box = {
	name = "Box",
	height = 4,
	bits = {
		{ shape = "Block", size = v(4.6, 3.4, 4.6), at = v(0, 1.7, 0), colour = P.Caramel },
		{ shape = "Block", size = v(1, 3.44, 4.64), at = v(0, 1.7, 0), colour = P.Butter },
		{
			shape = "Block",
			size = v(4.6, 0.2, 2),
			at = v(0, 3.7, -3),
			colour = P.Caramel,
			turn = v(28, 0, 0),
		},
		{
			shape = "Block",
			size = v(4.6, 0.2, 2),
			at = v(0, 3.7, 3),
			colour = P.Caramel,
			turn = v(-28, 0, 0),
		},
	},
	face = {
		centre = v(0, 1.7, 0),
		radius = v(50, 50, 2.3),
		y = 1.9,
		gap = 1.1,
		eye = v(0.42, 0.62),
		mouthY = 1.3,
	},
}

return Characters
