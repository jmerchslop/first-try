--!strict

local Catalog = require(script.Parent.Catalog)
local Ownership = require(script.Parent.Ownership)
local Profile = require(script.Parent.Profile)

local TradeSession = {}

export type Session = {
	a: string?,
	b: string?,
}

function TradeSession.new(): Session
	return { a = nil, b = nil }
end

function TradeSession.offer(session: Session, side: string, trickId: string, profile: Profile.Data): (boolean, string)
	if side ~= "a" and side ~= "b" then
		return false, "side"
	end
	local trick = Catalog.get(trickId)
	if trick == nil then
		return false, "unknown"
	end
	if trick.starter then
		return false, "starter"
	end
	if not Ownership.ownsTrick(profile, trickId) then
		return false, "not_owned"
	end
	if side == "a" then
		session.a = trickId
	else
		session.b = trickId
	end
	return true, "ok"
end

function TradeSession.commit(session: Session, profileA: Profile.Data, profileB: Profile.Data): (boolean, string)
	local offerA = session.a
	local offerB = session.b
	if offerA == nil or offerB == nil then
		return false, "incomplete"
	end
	if offerA == offerB then
		return false, "same"
	end
	if not Ownership.ownsTrick(profileA, offerA) or not Ownership.ownsTrick(profileB, offerB) then
		return false, "not_owned"
	end
	local trickA = Catalog.get(offerA)
	local trickB = Catalog.get(offerB)
	if trickA == nil or trickB == nil or trickA.starter or trickB.starter then
		return false, "starter"
	end
	profileA.ownedTricks[offerA] = nil
	profileB.ownedTricks[offerB] = nil
	profileA.ownedTricks[offerB] = true
	profileB.ownedTricks[offerA] = true
	session.a = nil
	session.b = nil
	return true, "ok"
end

return TradeSession
