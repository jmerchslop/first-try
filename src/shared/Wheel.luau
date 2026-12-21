--!strict

local Catalog = require(script.Parent.Catalog)
local Profile = require(script.Parent.Profile)

local Wheel = {}

function Wheel.pool(): { string }
	local ids = {}
	for _, trick in Catalog.bySource("winter_wheel_1") do
		table.insert(ids, trick.id)
	end
	return ids
end

function Wheel.spin(profile: Profile.Data, roll: number): (boolean, string, string?)
	local pool = Wheel.pool()
	if #pool == 0 then
		return false, "empty", nil
	end
	if profile.wheelTokens < 1 then
		return false, "tokens", nil
	end
	local index = math.clamp(math.floor(roll), 1, #pool)
	local trickId = pool[index]
	profile.wheelTokens -= 1
	if profile.ownedTricks[trickId] then
		return true, "duplicate", trickId
	end
	profile.ownedTricks[trickId] = true
	return true, "granted", trickId
end

return Wheel
