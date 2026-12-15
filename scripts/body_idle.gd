class_name BodyIdle
extends RefCounted

## FT26B: small procedural "alive" motion on top of the FT26A body poses: breathing in the chest and
## spine, a slow weight shift in the hips, and a little head drift. All turns are tiny and in degrees.
## Turns are around skeleton-space axes (+X right, +Y up, -Z forward), so both bodies move the same way
## even though their rest poses differ. Nothing here touches game rules, hitboxes or the first-person view.

# Breathing: one breath every 4 seconds.
const BREATH_HZ := 0.25
const CHEST_BREATH_DEG := 2.2      # chest tips back a little on the in-breath
const SPINE_BREATH_DEG := 1.1

# Weight shift: the hips roll and turn a touch, the spine leans the other way to keep the head steady.
const SWAY_HZ := 0.30
const HIPS_ROLL_DEG := 3.0
const HIPS_YAW_DEG := 1.8
const SPINE_COUNTER_ROLL_DEG := 1.8
const CHEST_COUNTER_SHARE := 0.5   # the chest gives back half of what the spine gives back

# Head drift: two slow waves with different speeds so it never repeats in a neat loop.
const HEAD_YAW_HZ := 0.17
const HEAD_PITCH_HZ := 0.23
const HEAD_YAW_DEG := 3.5
const HEAD_PITCH_DEG := 2.0
const NECK_SHARE := 0.4            # the neck takes 40% of the head drift, the head the rest

## Seconds (real time) for the idle motion to fade in and out. It only starts fading in once the
## pose blend has finished, so the pose settles first. It fades out quickly, so a flip tuck is clean.
const FADE_IN_SEC := 0.35
const FADE_OUT_SEC := 0.15

## How much idle motion each pose gets. The flip tuck gets none, so a tucked flip stays clean.
const POSE_WEIGHT := {
	"rest": 0.0,
	"air_idle": 1.0,
	"hold_prop": 0.6,
	"flip_tuck": 0.0,
}

## Where in its cycle each body starts (0..1), so two characters never move in sync.
const BODY_PHASE := {
	"player_body": 0.0,
	"ace_partner_body": 0.37,
}

## Bones in parent-first order. Each bone's turn is applied on top of its already-turned parent.
const BONES := ["Hips", "Spine", "Chest", "Neck", "Head"]


static func phase_for(body_key: String) -> float:
	if BODY_PHASE.has(body_key):
		return float(BODY_PHASE[body_key])
	# Unknown body: a steady phase from its name, so it still differs from the others.
	return float(absi(hash(body_key)) % 100) / 100.0


static func weight_for_pose(pose_name: String) -> float:
	return float(POSE_WEIGHT.get(pose_name, 0.0))


static func _wave(hz: float, t: float, phase: float, shift: float = 0.0) -> float:
	return sin(TAU * (hz * t + phase + shift))


## The turn of each idle bone at time t (seconds) for a body phase, at full strength.
## Returns {bone name: Quaternion in skeleton space}.
static func offsets(t: float, phase: float) -> Dictionary:
	var breath := _wave(BREATH_HZ, t, phase)
	# The weight shift mixes a slow wave with a faster, smaller one so it feels less mechanical.
	var sway := 0.85 * _wave(SWAY_HZ, t, phase, 0.25) + 0.15 * _wave(SWAY_HZ * 2.3, t, phase, 0.1)
	var head_yaw := HEAD_YAW_DEG * _wave(HEAD_YAW_HZ, t, phase, 0.5)
	var head_pitch := HEAD_PITCH_DEG * _wave(HEAD_PITCH_HZ, t, phase, 0.1)
	var counter := SPINE_COUNTER_ROLL_DEG * sway
	return {
		"Hips": _turn(0.0, HIPS_YAW_DEG * sway, HIPS_ROLL_DEG * sway),
		"Spine": _turn(SPINE_BREATH_DEG * breath, 0.0, -counter),
		"Chest": _turn(CHEST_BREATH_DEG * breath, -HIPS_YAW_DEG * sway * CHEST_COUNTER_SHARE, -counter * CHEST_COUNTER_SHARE),
		"Neck": _turn(head_pitch * NECK_SHARE, head_yaw * NECK_SHARE, 0.0),
		"Head": _turn(head_pitch * (1.0 - NECK_SHARE), head_yaw * (1.0 - NECK_SHARE), 0.0),
	}


## Pitch (around X), yaw (around Y) and roll (around Z), in degrees, as one turn.
static func _turn(pitch_deg: float, yaw_deg: float, roll_deg: float) -> Quaternion:
	var qx := Quaternion(Vector3.RIGHT, deg_to_rad(pitch_deg))
	var qy := Quaternion(Vector3.UP, deg_to_rad(yaw_deg))
	var qz := Quaternion(Vector3.BACK, deg_to_rad(roll_deg))
	return qy * qx * qz


## Adds the idle turns on top of whatever pose the skeleton has now. weight 0..1 scales every turn.
## Returns {bone index: rotation before the idle turn}, so the caller can take the turn off again.
static func apply(sk: Skeleton3D, offs: Dictionary, weight: float) -> Dictionary:
	var undo := {}
	if sk == null or weight <= 0.0:
		return undo
	for bone in BONES:
		var i := sk.find_bone(bone)
		if i < 0 or not offs.has(bone):
			continue
		var pose := sk.get_bone_pose_rotation(i)
		var turn := Quaternion.IDENTITY.slerp(offs[bone], clampf(weight, 0.0, 1.0))
		var parent := sk.get_bone_parent(i)
		var pg := Quaternion.IDENTITY
		if parent >= 0:
			pg = sk.get_bone_global_pose(parent).basis.get_rotation_quaternion()
		undo[i] = pose
		sk.set_bone_pose_rotation(i, (pg.inverse() * turn * pg * pose).normalized())
	return undo
