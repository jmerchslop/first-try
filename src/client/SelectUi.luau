--!nonstrict
-- Owned cards sort first. Locked cards are dimmed and show an unlock badge.
-- ALL / UNLOCKED / LOCKED rebuild the grid immediately.

local ItemPreview = require(script.Parent.ItemPreview)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local SelectBoard = require(Shared:WaitForChild("SelectBoard"))

local SelectUi = {}

local function round(parent, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

function SelectUi.mount(parent, props)
	local filter = "ALL"
	local root = Instance.new("Frame")
	root.Name = "Selector"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = parent

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0, 28)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 18
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = Color3.fromRGB(236, 240, 246)
	title.Text = props.title or "SELECT"
	title.Parent = root

	local pills = Instance.new("Frame")
	pills.Name = "Filters"
	pills.BackgroundTransparency = 1
	pills.Position = UDim2.fromOffset(0, 34)
	pills.Size = UDim2.new(1, 0, 0, 36)
	pills.Parent = root
	local pillLayout = Instance.new("UIListLayout")
	pillLayout.FillDirection = Enum.FillDirection.Horizontal
	pillLayout.Padding = UDim.new(0, 8)
	pillLayout.Parent = pills

	local banner = Instance.new("TextLabel")
	banner.Name = "SourceBanner"
	banner.BackgroundColor3 = Color3.fromRGB(42, 32, 18)
	banner.BackgroundTransparency = 1
	banner.Position = UDim2.new(0, 0, 1, -36)
	banner.Size = UDim2.new(1, 0, 0, 32)
	banner.Font = Enum.Font.GothamMedium
	banner.TextSize = 15
	banner.TextColor3 = Color3.fromRGB(255, 196, 120)
	banner.Text = ""
	banner.Parent = root
	round(banner, 8)

	local grid = Instance.new("ScrollingFrame")
	grid.Name = "Grid"
	grid.Position = UDim2.fromOffset(0, 78)
	grid.Size = UDim2.new(1, 0, 1, -122)
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.ScrollBarThickness = 6
	grid.CanvasSize = UDim2.new()
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.Parent = root
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(168, 196)
	layout.CellPadding = UDim2.fromOffset(10, 10)
	layout.Parent = grid

	local pillButtons = {}

	local function paintPills()
		for name, button in pillButtons do
			local active = name == filter
			button.BackgroundColor3 = if active then Color3.fromRGB(240, 186, 64) else Color3.fromRGB(36, 40, 48)
			button.TextColor3 = if active then Color3.fromRGB(24, 18, 8) else Color3.fromRGB(220, 226, 232)
		end
	end

	local function rebuild()
		for _, child in grid:GetChildren() do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end
		local rows = SelectBoard.visible(props.items, filter, props.owns)
		for _, row in rows do
			local card = Instance.new("TextButton")
			card.Name = row.item.id
			card.AutoButtonColor = true
			card.Text = ""
			card.BackgroundColor3 = if row.dimmed then Color3.fromRGB(26, 28, 32) else Color3.fromRGB(32, 38, 48)
			card.Parent = grid
			round(card, 12)
			if row.item.kind == "trick" then
				ItemPreview.mount(card, row.item.id, row.dimmed)
			else
				local swatch = Instance.new("Frame")
				swatch.Size = UDim2.new(1, -16, 0, 78)
				swatch.Position = UDim2.fromOffset(8, 10)
				swatch.BackgroundColor3 = if row.dimmed then Color3.fromRGB(70, 74, 80) else Color3.fromRGB(90, 140, 190)
				swatch.BorderSizePixel = 0
				swatch.Parent = card
				round(swatch, 8)
			end
			local name = Instance.new("TextLabel")
			name.BackgroundTransparency = 1
			name.Position = UDim2.fromOffset(10, 132)
			name.Size = UDim2.new(1, -20, 0, 36)
			name.Font = Enum.Font.GothamMedium
			name.TextSize = 14
			name.TextWrapped = true
			name.TextXAlignment = Enum.TextXAlignment.Left
			name.TextYAlignment = Enum.TextYAlignment.Top
			name.TextColor3 = if row.dimmed then Color3.fromRGB(138, 142, 148) else Color3.fromRGB(236, 240, 246)
			name.Text = row.item.name
			name.Parent = card
			if row.badge ~= nil and row.badge ~= "" then
				local badge = Instance.new("TextLabel")
				badge.Name = "Badge"
				badge.BackgroundColor3 = Color3.fromRGB(58, 46, 24)
				badge.Position = UDim2.fromOffset(8, 96)
				badge.Size = UDim2.new(1, -16, 0, 22)
				badge.Font = Enum.Font.GothamBold
				badge.TextSize = 11
				badge.TextColor3 = Color3.fromRGB(255, 206, 130)
				badge.Text = row.badge
				badge.Parent = card
				round(badge, 6)
			end
			card.MouseButton1Click:Connect(function()
				if row.item.kind == "trick" then
					local result = SelectBoard.activate(row.item, row.owned)
				if result.action == "source" then
					banner.Text = result.text
					banner.BackgroundTransparency = 0
					if props.onLocked ~= nil then
						props.onLocked(row.item, result)
					end
				else
						banner.Text = ""
						banner.BackgroundTransparency = 1
						if props.onEquip ~= nil then
							props.onEquip(row.item)
						end
					end
				elseif props.onSkin ~= nil then
					props.onSkin(row.item)
				end
			end)
		end
		paintPills()
	end

	for _, name in SelectBoard.filters() do
		local button = Instance.new("TextButton")
		button.Name = name
		button.Size = UDim2.fromOffset(120, 32)
		button.Text = name
		button.Font = Enum.Font.GothamBold
		button.TextSize = 13
		button.AutoButtonColor = true
		button.Parent = pills
		round(button, 16)
		pillButtons[name] = button
		button.MouseButton1Click:Connect(function()
			filter = name
			rebuild()
		end)
	end

	rebuild()
	return {
		root = root,
		setItems = function(items)
			props.items = items
			rebuild()
		end,
		refresh = rebuild,
	}
end

return SelectUi
