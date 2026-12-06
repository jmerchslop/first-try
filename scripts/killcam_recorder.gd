class_name KillcamRecorder
extends RefCounted

## Ring buffer of the last 10 seconds. A kill stops the recording and holds the shot.

const CAPACITY := 600
const LEAD_IN_FRAMES := 30
const POST_KILL_FRAMES := 30
const GROUND_KILL_LEAD_FRAMES := 120

var _frames: Array[Dictionary] = []
var _recording := false
var _air_index := -1
var _kill_index := -1
var _air_marked := false
var _kill_marked := false


func clear() -> void:
	_frames.clear()
	_recording = true
	_air_index = -1
	_kill_index = -1
	_air_marked = false
	_kill_marked = false


func push(frame: Dictionary, landed_without_kill: bool) -> void:
	if not _recording:
		return
	_frames.append(frame)
	_drop_oldest_if_needed()
	if landed_without_kill:
		stop()


func stop() -> void:
	_recording = false


func pad_hold(copies: int) -> void:
	if _frames.is_empty():
		stop()
		return
	var last: Dictionary = _frames[_frames.size() - 1]
	for _i in copies:
		var copy: Dictionary = last.duplicate(true)
		copy["downs"] = PackedStringArray()
		_frames.append(copy)
		_drop_oldest_if_needed()
	stop()


func is_recording() -> bool:
	return _recording


func frame_count() -> int:
	return _frames.size()


func mark_air_start() -> void:
	if _air_marked:
		return
	_air_marked = true
	# The airborne frame is the one pushed at the end of this step.
	_air_index = _frames.size()


func mark_kill() -> void:
	if _kill_marked or _frames.is_empty():
		return
	_kill_marked = true
	_kill_index = _frames.size() - 1


func ordered() -> Array[Dictionary]:
	var copy: Array[Dictionary] = []
	copy.append_array(_frames)
	return copy


func start_index() -> int:
	var index := 0
	if _air_marked:
		index = _air_index - LEAD_IN_FRAMES
	elif _kill_marked:
		index = _kill_index - GROUND_KILL_LEAD_FRAMES
	return clampi(index, 0, maxi(_frames.size() - 1, 0))


func _drop_oldest_if_needed() -> void:
	if _frames.size() <= CAPACITY:
		return
	_frames.pop_front()
	_air_index -= 1
	_kill_index -= 1
