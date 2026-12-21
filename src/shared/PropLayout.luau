--!strict
-- Raw Creator Store bounds are intentionally tilted and the wrong size.
-- normalize() stands them upright, points them forward, and scales the
-- longest edge into a hand-held range. Placement keeps the prop's back face
-- in front of the body and tucks the sniper on two-hand tricks.

local ModelIds = require(script.Parent.ModelIds)
local PropFit = require(script.Parent.PropFit)
local Vec = require(script.Parent.Vec)

local PropLayout = {}

PropLayout.TORSO = Vec.v(0, 1.12, 0)
PropLayout.TORSO_RADIUS = 0.36
PropLayout.HEAD = Vec.v(0, 1.66, 0)
PropLayout.HEAD_RADIUS = 0.27
PropLayout.FP_CAMERA = Vec.v(0.08, 1.72, 0)
PropLayout.AIM_ORIGIN = Vec.v(0.08, 1.72, 0)
PropLayout.AIM_DIR = Vec.v(1, 0, 0)
PropLayout.RIGHT_SHOULDER = Vec.v(0.04, 1.36, 0.48)
PropLayout.LEFT_SHOULDER = Vec.v(0.04, 1.36, -0.48)
PropLayout.UPPER = 0.55
PropLayout.LOWER = 0.50
PropLayout.POLE = Vec.v(1, 0, 0)
PropLayout.INSET = 0.12
PropLayout.MIN_TORSO = 0.12
PropLayout.MIN_HEAD = 0.12
PropLayout.MIN_CAMERA = 0.15
PropLayout.MIN_SNIPER = 0.15
PropLayout.MIN_AIM = 0.35
PropLayout.TUCK_PITCH = -48

local MESS = { 0.035, 18, 0.06, 24, 0.028, 15, 0.08, 32 }

type Dim = { id: string, length: number, height: number, width: number }

local function dim(id: string, length: number, height: number, width: number): Dim
	return { id = id, length = length, height = height, width = width }
end

local DIMS: { Dim } = {
	dim("frontflip", 0.55, 0.2, 0.2),
	dim("backflip", 0.55, 0.2, 0.2),
	dim("coffee_sip", 0.42, 0.58, 0.4),
	dim("selfie", 0.16, 0.62, 0.32),
	dim("energy_drink_chug", 0.28, 0.7, 0.28),
	dim("yoyo", 0.55, 0.16, 0.5),
	dim("autograph", 0.62, 0.08, 0.08),
	dim("kickflip", 1.1, 0.12, 0.32),
	dim("fushigi", 0.52, 0.52, 0.52),
	dim("dumbbell_curl", 0.7, 0.22, 0.22),
	dim("burrito_roll", 0.7, 0.28, 0.28),
	dim("defib_charge", 0.55, 0.35, 0.62),
	dim("basketball_spin", 0.7, 0.7, 0.7),
	dim("cereal_eat", 0.55, 0.28, 0.5),
	dim("rock_paper_scissors", 0.5, 0.22, 0.4),
	dim("shotgun_fizz", 0.3, 0.65, 0.3),
	dim("handheld", 0.45, 0.22, 0.62),
	dim("crochet", 0.6, 0.12, 0.2),
	dim("blunt_roll", 0.55, 0.12, 0.12),
	dim("inspect", 0.5, 0.2, 0.24),
	dim("bottle_flip", 0.28, 0.72, 0.28),
	dim("rubiks_cube", 0.62, 0.62, 0.62),
	dim("card_fan", 0.2, 0.55, 0.68),
	dim("origami_crane", 0.7, 0.35, 0.5),
	dim("phone_doomscroll", 0.12, 0.68, 0.34),
	dim("dice_roll", 0.5, 0.5, 0.5),
	dim("pen_spin", 0.72, 0.08, 0.08),
	dim("tea_pour", 0.55, 0.5, 0.42),
	dim("three_ball_juggle", 0.7, 0.5, 0.62),
	dim("hat_tip", 0.7, 0.28, 0.66),
	dim("hot_cocoa_toast", 0.48, 0.58, 0.4),
	dim("snowball_juggle", 0.75, 0.5, 0.55),
	dim("ice_sculpture_carve", 0.45, 0.85, 0.4),
	dim("snowboard_360", 1.65, 0.12, 0.5),
	dim("blizzard_guitar_shred", 1.5, 0.45, 0.18),
	dim("goblet_raise", 0.32, 0.7, 0.32),
	dim("shield_bash", 0.16, 1.15, 0.75),
	dim("sword_flourish", 1.45, 0.1, 0.1),
	dim("royal_trumpet_fanfare", 1.15, 0.28, 0.28),
	dim("excalibur_pull", 1.6, 0.14, 0.14),
	dim("pizza_dough_toss", 0.9, 0.08, 0.9),
	dim("balloon_animal", 0.85, 0.4, 0.35),
	dim("dj_scratch", 0.7, 0.2, 0.55),
	dim("nunchuck_spin", 0.9, 0.16, 0.38),
	dim("money_gun_rain", 0.7, 0.28, 0.22),
}

