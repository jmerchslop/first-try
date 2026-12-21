--!strict
-- Bounding-box scale plus an upright/forward pivot.
-- Character space: +X forward, +Y up, +Z right.

local Vec = require(script.Parent.Vec)

local PropFit = {}

export type Axis = string

export type RawProp = {
	size: { number },
	up: string,
	forward: string,
	target: number,
}

export type Xform = {
	scale: number,
	target: number,
	columns: { Vec.V },
	up: Vec.V,
	forward: Vec.V,
	right: Vec.V,
	fitted: { number },
	half: { number },
	rawSize: { number },
	rawUp: string,
	rawForward: string,
}

local AXIS: { [string]: Vec.V } = {
	px = { 1, 0, 0 },
	nx = { -1, 0, 0 },
	py = { 0, 1, 0 },
	ny = { 0, -1, 0 },
	pz = { 0, 0, 1 },
	nz = { 0, 0, -1 },
}

local CHAR_FORWARD: Vec.V = { 1, 0, 0 }
local CHAR_UP: Vec.V = { 0, 1, 0 }

local function axisSize(size: { number }, axis: string): number
	local letter = string.sub(axis, 2, 2)
	if letter == "x" then
		return size[1]
	elseif letter == "y" then
		return size[2]
	end
	return size[3]
end

function PropFit.axisVector(axis: string): Vec.V
	return AXIS[axis]
end

function PropFit.normalize(raw: RawProp): Xform
	local forward = AXIS[raw.forward]
	local up = AXIS[raw.up]
	if forward == nil or up == nil then
		error("unknown prop axis")
	end
	if math.abs(Vec.dot(forward, up)) > 0.01 then
		error("prop up and forward are not perpendicular")
	end
	local right = Vec.norm(Vec.cross(forward, up))
	local function mulR(v: Vec.V): Vec.V
		return Vec.add(
			Vec.add(Vec.mul(CHAR_FORWARD, Vec.dot(v, forward)), Vec.mul(CHAR_UP, Vec.dot(v, up))),
			Vec.mul({ 0, 0, 1 }, Vec.dot(v, right))
		)
	end
	local longest = math.max(raw.size[1], raw.size[2], raw.size[3])
	local scale = raw.target / longest
	local rightName = "px"
	if math.abs(right[1]) > 0.5 then
		rightName = if right[1] > 0 then "px" else "nx"
	elseif math.abs(right[2]) > 0.5 then
		rightName = if right[2] > 0 then "py" else "ny"
	else
		rightName = if right[3] > 0 then "pz" else "nz"
	end
	local fitted = {
		axisSize(raw.size, raw.forward) * scale,
		axisSize(raw.size, raw.up) * scale,
		axisSize(raw.size, rightName) * scale,
	}
	return {
		scale = scale,
		target = raw.target,
		columns = { mulR({ 1, 0, 0 }), mulR({ 0, 1, 0 }), mulR({ 0, 0, 1 }) },
		up = mulR(up),
		forward = mulR(forward),
		right = mulR(right),
		fitted = fitted,
		half = { fitted[1] * 0.5, fitted[2] * 0.5, fitted[3] * 0.5 },
		rawSize = { raw.size[1], raw.size[2], raw.size[3] },
		rawUp = raw.up,
		rawForward = raw.forward,
	}
end

function PropFit.determinant(xform: Xform): number
	local c1 = xform.columns[1]
	local c2 = xform.columns[2]
	local c3 = xform.columns[3]
	return Vec.dot(c1, Vec.cross(c2, c3))
end

function PropFit.sanity(xform: Xform): (boolean, string)
	if xform.scale ~= xform.scale or xform.scale <= 0 or xform.scale == math.huge then
		return false, "scale"
	end
	if xform.target < 0.5 or xform.target > 1.85 then
		return false, "target"
	end
	if not Vec.finite(xform.up) or not Vec.finite(xform.forward) or not Vec.finite(xform.right) then
		return false, "nan"
	end
	for index = 1, 3 do
		local column = xform.columns[index]
		if not Vec.finite(column) then
			return false, "column"
		end
		local length = Vec.len(column)
		if math.abs(length - 1) > 1e-3 then
			return false, "unit"
		end
		if xform.fitted[index] <= 0.02 or xform.fitted[index] ~= xform.fitted[index] then
			return false, "extent"
		end
	end
	if math.abs(Vec.dot(xform.columns[1], xform.columns[2])) > 1e-3 then
		return false, "ortho"
	end
	if math.abs(Vec.dot(xform.columns[1], xform.columns[3])) > 1e-3 then
		return false, "ortho"
	end
	if math.abs(Vec.dot(xform.columns[2], xform.columns[3])) > 1e-3 then
		return false, "ortho"
	end
	local det = PropFit.determinant(xform)
	if math.abs(det - 1) > 1e-3 then
		return false, "det"
	end
	if Vec.dist(xform.up, { 0, 1, 0 }) > 1e-3 then
		return false, "up"
	end
	if Vec.dist(xform.forward, { 1, 0, 0 }) > 1e-3 then
		return false, "forward"
	end
	local longest = math.max(xform.fitted[1], xform.fitted[2], xform.fitted[3])
	if math.abs(longest - xform.target) > 1e-3 then
		return false, "longest"
	end
	return true, "ok"
end

return PropFit
