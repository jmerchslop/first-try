--!nonstrict
-- Winter wheel. The disc spins. Frame, hub, and pointer stay put.
-- The RenderStepped connection is disconnected when the panel closes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local UiArtIds = require(Shared:WaitForChild("UiArtIds"))
local WinterWheel = require(Shared:WaitForChild("WinterWheel"))

local UiArt = require(script.Parent.UiArt)

local WheelPanel = {}

function WheelPanel.mount(parent)
	local root = Instance.new("Frame")
	root.Name = "WinterWheel"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = parent

	UiArt.row(root, { "Icon2xLikes", "IconExtraTry", "IconSpinToken" }, 36)

	local stage = Instance.new("Frame")
	stage.Name = "Stage"
	stage.BackgroundTransparency = 1
	stage.AnchorPoint = Vector2.new(0.5, 0.5)
	stage.Position = UDim2.fromScale(0.5, 0.55)
	stage.Size = UDim2.fromOffset(360, 360)
	stage.Parent = root

	local disc = Instance.new("Frame")
	disc.Name = "Disc"
	disc.BackgroundTransparency = 1
	disc.Size = UDim2.fromScale(1, 1)
	disc.Parent = stage
	local slices = WinterWheel.slices()
	for index, trickId in slices do
		local wedge = Instance.new("Frame")
		wedge.Name = "Slice" .. tostring(index)
		wedge.AnchorPoint = Vector2.new(0.5, 1)
		wedge.Position = UDim2.fromScale(0.5, 0.5)
		wedge.Size = UDim2.fromOffset(14, 150)
		wedge.Rotation = (index - 1) * (360 / WinterWheel.SLICES)
		wedge.BorderSizePixel = 0
		wedge.BackgroundColor3 = if index % 2 == 0 then Color3.fromRGB(186, 214, 232) else Color3.fromRGB(92, 140, 176)
		wedge.ZIndex = 1
		wedge.Parent = disc
		local tag = Instance.new("TextLabel")
		tag.BackgroundTransparency = 1
		tag.Size = UDim2.fromScale(1, 0.2)
		tag.Text = string.sub(trickId, 1, 1)
		tag.TextColor3 = Color3.fromRGB(20, 28, 36)
		tag.Font = Enum.Font.GothamBold
		tag.TextSize = 10
		tag.ZIndex = 1
		tag.Parent = wedge
	end

	local function layerImage(spec)
		local image = Instance.new("ImageLabel")
		image.Name = spec.name
		image.AnchorPoint = Vector2.new(spec.anchor[1], spec.anchor[2])
		image.Position = UDim2.fromScale(spec.position[1], spec.position[2])
		image.BackgroundTransparency = 1
		image.ScaleType = Enum.ScaleType.Fit
		image.ZIndex = spec.zIndex
		image.Image = UiArtIds.thumb(spec.art)
		if spec.name == "pointer" then
			image.Size = UDim2.fromOffset(72, 72)
		elseif spec.name == "hub" then
			image.Size = UDim2.fromOffset(96, 96)
		else
			image.Size = UDim2.fromScale(1, 1)
		end
		image.Parent = stage
		return image
	end

	for _, spec in WinterWheel.layers() do
		if spec.art ~= nil then
			layerImage(spec)
		end
	end

	local angle = 0
	local connection = RunService.RenderStepped:Connect(function(dt)
		angle = WinterWheel.step(angle, dt)
		disc.Rotation = angle
	end)

	return {
		root = root,
		destroy = function()
			if connection ~= nil then
				connection:Disconnect()
				connection = nil
			end
			root:Destroy()
		end,
	}
end

return WheelPanel
