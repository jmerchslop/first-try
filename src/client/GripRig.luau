--!nonstrict
-- Viewmodel prop grip. Creator Store meshes are scaled from their live bounds
-- and pivoted upright/forward. A miss builds the procedural recipe instead.
-- Two-hand tricks tuck the sniper down and off the aim line.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local PropLoader = require(Shared:WaitForChild("PropLoader"))
local PropLayout = require(Shared:WaitForChild("PropLayout"))
local PropRecipes = require(Shared:WaitForChild("PropRecipes"))
local TrickMotion = require(Shared:WaitForChild("TrickMotion"))

local GripRig = {}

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

local function rotationOnly(fit)
	local x = fit.columns[1]
	local y = fit.columns[2]
	return CFrame.fromMatrix(Vector3.zero, Vector3.new(x[1], x[2], x[3]), Vector3.new(y[1], y[2], y[3]))
end

local function prepare(model)
	for _, desc in model:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = false
			desc.CastShadow = false
		end
	end
end

local function buildProcedural(trickId)
	local model = Instance.new("Model")
	model.Name = trickId .. "_proc"
	local fit = PropLayout.fit(trickId)
	local shift = fit.half[1] - PropLayout.INSET
	for _, spec in PropRecipes.parts(trickId) do
		local part = Instance.new("Part")
		part.Name = spec.name
		part.Size = Vector3.new(spec.size[1], spec.size[2], spec.size[3])
		part.Color = color3(spec.color)
		part.Material = materialOf(spec.material)
		part.Anchored = true
		part.CanCollide = false
		part.CastShadow = false
		if spec.shape == "ball" then
			part.Shape = Enum.PartType.Ball
		elseif spec.shape == "cylinder" then
			part.Shape = Enum.PartType.Cylinder
		end
		part.CFrame = CFrame.new(shift + spec.offset[1], spec.offset[2], spec.offset[3])
		part.Parent = model
	end
	model.PrimaryPart = model:FindFirstChildWhichIsA("BasePart")
	return model
end

local function creatorDeps()
	local ContentProvider = game:GetService("ContentProvider")
	local InsertService = game:GetService("InsertService")
	return {
		isCached = function(assetId)
			local status = ContentProvider:GetAssetFetchStatus("rbxassetid://" .. tostring(assetId))
			return status == Enum.AssetFetchStatus.Success
		end,
		loadAsset = function(assetId)
			local ok, result = pcall(function()
				return InsertService:LoadAsset(assetId)
			end)
			if not ok or typeof(result) ~= "Instance" then
				return false, nil
			end
			return true, result
		end,
		build = buildProcedural,
	}
end

local function fitCreator(model, fit)
	prepare(model)
	local rotation = rotationOnly(fit)
	model:PivotTo(rotation)
	local extents = model:GetExtentsSize()
	local longest = math.max(extents.X, extents.Y, extents.Z)
	if longest > 1e-4 then
		local current = 1
		pcall(function()
			current = model:GetScale()
		end)
		pcall(function()
			model:ScaleTo(current * (fit.target / longest))
		end)
	end
	return rotation
end

function GripRig.sniperPart(layout)
	local a = layout.sniperA
	local b = layout.sniperB
	local origin = Vector3.new(a[1], a[2], a[3])
	local tip = Vector3.new(b[1], b[2], b[3])
	local part = Instance.new("Part")
	part.Name = "SniperTuck"
	part.Anchored = true
	part.CanCollide = false
	part.Color = Color3.fromRGB(28, 30, 34)
	part.Material = Enum.Material.Metal
	local delta = tip - origin
	local length = math.max(delta.Magnitude, 0.2)
	part.Size = Vector3.new(0.12, 0.16, length)
	part.CFrame = CFrame.lookAt(origin:Lerp(tip, 0.5), tip)
	return part
end

function GripRig.build(trick, parent)
	local layout = PropLayout.measure(trick, nil)
	local loaded = PropLoader.load(trick.id, creatorDeps())
	local model = loaded.model
	if model == nil then
		model = buildProcedural(trick.id)
	end
	model.Name = trick.id .. "_grip"
	prepare(model)
	local grip = layout.grip
	local gripCF = CFrame.new(grip[1], grip[2], grip[3])
	if loaded.source == "creator" then
		local rotation = fitCreator(model, loaded.fit)
		model:PivotTo(gripCF * rotation)
	else
		model:PivotTo(gripCF)
	end
	local root = Instance.new("Part")
	root.Name = "GripRoot"
	root.Size = Vector3.new(0.08, 0.08, 0.08)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CFrame = gripCF
	root.Parent = model
	local weld = Instance.new("WeldConstraint")
	weld.Name = "GripLock"
	weld.Part0 = root
	weld.Part1 = model:FindFirstChildWhichIsA("BasePart") or root
	weld.Parent = root
	model.Parent = parent
	local juggle = TrickMotion.jugglePoints(trick.id, 0.35)
	if juggle ~= nil then
		model:PivotTo(CFrame.new(juggle[1][1], juggle[1][2], juggle[1][3]))
		for index = 2, #juggle do
			local clone = model:Clone()
			clone.Name = trick.id .. "_ball" .. tostring(index)
			clone:PivotTo(CFrame.new(juggle[index][1], juggle[index][2], juggle[index][3]))
			clone.Parent = parent
		end
	end
	local bills = TrickMotion.billPoints(trick.id, 0.35)
	if bills ~= nil then
		for index, bill in bills do
			local note = Instance.new("Part")
			note.Name = "Bill" .. tostring(index)
			note.Size = Vector3.new(0.22, 0.01, 0.12)
			note.Color = Color3.fromRGB(70, 160, 80)
			note.Material = Enum.Material.SmoothPlastic
			note.Anchored = true
			note.CanCollide = false
			note.CFrame = CFrame.new(bill[1], bill[2], bill[3])
			note.Parent = parent
		end
	end
	local sniper = GripRig.sniperPart(layout)
	sniper.Parent = parent
	return {
		model = model,
		sniper = sniper,
		layout = layout,
		source = loaded.source,
		fit = loaded.fit,
	}
end

return GripRig
