--!strict
-- Procedural props authored already upright (+Y) and forward (+X).
-- They are the fallback when a Creator Store model is missing, uncached, or fails.

local PropLayout = require(script.Parent.PropLayout)

local PropRecipes = {}

export type Part = {
	name: string,
	size: { number },
	offset: { number },
	color: { number },
	material: string,
	shape: string,
}

export type Silhouette = {
	x: number,
	y: number,
	w: number,
	h: number,
}

local SHAPE: { [string]: string } = {
	frontflip = "chevron",
	backflip = "chevron",
	coffee_sip = "mug",
	selfie = "phone",
	energy_drink_chug = "can",
	yoyo = "disc",
	autograph = "pen",
	kickflip = "board",
	fushigi = "orb",
	dumbbell_curl = "bar",
	burrito_roll = "wrap",
	defib_charge = "paddles",
	basketball_spin = "orb",
	cereal_eat = "bowl",
	rock_paper_scissors = "hands",
	shotgun_fizz = "can",
	handheld = "slab",
	crochet = "hook",
	blunt_roll = "wrap",
	inspect = "tag",
	bottle_flip = "bottle",
	rubiks_cube = "cube",
	card_fan = "fan",
	origami_crane = "crane",
	phone_doomscroll = "phone",
	dice_roll = "cube",
	pen_spin = "pen",
	tea_pour = "pot",
	three_ball_juggle = "cluster",
	hat_tip = "hat",
	hot_cocoa_toast = "mug",
	snowball_juggle = "cluster",
	ice_sculpture_carve = "chisel",
	snowboard_360 = "board",
	blizzard_guitar_shred = "guitar",
	goblet_raise = "goblet",
	shield_bash = "shield",
	sword_flourish = "blade",
	royal_trumpet_fanfare = "horn",
	excalibur_pull = "blade",
	pizza_dough_toss = "disc",
	balloon_animal = "balloon",
	dj_scratch = "deck",
	nunchuck_spin = "chucks",
	money_gun_rain = "blaster",
}

local TINT: { [string]: { number } } = {
	chevron = { 0.95, 0.85, 0.25 },
	mug = { 0.55, 0.28, 0.16 },
	phone = { 0.12, 0.12, 0.14 },
	can = { 0.2, 0.75, 0.35 },
	disc = { 0.85, 0.2, 0.25 },
	pen = { 0.1, 0.25, 0.85 },
	board = { 0.9, 0.92, 0.95 },
	orb = { 0.85, 0.45, 0.15 },
	bar = { 0.35, 0.35, 0.38 },
	wrap = { 0.85, 0.7, 0.4 },
	paddles = { 0.8, 0.15, 0.18 },
	bowl = { 0.92, 0.92, 0.88 },
	hands = { 0.95, 0.8, 0.68 },
	slab = { 0.25, 0.28, 0.4 },
	hook = { 0.65, 0.45, 0.75 },
	tag = { 0.7, 0.7, 0.72 },
	bottle = { 0.35, 0.7, 0.85 },
	cube = { 0.9, 0.25, 0.2 },
	fan = { 0.95, 0.95, 0.9 },
	crane = { 0.95, 0.95, 0.98 },
	pot = { 0.72, 0.74, 0.7 },
	cluster = { 0.9, 0.95, 0.98 },
	hat = { 0.15, 0.12, 0.1 },
	chisel = { 0.75, 0.88, 0.95 },
	guitar = { 0.55, 0.7, 0.85 },
	goblet = { 0.72, 0.58, 0.22 },
	shield = { 0.55, 0.56, 0.58 },
	blade = { 0.78, 0.8, 0.82 },
	horn = { 0.83, 0.68, 0.28 },
	balloon = { 0.95, 0.2, 0.55 },
	deck = { 0.08, 0.08, 0.1 },
	chucks = { 0.55, 0.32, 0.16 },
	blaster = { 0.75, 0.08, 0.1 },
}

local function part(name: string, size: { number }, offset: { number }, color: { number }, material: string, shape: string): Part
	return {
		name = name,
		size = size,
		offset = offset,
		color = color,
		material = material,
		shape = shape,
	}
