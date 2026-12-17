class_name BodyHold
extends RefCounted

## FT26C: puts the held prop in the third-person body's real hands.
## In first person the props and the trick arms are placed for the eye camera, so from the
## killcam's third-person camera they hung in the air near the face. Here the body's own arm bones
## reach the same hold the first-person hands made, the fingers close into a fist, and the prop
## follows the real hand. Everything is bone rotations only, so no bone ever stretches.
## Hold space: the point between the two shoulders is the origin, +X is the character's right,
## +Y up, -Z forward. It is the same axes as the camera space the first-person holds are written in.

const SIDES := ["Left", "Right"]
const FINGERS := ["Index", "Middle", "Ring", "Little"]
const SEGMENTS := ["Proximal", "Intermediate", "Distal"]
const CURL_DEG := {"Proximal": 55.0, "Intermediate": 70.0, "Distal": 40.0}
const ARM_PARTS := ["UpperArm", "LowerArm", "Hand"]
## Seconds to blend the arms in and out of the hold.
const BLEND_SEC := 0.15
## The arm length (upper arm plus forearm) of the Arcade Ace body. Hold numbers are written for it
## and scaled by arm length for any other body, so a shorter-armed body is never asked to overstretch.
const REFERENCE_REACH := 0.5217
## The elbow points down and out, a little back. The X sign flips for the left arm.
const ELBOW_POLE := Vector3(0.55, -0.8, 0.35)
const REACH_MARGIN := 0.004

## Where my mouth is, in hold space (not scaled, the head does not shrink with the arms).
const MOUTH := Vector3(0.0, 0.09, -0.12)

## Per trick: a first-person camera-space point and where it lands in hold space, plus a scale per axis.
## hold = ref_body + (cam - ref_cam) * scale, then everything is scaled by the body's reach.
const MAPS := {
	"defib_charge": {"ref_cam": Vector3(0.0, -0.14, -0.70), "ref_body": Vector3(0.0, -0.14, -0.30), "scale": Vector3(0.8, 0.5, 0.55)},
	"coffee_sip": {"ref_cam": Vector3(-0.10, -0.10, -0.50), "ref_body": Vector3(-0.16, -0.10, -0.28), "scale": Vector3(0.8, 0.5, 0.55)},
	"fushigi": {"ref_cam": Vector3(-0.07, -0.07, -0.46), "ref_body": Vector3(-0.16, -0.10, -0.26), "scale": Vector3(0.8, 0.5, 0.55)},
	"yoyo": {"ref_cam": Vector3(-0.12, 0.03, -0.56), "ref_body": Vector3(-0.16, -0.06, -0.28), "scale": Vector3(0.8, 0.5, 0.55)},
	"selfie": {"ref_cam": Vector3(-0.15, -0.05, -0.40), "ref_body": Vector3(-0.16, -0.06, -0.26), "scale": Vector3(0.8, 0.5, 0.55)},
	"autograph": {"ref_cam": Vector3(-0.10, -0.05, -0.52), "ref_body": Vector3(-0.14, -0.08, -0.28), "scale": Vector3(0.8, 0.5, 0.55)},
	"cereal_eat": {"ref_cam": Vector3(-0.10, -0.25, -0.44), "ref_body": Vector3(-0.10, -0.20, -0.28), "scale": Vector3(0.8, 0.6, 0.6)},
	"handheld": {"ref_cam": Vector3(0.0, -0.15, -0.40), "ref_body": Vector3(0.0, -0.14, -0.28), "scale": Vector3(0.8, 0.6, 0.6)},
	"blunt_roll": {"ref_cam": Vector3(0.10, -0.15, -0.48), "ref_body": Vector3(0.12, -0.12, -0.28), "scale": Vector3(0.8, 0.6, 0.6)},
}
const SPOON_HEAD_BACK := 0.125
const BLUNT_MOUTH_BACK := 0.075
const COFFEE_MOUTH_FIST := Vector3(-0.045, -0.07, -0.12)


static func has_map(id: String) -> bool:
	return MAPS.has(id)


