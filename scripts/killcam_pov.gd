class_name KillcamPov
extends RefCounted

## FT24C1: decides which camera the killcam uses, and when.
## Frames come from the killcam recorder. Each frame can carry:
##   "kit_id"      the prop trick running on that frame ("" if none)
##   "flip_id"     "frontflip" / "backflip" while a flip runs ("" if none)
## A trick counts when it is running at the kill, or ended at most RIGHT_AFTER_FRAMES before it.
## The latest such trick decides. Its preferred_killcam_pov is the signature view.
## FT27A: a flip also counts when it happened earlier in the same fall. That flip gets a short third-person
## moment when it plays, then the eyes come back for the aim and the kill.

const POV_FIRST := "first_person"
const POV_THIRD := "third_person"
const RIGHT_AFTER_FRAMES := 36
const BLEND_FRAMES := 8
const LATE_FLIP_HOLD_FRAMES := 12

# Third-person camera placement, relative to the player's feet and facing.
const THIRD_SIDE_M := 0.0
const THIRD_FRONT_M := 3.4
const THIRD_UP_M := 1.8
const THIRD_LOOK_UP_M := 1.0
const THIRD_FOV := 60.0
const EYE_LOOK_AHEAD_M := 20.0
const SWING_SIDE_M := 3.0
const SWING_UP_M := 0.6
const TURN_DONE_AT := 0.45
const WALL_PAD_M := 0.15
const BODY_CENTER_Y := 0.95


## The id of the trick that owns the kill, or "" when there is none.
static func pick_trick(frames: Array[Dictionary], kill_index: int) -> String:
	if frames.is_empty():
		return ""
	var kill := kill_index if kill_index >= 0 else frames.size() - 1
	kill = clampi(kill, 0, frames.size() - 1)
	var last_end := -1
	var last_id := ""
	for index in range(kill, -1, -1):
		var id := _trick_at(frames[index])
		if id == "":
			continue
		last_end = index
		last_id = id
		break
	if last_id == "":
		return ""
	if kill - last_end > RIGHT_AFTER_FRAMES:
		return _latest_flip(frames, kill)
	return last_id


## FT27A: the id of the most recent flip anywhere before the kill, or "" when the fall had none.
static func _latest_flip(frames: Array[Dictionary], kill: int) -> String:
	for index in range(kill, -1, -1):
		var flip := str(frames[index].get("flip_id", ""))
		if flip != "":
			return flip
	return ""


static func _trick_at(frame: Dictionary) -> String:
	var kit := str(frame.get("kit_id", ""))
	if kit != "":
		return kit
	return str(frame.get("flip_id", ""))


## The first frame of the run of trick_id that ends at or before the kill.
static func trick_start(frames: Array[Dictionary], kill_index: int, trick_id: String) -> int:
	if trick_id == "" or frames.is_empty():
		return -1
	var kill := clampi(kill_index if kill_index >= 0 else frames.size() - 1, 0, frames.size() - 1)
	var end := -1
	for index in range(kill, -1, -1):
		if _trick_at(frames[index]) == trick_id:
			end = index
			break
	if end < 0:
		return -1
	var start := end
	while start - 1 >= 0 and _trick_at(frames[start - 1]) == trick_id:
		start -= 1
	return start


## FT27A: the last frame of the run of trick_id that ends at or before the kill, or -1 when there is none.
static func trick_end(frames: Array[Dictionary], kill_index: int, trick_id: String) -> int:
	if trick_id == "" or frames.is_empty():
		return -1
	var kill := clampi(kill_index if kill_index >= 0 else frames.size() - 1, 0, frames.size() - 1)
	for index in range(kill, -1, -1):
		if _trick_at(frames[index]) == trick_id:
			return index
	return -1


## FT27A: -1 when the trick is still running or ended just before the kill (the normal third person until
## the kill). Otherwise the frame where its short third-person moment ends, because the kill came much later.
static func late_third_end(frames: Array[Dictionary], kill_index: int, trick_id: String) -> int:
	var end := trick_end(frames, kill_index, trick_id)
	if end < 0:
		return -1
	var kill := clampi(kill_index if kill_index >= 0 else frames.size() - 1, 0, frames.size() - 1)
	if kill - end <= RIGHT_AFTER_FRAMES:
		return -1
	return end + LATE_FLIP_HOLD_FRAMES


static func preferred(trick_id: String) -> String:
	if not TrickCatalog.has(trick_id):
		return POV_FIRST
	return TrickCatalog.killcam_pov(trick_id)


## How much of the third-person view to show at a replay position (0 = eyes, 1 = third person).
## Before the trick: eyes. From the trick start: the trick's preferred view. After the kill: the other view.
## FT27A: late_end >= 0 means the trick was long before the kill. Its view ends at that frame instead of at the kill.
static func third_weight(position: float, trick_start_index: int, kill_index: int, signature: String, late_end: int = -1) -> float:
	if trick_start_index < 0:
		return 0.0
	var signature_third := 1.0 if signature == POV_THIRD else 0.0
	var after_third := 1.0 - signature_third
	var enter := clampf((position - float(trick_start_index)) / float(BLEND_FRAMES), 0.0, 1.0)
	var weight := lerpf(0.0, signature_third, smoothstep(0.0, 1.0, enter))
	if late_end >= 0:
		if position > float(late_end):
			var back := clampf((position - float(late_end)) / float(BLEND_FRAMES), 0.0, 1.0)
			weight = lerpf(signature_third, after_third, smoothstep(0.0, 1.0, back))
		return weight
	if kill_index >= 0 and position > float(kill_index):
		var leave := clampf((position - float(kill_index)) / float(BLEND_FRAMES), 0.0, 1.0)
		weight = lerpf(signature_third, after_third, smoothstep(0.0, 1.0, leave))
	return weight


## Where the third-person camera sits, in the player's own space (player faces -Z).
## In front of the player, a little above, so the face and the flip are easy to read.
static func third_offset() -> Vector3:
	return Vector3(THIRD_SIDE_M, THIRD_UP_M, -THIRD_FRONT_M)
