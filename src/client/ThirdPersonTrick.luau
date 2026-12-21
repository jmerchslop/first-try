--!nonstrict
-- Block R15 posed by 2-bone IK. Elbows bend on +X, props sit off the torso.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local PropLayout = require(Shared:WaitForChild("PropLayout"))
local TrickMotion = require(Shared:WaitForChild("TrickMotion"))
local GripRig = require(script.Parent.GripRig)

local ThirdPersonTrick = {}

local LIMB_COLOR = Color3.fromRGB(214, 176, 148)
local CLOTH = Color3.fromRGB(36, 92, 168)

local function vec(v)
	return Vector3.new(v[1], v[2], v[3])
end

local function bone(name, parent)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.Color = LIMB_COLOR
	part.Material = Enum.Material.SmoothPlastic
	part.Size = Vector3.new(0.22, 0.22, 0.4)
	part.Parent = parent
	return part
end

local function motor(name, part0, part1)
	local joint = Instance.new("Motor6D")
	joint.Name = name
	joint.Part0 = part0
	joint.Part1 = part1
	joint.Parent = part1
	return joint
end

function ThirdPersonTrick.mount(parent)
	local model = Instance.new("Model")
	model.Name = "TrickRig"
	local root = bone("HumanoidRootPart", model)
	root.Size = Vector3.new(0.4, 0.4, 0.4)
	root.Transparency = 1
	root.CFrame = CFrame.new(0, 1.12, 0)
	local torso = bone("UpperTorso", model)
	torso.Color = CLOTH
	torso.Size = Vector3.new(0.7, 0.8, 0.4)
	local head = bone("Head", model)
	head.Size = Vector3.new(0.42, 0.42, 0.42)
	head.Shape = Enum.PartType.Ball
	local rightUpper = bone("RightUpperArm", model)
	local rightLower = bone("RightLowerArm", model)
	local rightHand = bone("RightHand", model)
	local leftUpper = bone("LeftUpperArm", model)
	local leftLower = bone("LeftLowerArm", model)
	local leftHand = bone("LeftHand", model)
	motor("Root", root, torso)
	motor("Neck", torso, head)
	motor("RightShoulder", torso, rightUpper)
	motor("RightElbow", rightUpper, rightLower)
	motor("RightWrist", rightLower, rightHand)
	motor("LeftShoulder", torso, leftUpper)
	motor("LeftElbow", leftUpper, leftLower)
	motor("LeftWrist", leftLower, leftHand)
	model.PrimaryPart = root
	model.Parent = parent
	return {
		model = model,
		torso = torso,
		head = head,
		rightUpper = rightUpper,
		rightLower = rightLower,
		rightHand = rightHand,
		leftUpper = leftUpper,
		leftLower = leftLower,
		leftHand = leftHand,
	}
end

local function placeBone(part, fromPos, toPos, thickness)
	local a = vec(fromPos)
	local b = vec(toPos)
	local delta = b - a
	local length = math.max(delta.Magnitude, 0.05)
	part.Size = Vector3.new(thickness, thickness, length)
	part.CFrame = CFrame.lookAt(a:Lerp(b, 0.5), b)
end

local function syncMotor(part)
	local joint = part:FindFirstChildWhichIsA("Motor6D")
	if joint == nil or joint.Part0 == nil then
		return
	end
	joint.C0 = joint.Part0.CFrame:ToObjectSpace(part.CFrame)
	joint.C1 = CFrame.new()
end

function ThirdPersonTrick.pose(rig, trick, alpha, propFolder)
	local pose = TrickMotion.pose(trick, alpha or 0.35)
	local layout = pose.layout
	local yaw = CFrame.Angles(0, pose.yaw, 0)
	rig.torso.Size = Vector3.new(0.7, 0.85, 0.42)
	rig.torso.CFrame = yaw * CFrame.new(vec(PropLayout.TORSO))
	rig.head.CFrame = yaw * CFrame.new(vec(PropLayout.HEAD))
	placeBone(rig.rightUpper, PropLayout.RIGHT_SHOULDER, pose.right.elbow, 0.2)
	placeBone(rig.rightLower, pose.right.elbow, pose.right.hand, 0.18)
	placeBone(rig.rightHand, pose.right.hand, { pose.right.hand[1] + 0.12, pose.right.hand[2], pose.right.hand[3] }, 0.16)
	placeBone(rig.leftUpper, PropLayout.LEFT_SHOULDER, pose.left.elbow, 0.2)
	placeBone(rig.leftLower, pose.left.elbow, pose.left.hand, 0.18)
	placeBone(rig.leftHand, pose.left.hand, { pose.left.hand[1] + 0.12, pose.left.hand[2], pose.left.hand[3] }, 0.16)
	for _, part in { rig.rightUpper, rig.rightLower, rig.rightHand, rig.leftUpper, rig.leftLower, rig.leftHand } do
		part.CFrame = yaw * part.CFrame
		syncMotor(part)
	end
	syncMotor(rig.torso)
	syncMotor(rig.head)
	if propFolder ~= nil then
		propFolder:ClearAllChildren()
		local built = GripRig.build(trick, propFolder)
		built.model:PivotTo(yaw * built.model:GetPivot())
		built.sniper.CFrame = yaw * built.sniper.CFrame
	end
	local camera = vec(layout.camera)
	local look = vec(layout.lookAt)
	return pose, CFrame.lookAt(yaw * camera, yaw * look)
end

return ThirdPersonTrick
