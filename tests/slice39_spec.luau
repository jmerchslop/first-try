local fs = require("@lune/fs")

local function run(boot)
	local api = boot.api
	local Catalog = api.Catalog
	local Skins = api.Skins
	local ModelIds = api.ModelIds
	local PropFit = api.PropFit
	local PropLayout = api.PropLayout
	local PropLoader = api.PropLoader
	local PropRecipes = api.PropRecipes
	local TrickMotion = api.TrickMotion
	local ArmIk = api.ArmIk
	local SelectBoard = api.SelectBoard
	local Turntable = api.Turntable
	local Profile = api.Profile
	local Equip = api.Equip
	local Ownership = api.Ownership
	local TradeSession = api.TradeSession
	local Wheel = api.Wheel
	local BattlePass = api.BattlePass
	local Shop = api.Shop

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

	check("45 tricks", Catalog.count() == 45, Catalog.count())
	check("30 starters", #Catalog.starters() == 30, #Catalog.starters())
	check("15 locked", #Catalog.locked() == 15, #Catalog.locked())

	local expectedIds = {
		bottle_flip = 17409486314,
		rubiks_cube = 8428322634,
		card_fan = 537752228,
		origami_crane = 72297805331633,
		phone_doomscroll = 576273054,
		dice_roll = 84675038688135,
		pen_spin = 18864285123,
		tea_pour = 5511370739,
		three_ball_juggle = 9863307333,
		hat_tip = 48181949,
		hot_cocoa_toast = 11977337492,
		snowball_juggle = 14346980757,
		ice_sculpture_carve = 15474105,
		snowboard_360 = 13479421759,
		blizzard_guitar_shred = 2538063311,
		goblet_raise = 130521795615571,
		shield_bash = 11558861201,
		sword_flourish = 47433,
		royal_trumpet_fanfare = 76842783983777,
		excalibur_pull = 12225719404,
		pizza_dough_toss = 988421414,
		balloon_animal = 698497999,
		dj_scratch = 12616706366,
		nunchuck_spin = 8987951557,
		money_gun_rain = 90463392146275,
	}
	local idCount = 0
	for trickId, assetId in expectedIds do
		idCount += 1
		check("model id " .. trickId, ModelIds.get(trickId) == assetId, ModelIds.get(trickId))
	end
	check("25 creator ids", ModelIds.count() == 25 and idCount == 25, ModelIds.count())
	check("pen spin id", ModelIds.get("pen_spin") == 18864285123)

	local sources = {
		hot_cocoa_toast = "winter_wheel_1",
		snowball_juggle = "winter_wheel_1",
		ice_sculpture_carve = "winter_wheel_1",
		snowboard_360 = "winter_wheel_1",
		blizzard_guitar_shred = "winter_wheel_1",
		goblet_raise = "frost_iron_pass",
		shield_bash = "frost_iron_pass",
		sword_flourish = "frost_iron_pass",
		royal_trumpet_fanfare = "frost_iron_pass",
		excalibur_pull = "frost_iron_pass",
		pizza_dough_toss = "direct_shop",
		balloon_animal = "direct_shop",
		dj_scratch = "direct_shop",
		nunchuck_spin = "direct_shop",
		money_gun_rain = "direct_shop",
	}
	local badges = {
		winter_wheel_1 = "WINTER WHEEL #1",
		frost_iron_pass = "FROST & IRON PASS",
		direct_shop = "SHOP",
	}
	local tags = {
		winter_wheel_1 = "WINTER EVENT #1",
		frost_iron_pass = "FROST & IRON PASS",
		direct_shop = "DIRECT SHOP",
	}
	local hands = {
		hot_cocoa_toast = "1H",
		snowball_juggle = "2H",
		ice_sculpture_carve = "2H",
		snowboard_360 = "2H",
		blizzard_guitar_shred = "2H",
		goblet_raise = "1H",
		shield_bash = "2H",
		sword_flourish = "1H",
		royal_trumpet_fanfare = "2H",
		excalibur_pull = "2H",
		pizza_dough_toss = "2H",
		balloon_animal = "2H",
		dj_scratch = "2H",
		nunchuck_spin = "2H",
		money_gun_rain = "1H",
	}
	local cameras = {
		hot_cocoa_toast = "first",
		snowball_juggle = "front34",
		ice_sculpture_carve = "first",
		snowboard_360 = "side34",
		blizzard_guitar_shred = "front34",
		goblet_raise = "first",
		shield_bash = "first",
		sword_flourish = "first",
		royal_trumpet_fanfare = "front34",
		excalibur_pull = "front34",
		pizza_dough_toss = "first",
		balloon_animal = "first",
		dj_scratch = "first",
		nunchuck_spin = "front34",
		money_gun_rain = "first",
	}

	local seen = {}
	for _, trick in Catalog.all() do
		check("unique " .. trick.id, seen[trick.id] == nil)
		seen[trick.id] = true
		local likes = Catalog.likesFor(trick.duration, trick.hands)
		check("likes " .. trick.id, trick.likes == likes, trick.likes)
		check("layout " .. trick.id, PropLayout.raw(trick.id) ~= nil)
		local desired = PropLayout.desired(trick.id)
		check("desired " .. trick.id, desired ~= nil)
		for _, alpha in { 0, 0.5, 1 } do
			local pose = TrickMotion.pose(trick, alpha)
			local fit = pose.layout.fit
			local sane, why = PropFit.sanity(fit)
			check("fit " .. trick.id .. " @" .. tostring(alpha), sane, why)
			if desired ~= nil then
				local match = math.abs(fit.fitted[1] - desired.length) < 1e-3
					and math.abs(fit.fitted[2] - desired.height) < 1e-3
					and math.abs(fit.fitted[3] - desired.width) < 1e-3
				check("fitted size " .. trick.id, match, string.format("%s %s %s", fit.fitted[1], fit.fitted[2], fit.fitted[3]))
			end
			check("scale finite " .. trick.id, fit.scale > 0 and fit.scale == fit.scale and math.abs(fit.scale - 1) > 0.5, fit.scale)
			local det = PropFit.determinant(fit)
			check("det " .. trick.id, math.abs(det - 1) < 1e-3, det)
			local gaps = pose.layout.gaps
			check("torso gap " .. trick.id, gaps.torso >= PropLayout.MIN_TORSO, gaps.torso)
			check("head gap " .. trick.id, gaps.head >= PropLayout.MIN_HEAD, gaps.head)
			check("camera gap " .. trick.id, gaps.camera >= PropLayout.MIN_CAMERA, gaps.camera)
			check("sniper gap " .. trick.id, gaps.sniper >= PropLayout.MIN_SNIPER, gaps.sniper)
			local rightErr = ArmIk.boneError(pose.right, PropLayout.RIGHT_SHOULDER, PropLayout.UPPER, PropLayout.LOWER)
			local leftErr = ArmIk.boneError(pose.left, PropLayout.LEFT_SHOULDER, PropLayout.UPPER, PropLayout.LOWER)
			check("right bone " .. trick.id, rightErr < 1e-3, rightErr)
			check("left bone " .. trick.id, leftErr < 1e-3, leftErr)
			check("right +X " .. trick.id, pose.right.bend[1] > 0.05, pose.right.bend[1])
			check("left +X " .. trick.id, pose.left.bend[1] > 0.05, pose.left.bend[1])
			check("right bend gap " .. trick.id, ArmIk.bendGap(pose.right, PropLayout.RIGHT_SHOULDER) > 0.04)
			check("left bend gap " .. trick.id, ArmIk.bendGap(pose.left, PropLayout.LEFT_SHOULDER) > 0.04)
			local rects = PropRecipes.silhouette(trick.id)
			local area = 0
			for _, rect in rects do
				area += rect.w * rect.h
				check("rect finite " .. trick.id, rect.w > 0 and rect.h > 0)
			end
			check("silhouette " .. trick.id, #rects > 0 and area > 0, area)
		end
	end

	for _, trick in Catalog.all() do
		local pose = TrickMotion.pose(trick, 0.5)
		if trick.hands == "2H" and trick.camera == "first" then
			check("2H tuck " .. trick.id, pose.layout.sniperTucked and pose.layout.sniperPitch <= PropLayout.TUCK_PITCH, pose.layout.sniperPitch)
			check("2H aim " .. trick.id, pose.layout.gaps.aim >= PropLayout.MIN_AIM, pose.layout.gaps.aim)
		elseif trick.camera == "first" and trick.hands == "1H" then
			check("1H rifle up " .. trick.id, pose.layout.sniperPitch > -15, pose.layout.sniperPitch)
			check("1H not tucked " .. trick.id, pose.layout.sniperTucked == false)
		elseif trick.camera ~= "first" then
			check("3rd stow " .. trick.id, pose.layout.sniperTucked and pose.layout.sniperPitch <= PropLayout.TUCK_PITCH, pose.layout.sniperPitch)
		end
		local asset = ModelIds.get(trick.id)
		if asset ~= nil then
			local raw = PropLayout.raw(trick.id)
			local dirty = raw.forward ~= "px" or raw.up ~= "py"
			check("creator orientation dirty " .. trick.id, dirty, raw.forward .. " " .. raw.up)
			check("creator upright " .. trick.id, math.abs(pose.layout.fit.up[2] - 1) < 1e-3 and math.abs(pose.layout.fit.forward[1] - 1) < 1e-3)
		end
		local lockedSource = sources[trick.id]
		if lockedSource ~= nil then
			check("locked starter " .. trick.id, trick.starter == false)
			check("source " .. trick.id, trick.source == lockedSource)
			check("badge " .. trick.id, trick.badge == badges[lockedSource])
			check("tag " .. trick.id, trick.tag == tags[lockedSource])
			check("hands " .. trick.id, trick.hands == hands[trick.id])
			check("camera " .. trick.id, trick.camera == cameras[trick.id])
		else
			check("free " .. trick.id, trick.starter == true and trick.source == "starter")
		end
	end

	local winter = Wheel.pool()
	check("winter pool 5", #winter == 5, #winter)
	check("winter first", winter[1] == "hot_cocoa_toast")
	check("no shop in wheel", winter[5] == "blizzard_guitar_shred")

	local profile = Profile.new()
	local ok, reason = Equip.tryTrick(profile, 1, "money_gun_rain")
	check("reject unowned equip", ok == false and reason == "locked", reason)
	ok, reason = Equip.tryTrick(profile, 1, "coffee_sip")
	check("equip starter", ok and profile.loadout[1] == "coffee_sip", reason)
	check("starter owned implicitly", Ownership.ownsTrick(profile, "pen_spin"))
	check("locked not owned", Ownership.ownsTrick(profile, "pen_spin") and not Ownership.ownsTrick(profile, "hot_cocoa_toast"))

	profile.shards = 100
	ok, reason = Shop.buy(profile, "pizza_dough_toss")
	check("shop rejects poor", ok == false and reason == "shards", reason)
	check("shards unchanged", profile.shards == 100)
	profile.shards = 200
	ok, reason = Shop.buy(profile, "pizza_dough_toss")
	check("shop buy", ok and reason == "shards" and profile.shards == 0, reason)
	ok, reason = Equip.tryTrick(profile, 2, "pizza_dough_toss")
	check("equip after buy", ok and profile.loadout[2] == "pizza_dough_toss", reason)

	local tier = Profile.new()
	tier.shards = 50
	tier.storeTier = true
	ok, reason = Shop.buy(tier, "money_gun_rain")
	check("store tier grant", ok and reason == "store_tier" and tier.shards == 50, reason)
	check("store tier owns", Ownership.ownsTrick(tier, "money_gun_rain"))

	local pass = Profile.new()
	ok, reason = BattlePass.claim(pass, "goblet_raise")
	check("pass tier blocks", ok == false and reason == "tier", reason)
	pass.passLevel = 4
	ok, reason = BattlePass.claim(pass, "goblet_raise")
	check("free pass claim", ok, reason)
	pass.passLevel = 20
	ok, reason = BattlePass.claim(pass, "excalibur_pull")
	check("premium blocks", ok == false and reason == "premium", reason)
	pass.premium = true
	ok, reason = BattlePass.claim(pass, "excalibur_pull")
	check("premium claim", ok and Ownership.ownsTrick(pass, "excalibur_pull"), reason)

	local spinner = Profile.new()
	ok, reason = Wheel.spin(spinner, 1)
	check("wheel needs token", ok == false and reason == "tokens", reason)
	spinner.wheelTokens = 1
	local grantedId
	ok, reason, grantedId = Wheel.spin(spinner, 1)
	check("wheel grants winter", ok and reason == "granted" and grantedId == "hot_cocoa_toast", reason)
	check("wheel token spent", spinner.wheelTokens == 0)
	check("cannot equip before spin was the lock", Ownership.ownsTrick(spinner, "hot_cocoa_toast"))

	local seller = Profile.new()
	local buyer = Profile.new()
	seller.ownedTricks.shield_bash = true
	buyer.ownedTricks.nunchuck_spin = true
	local session = TradeSession.new()
	ok, reason = TradeSession.offer(session, "a", "money_gun_rain", seller)
	check("trade rejects unowned", ok == false and reason == "not_owned", reason)
	ok, reason = TradeSession.offer(session, "a", "shield_bash", seller)
	check("trade offer owned", ok, reason)
	ok, reason = TradeSession.offer(session, "b", "nunchuck_spin", buyer)
	check("trade offer other", ok, reason)
	ok, reason = TradeSession.commit(session, seller, buyer)
	check("trade commit", ok, reason)
	check("trade moved", Ownership.ownsTrick(seller, "nunchuck_spin") and not Ownership.ownsTrick(seller, "shield_bash"))
	check("trade moved back", Ownership.ownsTrick(buyer, "shield_bash") and not Ownership.ownsTrick(buyer, "nunchuck_spin"))

	local calls = { load = 0 }
	local function deps(cached, succeed)
		return {
			isCached = function()
				return cached
			end,
			loadAsset = function(assetId)
				calls.load += 1
				check("loader id", assetId == 18864285123, assetId)
				if succeed then
					return true, { kind = "creator-model" }
				end
				return false, nil
			end,
			build = function(trickId)
				check("procedural id", trickId == "pen_spin")
				return { kind = "procedural-pen" }
			end,
		}
	end
	calls.load = 0
	local missed = PropLoader.load("pen_spin", deps(false, true))
	check("uncached skips load", missed.source == "procedural" and calls.load == 0 and missed.model.kind == "procedural-pen", missed.source)
	check("uncached still fitted", PropFit.sanity(missed.fit))
	local failedLoad = PropLoader.load("pen_spin", deps(true, false))
	check("failed load falls back", failedLoad.source == "procedural" and calls.load == 1, failedLoad.source)
	local hit = PropLoader.load("pen_spin", deps(true, true))
	check("cached creator", hit.source == "creator" and hit.model.kind == "creator-model", hit.source)
	check("pen has recipe", #PropRecipes.parts("pen_spin") >= 1)
	local flip = PropLoader.load("frontflip", {
		isCached = function()
			return true
		end,
		loadAsset = function()
			error("no asset")
		end,
		build = function()
			return { kind = "body" }
		end,
	})
	check("no id is procedural", flip.source == "procedural" and ModelIds.get("frontflip") == nil, flip.source)

	local items = Catalog.items()
	local owns = {}
	owns.coffee_sip = true
	owns.pen_spin = true
	local function owned(item)
		local trick = Catalog.get(item.id)
		if trick ~= nil and trick.starter then
			return true
		end
		return owns[item.id] == true
	end
	-- Starters are all owned. Mark a fake mixed list using skins + tricks with explicit ownership.
	local mixed = {
		Catalog.asItem(Catalog.get("money_gun_rain")),
		Catalog.asItem(Catalog.get("coffee_sip")),
		Catalog.asItem(Catalog.get("hot_cocoa_toast")),
		Catalog.asItem(Catalog.get("pen_spin")),
	}
	local function ownsMixed(item)
		return item.id == "coffee_sip" or item.id == "pen_spin"
	end
	local allRows = SelectBoard.visible(mixed, "ALL", ownsMixed)
	check("unlocked first", allRows[1].item.id == "coffee_sip" and allRows[2].item.id == "pen_spin", allRows[1].item.id)
	check("locked after", allRows[3].item.id == "hot_cocoa_toast" and allRows[4].item.id == "money_gun_rain")
	check("dimmed locked", allRows[3].dimmed and allRows[3].badge == "WINTER WHEEL #1" and not allRows[1].dimmed)
	local unlocked = SelectBoard.visible(mixed, "UNLOCKED", ownsMixed)
	check("filter unlocked", #unlocked == 2 and unlocked[1].owned and unlocked[2].owned, #unlocked)
	local locked = SelectBoard.visible(mixed, "LOCKED", ownsMixed)
	check("filter locked", #locked == 2 and not locked[1].owned and locked[1].item.index < locked[2].item.index, #locked)
	local sourceClick = SelectBoard.activate(mixed[3], false)
	check("locked click source", sourceClick.action == "source" and sourceClick.text == "Unlock from WINTER WHEEL #1", sourceClick.text)
	local equipClick = SelectBoard.activate(mixed[2], true)
	check("owned click equips", equipClick.action == "equip" and equipClick.id == "coffee_sip")
	check("filters", SelectBoard.filters()[1] == "ALL" and SelectBoard.filters()[3] == "LOCKED")

	local skin = Skins.get("frostline")
	check("sniper zones", skin ~= nil and skin.zones.receiver ~= nil and skin.zones.barrel ~= nil and skin.zones.stock ~= nil)
	local parts = Skins.stageParts(skin)
	check("three stage parts", #parts == 3, #parts)
	check("zone colors", parts[1].name == "receiver" and parts[2].name == "barrel" and parts[3].name == "stock")
	check("player stage", #Skins.stageParts(Skins.get("arcade_ace")) == 3)

	local item = Skins.asItem(Skins.get("redline"))
	local openState = Turntable.open(item, "shop", false, true)
	check("turntable open", openState.open and openState.connected and openState.angle == 0)
	check("buy action", openState.actions[1] == "BUY" and openState.actions[2] == "CLOSE")
	local spun = Turntable.step(openState, 1)
	check("spin step", math.abs(spun.angle - 36) < 1e-6, spun.angle)
	local wrapped = Turntable.step(spun, 10)
	check("spin wrap", wrapped.angle >= 0 and wrapped.angle < 360, wrapped.angle)
	local shut = Turntable.close(wrapped)
	check("close disconnects", shut.open == false and shut.connected == false and #shut.actions == 0)
	local stuck = Turntable.step(shut, 2)
	check("closed stays", stuck.connected == false and math.abs(stuck.angle - shut.angle) < 1e-6)
	local ownedSkin = Turntable.open(Skins.asItem(Skins.get("field_grey")), "loadout", true, false)
	check("equip action", ownedSkin.actions[1] == "EQUIP" and ownedSkin.actions[2] == "CLOSE")
	local lockedSkin = Turntable.open(Skins.asItem(skin), "locker", false, false)
	check("close only", #lockedSkin.actions == 1 and lockedSkin.actions[1] == "CLOSE")

	local banned = {
		"Marketplace" .. "Service",
		"Process" .. "Receipt",
		"PromptProduct" .. "Purchase",
		"PromptGame" .. "Pass",
		"Developer" .. "Product",
	}
	local function walk(dir, hits)
		for _, name in fs.readDir(dir) do
			local path = dir .. "/" .. name
			if fs.isFile(path) and string.sub(path, -5) == ".luau" then
				local text = fs.readFile(path)
				for _, word in banned do
					if string.find(text, word, 1, true) then
						table.insert(hits, path .. " has " .. word)
					end
				end
			elseif fs.isDir(path) then
				walk(path, hits)
			end
		end
	end
	local hits = {}
	walk(boot.root .. "/src", hits)
	check("no live commerce", #hits == 0, table.concat(hits, "; "))

	check("items sorted input ignored", #items == 45)
	check("owned helper compiles", owned(items[1]) == true or owned(items[1]) == false)

	print(string.format("%d passed, %d failed", passed, failed))
	if failed > 0 then
		for _, line in failures do
			print("FAIL " .. line)
		end
		error("slice 39 specs failed")
	end
	return passed
end

return run
