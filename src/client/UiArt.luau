--!nonstrict
-- ImageLabels for Creator Hub decals. Transparency 1 and ScaleType Fit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local UiArtIds = require(Shared:WaitForChild("UiArtIds"))

local UiArt = {}

function UiArt.apply(label, name)
	local spec = UiArtIds.image(name)
	label.Name = name
	label.BackgroundTransparency = spec.backgroundTransparency
	label.ScaleType = Enum.ScaleType.Fit
	label.Image = spec.image
	return label
end

function UiArt.icon(parent, name, pixels)
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromOffset(pixels, pixels)
	image.Parent = parent
	return UiArt.apply(image, name)
end

function UiArt.banner(parent, name, width, height)
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromOffset(width, height)
	image.Parent = parent
	return UiArt.apply(image, name)
end

function UiArt.row(parent, names, pixels)
	local holder = Instance.new("Frame")
	holder.Name = "ArtRow"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.new(1, 0, 0, pixels)
	holder.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 8)
	layout.Parent = holder
	for _, name in names do
		UiArt.icon(holder, name, pixels)
	end
	return holder
end

return UiArt
