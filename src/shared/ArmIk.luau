--!strict
-- Two-bone IK. The elbow pole is +X (forward) in character space.

local Vec = require(script.Parent.Vec)

local ArmIk = {}

export type Solve = {
	elbow: Vec.V,
	hand: Vec.V,
	bend: Vec.V,
	reach: number,
}

function ArmIk.solve(shoulder: Vec.V, target: Vec.V, upperLen: number, lowerLen: number, pole: Vec.V): Solve
	local toTarget = Vec.sub(target, shoulder)
	local dist = Vec.len(toTarget)
	local maxReach = upperLen + lowerLen - 1e-4
	local minReach = math.abs(upperLen - lowerLen) + 1e-4
	dist = math.clamp(dist, minReach, maxReach)
	local dir = Vec.norm(toTarget)
	if Vec.len(dir) < 0.5 then
		dir = { 1, 0, 0 }
	end
	local hand = Vec.add(shoulder, Vec.mul(dir, dist))
	local poleDir = Vec.norm(pole)
	local bend = Vec.sub(poleDir, Vec.mul(dir, Vec.dot(poleDir, dir)))
	if Vec.len(bend) < 1e-4 then
		bend = Vec.cross(dir, { 0, 1, 0 })
		if Vec.len(bend) < 1e-4 then
			bend = Vec.cross(dir, { 0, 0, 1 })
		end
		if bend[1] < 0 then
			bend = Vec.mul(bend, -1)
		end
	end
	bend = Vec.norm(bend)
	local cosShoulder = (upperLen * upperLen + dist * dist - lowerLen * lowerLen) / (2 * upperLen * dist)
	cosShoulder = math.clamp(cosShoulder, -1, 1)
	local sinShoulder = math.sqrt(math.max(0, 1 - cosShoulder * cosShoulder))
	local elbow = Vec.add(shoulder, Vec.add(Vec.mul(dir, cosShoulder * upperLen), Vec.mul(bend, sinShoulder * upperLen)))
	return {
		elbow = elbow,
		hand = hand,
		bend = bend,
		reach = dist,
	}
end

function ArmIk.boneError(solve: Solve, shoulder: Vec.V, upperLen: number, lowerLen: number): number
	local upper = math.abs(Vec.dist(solve.elbow, shoulder) - upperLen)
	local lower = math.abs(Vec.dist(solve.hand, solve.elbow) - lowerLen)
	return math.max(upper, lower)
end

function ArmIk.bendGap(solve: Solve, shoulder: Vec.V): number
	local line = Vec.sub(solve.hand, shoulder)
	local length = Vec.len(line)
	if length < 1e-6 then
		return 0
	end
	local dir = Vec.mul(line, 1 / length)
	local offset = Vec.sub(solve.elbow, shoulder)
	local along = Vec.dot(offset, dir)
	local closest = Vec.add(shoulder, Vec.mul(dir, along))
	return Vec.dist(solve.elbow, closest)
end

return ArmIk
