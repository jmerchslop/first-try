local function run(boot)
	local api = boot.api
	local Catalog = api.Catalog
	local PlaytestConfig = api.PlaytestConfig
	local Profile = api.Profile
	local PropLayout = api.PropLayout
	local TrickMotion = api.TrickMotion
	local UiArtIds = api.UiArtIds
	local Vec = api.Vec
	local WinterWheel = api.WinterWheel

	local passed = 0
	local failed = 0
	local failures = {}

	local function check(name, cond, detail)
		if cond then
			passed += 1
		else
			failed += 1
			table.insert(failures, name .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else ""))
		end
	end

	local expected = {
		LogoFirstTry = 130633612053752,
		BannerFrostAndIron = 76026729165715,
		Icon2xLikes = 109150839584448,
		IconExtraTry = 94716557596620,
		IconSpinShard = 133805979313487,
		IconSpinToken = 83163485269031,
		WheelFrame = 87474133226243,
		WheelHub = 139269212530492,
		WheelPointer = 88202294782176,
	}
	local names = UiArtIds.names()
	check("nine art ids", #names == 9, #names)
	for _, name in names do
		local spec = UiArtIds.image(name)
		check("id " .. name, spec.id == expected[name], spec.id)
		local wide = name == "LogoFirstTry" or name == "BannerFrostAndIron"
		local url = if wide
			then string.format("rbxthumb://type=Asset&id=%d&w=768&h=432", expected[name])
			else string.format("rbxthumb://type=Asset&id=%d&w=420&h=420", expected[name])
		check("thumb " .. name, spec.image == url, spec.image)
		check("fit " .. name, spec.backgroundTransparency == 1 and spec.scaleType == "Fit")
		check("wide " .. name, spec.wide == wide)
	end

	local money = Catalog.get("money_gun_rain")
	local balls = Catalog.get("three_ball_juggle")
	local snow = Catalog.get("snowball_juggle")
	check("money camera", money.camera == "front34" and money.pov == "third" and money.hands == "1H")
	check("balls camera", balls.camera == "first" and balls.pov == "first" and balls.hands == "2H")
	check("snow camera", snow.camera == "first" and snow.pov == "first" and snow.hands == "2H")

	local moneyPose = TrickMotion.pose(money, 0.4)
	check("money front 3/4", moneyPose.layout.camera[1] > 2 and moneyPose.layout.camera[3] > 0.5, moneyPose.layout.camera[1])
	check("money elbow +X", moneyPose.right.bend[1] > 0.05 and moneyPose.left.bend[1] > 0.05)
	local bills = TrickMotion.billPoints("money_gun_rain", 0.4)
	check("five bills", bills ~= nil and #bills == 5, if bills then #bills else 0)
	if bills ~= nil then
		for index, bill in bills do
			local gap = Vec.aabbSphereGap(bill, { 0.11, 0.02, 0.06 }, PropLayout.TORSO, PropLayout.TORSO_RADIUS)
			check("bill forward " .. tostring(index), bill[1] > 1 and gap > 0.2, gap)
		end
	end

	for _, trick in { balls, snow } do
		local pose = TrickMotion.pose(trick, 0.35)
		check(trick.id .. " fp camera", pose.layout.camera[2] > 1.6 and pose.layout.sniperTucked)
		check(trick.id .. " sniper dipped", pose.layout.sniperPitch <= PropLayout.TUCK_PITCH, pose.layout.sniperPitch)
		check(trick.id .. " aim clear", pose.layout.gaps.aim >= PropLayout.MIN_AIM, pose.layout.gaps.aim)
		local points = TrickMotion.jugglePoints(trick.id, 0.2)
		check(trick.id .. " three props", points ~= nil and #points == 3)
		if points ~= nil then
			local minZ = math.huge
			local maxZ = -math.huge
			for index, point in points do
				minZ = math.min(minZ, point[3])
				maxZ = math.max(maxZ, point[3])
				check(trick.id .. " in front " .. tostring(index), point[1] > 0.8 and point[2] < PropLayout.FP_CAMERA[2])
				local sniperGap = Vec.segmentAabbDistance(pose.layout.sniperA, pose.layout.sniperB, point, { 0.08, 0.08, 0.08 })
				check(trick.id .. " ball clear " .. tostring(index), sniperGap >= 0.2, sniperGap)
			end
			check(trick.id .. " figure spread", maxZ - minZ > 0.04, maxZ - minZ)
		end
	end
	check("no juggle on coffee", TrickMotion.jugglePoints("coffee_sip", 0) == nil)
	check("no bills on snow", TrickMotion.billPoints("snowball_juggle", 0) == nil)

	local slices = WinterWheel.slices()
	check("18 slices", #slices == 18, #slices)
	check("slice from winter pool", slices[1] == "hot_cocoa_toast" and slices[6] == "hot_cocoa_toast")
	local layers = WinterWheel.layers()
	local byName = {}
	for _, layer in layers do
		byName[layer.name] = layer
	end
	check("frame above disc", byName.frame.zIndex > byName.disc.zIndex)
	check("pointer above frame", byName.pointer.zIndex > byName.frame.zIndex)
	check("hub centered", byName.hub.anchor[1] == 0.5 and byName.hub.anchor[2] == 0.5 and byName.hub.position[1] == 0.5)
	check("pointer at top", byName.pointer.position[2] < 0.2 and byName.pointer.art == "WheelPointer")
	check("frame art", byName.frame.art == "WheelFrame" and byName.frame.anchor[1] == 0.5)
	check("wheel step", math.abs(WinterWheel.step(10, 0.5) - 34) < 1e-6)

	check("playtest flag on", PlaytestConfig.PLAYTEST_MODE == true)
	check("live playtest grants", PlaytestConfig.grantsEnabled(false) == true)
	check("flag off blocks", PlaytestConfig.grantsEnabled(false, false) == false)
	check("studio still grants", PlaytestConfig.grantsEnabled(true, false) == true)

	local blocked = Profile.new()
	local ok, reason = PlaytestConfig.grant(blocked, "spin_tokens", false, false)
	check("disabled token", ok == false and reason == "disabled" and blocked.wheelTokens == 0, reason)
	ok, reason = PlaytestConfig.grant(blocked, "pass_xp", false, false)
	check("disabled xp", ok == false and blocked.passXp == 0, reason)
	ok, reason = PlaytestConfig.grant(blocked, "premium", false, false)
	check("disabled premium", ok == false and blocked.premium == false, reason)
	ok, reason = PlaytestConfig.grant(blocked, "store", false, false)
	check("disabled store", ok == false and blocked.storeTier == false, reason)
	local bot = Profile.new()
	ok, reason = PlaytestConfig.grant(blocked, "trade_bot", false, false, nil, bot)
	check("disabled trade", ok == false and reason == "disabled", reason)

	local live = Profile.new()
	local liveBot = Profile.new()
	ok, reason = PlaytestConfig.grant(live, "spin_tokens", false, true)
	check("five tokens", ok and live.wheelTokens == 5, live.wheelTokens)
	ok, reason = PlaytestConfig.grant(live, "pass_xp", false, true)
	check("pass xp", ok and live.passXp == 25000 and live.passLevel == 20, live.passLevel)
	ok, reason = PlaytestConfig.grant(live, "premium", false, nil)
	check("premium uses flag", ok and live.premium == true, reason)
	ok, reason = PlaytestConfig.grant(live, "store", true, false)
	check("studio store", ok and live.storeTier == true, reason)
	local gifted
	ok, reason, gifted = PlaytestConfig.grant(live, "trade_bot", false, true, nil, liveBot)
	check("trade bot gift", ok and reason == "trade_bot" and gifted ~= nil and live.ownedTricks[gifted] == true, reason)
	check("bot holds gift", gifted ~= nil and liveBot.ownedTricks[gifted] == true)

	print(string.format("slice 40 %d passed, %d failed", passed, failed))
	if failed > 0 then
		for _, line in failures do
			print("FAIL " .. line)
		end
		error("slice 40 specs failed")
	end
	return passed
end

return run
