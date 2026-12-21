--!strict

local Catalog = require(script.Parent.Catalog)
local Profile = require(script.Parent.Profile)
local Skins = require(script.Parent.Skins)

local BattlePass = {}

function BattlePass.claim(profile: Profile.Data, rewardId: string): (boolean, string)
	local trick = Catalog.get(rewardId)
	if trick ~= nil then
		if trick.source ~= "frost_iron_pass" then
			return false, "not_pass"
		end
		if profile.passLevel < trick.passTier then
			return false, "tier"
		end
		if trick.passTrack == "premium" and not profile.premium then
			return false, "premium"
		end
		profile.ownedTricks[rewardId] = true
		return true, "ok"
	end
	local skin = Skins.get(rewardId)
	if skin == nil or skin.source ~= "frost_iron_pass" then
		return false, "not_pass"
	end
	if profile.passLevel < skin.passTier then
		return false, "tier"
	end
	if skin.passTrack == "premium" and not profile.premium then
		return false, "premium"
	end
	profile.ownedSkins[rewardId] = true
	return true, "ok"
end

return BattlePass
