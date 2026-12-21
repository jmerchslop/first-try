--!strict

local Catalog = require(script.Parent.Catalog)
local Ownership = require(script.Parent.Ownership)
local Profile = require(script.Parent.Profile)
local Skins = require(script.Parent.Skins)

local Equip = {}

function Equip.tryTrick(profile: Profile.Data, slot: number, trickId: string): (boolean, string)
	if slot < 1 or slot > 4 or slot ~= math.floor(slot) then
		return false, "slot"
	end
	local trick = Catalog.get(trickId)
	if trick == nil then
		return false, "unknown"
	end
	if not Ownership.ownsTrick(profile, trickId) then
		return false, "locked"
	end
	for index = 1, 4 do
		if index ~= slot and profile.loadout[index] == trickId then
			return false, "duplicate"
		end
	end
	profile.loadout[slot] = trickId
	return true, "ok"
end

function Equip.trySkin(profile: Profile.Data, skinId: string): (boolean, string)
	local skin = Skins.get(skinId)
	if skin == nil then
		return false, "unknown"
	end
	if not Ownership.ownsSkin(profile, skinId) then
		return false, "locked"
	end
	if skin.kind == "sniper" then
		profile.sniperSkin = skinId
	elseif skin.kind == "player" then
		profile.playerSkin = skinId
	else
		return false, "kind"
	end
	return true, "ok"
end

return Equip