end

function PropRecipes.shape(trickId: string): string
	return SHAPE[trickId] or "tag"
end

function PropRecipes.parts(trickId: string): { Part }
	local desired = PropLayout.desired(trickId)
	local length = if desired ~= nil then desired.length else 0.5
	local height = if desired ~= nil then desired.height else 0.2
	local width = if desired ~= nil then desired.width else 0.2
	local shape = PropRecipes.shape(trickId)
	local color = TINT[shape] or { 0.8, 0.8, 0.8 }
	local body = part("body", { length, height, width }, { 0, 0, 0 }, color, "SmoothPlastic", "block")
	if shape == "mug" or shape == "goblet" or shape == "pot" or shape == "bottle" or shape == "can" then
		body.shape = "cylinder"
		body.material = if shape == "goblet" then "Metal" else "SmoothPlastic"
		local steam = part("lip", { width * 0.7, height * 0.08, width * 0.7 }, { 0, height * 0.46, 0 }, { 0.95, 0.95, 0.95 }, "SmoothPlastic", "cylinder")
		return { body, steam }
	elseif shape == "pen" or shape == "hook" or shape == "blade" or shape == "horn" then
		body.shape = "cylinder"
		body.material = if shape == "blade" or shape == "horn" then "Metal" else "SmoothPlastic"
		local tip = part("tip", { length * 0.12, height, width }, { length * 0.44, 0, 0 }, { 0.95, 0.95, 0.95 }, "Metal", "block")
		return { body, tip }
	elseif shape == "phone" or shape == "slab" or shape == "deck" or shape == "fan" then
		local screen = part(
			"screen",
			{ length * 0.2, height * 0.72, width * 0.7 },
			{ length * 0.2, 0, 0 },
			{ 0.15, 0.55, 0.85 },
			"Glass",
			"block"
		)
		return { body, screen }
	elseif shape == "orb" or shape == "cluster" then
		body.shape = "ball"
		local extra = part("second", { width * 0.45, height * 0.45, width * 0.45 }, { length * 0.2, height * 0.2, 0 }, color, "SmoothPlastic", "ball")
		return { body, extra }
	elseif shape == "shield" then
		body.material = "DiamondPlate"
		local boss = part("boss", { length, height * 0.18, width * 0.18 }, { 0, 0, 0 }, { 0.75, 0.6, 0.3 }, "Metal", "cylinder")
		return { body, boss }
	elseif shape == "guitar" or shape == "board" then
		local neck = part("neck", { length * 0.55, height * 0.35, width * 0.28 }, { length * 0.2, 0, 0 }, { 0.35, 0.22, 0.14 }, "Wood", "block")
		return { body, neck }
	elseif shape == "chucks" then
		local handle = part("handle", { length * 0.28, height, width * 0.45 }, { -length * 0.3, 0, 0 }, color, "Wood", "block")
		local link = part("link", { length * 0.25, height * 0.25, width * 0.15 }, { 0, 0, 0 }, { 0.7, 0.7, 0.72 }, "Metal", "block")
		return { body, handle, link }
	elseif shape == "blaster" then
		body.material = "SmoothPlastic"
		local muzzle = part("muzzle", { length * 0.25, height * 0.45, width * 0.45 }, { length * 0.4, 0, 0 }, { 0.15, 0.15, 0.15 }, "Metal", "cylinder")
		return { body, muzzle }
	elseif shape == "chisel" then
		local ice = part("ice", { length * 0.7, height * 0.85, width * 0.8 }, { length * 0.25, 0, 0 }, { 0.75, 0.9, 0.95 }, "Ice", "block")
		return { body, ice }
	end
	return { body }
end

function PropRecipes.silhouette(trickId: string): { Silhouette }
	local rects = {}
	for _, piece in PropRecipes.parts(trickId) do
		local w = math.max(piece.size[1], 0.04)
		local h = math.max(piece.size[2], 0.04)
		table.insert(rects, {
			x = piece.offset[1] - w * 0.5,
			y = piece.offset[2] - h * 0.5,
			w = w,
			h = h,
		})
	end
	return rects
end

return PropRecipes
