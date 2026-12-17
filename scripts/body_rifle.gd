class_name BodyRifle
extends RefCounted

## FT27C: the third-person body holds a rifle in its own hands.
## In first person the rifle and the gloved arms hang off the eye camera, so the killcam's third-person
## camera used to show a body with empty hands. Here a second, world-lit copy of the same sniper is carried by the
## body's real hands: right hand on the grip, left hand under the forend, stock at the right shoulder.
## It is the same idea as BodyHold: bone rotations only, no IK, no stretching.
## Hold space is the one BodyHold uses: origin between the shoulders, +X the character's right, +Y up, -Z forward.

## Where each gloved hand sits on the first-person rifle, in the rifle's own space (measured from the
## first-person arms: origin in the middle of the fist, same axes as BodyHold.grip_frame).
const RIGHT_GRIP_BASIS := Basis(
	Vector3(-0.255052, -0.503701, -0.825369),
	Vector3(0.966927, -0.132865, -0.217712),
	Vector3(-0.000001, -0.8536, 0.52093))
const RIGHT_GRIP_ORIGIN := Vector3(0.017391, -0.010526, -0.000036)
const LEFT_GRIP_BASIS := Basis(
	Vector3(0.861791, 0.402566, -0.308636),
	Vector3(-0.500499, 0.773833, -0.38818),
	Vector3(0.082564, 0.489002, 0.868367))
const LEFT_GRIP_ORIGIN := Vector3(0.011008, 0.049349, -0.465033)

## The third-person copy is smaller than the first-person gun, and smaller still on a body with shorter arms,
## so both gloves can reach it. Scale = RIFLE_SCALE * the body's arm_scale.
const RIFLE_SCALE := 0.85
## 1.0 puts the left hand at the forend the first-person glove holds. Less brings it back toward the grip.
const LEFT_HAND_ALONG := 1.0
## Where the right hand holds the grip, in hold space for the Arcade Ace body. Scaled by arm_scale.
const RIGHT_FIST := Vector3(0.12, -0.10, -0.06)
## The rifle turns a little toward the middle of the chest and tips up, degrees.
const YAW_DEG := 28.0
const PITCH_DEG := 5.0
## FT27D: the kick on the shot. At full kick the muzzle tips up this many more degrees (turning around the right hand)
## and the right hand pulls back toward the body this far (metres, scaled by arm_scale).
const KICK_PITCH_DEG := 10.0
const KICK_BACK_M := 0.08


## Where both fists go, and where the rifle sits, for a body with this arm_scale.
## Returns {"fists": {"Left": Transform3D, "Right": Transform3D}, "rifle_in_right_fist": Transform3D, "scale": float}.
## The fists are in hold space and have no scale. The rifle's own scale is "scale".
## kick is 0 to 1 (FT27D): 0 is the plain hold, 1 is the top of the shot's kick. Both hands move with the rifle.
static func placement(arm_scale: float, kick: float = 0.0) -> Dictionary:
	var k := clampf(arm_scale, 0.3, 1.5)
	var w := clampf(kick, 0.0, 1.0)
	var s := RIFLE_SCALE * k
	var turn := Basis(Vector3.UP, deg_to_rad(YAW_DEG)) * Basis(Vector3.RIGHT, deg_to_rad(PITCH_DEG + KICK_PITCH_DEG * w))
	var right_rifle := Transform3D(RIGHT_GRIP_BASIS, RIGHT_GRIP_ORIGIN * s)
	var left_origin := RIGHT_GRIP_ORIGIN.lerp(LEFT_GRIP_ORIGIN, LEFT_HAND_ALONG)
	var left_rifle := Transform3D(LEFT_GRIP_BASIS, left_origin * s)
	var rifle := Transform3D(turn, Vector3.ZERO)
	var right_fist := Transform3D(rifle.basis * right_rifle.basis, RIGHT_FIST * k + Vector3(0.0, 0.0, KICK_BACK_M * k * w))
	rifle.origin = right_fist.origin - rifle.basis * right_rifle.origin
	var left_fist := Transform3D(rifle.basis * left_rifle.basis, rifle.origin + rifle.basis * left_rifle.origin)
	return {
		"fists": {"Left": left_fist, "Right": right_fist},
		"rifle_in_right_fist": right_fist.affine_inverse() * rifle,
		"scale": s,
	}


## True when the third-person body should carry the rifle on this recorded frame:
## not while the pistol or the knife is out, and not during a two-hand trick (that stows the rifle).
static func wanted(frame: Dictionary, kit_id: String) -> bool:
	if frame.is_empty():
		return false
	if bool(frame.get("pistol_on", false)) or bool(frame.get("gadget_on", false)):
		return false
	if kit_id != "" and TrickCatalog.is_prop(kit_id) and TrickCatalog.is_two_hand(kit_id):
		return false
	return true
