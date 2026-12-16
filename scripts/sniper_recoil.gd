class_name SniperRecoil
extends RefCounted

## FT27D: the sniper's recoil, as pure functions of the seconds since the shot (t).
## One shot kicks the camera and the gun up and back, settles, then the bolt is worked (lift, back, forward, down).
## Everything is back at exactly zero by TOTAL_S, which is the rifle's fire interval, so the next shot always
## starts from a still gun. Nothing here moves the shot itself: the shot is aimed before the kick starts.

## Camera: the view jumps up this far in RISE_S, then eases back to zero by SETTLE_S. Scoped in, the kick is smaller.
const CAMERA_KICK_DEG := 2.5
const ADS_KICK_SCALE := 0.4
const RISE_S := 0.04
const SETTLE_S := 0.25
## Gun in the hands (first person): back toward me, up, and the muzzle tips up. Same rise and settle as the camera.
const VIEW_BACK_M := 0.07
const VIEW_UP_M := 0.012
const VIEW_PITCH_DEG := 4.0
## Bolt cycle, in seconds after the shot. It lines up with sniper_bolt_01.ogg, which starts at BOLT_START_S:
## the file's lift click is at about +0.01, the pull-back at +0.23 to +0.27, the push-forward at +0.41, the lock-down at +0.58 to +0.63.
const BOLT_START_S := 0.06
const BOLT_LIFT := Vector2(0.06, 0.13)
const BOLT_BACK := Vector2(0.20, 0.32)
const BOLT_FORWARD := Vector2(0.40, 0.48)
const BOLT_DOWN := Vector2(0.58, 0.69)
const TOTAL_S := 0.70
## What the bolt does at full travel, and how much the whole gun sags while I work it.
const BOLT_LIFT_DEG := 65.0
const BOLT_SLIDE_M := 0.075
const BOLT_RIFLE_DIP_M := 0.012
const BOLT_RIFLE_ROLL_DEG := 4.0


static func active(t: float) -> bool:
	return t >= 0.0 and t < TOTAL_S


static func _ease(t: float, span: Vector2) -> float:
	return smoothstep(span.x, span.y, t)


## 0 before the shot, 1 at the peak (RISE_S), then back to exactly 0 at SETTLE_S and after.
static func kick(t: float) -> float:
	if t <= 0.0 or t >= SETTLE_S:
		return 0.0
	if t < RISE_S:
		return t / RISE_S
	var u := (t - RISE_S) / (SETTLE_S - RISE_S)
	return (1.0 - u) * (1.0 - u) * (1.0 + 2.0 * u)


## How far the view is kicked up, in radians. Positive is up.
static func camera_kick_rad(t: float, ads: bool) -> float:
	var scale := ADS_KICK_SCALE if ads else 1.0
	return deg_to_rad(CAMERA_KICK_DEG) * kick(t) * scale


## 0 = bolt down and shut, 1 = handle fully lifted. Lifts first, comes back down last.
static func bolt_lift(t: float) -> float:
	return _ease(t, BOLT_LIFT) - _ease(t, BOLT_DOWN)


## 0 = bolt closed, 1 = pulled all the way back.
static func bolt_back(t: float) -> float:
	return _ease(t, BOLT_BACK) - _ease(t, BOLT_FORWARD)


static func bolt_lift_deg(t: float) -> float:
	return BOLT_LIFT_DEG * bolt_lift(t)


## Metres the bolt slides back along the rifle.
static func bolt_slide_m(t: float) -> float:
	return BOLT_SLIDE_M * bolt_back(t)


## The shot's kick of the gun in the camera's space (+Z is back toward me): back and a little up.
static func kick_position(t: float) -> Vector3:
	var k := kick(t)
	return Vector3(0.0, VIEW_UP_M * k, VIEW_BACK_M * k)


## The gun's whole offset: the kick plus the small sag while the bolt is worked.
static func view_position(t: float) -> Vector3:
	return kick_position(t) + Vector3(0.0, -BOLT_RIFLE_DIP_M * bolt_lift(t), 0.0)


static func view_pitch_deg(t: float) -> float:
	return VIEW_PITCH_DEG * kick(t)


static func view_roll_deg(t: float) -> float:
	return BOLT_RIFLE_ROLL_DEG * bolt_lift(t)


## How much of the full kick the third-person body shows, 0 to 1. Same curve as the camera.
static func body_kick(t: float) -> float:
	return kick(t)
