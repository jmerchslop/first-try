--!strict
-- Per-trick motion on top of the shared grip. Elbows stay bent on +X.

local ArmIk = require(script.Parent.ArmIk)
local PropLayout = require(script.Parent.PropLayout)
local Vec = require(script.Parent.Vec)

local TrickMotion = {}

local function yawFor(id: string, alpha: number): number
	if id == "snowboard_360" then
		return alpha * math.pi * 2
	elseif id == "sword_flourish" or id == "pen_spin" then
		return math.sin(alpha * math.pi * 2) * 0.35
	end
	return 0
end

local function spinFor(id: string, alpha: number): number
	if id == "pizza_dough_toss" or id == "bottle_flip" or id == "basketball_spin" then
		return alpha * math.pi * 4
	elseif id == "nunchuck_spin" then
		return math.sin(alpha * math.pi * 2) * 1.6
	elseif id == "dj_scratch" then
		return math.sin(alpha * math.pi * 6) * 0.5
	elseif id == "three_ball_juggle" or id == "snowball_juggle" or id == "yoyo" then
		return alpha * math.pi * 2
	elseif id == "pen_spin" then
		return alpha * math.pi * 8
	end
	return alpha * 0.4
end

function TrickMotion.pose(trick: { id: string, hands: string, camera: string }, alpha: number)
	local base = PropLayout.baseGrip(trick)
	local wave = math.sin(alpha * math.pi) * 0.04
	local grip = { base[1], base[2] + wave, base[3] }
	local layout = PropLayout.measure(trick, grip)
	local right = ArmIk.solve(PropLayout.RIGHT_SHOULDER, layout.rightHand, PropLayout.UPPER, PropLayout.LOWER, PropLayout.POLE)
	local left = ArmIk.solve(PropLayout.LEFT_SHOULDER, layout.leftHand, PropLayout.UPPER, PropLayout.LOWER, PropLayout.POLE)
	return {
		layout = layout,
		right = right,
		left = left,
		yaw = yawFor(trick.id, alpha),
		propSpin = spinFor(trick.id, alpha),
		alpha = alpha,
	}
end

function TrickMotion.forwardBend(solve: { bend: Vec.V }): number
	return solve.bend[1]
end

return TrickMotion