static func finger_bone_names(side: String) -> Array[String]:
	var out: Array[String] = []
	for f in FINGERS:
		for s in SEGMENTS:
			out.append(side + f + s)
	return out


## Everything a hold may move on one side: the arm and the four fingers.
static func hold_bone_names(side: String) -> Array[String]:
	var out: Array[String] = []
	for p in ARM_PARTS:
		out.append(side + p)
	out.append_array(finger_bone_names(side))
	return out


static func has_hands(sk: Skeleton3D) -> bool:
	if sk == null or not ArmHold.has_arm(sk, "Left") or not ArmHold.has_arm(sk, "Right"):
		return false
	for side in SIDES:
		for n in finger_bone_names(side):
			if sk.find_bone(n) < 0:
				return false
	return true


## Arm length (upper arm + forearm) from the rest pose.
static func arm_reach(sk: Skeleton3D, side: String) -> float:
	var up := sk.get_bone_global_rest(sk.find_bone(side + "UpperArm")).origin
	var lo := sk.get_bone_global_rest(sk.find_bone(side + "LowerArm")).origin
	var ha := sk.get_bone_global_rest(sk.find_bone(side + "Hand")).origin
	return up.distance_to(lo) + lo.distance_to(ha)


## The finger bone rotations that close the hand, measured from the pose the skeleton is in right now
## (call it with the imported base pose on). Returns {bone index: local rotation}. The skeleton is put back.
static func fist_rotations(sk: Skeleton3D, base: Array[Quaternion]) -> Dictionary:
	BodyPose.write_pose(sk, base)
	for side in SIDES:
		var hand := sk.get_bone_global_pose(sk.find_bone(side + "Hand")).origin
		var index_p := sk.get_bone_global_pose(sk.find_bone(side + "IndexProximal")).origin
		var little_p := sk.get_bone_global_pose(sk.find_bone(side + "LittleProximal")).origin
		var tip := sk.get_bone_global_pose(sk.find_bone(side + "MiddleDistal")).origin
		var axis := (index_p - little_p).normalized()
		var along := (tip - hand).normalized()
		# The palm faces the body in the imported pose, so the fingers curl toward the middle of the body.
		var palm := Vector3(1.0, 0.0, 0.0) if side == "Left" else Vector3(-1.0, 0.0, 0.0)
		var sign := 1.0 if axis.cross(along).dot(palm) > 0.0 else -1.0
		for f in FINGERS:
			for s in SEGMENTS:
				var i := sk.find_bone(side + f + s)
				var parent := sk.get_bone_parent(i)
				var pg := sk.get_bone_global_pose(parent).basis.get_rotation_quaternion()
				var g := sk.get_bone_global_pose(i).basis.get_rotation_quaternion()
				var turn := Quaternion(axis, sign * deg_to_rad(float(CURL_DEG[s])))
				sk.set_bone_pose_rotation(i, (pg.inverse() * (turn * g)).normalized())
	var out := {}
	for side in SIDES:
		for n in finger_bone_names(side):
			var i := sk.find_bone(n)
			out[i] = sk.get_bone_pose_rotation(i)
	BodyPose.write_pose(sk, base)
	return out


## The fist frame in the hand bone's own space, with the fingers closed. Same idea as ArmHold.grip_frame:
## origin in the middle of the fist, -Z from the little finger toward the index finger, +X out through the palm.
static func grip_frame(sk: Skeleton3D, side: String) -> Transform3D:
	var hand := sk.get_bone_global_pose(sk.find_bone(side + "Hand"))
	var index_p := sk.get_bone_global_pose(sk.find_bone(side + "IndexProximal")).origin
	var little_p := sk.get_bone_global_pose(sk.find_bone(side + "LittleProximal")).origin
	var tip := sk.get_bone_global_pose(sk.find_bone(side + "MiddleDistal")).origin
	var center := (hand.origin + index_p + little_p + tip) * 0.25
	var axis := (index_p - little_p).normalized()
	var out := center - hand.origin
	out = (out - axis * out.dot(axis)).normalized()
	var z := -axis
	var y := z.cross(out).normalized()
	return hand.affine_inverse() * Transform3D(Basis(out, y, z), center)


