--!strict
-- Plain 3-vectors so fit, clearance, and IK can run under lune and in Studio.

local Vec = {}

export type V = { number }

function Vec.v(x: number, y: number, z: number): V
	return { x, y, z }
end

function Vec.add(a: V, b: V): V
	return { a[1] + b[1], a[2] + b[2], a[3] + b[3] }
end

function Vec.sub(a: V, b: V): V
	return { a[1] - b[1], a[2] - b[2], a[3] - b[3] }
end

function Vec.mul(a: V, s: number): V
	return { a[1] * s, a[2] * s, a[3] * s }
end

function Vec.dot(a: V, b: V): number
	return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end

function Vec.cross(a: V, b: V): V
	return {
		a[2] * b[3] - a[3] * b[2],
		a[3] * b[1] - a[1] * b[3],
		a[1] * b[2] - a[2] * b[1],
	}
end

function Vec.len(a: V): number
	return math.sqrt(Vec.dot(a, a))
end

function Vec.dist(a: V, b: V): number
	return Vec.len(Vec.sub(a, b))
end

function Vec.norm(a: V): V
	local length = Vec.len(a)
	if length < 1e-8 then
		return { 0, 0, 0 }
	end
	return Vec.mul(a, 1 / length)
end

function Vec.lerp(a: V, b: V, t: number): V
	return Vec.add(a, Vec.mul(Vec.sub(b, a), t))
end

function Vec.finite(a: V): boolean
	return a[1] == a[1]
		and a[2] == a[2]
		and a[3] == a[3]
		and math.abs(a[1]) ~= math.huge
		and math.abs(a[2]) ~= math.huge
		and math.abs(a[3]) ~= math.huge
end

function Vec.near(a: V, b: V, eps: number): boolean
	return Vec.dist(a, b) <= eps
end

function Vec.pointAabbDistance(point: V, bmin: V, bmax: V): number
	local dx = math.max(bmin[1] - point[1], 0, point[1] - bmax[1])
	local dy = math.max(bmin[2] - point[2], 0, point[2] - bmax[2])
	local dz = math.max(bmin[3] - point[3], 0, point[3] - bmax[3])
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

function Vec.segmentAabbDistance(a: V, b: V, center: V, half: V): number
	local bmin = Vec.sub(center, half)
	local bmax = Vec.add(center, half)
	local function at(t: number): number
		return Vec.pointAabbDistance(Vec.lerp(a, b, t), bmin, bmax)
	end
	local lo = 0
	local hi = 1
	for _ = 1, 48 do
		local m1 = lo + (hi - lo) / 3
		local m2 = hi - (hi - lo) / 3
		if at(m1) < at(m2) then
			hi = m2
		else
			lo = m1
		end
	end
	return at((lo + hi) * 0.5)
end

function Vec.aabbSphereGap(center: V, half: V, sphereCenter: V, sphereRadius: number): number
	local bmin = Vec.sub(center, half)
	local bmax = Vec.add(center, half)
	return Vec.pointAabbDistance(sphereCenter, bmin, bmax) - sphereRadius
end

function Vec.pointRayDistance(point: V, origin: V, dir: V): number
	local direction = Vec.norm(dir)
	local offset = Vec.sub(point, origin)
	local t = Vec.dot(offset, direction)
	if t < 0 then
		return Vec.dist(point, origin)
	end
	return Vec.dist(point, Vec.add(origin, Vec.mul(direction, t)))
end

function Vec.segmentRayDistance(a: V, b: V, origin: V, dir: V): number
	local best = math.huge
	for i = 0, 24 do
		local point = Vec.lerp(a, b, i / 24)
		local dist = Vec.pointRayDistance(point, origin, dir)
		if dist < best then
			best = dist
		end
	end
	return best
end

return Vec
