--!strict

local Catalog = require(script.Parent.Catalog)
local Profile = require(script.Parent.Profile)
local Skins = require(script.Parent.Skins)

local Ownership = {}

function Ownership.ownsTrick(profile: Profile.Data, trickId: string): boolean
	local trick = Catalog.get(trickId)
	if trick == nil then
		return false
	end
	if trick.starter then
		return true
	end
	return profile.ownedTricks[trickId] == true
end

function Ownership.ownsSkin(profile: Profile.Data, skinId: string): boolean
	local skin = Skins.get(skinId)
	if skin == nil then
		return false
	end
	if skin.starter then
		return true
	end
	return profile.ownedSkins[skinId] == true
end

return Ownership
