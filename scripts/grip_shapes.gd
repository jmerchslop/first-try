class_name GripShapes
extends RefCounted

## FT27E: hand shapes for the third-person body, so a hand looks like it holds what it holds.
## FT26C closed every hand into the same fist. Now each prop picks a shape per hand from GRIPS, and anything not
## in the table keeps that fist. Only the finger bones change: where the hand goes, and where the prop sits in it,
## stay exactly as FT26C and FT27C measured them (the fist's grip frame), so no prop moves.
## Each shape is degrees of curl for the three segments of each finger, from the body's imported (open) hand.

const FIST := "fist"
const PISTOL := "pistol"
const CUP := "cup"
const PINCH := "pinch"
const NAMES := [FIST, PISTOL, CUP, PINCH]
const FINGERS := ["Index", "Middle", "Ring", "Little", "Thumb"]
const THUMB_SEGMENTS := ["Metacarpal", "Proximal", "Distal"]
const SEGMENTS := ["Proximal", "Intermediate", "Distal"]

## [proximal, middle, tip] degrees per finger. The thumb's three are metacarpal, proximal, distal.
## fist is FT26C's fist exactly (the thumb was never moved).
const SHAPES := {
	FIST: {"Thumb": [0.0, 0.0, 0.0], "Index": [55.0, 70.0, 40.0], "Middle": [55.0, 70.0, 40.0], "Ring": [55.0, 70.0, 40.0], "Little": [55.0, 70.0, 40.0]},
	## Rifle grip: three fingers wrapped tight, the trigger finger hooked lightly on the trigger, the thumb over the top.
	PISTOL: {"Thumb": [10.0, 25.0, 20.0], "Index": [20.0, 40.0, 20.0], "Middle": [60.0, 75.0, 45.0], "Ring": [60.0, 75.0, 45.0], "Little": [60.0, 75.0, 45.0]},
	## Under a forend, a cup or a phone: fingers half closed, the hand open enough to carry it.
	CUP: {"Thumb": [10.0, 15.0, 10.0], "Index": [30.0, 35.0, 20.0], "Middle": [30.0, 40.0, 25.0], "Ring": [32.0, 42.0, 25.0], "Little": [35.0, 45.0, 25.0]},
	## A spoon, a marker, a blunt: thumb and index meet, the rest tuck in.
	PINCH: {"Thumb": [10.0, 25.0, 25.0], "Index": [50.0, 60.0, 35.0], "Middle": [55.0, 65.0, 40.0], "Ring": [65.0, 75.0, 45.0], "Little": [70.0, 75.0, 45.0]},
}

## Which shape each hand makes, per prop. "rifle" is the third-person sniper (FT27C). Anything missing is FIST.
const GRIPS := {
	"rifle": {"Right": PISTOL, "Left": CUP},
	"coffee_sip": {"Left": CUP},
	"fushigi": {"Left": CUP},
	"selfie": {"Left": CUP},
	"autograph": {"Left": PINCH},
	"cereal_eat": {"Left": CUP, "Right": PINCH},
	"handheld": {"Left": CUP, "Right": CUP},
	"blunt_roll": {"Left": PINCH, "Right": PINCH},
}


static func grip_for(id: String, side: String) -> String:
	var row: Dictionary = GRIPS.get(id, {})
	return str(row.get(side, FIST))


static func segments_of(finger: String) -> Array:
	return THUMB_SEGMENTS if finger == "Thumb" else SEGMENTS


static func bone_names(side: String) -> Array[String]:
	var out: Array[String] = []
	for f in FINGERS:
		for s in segments_of(f):
			out.append(side + f + s)
	return out


static func has_thumbs(sk: Skeleton3D) -> bool:
	if sk == null:
		return false
	for side in BodyHold.SIDES:
		for n in bone_names(side):
			if sk.find_bone(n) < 0:
				return false
	return true


## The finger and thumb rotations for one shape, measured from the pose the skeleton is in right now
## (call it with the imported base pose on). Returns {bone index: local rotation}. The skeleton is put back.
## Each finger turns about the knuckle line (index to little). The thumb turns about the hand's length, across the palm.
## The fingers turn the same way as FT26C's fist. The thumb goes last, and each of its bones is turned the way that
## brings the thumb tip closer to the curled index finger's tip (tested, not assumed).
static func shape_rotations(sk: Skeleton3D, base: Array[Quaternion], shape: String) -> Dictionary:
	var curls: Dictionary = SHAPES.get(shape, SHAPES[FIST])
	BodyPose.write_pose(sk, base)
	for side in BodyHold.SIDES:
		var hand := sk.get_bone_global_pose(sk.find_bone(side + "Hand")).origin
		var index_p := sk.get_bone_global_pose(sk.find_bone(side + "IndexProximal")).origin
		var little_p := sk.get_bone_global_pose(sk.find_bone(side + "LittleProximal")).origin
		var middle_tip := sk.get_bone_global_pose(sk.find_bone(side + "MiddleDistal")).origin
		var knuckles := (index_p - little_p).normalized()
		var along := (middle_tip - hand).normalized()
		for f in FINGERS:
			var segs := segments_of(f)
			var degs: Array = curls[f]
			var axis := along if f == "Thumb" else knuckles
			# The fingers are already curled when the thumb goes (it is last), so it closes toward the index tip.
			var goal := sk.get_bone_global_pose(sk.find_bone(side + "IndexDistal")).origin
			var tip_bone := sk.find_bone(side + f + str(segs[segs.size() - 1]))
			# Fingers curl the same way FT26C's fist does (the palm faces the body in the imported pose).
			var palm := Vector3(1.0, 0.0, 0.0) if side == "Left" else Vector3(-1.0, 0.0, 0.0)
			var sign := 1.0 if knuckles.cross(along).dot(palm) > 0.0 else -1.0
			for k in segs.size():
				var i := sk.find_bone(side + f + str(segs[k]))
				var parent := sk.get_bone_parent(i)
				var pg := sk.get_bone_global_pose(parent).basis.get_rotation_quaternion()
				var g := sk.get_bone_global_pose(i).basis.get_rotation_quaternion()
				# The thumb's joints sit at different angles, so each of its bones finds its own way to turn.
				if f == "Thumb":
					sign = _curl_sign(sk, i, tip_bone, axis, goal)
				var turn := Quaternion(axis, sign * deg_to_rad(float(degs[k])))
				sk.set_bone_pose_rotation(i, (pg.inverse() * (turn * g)).normalized())
	var out := {}
	for side in BodyHold.SIDES:
		for n in bone_names(side):
			var i := sk.find_bone(n)
			out[i] = sk.get_bone_pose_rotation(i)
	BodyPose.write_pose(sk, base)
	return out


## +1 or -1: the way of turning the first bone of a finger that brings its tip closer to goal.
static func _curl_sign(sk: Skeleton3D, first: int, tip: int, axis: Vector3, goal: Vector3) -> float:
	var keep := sk.get_bone_pose_rotation(first)
	var parent := sk.get_bone_parent(first)
	var pg := sk.get_bone_global_pose(parent).basis.get_rotation_quaternion()
	var g := sk.get_bone_global_pose(first).basis.get_rotation_quaternion()
	var best := 1.0
	var best_d := INF
	for s in [1.0, -1.0]:
		sk.set_bone_pose_rotation(first, (pg.inverse() * (Quaternion(axis, s * deg_to_rad(30.0)) * g)).normalized())
		var d := sk.get_bone_global_pose(tip).origin.distance_to(goal)
		if d < best_d:
			best_d = d
			best = s
	sk.set_bone_pose_rotation(first, keep)
	return best
