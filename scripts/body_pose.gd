class_name BodyPose
extends RefCounted

## FT26A: body poses for the third-person killcam, so the body is not a stiff A-pose.
## Poses are "aim" steps: point a bone (toward its child bone) in a direction in skeleton space.
## Skeleton space: +X is the character's right, +Y is up, -Z is forward (the way the character faces).
## Aiming by direction works on both bodies even though their rest poses differ a little.
## If a body ever ships with animation clips named like the poses (for example from Polycount),
## those clips are used instead of these poses.

const REST := "rest"
const AIR_IDLE := "air_idle"
const FLIP_TUCK := "flip_tuck"
const HOLD_PROP := "hold_prop"
const POSES := [AIR_IDLE, FLIP_TUCK, HOLD_PROP]

## Seconds to blend from one pose to another.
const BLEND_SEC := 0.15
## Clip files tried, in order, for a pose. {body} is "player_body" or "ace_partner_body".
const CLIP_PATHS := [
	"res://assets/models/characters/anims/{body}_anims.glb",
	"res://assets/models/characters/anims/body_anims.glb",
]

const POSE_STEPS := {
	AIR_IDLE: [
		["LeftUpperArm", "LeftLowerArm", -0.22, -0.95, -0.22],
		["RightUpperArm", "RightLowerArm", 0.22, -0.95, -0.22],
		["LeftLowerArm", "LeftHand", -0.10, -0.55, -0.83],
		["RightLowerArm", "RightHand", 0.10, -0.55, -0.83],
		["LeftUpperLeg", "LeftLowerLeg", -0.08, -0.80, -0.59],
		["LeftLowerLeg", "LeftFoot", -0.05, -0.62, 0.78],
		["RightUpperLeg", "RightLowerLeg", 0.08, -0.97, -0.22],
		["RightLowerLeg", "RightFoot", 0.05, -0.93, 0.36],
		["LeftFoot", "LeftToes", -0.05, -0.75, -0.66],
		["RightFoot", "RightToes", 0.05, -0.70, -0.71],
		["Spine", "Chest", 0.0, 0.97, -0.24],
	],
	FLIP_TUCK: [
		["LeftUpperArm", "LeftLowerArm", -0.30, -0.55, -0.78],
		["RightUpperArm", "RightLowerArm", 0.30, -0.55, -0.78],
		["LeftLowerArm", "LeftHand", 0.35, -0.35, -0.87],
		["RightLowerArm", "RightHand", -0.35, -0.35, -0.87],
		["LeftUpperLeg", "LeftLowerLeg", -0.12, -0.25, -0.96],
		["LeftLowerLeg", "LeftFoot", -0.08, -0.95, 0.30],
		["RightUpperLeg", "RightLowerLeg", 0.12, -0.25, -0.96],
		["RightLowerLeg", "RightFoot", 0.08, -0.95, 0.30],
		["Spine", "Chest", 0.0, 0.90, -0.44],
	],
	HOLD_PROP: [
		["LeftUpperArm", "LeftLowerArm", -0.25, -0.70, -0.67],
		["RightUpperArm", "RightLowerArm", 0.25, -0.70, -0.67],
		["LeftLowerArm", "LeftHand", 0.30, 0.10, -0.95],
		["RightLowerArm", "RightHand", -0.30, 0.10, -0.95],
		["LeftUpperLeg", "LeftLowerLeg", -0.08, -0.85, -0.52],
		["LeftLowerLeg", "LeftFoot", -0.05, -0.70, 0.71],
		["RightUpperLeg", "RightLowerLeg", 0.08, -0.97, -0.22],
		["RightLowerLeg", "RightFoot", 0.05, -0.93, 0.36],
	],
}


## Which pose fits a replayed frame: a flip tucks, a prop trick holds, otherwise relaxed in the air.
static func pose_for_frame(frame: Dictionary) -> String:
	if str(frame.get("flip_id", "")) != "":
		return FLIP_TUCK
	# Prop tricks keep the relaxed air pose for now. The replayed props and trick arms are placed
	# for the first-person camera, so a hold pose on the body would not meet them (hands in front of
	# the chest while the paddles float at the shoulders). HOLD_PROP stays defined for a later step.
	return AIR_IDLE


## Points one bone so the line from it to its child bone follows dir (skeleton space).
## In these imported bodies the local bone transform is parent_global * pose_rotation,
## so the new pose rotation is parent_global^-1 * wanted_global.
static func aim_bone(sk: Skeleton3D, bone: String, child: String, dir: Vector3) -> void:
	var b := sk.find_bone(bone)
	var c := sk.find_bone(child)
	if b < 0 or c < 0 or dir.length() < 0.0001:
		return
	var gb := sk.get_bone_global_pose(b)
	var cur := sk.get_bone_global_pose(c).origin - gb.origin
	if cur.length() < 0.00001:
		return
	var q := Quaternion(cur.normalized(), dir.normalized())
	var parent := sk.get_bone_parent(b)
	var pg := Quaternion.IDENTITY
	if parent >= 0:
		pg = sk.get_bone_global_pose(parent).basis.get_rotation_quaternion()
	var want := q * gb.basis.get_rotation_quaternion()
	sk.set_bone_pose_rotation(b, (pg.inverse() * want).normalized())


static func read_pose(sk: Skeleton3D) -> Array[Quaternion]:
	var out: Array[Quaternion] = []
	for i in sk.get_bone_count():
		out.append(sk.get_bone_pose_rotation(i))
	return out


static func write_pose(sk: Skeleton3D, pose: Array[Quaternion]) -> void:
	for i in mini(sk.get_bone_count(), pose.size()):
		sk.set_bone_pose_rotation(i, pose[i])


## Builds the bone rotations for one pose, starting from the base (imported) pose.
static func build_pose(sk: Skeleton3D, base: Array[Quaternion], pose_name: String) -> Array[Quaternion]:
	write_pose(sk, base)
	if POSE_STEPS.has(pose_name):
		for step in POSE_STEPS[pose_name]:
			aim_bone(sk, step[0], step[1], Vector3(step[2], step[3], step[4]))
	var out := read_pose(sk)
	write_pose(sk, base)
	return out


static func blend(a: Array[Quaternion], b: Array[Quaternion], t: float) -> Array[Quaternion]:
	var out: Array[Quaternion] = []
	for i in mini(a.size(), b.size()):
		out.append(a[i].slerp(b[i], clampf(t, 0.0, 1.0)))
	return out


## Loads optional pose clips for a body. Returns {pose_name: Animation}. Empty when there are no clips,
## or when a file is missing or broken, so the game falls back to the poses above.
static func load_clips(body_key: String) -> Dictionary:
	var out := {}
	for pattern in CLIP_PATHS:
		var path: String = str(pattern).replace("{body}", body_key)
		if not ResourceLoader.exists(path):
			continue
		var packed := load(path) as PackedScene
		if packed == null:
			continue
		var inst := packed.instantiate()
		var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap != null:
			for pose_name in POSES:
				var found := find_clip_name(ap, pose_name)
				if found != "":
					out[pose_name] = ap.get_animation(found)
		inst.free()
		if not out.is_empty():
			return out
	return out


## A clip matches a pose when its name is the pose name, or ends with it (for example "Armature|air_idle").
static func find_clip_name(ap: AnimationPlayer, pose_name: String) -> String:
	for n in ap.get_animation_list():
		var s := str(n)
		if s == pose_name or s.ends_with("|" + pose_name) or s.ends_with("/" + pose_name):
			return s
	return ""
