class_name TrickTracker
extends RefCounted

## Spins and the killing shot's scope tier. Likes are paid once, on the kill.

const SPIN_360_BASE := 300
const SPIN_720_BASE := 700
const SPIN_1080_BASE := 1200
const NO_SCOPE_BASE := 600
const QUICKSCOPE_BASE := 400
const HARD_SCOPE_BASE := 150
const STALE_MULT := 0.5
const QUICKSCOPE_WINDOW_S := 0.30
const SPIN_REVERSE_DEADZONE_DEG := 20.0
const COLLATERAL_EXTRA_MULT := 1.0

const LABEL_360 := "360"
const LABEL_720 := "720"
const LABEL_1080 := "1080+"
const LABEL_NO_SCOPE := "NO-SCOPE"
const LABEL_QUICKSCOPE := "QUICKSCOPE"
const LABEL_HARD_SCOPE := "HARD-SCOPE"

var _spin_ids: PackedStringArray = PackedStringArray()
var _spin_bases: Array[int] = []
var _segment_deg: float = 0.0
var _segment_sign: int = 0
var _wobble_deg: float = 0.0
var _airborne: bool = false
var _settled: bool = false
var _scope_id: String = ""
var _scope_base: int = 0
var _kills: int = 0


func set_airborne(airborne: bool) -> void:
	_airborne = airborne


func reseed() -> void:
	pass


func add_yaw_degrees(delta_deg: float) -> void:
	if not _airborne or _settled or is_zero_approx(delta_deg):
		return
	var incoming_sign := 1 if delta_deg > 0.0 else -1
	var amount := absf(delta_deg)
	if _segment_sign == 0:
		_segment_sign = incoming_sign
		_segment_deg = amount
		_wobble_deg = 0.0
		return
	if incoming_sign == _segment_sign:
		_wobble_deg = 0.0
		_segment_deg += amount
		return
	_wobble_deg += amount
	if _wobble_deg + 0.0001 < SPIN_REVERSE_DEADZONE_DEG:
		return
	var against := _wobble_deg
	_bank_open_segment()
	_segment_sign = incoming_sign
	_segment_deg = against
	_wobble_deg = 0.0


func classify_scope(held: bool, hold_s: float) -> String:
	if not held:
		return LABEL_NO_SCOPE
	if hold_s <= QUICKSCOPE_WINDOW_S:
		return LABEL_QUICKSCOPE
	return LABEL_HARD_SCOPE


func settle_kill(kills: int, ads_held: bool, ads_hold_s: float) -> void:
	if _settled:
		return
	_bank_open_segment()
	_kills = maxi(kills, 0)
	_scope_id = classify_scope(ads_held, ads_hold_s)
	_scope_base = _base_for(_scope_id)
	_settled = true


func clear() -> void:
	_spin_ids = PackedStringArray()
	_spin_bases = []
	_segment_deg = 0.0
	_segment_sign = 0
	_wobble_deg = 0.0
	_settled = false
	_scope_id = ""
	_scope_base = 0
	_kills = 0


func spin_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	ids.append_array(_spin_ids)
	var live := _live_id()
	if live != "":
		ids.append(live)
	return ids


func has_spin() -> bool:
	return spin_ids().size() > 0


func chain_text() -> String:
	var parts := PackedStringArray()
	parts.append_array(spin_ids())
	if _settled and _scope_id != "":
		parts.append(_scope_id)
	return " + ".join(parts)


func base_sum() -> int:
	var total := 0
	for base in _counted_bases():
		total += base
	if _settled:
		total += _scope_base
	return total


func unique_mult() -> int:
	var count := 0
	if has_spin():
		count += 1
	if _settled and _scope_id != "":
		count += 1
	return count


func collateral_mod() -> float:
	if not _settled:
		return 1.0
	return 1.0 + COLLATERAL_EXTRA_MULT * float(maxi(_kills - 1, 0))


func likes() -> int:
	if not _settled:
		return 0
	return roundi(float(base_sum()) * float(unique_mult()) * collateral_mod())


func math_text() -> String:
	var text := "%d x %d" % [base_sum(), unique_mult()]
	if _settled:
		var mod := collateral_mod()
		if mod > 1.001:
			text += " x %d" % int(round(mod))
	return text


func _bank_open_segment() -> void:
	var id := _step_id(_segment_deg)
	if id != "":
		_append_spin(id)
	_segment_deg = 0.0
	_segment_sign = 0
	_wobble_deg = 0.0


func _append_spin(id: String) -> void:
	var base := _base_for(id)
	if _spin_ids.size() > 0 and _spin_ids[_spin_ids.size() - 1] == id:
		base = roundi(float(base) * STALE_MULT)
	_spin_ids.append(id)
	_spin_bases.append(base)


func _live_id() -> String:
	return _step_id(_segment_deg)


func _counted_bases() -> Array[int]:
	var bases: Array[int] = []
	bases.append_array(_spin_bases)
	var live := _live_id()
	if live != "":
		var base := _base_for(live)
		if _spin_ids.size() > 0 and _spin_ids[_spin_ids.size() - 1] == live:
			base = roundi(float(base) * STALE_MULT)
		bases.append(base)
	return bases


func _step_id(degrees: float) -> String:
	if degrees >= 1080.0:
		return LABEL_1080
	if degrees >= 720.0:
		return LABEL_720
	if degrees >= 360.0:
		return LABEL_360
	return ""


func _base_for(id: String) -> int:
	match id:
		LABEL_360:
			return SPIN_360_BASE
		LABEL_720:
			return SPIN_720_BASE
		LABEL_1080:
			return SPIN_1080_BASE
		LABEL_NO_SCOPE:
			return NO_SCOPE_BASE
		LABEL_QUICKSCOPE:
			return QUICKSCOPE_BASE
		LABEL_HARD_SCOPE:
			return HARD_SCOPE_BASE
		_:
			return 0
