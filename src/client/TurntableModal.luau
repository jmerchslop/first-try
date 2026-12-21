--!nonstrict
-- Centered skin preview. The model spins on RenderStepped and the connection
-- is disconnected when the modal closes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Skins = require(Shared:WaitForChild("Skins"))
local Turntable = require(Shared:WaitForChild("Turntable"))

local TurntableModal = {}

local connection = nil
local layer = nil
local state = Turntable.closed()

local function color3(rgb)
	return Color3.new(rgb[1], rgb[2], rgb[3])
end

local function materialOf(name)
	local material = Enum.Material[name]
	if material == nil then
		return Enum.Material.SmoothPlastic
	end
	return material
end

local function buildStage(skin)
	local model = Instance.new("Model")
	model.Name = skin.id
	for _, spec in Skins.stageParts(skin) do
		local part = Instance.new("Part")
		part.Name = spec.name
		part.Size = Vector3.new(spec.size[1], spec.size[2], spec.size[3])
		part.Color = color3(spec.color)
		part.Material = materialOf(spec.material)
		part.Anchored = true
		part.CanCollide = false
		if spec.shape == "cylinder" then
			part.Shape = Enum.PartType.Cylinder
		elseif spec.shape == "ball" then
			part.Shape = Enum.PartType.Ball
		end
		part.CFrame = CFrame.new(spec.offset[1], spec.offset[2], spec.offset[3])
		part.Parent = model
	end
	model.PrimaryPart = model:FindFirstChildWhichIsA("BasePart")
	return model
end

function TurntableModal.state()
	return state
end

function TurntableModal.close()
	state = Turntable.close(state)
	if connection ~= nil then
		connection:Disconnect()
		connection = nil
	end
	if layer ~= nil then
		layer:Destroy()
		layer = nil
	end
end

function TurntableModal.open(screen, item, skin, context, owned, purchasable, onAction)
	TurntableModal.close()
	state = Turntable.open(item, context, owned, purchasable)
	layer = Instance.new("Frame")
	layer.Name = "TurntableModal"
	layer.Size = UDim2.fromScale(1, 1)
	layer.BackgroundColor3 = Color3.fromRGB(6, 8, 12)
	layer.BackgroundTransparency = 0.35
	layer.ZIndex = 20
	layer.Parent = screen

	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(460, 560)
	card.BackgroundColor3 = Color3.fromRGB(18, 22, 30)
	card.BorderSizePixel = 0
	card.ZIndex = 21
	card.Parent = layer
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 16)
	corner.Parent = card

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Stage"
	viewport.Size = UDim2.new(1, -32, 0, 280)
	viewport.Position = UDim2.fromOffset(16, 16)
	viewport.BackgroundColor3 = Color3.fromRGB(10, 12, 16)
	viewport.BorderSizePixel = 0
	viewport.ZIndex = 22
	viewport.Parent = card
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	local model = buildStage(skin)
	model.Parent = world
	local camera = Instance.new("Camera")
	camera.CFrame = CFrame.lookAt(Vector3.new(4.2, 2.1, 2.4), Vector3.new(0, 0.8, 0))
	camera.Parent = viewport
	viewport.CurrentCamera = camera

	local function label(name, text, pos, size, color, fontSize)
		local textLabel = Instance.new("TextLabel")
		textLabel.Name = name
		textLabel.BackgroundTransparency = 1
		textLabel.Position = pos
		textLabel.Size = size
		textLabel.Font = Enum.Font.GothamMedium
		textLabel.TextSize = fontSize
		textLabel.TextXAlignment = Enum.TextXAlignment.Left
		textLabel.TextColor3 = color
		textLabel.Text = text
		textLabel.TextWrapped = true
		textLabel.ZIndex = 22
		textLabel.Parent = card
		return textLabel
	end

	label("Name", skin.name, UDim2.fromOffset(20, 308), UDim2.new(1, -40, 0, 32), Color3.fromRGB(240, 244, 248), 24)
	local rarity = skin.rarity
	if skin.badge ~= nil and skin.badge ~= "" then
		rarity = rarity .. "  ·  " .. skin.badge
	end
	label("Rarity", rarity, UDim2.fromOffset(20, 340), UDim2.new(1, -40, 0, 22), Color3.fromRGB(255, 196, 96), 16)
	local priceText = skin.description
	if not owned and skin.price ~= nil and skin.price > 0 then
		priceText = tostring(skin.price) .. " Spin Shards. " .. skin.description
	elseif not owned and skin.badge ~= nil and skin.badge ~= "" then
		priceText = "Unlock from " .. skin.badge .. ". " .. skin.description
	end
	label("Body", priceText, UDim2.fromOffset(20, 366), UDim2.new(1, -40, 0, 72), Color3.fromRGB(180, 188, 198), 15)

	local buttons = Instance.new("Frame")
	buttons.Name = "Actions"
	buttons.BackgroundTransparency = 1
	buttons.Position = UDim2.fromOffset(20, 470)
	buttons.Size = UDim2.new(1, -40, 0, 64)
	buttons.ZIndex = 22
	buttons.Parent = card
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 10)
	layout.Parent = buttons

	for _, action in state.actions do
		local button = Instance.new("TextButton")
		button.Name = action
		button.Size = UDim2.fromOffset(130, 44)
		button.BackgroundColor3 = if action == "CLOSE" then Color3.fromRGB(48, 52, 60) else Color3.fromRGB(240, 186, 64)
		button.Text = action
		button.Font = Enum.Font.GothamBold
		button.TextSize = 16
		button.TextColor3 = if action == "CLOSE" then Color3.fromRGB(230, 234, 240) else Color3.fromRGB(20, 16, 8)
		button.ZIndex = 23
		button.Parent = buttons
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0, 8)
		round.Parent = button
		button.MouseButton1Click:Connect(function()
			if action == "CLOSE" then
				TurntableModal.close()
			elseif onAction ~= nil then
				onAction(action, skin)
			end
		end)
	end

	connection = RunService.RenderStepped:Connect(function(dt)
		state = Turntable.step(state, dt)
		model:PivotTo(CFrame.Angles(0, math.rad(state.angle), 0))
	end)
	return state
end

return TurntableModal
