--!nonstrict
-- Flat silhouette of the procedural prop, used on trick cards.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local PropRecipes = require(Shared:WaitForChild("PropRecipes"))

local UiArt = require(script.Parent.UiArt)

local ItemPreview = {}

function ItemPreview.mount(parent, trickId, dimmed)
	local rects = PropRecipes.silhouette(trickId)
	local holder = Instance.new("Frame")
	holder.Name = "Silhouette"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 0.62)
	holder.Parent = parent
	local minX, minY = math.huge, math.huge
	local maxX, maxY = -math.huge, -math.huge
	for _, rect in rects do
		minX = math.min(minX, rect.x)
		minY = math.min(minY, rect.y)
		maxX = math.max(maxX, rect.x + rect.w)
		maxY = math.max(maxY, rect.y + rect.h)
	end
	local spanX = math.max(maxX - minX, 0.05)
	local spanY = math.max(maxY - minY, 0.05)
	local tint = if dimmed then Color3.fromRGB(120, 124, 130) else Color3.fromRGB(236, 196, 96)
	for _, rect in rects do
		local block = Instance.new("Frame")
		block.Name = "Shard"
		block.BorderSizePixel = 0
		block.BackgroundColor3 = tint
		block.AnchorPoint = Vector2.new(0.5, 0.5)
		local cx = ((rect.x + rect.w * 0.5) - minX) / spanX
		local cy = 1 - (((rect.y + rect.h * 0.5) - minY) / spanY)
		block.Position = UDim2.fromScale(0.15 + cx * 0.7, 0.12 + cy * 0.76)
		block.Size = UDim2.fromScale(math.clamp(rect.w / spanX, 0.08, 0.9), math.clamp(rect.h / spanY, 0.08, 0.9))
		block.Parent = holder
	end
	local boosts = Instance.new("Frame")
	boosts.Name = "Boosts"
	boosts.BackgroundTransparency = 1
	boosts.AnchorPoint = Vector2.new(1, 0)
	boosts.Position = UDim2.new(1, -4, 0, 4)
	boosts.Size = UDim2.fromOffset(52, 22)
	boosts.Parent = holder
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.Padding = UDim.new(0, 4)
	row.Parent = boosts
	UiArt.icon(boosts, "Icon2xLikes", 22)
	UiArt.icon(boosts, "IconExtraTry", 22)
	return holder
end

return ItemPreview
