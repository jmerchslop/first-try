--!nonstrict
-- Trick loadout, skin select, locker, shop, pass, and trade share one grid.
-- Skin clicks open the turntable. Locked tricks show their unlock source.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared:WaitForChild("Catalog"))
local PlaytestConfig = require(Shared:WaitForChild("PlaytestConfig"))
local SelectBoard = require(Shared:WaitForChild("SelectBoard"))
local Skins = require(Shared:WaitForChild("Skins"))

local SelectUi = require(script.Parent.SelectUi)
local ThirdPersonTrick = require(script.Parent.ThirdPersonTrick)
local TurntableModal = require(script.Parent.TurntableModal)
local UiArt = require(script.Parent.UiArt)
local WheelPanel = require(script.Parent.WheelPanel)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local ownedTricks = {}
local ownedSkins = {}
local snapshot = nil
local page = "tricks"
local view = nil
local wheelView = nil

local function remember(state)
	snapshot = state
	ownedTricks = {}
	ownedSkins = {}
	if state == nil then
		return
	end
	for _, id in state.ownedTricks do
		ownedTricks[id] = true
	end
	for _, id in state.ownedSkins do
		ownedSkins[id] = true
	end
end

local function ownsItem(item)
	if item.kind == "trick" then
		local trick = Catalog.get(item.id)
		if trick ~= nil and trick.starter then
			return true
		end
		return ownedTricks[item.id] == true
	end
	local skin = Skins.get(item.id)
	if skin ~= nil and skin.starter then
		return true
	end
	return ownedSkins[item.id] == true
end

local function itemsFor(which)
	if which == "sniper" then
		local list = {}
		for _, skin in Skins.ofKind("sniper") do
			table.insert(list, Skins.asItem(skin))
		end
		return list
	elseif which == "player" then
		local list = {}
		for _, skin in Skins.ofKind("player") do
			table.insert(list, Skins.asItem(skin))
		end
		return list
	elseif which == "shop" then
		local list = {}
		for _, trick in Catalog.bySource("direct_shop") do
			table.insert(list, Catalog.asItem(trick))
		end
		for _, skin in Skins.all() do
			if skin.source == "direct_shop" then
				table.insert(list, Skins.asItem(skin))
			end
		end
		return list
	elseif which == "pass" then
		local list = {}
		for _, trick in Catalog.bySource("frost_iron_pass") do
			table.insert(list, Catalog.asItem(trick))
		end
		for _, skin in Skins.all() do
			if skin.source == "frost_iron_pass" then
				table.insert(list, Skins.asItem(skin))
			end
		end
		return list
	elseif which == "trade" then
		local list = {}
		for _, trick in Catalog.locked() do
			table.insert(list, Catalog.asItem(trick))
		end
		return list
	end
	return Catalog.items()
end

local screen = Instance.new("ScreenGui")
screen.Name = "FirstTry"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.Parent = playerGui

local shell = Instance.new("Frame")
shell.Name = "Shell"
shell.Size = UDim2.fromScale(1, 1)
shell.BackgroundColor3 = Color3.fromRGB(12, 14, 18)
shell.BorderSizePixel = 0
shell.Parent = screen

local tabs = Instance.new("Frame")
tabs.Name = "Tabs"
tabs.BackgroundTransparency = 1
tabs.Position = UDim2.fromOffset(24, 18)
tabs.Size = UDim2.new(1, -48, 0, 40)
tabs.Parent = shell
local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.Padding = UDim.new(0, 8)
tabLayout.Parent = tabs

local host = Instance.new("Frame")
host.Name = "Host"
host.BackgroundTransparency = 1
host.Position = UDim2.fromOffset(24, 72)
host.Size = UDim2.new(1, -360, 1, -96)
host.Parent = shell

local pageHeader = Instance.new("Frame")
pageHeader.Name = "PageHeader"
pageHeader.BackgroundTransparency = 1
pageHeader.Size = UDim2.fromScale(1, 0)
pageHeader.Parent = host

local board = Instance.new("Frame")
board.Name = "Board"
board.BackgroundTransparency = 1
board.Position = UDim2.fromOffset(0, 0)
board.Size = UDim2.fromScale(1, 1)
board.Parent = host

local side = Instance.new("Frame")
side.Name = "Stage"
side.BackgroundColor3 = Color3.fromRGB(18, 22, 28)
side.Position = UDim2.new(1, -320, 0, 72)
side.Size = UDim2.fromOffset(296, 420)
side.BorderSizePixel = 0
side.Parent = shell
local sideCorner = Instance.new("UICorner")
sideCorner.CornerRadius = UDim.new(0, 12)
sideCorner.Parent = side

local hud = Instance.new("Frame")
hud.Name = "Hud"
hud.BackgroundTransparency = 1
hud.Position = UDim2.fromOffset(8, 8)
hud.Size = UDim2.new(1, -16, 0, 40)
hud.Parent = side
UiArt.row(hud, { "Icon2xLikes", "IconExtraTry", "IconSpinShard", "IconSpinToken" }, 36)

