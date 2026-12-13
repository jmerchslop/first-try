class_name WarmUpDrill
extends RefCounted

## One 30-second aim round. No nodes: the range builds the targets from these numbers.

enum State { WAITING, RUNNING, DONE }

const ID_GRIDSHOT := "gridshot"
const ID_FLICK := "quickscope_flick"
const ROUND_S := 30.0
const GRID_COLS := 5
const GRID_ROWS := 4
const GRID_SPACING := 1.5
const GRID_AHEAD := 14.0
const GRID_HEIGHT := 2.2
const GRID_LIVE := 3
const GRID_RADIUS := 0.45
const FLICK_RADIUS := 0.40
const FLICK_MIN_M := 30.0
const FLICK_MAX_M := 45.0
const FLICK_YAW_DEG := 35.0
const FLICK_SEPARATION_DEG := 8.0
const FLICK_MIN_UP := 0.8
const FLICK_MAX_UP := 5.0

var id := ID_GRIDSHOT
var state := State.WAITING
var time_left := ROUND_S
var score := 0
var best := 0
var new_best := false
var shots := 0
var hits := 0
var feet := Vector3.ZERO

var _time_sum := 0.0
var _rng := RandomNumberGenerator.new()
var _occupied: Array[int] = []
var _last_cell := -1
var _last_flick_yaw := 999.0


func display_name() -> String:
	if id == ID_FLICK:
		return "QUICKSCOPE FLICK"
	return "GRIDSHOT"


func reset(drill_id: String, best_score: int, seed: int) -> void:
	id = drill_id
	best = maxi(best_score, 0)
	new_best = false
	state = State.WAITING
	time_left = ROUND_S
	score = 0
	shots = 0
	hits = 0
	_time_sum = 0.0
	_occupied.clear()
	_last_cell = -1
	_last_flick_yaw = 999.0
	if seed <= -1:
		_rng.randomize()
	else:
		_rng.seed = seed


func tick(delta: float) -> void:
	if state != State.RUNNING:
		return
	time_left = maxf(0.0, time_left - delta)
	if time_left <= 0.0:
		time_left = 0.0
		state = State.DONE
		new_best = score > best
		if new_best:
			best = score


func register_shot(hit: bool, age: float, scoped: bool, ads_hold: float) -> void:
	if state == State.DONE:
		return
	if state == State.WAITING:
		state = State.RUNNING
	shots += 1
	if not hit:
		score = maxi(0, score - 25)
		return
	hits += 1
	_time_sum += age
	var gained := 100
	if id == ID_FLICK:
		gained += roundi(100.0 * clampf(1.0 - age / 1.5, 0.0, 1.0))
		if scoped and ads_hold <= 0.40:
			gained += 50
	score += gained


func accuracy_text() -> String:
	if shots <= 0:
		return "--"
	return str(roundi(100.0 * float(hits) / float(shots)))


func avg_time() -> float:
	if hits <= 0:
		return 0.0
	return _time_sum / float(hits)


func shown_best() -> int:
	if state == State.DONE:
		return best
	return maxi(best, score)


func grid_center() -> Vector3:
	return feet + Vector3(0.0, GRID_HEIGHT, -GRID_AHEAD)


func cell_count() -> int:
	return GRID_COLS * GRID_ROWS


func cell_position(index: int) -> Vector3:
	var col := index % GRID_COLS
	var row := int(index / GRID_COLS)
	var x := (float(col) - 2.0) * GRID_SPACING
	var y := (float(row) - 1.5) * GRID_SPACING
	return grid_center() + Vector3(x, y, 0.0)


func occupied_cells() -> Array[int]:
	return _occupied.duplicate()


func last_cell() -> int:
	return _last_cell


func take_grid_cell() -> int:
	var choices := _free_cells(true)
	if choices.is_empty():
		choices = _free_cells(false)
	var pick: int = choices[_rng.randi() % choices.size()]
	_occupied.append(pick)
	return pick


func release_grid_cell(index: int) -> void:
	_occupied.erase(index)
	_last_cell = index


func take_flick_point() -> Vector3:
	var yaw := 0.0
	for _try in 24:
		yaw = _rng.randf_range(-FLICK_YAW_DEG, FLICK_YAW_DEG)
		if _last_flick_yaw > 360.0 or absf(yaw - _last_flick_yaw) >= FLICK_SEPARATION_DEG:
			break
	_last_flick_yaw = yaw
	var dist := _rng.randf_range(FLICK_MIN_M, FLICK_MAX_M)
	var rad := deg_to_rad(yaw)
	var flat := Vector3(sin(rad), 0.0, -cos(rad))
	var up := _rng.randf_range(FLICK_MIN_UP, FLICK_MAX_UP)
	return feet + flat * dist + Vector3(0.0, up, 0.0)


func _free_cells(skip_last: bool) -> Array[int]:
	var choices: Array[int] = []
	for index in cell_count():
		if _occupied.has(index):
			continue
		if skip_last and index == _last_cell:
			continue
		choices.append(index)
	return choices
