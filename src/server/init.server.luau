--!nonstrict
-- Server-authoritative equips, trades, wheel spins, pass claims, and shop grants.
-- Studio test grants never leave Studio.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BattlePass = require(Shared:WaitForChild("BattlePass"))
local Catalog = require(Shared:WaitForChild("Catalog"))
local Equip = require(Shared:WaitForChild("Equip"))
local Profile = require(Shared:WaitForChild("Profile"))
local Shop = require(Shared:WaitForChild("Shop"))
local TradeSession = require(Shared:WaitForChild("TradeSession"))
local Wheel = require(Shared:WaitForChild("Wheel"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local profiles = {}
local sessions = {}
local partners = {}

local function dataFor(player)
	local profile = profiles[player]
	if profile == nil then
		profile = Profile.new()
		profiles[player] = profile
	end
	return profile
end

local function partnerFor(player)
	local profile = partners[player]
	if profile == nil then
		profile = Profile.new()
		partners[player] = profile
	end
	return profile
end

local function sessionFor(player)
	local session = sessions[player]
	if session == nil then
		session = TradeSession.new()
		sessions[player] = session
	end
	return session
end

local function pack(profile, ok, reason, extra)
	local payload = {
		ok = ok,
		reason = reason,
		state = Profile.snapshot(profile),
	}
	if extra ~= nil then
		payload.detail = extra
	end
	return payload
end

Remotes.GetState.OnServerInvoke = function(player)
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return { ok = false, reason = "player" }
	end
	return pack(dataFor(player), true, "ok")
end

Remotes.EquipTrick.OnServerInvoke = function(player, slot, trickId)
	if typeof(slot) ~= "number" or typeof(trickId) ~= "string" then
		return { ok = false, reason = "bad_request" }
	end
	local profile = dataFor(player)
	local ok, reason = Equip.tryTrick(profile, slot, trickId)
	return pack(profile, ok, reason)
end

Remotes.EquipSkin.OnServerInvoke = function(player, skinId)
	if typeof(skinId) ~= "string" then
		return { ok = false, reason = "bad_request" }
	end
	local profile = dataFor(player)
	local ok, reason = Equip.trySkin(profile, skinId)
	return pack(profile, ok, reason)
end

Remotes.TradeOffer.OnServerInvoke = function(player, trickId)
	if typeof(trickId) ~= "string" then
		return { ok = false, reason = "bad_request" }
	end
	local profile = dataFor(player)
	local ok, reason = TradeSession.offer(sessionFor(player), "a", trickId, profile)
	return pack(profile, ok, reason)
end

Remotes.TradeCommit.OnServerInvoke = function(player)
	local profile = dataFor(player)
	local ok, reason = TradeSession.commit(sessionFor(player), profile, partnerFor(player))
	return pack(profile, ok, reason)
end

Remotes.WheelSpin.OnServerInvoke = function(player, roll)
	if typeof(roll) ~= "number" then
		return { ok = false, reason = "bad_request" }
	end
	local profile = dataFor(player)
	local ok, reason, trickId = Wheel.spin(profile, roll)
	return pack(profile, ok, reason, trickId)
end

Remotes.PassClaim.OnServerInvoke = function(player, rewardId)
	if typeof(rewardId) ~= "string" then
		return { ok = false, reason = "bad_request" }
	end
	local profile = dataFor(player)
	local ok, reason = BattlePass.claim(profile, rewardId)
	return pack(profile, ok, reason)
end

Remotes.ShopBuy.OnServerInvoke = function(player, itemId)
	if typeof(itemId) ~= "string" then
		return { ok = false, reason = "bad_request" }
	end
	local profile = dataFor(player)
	local ok, reason = Shop.buy(profile, itemId)
	return pack(profile, ok, reason)
end

Remotes.StudioGrant.OnServerInvoke = function(player, kind, amount)
	if not RunService:IsStudio() then
		return { ok = false, reason = "studio_only" }
	end
	if typeof(kind) ~= "string" then
		return { ok = false, reason = "bad_request" }
	end
	local profile = dataFor(player)
	if kind == "shards" then
		local grant = if typeof(amount) == "number" then math.clamp(amount, 0, 100000) else 500
		profile.shards += grant
	elseif kind == "token" then
		profile.wheelTokens += 1
	elseif kind == "pass" then
		local level = if typeof(amount) == "number" then math.clamp(math.floor(amount), 0, 20) else 20
		profile.passLevel = level
	elseif kind == "premium" then
		profile.premium = true
	elseif kind == "store" then
		profile.storeTier = true
	elseif kind == "partner" then
		if typeof(amount) ~= "string" then
			return { ok = false, reason = "bad_request" }
		end
		local trick = Catalog.get(amount)
		if trick == nil or trick.starter then
			return { ok = false, reason = "unknown" }
		end
		local partner = partnerFor(player)
		partner.ownedTricks[amount] = true
		TradeSession.offer(sessionFor(player), "b", amount, partner)
	else
		return { ok = false, reason = "unknown" }
	end
	return pack(profile, true, kind)
end

Players.PlayerRemoving:Connect(function(player)
	profiles[player] = nil
	partners[player] = nil
	sessions[player] = nil
end)

for _, player in Players:GetPlayers() do
	dataFor(player)
end

Players.PlayerAdded:Connect(dataFor)