local status = Instance.new("TextLabel")
status.BackgroundTransparency = 1
status.Position = UDim2.fromOffset(12, 56)
status.Size = UDim2.new(1, -24, 0, 80)
status.Font = Enum.Font.Gotham
status.TextSize = 14
status.TextWrapped = true
status.TextXAlignment = Enum.TextXAlignment.Left
status.TextYAlignment = Enum.TextYAlignment.Top
status.TextColor3 = Color3.fromRGB(210, 216, 224)
status.Text = "Loading locker..."
status.Parent = side

local propFolder = Instance.new("Folder")
propFolder.Name = "TrickProps"
propFolder.Parent = Workspace
local rig = ThirdPersonTrick.mount(Workspace)

local function paintStatus()
	if snapshot == nil then
		status.Text = "Waiting for the server."
		return
	end
	status.Text = string.format(
		"Shards %d\nSpin tokens %d\nPass Lv %d  XP %d%s\nStore tier %s\nSniper %s\nPlayer %s",
		snapshot.shards,
		snapshot.wheelTokens,
		snapshot.passLevel,
		snapshot.passXp or 0,
		if snapshot.premium then " premium" else "",
		if snapshot.storeTier then "on" else "off",
		snapshot.sniperSkin,
		snapshot.playerSkin
	)
end

local function contextFor()
	if page == "shop" or page == "pass" or page == "trade" or page == "locker" then
		return page
	end
	return "loadout"
end

local function showSkin(item)
	local skin = Skins.get(item.id)
	if skin == nil then
		return
	end
	local owned = ownsItem(item)
	local purchasable = skin.source == "direct_shop" and skin.price > 0 and not owned
	TurntableModal.open(screen, item, skin, contextFor(), owned, purchasable, function(action)
		local result
		if action == "EQUIP" then
			result = Remotes.EquipSkin:InvokeServer(item.id)
		elseif action == "BUY" then
			result = Remotes.ShopBuy:InvokeServer(item.id)
			if result.ok then
				result = Remotes.EquipSkin:InvokeServer(item.id)
			end
		end
		if result ~= nil and result.state ~= nil then
			remember(result.state)
			paintStatus()
			if view ~= nil then
				view.refresh()
			end
		end
		if result ~= nil and result.ok and action == "EQUIP" then
			TurntableModal.close()
		end
	end)
end

local function showPage(which)
	page = which
	if view ~= nil then
		view.root:Destroy()
		view = nil
	end
	if wheelView ~= nil then
		wheelView.destroy()
		wheelView = nil
	end
	pageHeader:ClearAllChildren()
	local headerHeight = 0
	if which == "pass" then
		headerHeight = 132
		UiArt.banner(pageHeader, "BannerFrostAndIron", 640, 88)
		local icons = UiArt.row(pageHeader, { "Icon2xLikes", "IconExtraTry", "IconSpinToken" }, 32)
		icons.Position = UDim2.fromOffset(0, 96)
	elseif which == "shop" then
		headerHeight = 40
		UiArt.row(pageHeader, { "Icon2xLikes", "IconExtraTry", "IconSpinShard", "IconSpinToken" }, 32)
	elseif which == "locker" then
		headerHeight = 40
		UiArt.row(pageHeader, { "Icon2xLikes", "IconExtraTry", "IconSpinShard" }, 32)
	elseif which == "wheel" then
		board.Position = UDim2.fromOffset(0, 0)
		board.Size = UDim2.fromScale(1, 1)
		wheelView = WheelPanel.mount(board)
		return
	end
	pageHeader.Size = UDim2.new(1, 0, 0, headerHeight)
	board.Position = UDim2.fromOffset(0, headerHeight)
	board.Size = UDim2.new(1, 0, 1, -headerHeight)
	local titles = {
		tricks = "TRICK LOADOUT",
		sniper = "SNIPER SKINS",
		player = "PLAYER SKINS",
		locker = "LOCKER",
		shop = "DIRECT SHOP",
		pass = "FROST & IRON",
		trade = "TRADE",
	}
	view = SelectUi.mount(board, {
		title = titles[which] or "SELECT",
		items = itemsFor(which),
		owns = ownsItem,
		onEquip = function(item)
			if item.kind ~= "trick" then
				showSkin(item)
				return
			end
			local slot = 1
			if snapshot ~= nil then
				for index = 1, 4 do
					if snapshot.loadout[index] == "" or snapshot.loadout[index] == nil then
						slot = index
						break
					end
					slot = index
				end
			end
			local result = Remotes.EquipTrick:InvokeServer(slot, item.id)
			if result.state ~= nil then
				remember(result.state)
				paintStatus()
			end
			local trick = Catalog.get(item.id)
			if trick ~= nil then
				ThirdPersonTrick.pose(rig, trick, 0.35, propFolder)
			end
			if view ~= nil then
				view.refresh()
			end
		end,
		onSkin = showSkin,
		onLocked = function(item)
			local result = nil
			if page == "shop" then
				result = Remotes.ShopBuy:InvokeServer(item.id)
			elseif page == "pass" then
				result = Remotes.PassClaim:InvokeServer(item.id)
			elseif page == "trade" then
				result = Remotes.TradeOffer:InvokeServer(item.id)
			end
			if result ~= nil and result.state ~= nil then
				remember(result.state)
				paintStatus()
				if view ~= nil then
					view.refresh()
				end
			end
		end,
	})
