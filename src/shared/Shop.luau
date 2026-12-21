--!strict

local Catalog = require(script.Parent.Catalog)
local Ownership = require(script.Parent.Ownership)
local Profile = require(script.Parent.Profile)
local Skins = require(script.Parent.Skins)

local Shop = {}

local function priceOf(id: string): (number?, string?)
	local trick = Catalog.get(id)
	if trick ~= nil then
		if trick.source ~= "direct_shop" then
			return nil, "not_shop"
		end
		return trick.price, "trick"
	end
	local skin = Skins.get(id)
	if skin ~= nil then
		if skin.source ~= "direct_shop" then
			return nil, "not_shop"
		end
		return skin.price, "skin"
	end
	return nil, "unknown"
end

function Shop.buy(profile: Profile.Data, id: string): (boolean, string)
	local price, kind = priceOf(id)
	if price == nil or kind == nil then
		return false, if kind ~= nil then kind else "unknown"
	end
	local owned = if kind == "trick" then Ownership.ownsTrick(profile, id) else Ownership.ownsSkin(profile, id)
	if owned then
		return false, "owned"
	end
	if profile.storeTier then
		if kind == "trick" then
			profile.ownedTricks[id] = true
		else
			profile.ownedSkins[id] = true
		end
		return true, "store_tier"
	end
	if profile.shards < price then
		return false, "shards"
	end
	profile.shards -= price
	if kind == "trick" then
		profile.ownedTricks[id] = true
	else
		profile.ownedSkins[id] = true
	end
	return true, "shards"
end

return Shop
