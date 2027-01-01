-- Makes a puppet trot after a moving spot on the ground. Interns and puppies both use it.
local Motion = require(game:GetService("ReplicatedStorage").Shared.Motion)

local Follower = {}
Follower.__index = Follower

function Follower.new(puppet, position: Vector3)
	local self =
		setmetatable({ puppet = puppet, position = Vector3.new(position.X, 0, position.Z) }, Follower)
	puppet.cf = CFrame.new(self.position)
	return self
end

-- look: where to face once it has arrived. rate: how eagerly it follows.
function Follower:step(dt: number, goal: Vector3, look: Vector3?, rate: number?)
	goal = Vector3.new(goal.X, 0, goal.Z)
	local gap = goal - self.position
	if gap.Magnitude > 70 then
		self.position = goal -- left far behind, by a cannon for example
		gap = Vector3.zero
	end
	local move = gap * Motion.damp(rate or 4, dt)
	self.position += move
	local speed = move.Magnitude / math.max(dt, 1 / 240)
	self.puppet.walking = speed > 1.2
	local facing = self.puppet.cf.Rotation
	self.puppet.cf = CFrame.new(self.position) * facing
	if speed > 1.2 then
		self.puppet:lookAt(self.position + move.Unit * 5, dt)
	elseif look then
		self.puppet:lookAt(look, dt)
	end
end

return Follower