end

local tabNames = {
	{ "tricks", "TRICKS" },
	{ "sniper", "SNIPER" },
	{ "player", "PLAYER" },
	{ "locker", "LOCKER" },
	{ "shop", "SHOP" },
	{ "pass", "PASS" },
	{ "trade", "TRADE" },
	{ "wheel", "WHEEL" },
}

for _, spec in tabNames do
	local button = Instance.new("TextButton")
	button.Name = spec[1]
	button.Size = UDim2.fromOffset(96, 34)
	button.BackgroundColor3 = Color3.fromRGB(36, 40, 48)
	button.TextColor3 = Color3.fromRGB(230, 234, 240)
	button.Font = Enum.Font.GothamBold
	button.TextSize = 13
	button.Text = spec[2]
	button.Parent = tabs
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = button
	button.MouseButton1Click:Connect(function()
		showPage(spec[1])
	end)
end

local grants = Instance.new("Frame")
grants.Name = "StudioGrants"
grants.BackgroundTransparency = 1
grants.Position = UDim2.new(1, -320, 0, 500)
grants.Size = UDim2.fromOffset(296, 230)
grants.Parent = shell
local grantLayout = Instance.new("UIListLayout")
grantLayout.Padding = UDim.new(0, 6)
grantLayout.Parent = grants

local function grantButton(label, kind, amount)
	local button = Instance.new("TextButton")
	button.Size = UDim2.new(1, 0, 0, 28)
	button.BackgroundColor3 = Color3.fromRGB(46, 52, 62)
	button.TextColor3 = Color3.fromRGB(230, 234, 240)
	button.Font = Enum.Font.Gotham
	button.TextSize = 13
	button.Text = label
	button.Parent = grants
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = button
	button.MouseButton1Click:Connect(function()
		local result = Remotes.StudioGrant:InvokeServer(kind, amount)
		if result.state ~= nil then
			remember(result.state)
			paintStatus()
			if view ~= nil then
				view.refresh()
			end
		end
	end)
end

grants.Visible = PlaytestConfig.grantsEnabled(RunService:IsStudio())
grantButton("+5 SPIN TOKENS", "spin_tokens", 0)
grantButton("+25,000 PASS XP", "pass_xp", 0)
grantButton("UNLOCK PREMIUM PASS", "premium", 0)
grantButton("STORE TIER", "store", 0)
grantButton("TRADE WITH BOT", "trade_bot", 0)

local spin = Instance.new("TextButton")
spin.Size = UDim2.new(1, 0, 0, 28)
spin.BackgroundColor3 = Color3.fromRGB(46, 62, 78)
spin.TextColor3 = Color3.fromRGB(230, 234, 240)
spin.Font = Enum.Font.Gotham
spin.TextSize = 13
spin.Text = "SPIN WINTER WHEEL"
spin.Parent = grants
local spinCorner = Instance.new("UICorner")
spinCorner.CornerRadius = UDim.new(0, 6)
spinCorner.Parent = spin
spin.MouseButton1Click:Connect(function()
	local result = Remotes.WheelSpin:InvokeServer(1)
	if result.state ~= nil then
		remember(result.state)
		paintStatus()
		if view ~= nil then
			view.refresh()
		end
	end
end)

local ok, initial = pcall(function()
	return Remotes.GetState:InvokeServer()
end)
if ok and initial ~= nil and initial.state ~= nil then
	remember(initial.state)
end
paintStatus()
showPage("tricks")

local first = Catalog.get("frontflip")
if first ~= nil then
	ThirdPersonTrick.pose(rig, first, 0.2, propFolder)
end

local title = Instance.new("Frame")
title.Name = "Title"
title.Size = UDim2.fromScale(1, 1)
title.BackgroundColor3 = Color3.fromRGB(8, 10, 14)
title.BorderSizePixel = 0
title.ZIndex = 30
title.Parent = screen
local logo = UiArt.banner(title, "LogoFirstTry", 720, 405)
logo.AnchorPoint = Vector2.new(0.5, 0.5)
logo.Position = UDim2.fromScale(0.5, 0.42)
logo.ZIndex = 31
local play = Instance.new("TextButton")
play.Name = "Play"
play.AnchorPoint = Vector2.new(0.5, 0.5)
play.Position = UDim2.fromScale(0.5, 0.78)
play.Size = UDim2.fromOffset(220, 52)
play.BackgroundColor3 = Color3.fromRGB(240, 186, 64)
play.Text = "PLAY"
play.Font = Enum.Font.GothamBold
play.TextSize = 22
play.TextColor3 = Color3.fromRGB(20, 16, 8)
play.ZIndex = 31
play.Parent = title
local playCorner = Instance.new("UICorner")
playCorner.CornerRadius = UDim.new(0, 10)
playCorner.Parent = play
play.MouseButton1Click:Connect(function()
	title:Destroy()
end)

-- Keep SelectBoard referenced so the locker sort stays the shared one.
local _sorted = SelectBoard.filters()
return _sorted
