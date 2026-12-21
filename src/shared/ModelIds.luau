--!strict
-- Creator Store asset ids. Missing ids, failed loads, and uncached assets
-- fall back to the procedural prop for that trick.

local ModelIds = {}

local IDS: { [string]: number } = {
	bottle_flip = 17409486314,
	rubiks_cube = 8428322634,
	card_fan = 537752228,
	origami_crane = 72297805331633,
	phone_doomscroll = 576273054,
	dice_roll = 84675038688135,
	pen_spin = 18864285123,
	tea_pour = 5511370739,
	three_ball_juggle = 9863307333,
	hat_tip = 48181949,
	hot_cocoa_toast = 11977337492,
	snowball_juggle = 14346980757,
	ice_sculpture_carve = 15474105,
	snowboard_360 = 13479421759,
	blizzard_guitar_shred = 2538063311,
	goblet_raise = 130521795615571,
	shield_bash = 11558861201,
	sword_flourish = 47433,
	royal_trumpet_fanfare = 76842783983777,
	excalibur_pull = 12225719404,
	pizza_dough_toss = 988421414,
	balloon_animal = 698497999,
	dj_scratch = 12616706366,
	nunchuck_spin = 8987951557,
	money_gun_rain = 90463392146275,
}

function ModelIds.get(trickId: string): number?
	return IDS[trickId]
end

function ModelIds.all(): { [string]: number }
	return IDS
end

function ModelIds.count(): number
	local n = 0
	for _ in IDS do
		n += 1
	end
	return n
end

function ModelIds.assetUri(trickId: string): string?
	local id = IDS[trickId]
	if id == nil then
		return nil
	end
	return "rbxassetid://" .. tostring(id)
end

return ModelIds