local function pack(entry: Dim, mode: number, mess: number): PropFit.RawProp
	local length = entry.length * mess
	local height = entry.height * mess
	local width = entry.width * mess
	local target = math.max(entry.length, entry.height, entry.width)
	if mode == 1 then
		return { size = { length, height, width }, forward = "px", up = "py", target = target }
	elseif mode == 2 then
		return { size = { length, height, width }, forward = "px", up = "ny", target = target }
	elseif mode == 3 then
		return { size = { height, length, width }, forward = "py", up = "px", target = target }
	elseif mode == 4 then
		return { size = { width, height, length }, forward = "pz", up = "py", target = target }
	elseif mode == 5 then
		return { size = { height, width, length }, forward = "nz", up = "nx", target = target }
	elseif mode == 6 then
		return { size = { length, width, height }, forward = "px", up = "pz", target = target }
	elseif mode == 7 then
		return { size = { length, height, width }, forward = "nx", up = "py", target = target }
	end
	return { size = { width, length, height }, forward = "py", up = "nz", target = target }
end

local rawById: { [string]: PropFit.RawProp } = {}
local desiredById: { [string]: Dim } = {}

for index, entry in DIMS do
	local hasAsset = ModelIds.get(entry.id) ~= nil
	local mode = if hasAsset then ((index - 1) % 7) + 2 else ((index - 1) % 8) + 1
	local mess = MESS[((index - 1) % #MESS) + 1]
	rawById[entry.id] = pack(entry, mode, mess)
	desiredById[entry.id] = entry
end

export type Report = {
	fit: PropFit.Xform,
	center: Vec.V,
	half: Vec.V,
	grip: Vec.V,
	rightHand: Vec.V,
	leftHand: Vec.V,
	sniperA: Vec.V,
	sniperB: Vec.V,
	sniperPitch: number,
	sniperTucked: boolean,
	camera: Vec.V,
	lookAt: Vec.V,
	gaps: {
		torso: number,
		head: number,
		camera: number,
		sniper: number,
		aim: number,
	},
}

local function pitchOf(a: Vec.V, b: Vec.V): number
	local delta = Vec.sub(b, a)
	local horizontal = math.sqrt(delta[1] * delta[1] + delta[3] * delta[3])
	return math.deg(math.atan2(delta[2], horizontal))
end

function PropLayout.desired(id: string): Dim?
	return desiredById[id]
end

function PropLayout.raw(id: string): PropFit.RawProp?
	return rawById[id]
end

function PropLayout.fit(id: string): PropFit.Xform
	local raw = rawById[id]
	if raw == nil then
		error("no prop bounds for " .. id)
	end
	return PropFit.normalize(raw)
end

function PropLayout.baseGrip(trick: { hands: string, camera: string }): Vec.V
	if trick.camera == "first" and trick.hands == "1H" then
		return { 0.7, 1.05, -0.5 }
	elseif trick.camera == "first" then
		return { 0.72, 0.98, 0 }
	elseif trick.hands == "1H" then
		return { 0.74, 1.0, -0.16 }
	end
	return { 0.74, 1.0, 0 }
end

function PropLayout.measure(trick: { id: string, hands: string, camera: string }, grip: Vec.V?): Report
	local fit = PropLayout.fit(trick.id)
	local hold = if grip ~= nil then grip else PropLayout.baseGrip(trick)
	local half = fit.half
	local center = {
		hold[1] + half[1] - PropLayout.INSET,
		hold[2],
		hold[3],
	}
	local sniperA: Vec.V
	local sniperB: Vec.V
	local tucked: boolean
	local camera: Vec.V
	local lookAt: Vec.V
	local rightHand: Vec.V
	local leftHand: Vec.V
	if trick.camera == "first" and trick.hands == "1H" then
		sniperA = { 0.24, 1.4, 0.42 }
		sniperB = { 1.42, 1.36, 0.48 }
		tucked = false
		camera = PropLayout.FP_CAMERA
		lookAt = { 2.2, 1.45, 0 }
		leftHand = { hold[1] - 0.02, hold[2] + 0.02, hold[3] }
		rightHand = { 0.3, 1.32, 0.38 }
	elseif trick.camera == "first" then
		sniperA = { 0.02, 1.0, 0.52 }
		sniperB = { -0.46, 0.16, 0.82 }
		tucked = true
		camera = PropLayout.FP_CAMERA
		lookAt = { 2.2, 1.4, 0 }
		rightHand = { hold[1] - 0.05, hold[2] + 0.03, hold[3] + 0.16 }
		leftHand = { hold[1] - 0.05, hold[2] + 0.03, hold[3] - 0.16 }
	else
		sniperA = { -0.08, 1.2, 0.4 }
		sniperB = { -0.62, 0.34, 0.7 }
		tucked = true
		if trick.camera == "side34" then
			camera = { 1.35, 1.62, 3.35 }
			lookAt = { 0.35, 1.15, 0 }
		else
			camera = { 3.4, 1.7, 1.2 }
			lookAt = { 0.3, 1.15, 0 }
		end
		if trick.hands == "1H" then
			leftHand = { hold[1] - 0.02, hold[2] + 0.02, hold[3] }
			rightHand = { 0.46, 1.08, 0.3 }
		else
			rightHand = { hold[1] - 0.05, hold[2] + 0.03, hold[3] + 0.16 }
			leftHand = { hold[1] - 0.05, hold[2] + 0.03, hold[3] - 0.16 }
		end
	end
	local gaps = {
		torso = Vec.aabbSphereGap(center, half, PropLayout.TORSO, PropLayout.TORSO_RADIUS),
		head = Vec.aabbSphereGap(center, half, PropLayout.HEAD, PropLayout.HEAD_RADIUS),
		camera = Vec.aabbSphereGap(center, half, camera, 0.12),
		sniper = Vec.segmentAabbDistance(sniperA, sniperB, center, half),
		aim = Vec.segmentRayDistance(sniperA, sniperB, PropLayout.AIM_ORIGIN, PropLayout.AIM_DIR),
	}
	return {
		fit = fit,
		center = center,
		half = half,
		grip = hold,
		rightHand = rightHand,
		leftHand = leftHand,
		sniperA = sniperA,
		sniperB = sniperB,
		sniperPitch = pitchOf(sniperA, sniperB),
		sniperTucked = tucked,
		camera = camera,
		lookAt = lookAt,
		gaps = gaps,
	}
end

function PropLayout.ids(): { string }
	local ids = {}
	for _, entry in DIMS do
		table.insert(ids, entry.id)
	end
	return ids
end

return PropLayout
