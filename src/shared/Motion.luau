-- The movement rules from the design doc, as plain maths.
local Motion = {
	SQUASH = 0.25, -- 25% wider, 25% shorter
	SQUASH_HOLD = 0.1,
	SQUASH_RETURN = 0.25,
	WADDLE = math.rad(8),
}

-- How wide and how tall something is `age` seconds after landing.
function Motion.squash(age: number, strength: number?): (number, number)
	local amount = Motion.SQUASH * (strength or 1)
	if age < 0 or age >= Motion.SQUASH_HOLD + Motion.SQUASH_RETURN then
		return 1, 1
	elseif age > Motion.SQUASH_HOLD then
		-- Bounce back past normal, then settle.
		local t = (age - Motion.SQUASH_HOLD) / Motion.SQUASH_RETURN
		amount *= math.cos(t * math.pi * 1.5) * (1 - t)
	end
	return 1 + amount, 1 - amount
end

-- A hop between two heights: 0 at each end, `height` in the middle.
function Motion.arc(t: number, height: number): number
	return 4 * height * t * (1 - t)
end

-- Move a fraction of the way each frame, the same at any frame rate.
function Motion.damp(rate: number, dt: number): number
	return 1 - math.exp(-rate * dt)
end

return Motion
