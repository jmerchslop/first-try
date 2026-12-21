--!strict

local Profile = {}

export type Data = {
	ownedTricks: { [string]: boolean },
	ownedSkins: { [string]: boolean },
	shards: number,
	storeTier: boolean,
	passLevel: number,
	passXp: number,
	premium: boolean,
	loadout: { string },
	sniperSkin: string,
	playerSkin: string,
	wheelTokens: number,
}

function Profile.new(): Data
	return {
		ownedTricks = {},
		ownedSkins = {},
		shards = 0,
		storeTier = false,
		passLevel = 0,
		passXp = 0,
		premium = false,
		loadout = { "", "", "", "" },
		sniperSkin = "field_grey",
		playerSkin = "arcade_ace",
		wheelTokens = 0,
	}
end

function Profile.snapshot(profile: Data)
	local tricks = {}
	local skins = {}
	for id, owned in profile.ownedTricks do
		if owned then
			table.insert(tricks, id)
		end
	end
	for id, owned in profile.ownedSkins do
		if owned then
			table.insert(skins, id)
		end
	end
	table.sort(tricks)
	table.sort(skins)
	return {
		ownedTricks = tricks,
		ownedSkins = skins,
		shards = profile.shards,
		storeTier = profile.storeTier,
		passLevel = profile.passLevel,
		passXp = profile.passXp,
		premium = profile.premium,
		loadout = { profile.loadout[1], profile.loadout[2], profile.loadout[3], profile.loadout[4] },
		sniperSkin = profile.sniperSkin,
		playerSkin = profile.playerSkin,
		wheelTokens = profile.wheelTokens,
	}
end

return Profile
