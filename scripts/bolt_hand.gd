class_name BoltHand
extends RefCounted

## FT27E: in first person, the trigger hand works the bolt after each shot.
## The right glove lets go of the grip right after the shot, takes the bolt knob, rides it up, back, forward and
## down with FT27D's bolt cycle (SniperRecoil), and is back on the grip before the next shot is allowed (0.70 s).
## The first-person gloves already wrap the rifle in their imported pose, and that curled hand reads as a hand around
## the round knob, so only the arm moves here: the forearm and hand go together (ArmHold.place_hand), no finger bones.
## Everything below is in the rifle's own space (the Rifle node: -Z toward the muzzle, +X the right side, +Y up).

## The middle of the knob ball, in the Rifle_Bolt node's own space (measured from sniper_viewmodel.glb).
const KNOB_IN_BOLT := Vector3(0.0725, -0.0365, -0.0103)
## Where the knob ball sits inside the curled glove, in the fist frame (ArmHold.grip_frame: +X out from the palm,
## -Y toward the curled finger tips, -Z toward the index finger): in the hollow between the palm and the fingers.
const KNOB_IN_FIST := Vector3(0.02, -0.02, 0.0)
## Seconds after the shot. The hand leaves the grip and is on the knob by REACH.y (the lift starts at 0.06).
## It lets go as the handle is slapped down and is back on the grip at exactly TOTAL_S (0.70).
const REACH := Vector2(0.0, 0.07)
const LET_GO := Vector2(0.63, 0.70)
## On the knob the hand is turned a little around the barrel line, away from my eye, so the forearm (which moves
## with the hand as one piece) dips out of the way instead of swinging up into the view.
const HAND_OVER_DEG := -30.0
## The wrist turns with the handle by this share of the bolt's lift (65 degrees * 0.3 = about 20 degrees at the top).
const WRIST_TURN_SHARE := 0.3


## 0 = hand on the grip, 1 = hand on the knob.
static func weight(t: float) -> float:
	if t < 0.0 or t >= SniperRecoil.TOTAL_S:
		return 0.0
	return clampf(smoothstep(REACH.x, REACH.y, t) - smoothstep(LET_GO.x, LET_GO.y, t), 0.0, 1.0)


## The bolt node's transform in rifle space at time t, given its shut transform. Same moves as the controller's _pose_bolt.
static func bolt_at(bolt_rest: Transform3D, t: float) -> Transform3D:
	var lift := deg_to_rad(SniperRecoil.bolt_lift_deg(t)) if t >= 0.0 else 0.0
	var slide := SniperRecoil.bolt_slide_m(t) if t >= 0.0 else 0.0
	return Transform3D(bolt_rest.basis * Basis(Vector3(0.0, 0.0, 1.0), lift), bolt_rest.origin + Vector3(0.0, 0.0, slide))


## The middle of the knob ball in rifle space.
static func knob_point(bolt_now: Transform3D) -> Vector3:
	return bolt_now * KNOB_IN_BOLT


## Where the fist goes when it holds the knob: it rides the bolt, and the wrist turns with part of the lift.
## grip_fist is the fist on the pistol grip (rifle space).
static func knob_fist(grip_fist: Transform3D, bolt_rest: Transform3D, t: float) -> Transform3D:
	var bolt_now := bolt_at(bolt_rest, t)
	var lift := deg_to_rad(SniperRecoil.bolt_lift_deg(t)) if t >= 0.0 else 0.0
	var axis := (bolt_rest.basis * Vector3(0.0, 0.0, 1.0)).normalized()
	var basis := Basis(axis, deg_to_rad(HAND_OVER_DEG) + lift * WRIST_TURN_SHARE) * grip_fist.basis
	return Transform3D(basis, bolt_now * KNOB_IN_BOLT - basis * KNOB_IN_FIST)


## The fist this moment: the grip, the knob, or on the way between them.
static func fist_at(grip_fist: Transform3D, bolt_rest: Transform3D, t: float) -> Transform3D:
	var w := weight(t)
	if w <= 0.0:
		return grip_fist
	var knob := knob_fist(grip_fist, bolt_rest, t)
	if w >= 1.0:
		return knob
	var spin := grip_fist.basis.get_rotation_quaternion().slerp(knob.basis.get_rotation_quaternion(), w)
	return Transform3D(Basis(spin), grip_fist.origin.lerp(knob.origin, w))
