class_name ClipState
extends RefCounted

## Clip lifecycle for one drop. Landing ends the clip until a teleport starts another.

enum State { READY, AIRBORNE, LANDED }

const DROP_LABELS: PackedStringArray = [
	"DROP 1 CATWALK 6M",
	"DROP 2 ATRIUM 14M",
	"DROP 3 TOWER 24M",
	"DROP 4 CRANE 38M",
]
const ROUND_OVER_TEXT := "ROUND OVER"

var state: State = State.READY
var kills: int = 0
var shots: int = 0
var active_drop: int = 1
var round_over: bool = false
var killed_airborne: bool = false

# Stay READY through the spawn frames before the body has touched the platform.
# Leaving the floor only starts the clip after that first contact.
var _saw_floor: bool = false


func reset_clip(drop_index: int) -> void:
	active_drop = drop_index
	state = State.READY
	kills = 0
	shots = 0
	round_over = false
	killed_airborne = false
	_saw_floor = false


func note_floor(on_floor: bool) -> void:
	if state == State.READY:
		if on_floor:
			_saw_floor = true
		elif _saw_floor:
			state = State.AIRBORNE
	elif state == State.AIRBORNE:
		if on_floor:
			state = State.LANDED


func can_fire() -> bool:
	return state != State.LANDED and not round_over


func register_shot() -> bool:
	if not can_fire():
		return false
	shots += 1
	return true


func register_kill_shot(count: int) -> bool:
	if count < 1 or round_over or state == State.LANDED:
		return false
	kills = count
	round_over = true
	killed_airborne = state == State.AIRBORNE
	return true


func is_collateral(min_kills: int) -> bool:
	return kills >= min_kills


func status_text() -> String:
	if round_over:
		return ROUND_OVER_TEXT
	match state:
		State.READY:
			return "CLIP READY"
		State.AIRBORNE:
			return "IN THE AIR"
		State.LANDED:
			return "CLIP OVER"
	return ""


func drop_label() -> String:
	var index := clampi(active_drop - 1, 0, DROP_LABELS.size() - 1)
	return DROP_LABELS[index]