## Turns the arm so the hand bone lands on hand_target (skeleton space), as far as the arm can reach.
## Two-bone reach: the elbow is found from the two bone lengths, so neither bone ever changes length.
## Bone order matters: upper arm, then forearm, then hand, each read after its parent moved.
static func reach(sk: Skeleton3D, side: String, hand_target: Transform3D) -> void:
	var i_up := sk.find_bone(side + "UpperArm")
	var i_lo := sk.find_bone(side + "LowerArm")
	var i_ha := sk.find_bone(side + "Hand")
	var shoulder := sk.get_bone_global_pose(i_up).origin
	var l1 := sk.get_bone_global_rest(i_up).origin.distance_to(sk.get_bone_global_rest(i_lo).origin)
	var l2 := sk.get_bone_global_rest(i_lo).origin.distance_to(sk.get_bone_global_rest(i_ha).origin)
	var to_wrist := hand_target.origin - shoulder
	var dist := clampf(to_wrist.length(), absf(l1 - l2) + 0.01, l1 + l2 - REACH_MARGIN)
	var dir := to_wrist.normalized() if to_wrist.length() > 0.0001 else Vector3(0.0, 0.0, -1.0)
	var wrist := shoulder + dir * dist
	var pole := ELBOW_POLE
	if side == "Left":
		pole.x = -pole.x
	var perp := pole - dir * pole.dot(dir)
	if perp.length() < 0.0001:
		perp = Vector3.DOWN
	perp = perp.normalized()
	var a := (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
	var h := sqrt(maxf(l1 * l1 - a * a, 0.0))
	var elbow := shoulder + dir * a + perp * h
	BodyPose.aim_bone(sk, side + "UpperArm", side + "LowerArm", elbow - shoulder)
	var elbow_now := sk.get_bone_global_pose(i_lo).origin
	BodyPose.aim_bone(sk, side + "LowerArm", side + "Hand", wrist - elbow_now)
	var pg := sk.get_bone_global_pose(i_lo).basis.get_rotation_quaternion()
	var want := hand_target.basis.orthonormalized().get_rotation_quaternion()
	sk.set_bone_pose_rotation(i_ha, (pg.inverse() * want).normalized())


## Maps a first-person fist (camera space) to hold space for this trick and moment.
## t is the trick's progress 0..1. side is "Left" or "Right". k scales the chest-level holds to the body's arm length.
static func map_fist(id: String, side: String, fist_cam: Transform3D, t: float, k: float = 1.0) -> Transform3D:
	var m: Dictionary = MAPS.get(id, {})
	var pos := fist_cam.origin
	if not m.is_empty():
		var s: Vector3 = m["scale"]
		var d := fist_cam.origin - (m["ref_cam"] as Vector3)
		pos = (m["ref_body"] as Vector3) + Vector3(d.x * s.x, d.y * s.y, d.z * s.z)
	var dir := fist_cam.basis * Vector3(0.0, 0.0, -1.0)
	var mouth := 0.0
	var mouth_pos := pos
	match id:
		HeldTricks.BLUNT_ROLL:
			if side == "Right":
				mouth = HeldTricks.blunt_hit(t)
				mouth_pos = MOUTH + Vector3(0.0, -0.025, 0.0) + dir * BLUNT_MOUTH_BACK
		HeldTricks.CEREAL_EAT:
			if side == "Right":
				mouth = HeldTricks.spoon_up(t)
				mouth_pos = MOUTH - dir * SPOON_HEAD_BACK
		TrickCatalog.COFFEE_SIP:
			mouth = coffee_mouth(t)
			mouth_pos = MOUTH + COFFEE_MOUTH_FIST
	return Transform3D(fist_cam.basis, (pos * k).lerp(mouth_pos, mouth))


## How far the cup has come up toward my mouth, from the same timings the first-person sip uses.
static func coffee_mouth(t: float) -> float:
	var rise := smoothstep(PlayerController.COFFEE_REACH_END, PlayerController.COFFEE_RISE_END, t)
	var fall := 1.0 - smoothstep(PlayerController.COFFEE_LOWER_START, PlayerController.COFFEE_RETURN_START, t)
	return rise * fall
