-- The cannon: how you fly and what the landing is worth.
local CannonRules = {
	GRAVITY = 17, -- floaty on purpose: about four seconds in the air
	SPEED = 41,
	ANGLE = math.rad(50),
	STEER = 26, -- how hard you can push sideways
	MAX_STEER = 19, -- how fast steering can move you
	DRIFT = 1.6, -- how quickly a push wears off once you let go
	MIN_SECONDS = 3, -- quicker than this from "fired" to "landed" can't be real
	SERVER_SLACK = 30, -- studs between where the client says it landed and where the server sees it
}

-- Added to the 25% you always get. Bullseye makes 80%, the same as 2 hearts.
CannonRules.SHARE = { bullseye = 0.55, edge = 0.30, miss = 0 }

-- State: position and the velocity the cannon gave you, plus the velocity from steering.
function CannonRules.launch(x: number, y: number, z: number)
	return {
		x = x,
		y = y,
		z = z,
		vx = math.cos(CannonRules.ANGLE) * CannonRules.SPEED,
		vy = math.sin(CannonRules.ANGLE) * CannonRules.SPEED,
		sx = 0,
		sz = 0,
	}
end

-- ix, iz is the joystick, each -1 to 1.
function CannonRules.step(state, ix: number, iz: number, dt: number)
	local length = math.sqrt(ix * ix + iz * iz)
	if length > 1 then
		ix, iz = ix / length, iz / length
	end
	local keep = math.exp(-CannonRules.DRIFT * (1 - math.min(length, 1)) * dt)
	state.sx = state.sx * keep + ix * CannonRules.STEER * dt
	state.sz = state.sz * keep + iz * CannonRules.STEER * dt
	local steer = math.sqrt(state.sx ^ 2 + state.sz ^ 2)
	if steer > CannonRules.MAX_STEER then
		state.sx *= CannonRules.MAX_STEER / steer
		state.sz *= CannonRules.MAX_STEER / steer
	end
	state.vy -= CannonRules.GRAVITY * dt
	state.x += (state.vx + state.sx) * dt
	state.y += state.vy * dt
	state.z += state.sz * dt
end

-- targets: ParkMap.targets
function CannonRules.landing(targets, x: number, z: number)
	local result = { quality = "miss", share = 0, target = nil }
	for id, target in targets do
		local distance = math.sqrt((target.x - x) ^ 2 + (target.z - z) ^ 2)
		local quality = if distance <= target.r * 0.5
			then "bullseye"
			elseif distance <= target.r + 3 then "edge"
			else "miss"
		if CannonRules.SHARE[quality] > result.share then
			result = { quality = quality, share = CannonRules.SHARE[quality], target = id }
		end
	end
	return result
end

return CannonRules
