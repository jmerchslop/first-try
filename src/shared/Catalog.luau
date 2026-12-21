--!strict
-- Trick catalog. Likes = round(800 * duration * (1.7 if 2H else 1.0) / 50) * 50.

local Catalog = {}

export type Trick = {
	id: string,
	name: string,
	duration: number,
	hands: string,
	camera: string,
	pov: string,
	starter: boolean,
	source: string,
	tag: string,
	badge: string,
	description: string,
	likes: number,
	index: number,
	passTier: number,
	passTrack: string,
	price: number,
}

export type SelectItem = {
	id: string,
	name: string,
	index: number,
	starter: boolean,
	badge: string,
	description: string,
	kind: string,
	rarity: string,
	price: number,
	source: string,
	camera: string,
	hands: string,
}

type Row = {
	id: string,
	name: string,
	duration: number,
	hands: string,
	camera: string,
	source: string,
	description: string,
}

local SOURCE = {
	starter = { tag = "FREE", badge = "", starter = true },
	winter_wheel_1 = { tag = "WINTER EVENT #1", badge = "WINTER WHEEL #1", starter = false },
	frost_iron_pass = { tag = "FROST & IRON PASS", badge = "FROST & IRON PASS", starter = false },
	direct_shop = { tag = "DIRECT SHOP", badge = "SHOP", starter = false },
}

local EXTRA: { [string]: { passTier: number?, passTrack: string?, price: number? } } = {
	goblet_raise = { passTier = 4, passTrack = "free" },
	shield_bash = { passTier = 9, passTrack = "free" },
	sword_flourish = { passTier = 12, passTrack = "premium" },
	royal_trumpet_fanfare = { passTier = 16, passTrack = "premium" },
	excalibur_pull = { passTier = 20, passTrack = "premium" },
	pizza_dough_toss = { price = 200 },
	balloon_animal = { price = 350 },
	dj_scratch = { price = 500 },
	nunchuck_spin = { price = 750 },
	money_gun_rain = { price = 1000 },
}

local function row(
	id: string,
	name: string,
	duration: number,
	hands: string,
	camera: string,
	source: string,
	description: string
): Row
	return {
		id = id,
		name = name,
		duration = duration,
		hands = hands,
		camera = camera,
		source = source,
		description = description,
	}
end

local ROWS: { Row } = {
	row("frontflip", "Frontflip", 0.60, "2H", "side34", "starter", "Tuck and roll a clean frontflip over the drop."),
	row("backflip", "Backflip", 0.60, "2H", "side34", "starter", "Throw a backflip and spot the landing."),
	row("coffee_sip", "Coffee Sip", 0.75, "1H", "first", "starter", "Sip a coffee while the rifle stays up."),
	row("selfie", "Selfie", 0.80, "1H", "front34", "starter", "Frame a mid-air selfie on the phone."),
	row("energy_drink_chug", "Energy Drink Chug", 0.85, "1H", "first", "starter", "Crack and chug a can on the way down."),
	row("yoyo", "Yoyo", 0.90, "1H", "first", "starter", "Throw a yoyo and catch the return."),
	row("autograph", "Autograph", 0.90, "1H", "front34", "starter", "Sign the lens with a marker flick."),
	row("kickflip", "Kickflip", 0.90, "1H", "side34", "starter", "Kick the board into a single flip."),
	row("fushigi", "Fushigi", 1.00, "1H", "first", "starter", "Orbit the metal ball around an open hand."),
	row("dumbbell_curl", "Dumbbell Curl", 1.00, "1H", "front34", "starter", "Curl a dumbbell through one clean rep."),
	row("burrito_roll", "Burrito Roll", 1.10, "2H", "front34", "starter", "Roll a burrito tight with both hands."),
	row("defib_charge", "Defib Charge", 1.15, "2H", "front34", "starter", "Charge the paddles and flash them together."),
	row("basketball_spin", "Basketball Barrel Spin", 1.15, "2H", "first", "starter", "Spin the ball on a finger, then barrel it."),
	row("cereal_eat", "Cereal Eat", 1.20, "2H", "front34", "starter", "Scoop a spoonful and tip the bowl."),
	row("rock_paper_scissors", "Rock Paper Scissors", 1.20, "2H", "first", "starter", "Throw rock, paper, or scissors on the beat."),
	row("shotgun_fizz", "Shotgun Fizz", 1.25, "2H", "front34", "starter", "Shotgun the can and crush it flat."),
	row("handheld", "Handheld", 1.30, "2H", "first", "starter", "Mash a handheld through one tiny level."),
	row("crochet", "Crochet", 1.30, "2H", "front34", "starter", "Hook a stitch and pull the yarn through."),
	row("blunt_roll", "Blunt Roll", 1.10, "2H", "front34", "starter", "Roll, tuck, and spark a two-hand pass."),
	row("inspect", "Inspect", 0.70, "1H", "first", "starter", "Turn the rifle and check the receiver."),
	row("bottle_flip", "Bottle Flip", 0.80, "1H", "first", "starter", "Flip a bottle and stick the landing in hand."),
	row("rubiks_cube", "Rubik's Cube", 1.20, "2H", "first", "starter", "Turn two layers and show a solved face."),
	row("card_fan", "Card Fan", 0.90, "1H", "first", "starter", "Spring a fan of cards across the fingers."),
	row("origami_crane", "Origami Crane", 1.40, "2H", "first", "starter", "Fold the last creases and set the crane."),
	row("phone_doomscroll", "Phone Doomscroll", 1.00, "1H", "first", "starter", "Thumb through a feed that will not end."),
	row("dice_roll", "Dice Roll", 0.75, "1H", "first", "starter", "Rattle two dice and spill them forward."),
	row("pen_spin", "Pen Spin", 0.85, "1H", "first", "starter", "Walk a pen around the thumb and catch it."),
	row("tea_pour", "Tea Pour", 1.10, "2H", "first", "starter", "Pour from the pot into a steady cup."),
	row("three_ball_juggle", "3-Ball Juggle", 1.25, "2H", "first", "starter", "Juggle three balls in a figure-eight in front of the camera."),
	row("hat_tip", "Hat Tip", 0.65, "1H", "front34", "starter", "Pinch the brim and tip the hat."),
	row("hot_cocoa_toast", "Hot Cocoa Toast", 0.90, "1H", "first", "winter_wheel_1", "Raise a steaming cocoa mug for a winter toast."),
	row("snowball_juggle", "Snowball Juggle", 1.20, "2H", "first", "winter_wheel_1", "Juggle three snowballs in a first-person arc."),
	row("ice_sculpture_carve", "Ice Sculpture Carve", 1.40, "2H", "first", "winter_wheel_1", "Chip a mini ice sculpture with a chisel."),
	row("snowboard_360", "Snowboard 360", 1.15, "2H", "side34", "winter_wheel_1", "Snap the board and spin a full 360."),
	row("blizzard_guitar_shred", "Blizzard Guitar Shred", 1.30, "2H", "front34", "winter_wheel_1", "Shred a frosted electric guitar in the snow."),
	row("goblet_raise", "Goblet Raise", 0.80, "1H", "first", "frost_iron_pass", "Lift a medieval goblet and hold the toast."),
	row("shield_bash", "Shield Bash", 0.95, "2H", "first", "frost_iron_pass", "Slam an iron kite shield straight ahead."),
	row("sword_flourish", "Sword Flourish", 0.90, "1H", "first", "frost_iron_pass", "Twirl a steel longsword through a flourish."),
	row("royal_trumpet_fanfare", "Royal Trumpet Fanfare", 1.25, "2H", "front34", "frost_iron_pass", "Blast a short brass fanfare on a trumpet."),
	row("excalibur_pull", "Excalibur Pull", 1.50, "2H", "front34", "frost_iron_pass", "Haul the sword free of the stone."),
	row("pizza_dough_toss", "Pizza Dough Toss", 1.10, "2H", "first", "direct_shop", "Spin pizza dough flat and toss it high."),
	row("balloon_animal", "Balloon Animal", 1.35, "2H", "first", "direct_shop", "Twist a bright balloon into a dog."),
	row("dj_scratch", "DJ Scratch", 1.00, "2H", "first", "direct_shop", "Scratch a mini turntable with both hands."),
	row("nunchuck_spin", "Nunchuck Spin", 1.20, "2H", "front34", "direct_shop", "Swing a nunchuck through a figure-eight."),
	row("money_gun_rain", "Money Gun Rain", 0.85, "1H", "front34", "direct_shop", "Rain bills from a cash blaster on a front three-quarter killcam."),
}

