--!strict
-- Private-playtest grants. PLAYTEST_MODE lets friends use them in a live
-- private server. Studio still allows them when the flag is off.

local Catalog = require(script.Parent.Catalog)
local Profile = require(script.Parent.Profile)

local PlaytestConfig = {}

PlaytestConfig.PLAYTEST_MODE = true
PlaytestConfig.SPIN_TOKENS = 5
PlaytestConfig.PASS_XP = 25000
PlaytestConfig.XP_PER_LEVEL = 1250

function PlaytestConfig.grantsEnabled(isStudio: boolean, mode: boolean?): boolean
	local flag = if mode == nil then PlaytestConfig.PLAYTEST_MODE else mode
	return flag == true or isStudio == true
end

function PlaytestConfig.grant(
	profile: Profile.Data,
	kind: string,
	isStudio: boolean,
	mode: boolean?,
	amount: number?,
	bot: Profile.Data?
): (boolean, string, string?)
	if not PlaytestConfig.grantsEnabled(isStudio, mode) then
		return false, "disabled", nil
	end
	if kind == "spin_tokens" then
		profile.wheelTokens += PlaytestConfig.SPIN_TOKENS
		return true, "spin_tokens", nil
	elseif kind == "token" then
		profile.wheelTokens += 1
		return true, "token", nil
	elseif kind == "pass_xp" then
		profile.passXp += PlaytestConfig.PASS_XP
		profile.passLevel = math.clamp(math.floor(profile.passXp / PlaytestConfig.XP_PER_LEVEL), 0, 20)
		return true, "pass_xp", nil
	elseif kind == "pass" then
		local level = if amount ~= nil then math.clamp(math.floor(amount), 0, 20) else 20
		profile.passLevel = level
		return true, "pass", nil
	elseif kind == "premium" then
		profile.premium = true
		return true, "premium", nil
	elseif kind == "store" then
		profile.storeTier = true
		return true, "store", nil
	elseif kind == "shards" then
		local grant = if amount ~= nil then math.clamp(amount, 0, 100000) else 500
		profile.shards += grant
		return true, "shards", nil
	elseif kind == "trade_bot" then
		local gifted: string? = nil
		for _, trick in Catalog.locked() do
			if profile.ownedTricks[trick.id] ~= true then
				gifted = trick.id
				break
			end
		end
		if gifted == nil then
			return true, "complete", nil
		end
		profile.ownedTricks[gifted] = true
		if bot ~= nil then
			bot.ownedTricks[gifted] = true
		end
		return true, "trade_bot", gifted
	end
	return false, "unknown", nil
end

return PlaytestConfig