function Catalog.likesFor(duration: number, hands: string): number
	local mult = if hands == "2H" then 1.7 else 1.0
	return math.round(800 * duration * mult / 50) * 50
end

local list: { Trick } = {}
local byId: { [string]: Trick } = {}

for index, entry in ROWS do
	local meta = SOURCE[entry.source]
	local extra = EXTRA[entry.id]
	local trick: Trick = {
		id = entry.id,
		name = entry.name,
		duration = entry.duration,
		hands = entry.hands,
		camera = entry.camera,
		pov = if entry.camera == "first" then "first" else "third",
		starter = meta.starter,
		source = entry.source,
		tag = meta.tag,
		badge = meta.badge,
		description = entry.description,
		likes = Catalog.likesFor(entry.duration, entry.hands),
		index = index,
		passTier = if extra ~= nil and extra.passTier ~= nil then extra.passTier else 0,
		passTrack = if extra ~= nil and extra.passTrack ~= nil then extra.passTrack else "",
		price = if extra ~= nil and extra.price ~= nil then extra.price else 0,
	}
	list[index] = trick
	byId[entry.id] = trick
end

function Catalog.all(): { Trick }
	return list
end

function Catalog.get(id: string): Trick?
	return byId[id]
end

function Catalog.count(): number
	return #list
end

function Catalog.starters(): { Trick }
	local out = {}
	for _, trick in list do
		if trick.starter then
			table.insert(out, trick)
		end
	end
	return out
end

function Catalog.locked(): { Trick }
	local out = {}
	for _, trick in list do
		if not trick.starter then
			table.insert(out, trick)
		end
	end
	return out
end

function Catalog.bySource(source: string): { Trick }
	local out = {}
	for _, trick in list do
		if trick.source == source then
			table.insert(out, trick)
		end
	end
	return out
end

function Catalog.asItem(trick: Trick): SelectItem
	return {
		id = trick.id,
		name = trick.name,
		index = trick.index,
		starter = trick.starter,
		badge = trick.badge,
		description = trick.description,
		kind = "trick",
		rarity = "",
		price = trick.price,
		source = trick.source,
		camera = trick.camera,
		hands = trick.hands,
	}
end

function Catalog.items(): { SelectItem }
	local out = {}
	for _, trick in list do
		table.insert(out, Catalog.asItem(trick))
	end
	return out
end

return Catalog
