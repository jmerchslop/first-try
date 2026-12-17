class_name TrickTracker
extends RefCounted

## Spins, switchbacks, Y-Y, inspect, and the killing shot's scope tier. Likes are paid once, on the kill.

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
const SWITCHBACK_BASE := 350
const SWITCHBACK_MIN_PRIOR_DEG := 180.0
const SWITCHBACK_REVERSE_DEG := 90.0
const LABEL_SWITCHBACK := "SWITCHBACK"
const YY_BASE := 250
const YY_WINDOW_S := 0.25
const LABEL_YY := "Y-Y"
const INSPECT_BASE := 300
const LABEL_INSPECT := "INSPECT"
const GADGET_SWAP_BASE := 300
const GADGET_THROW_BASE := 450
const LABEL_GADGET_SWAP := "GADGET SWAP"
const LABEL_GADGET_THROW := "KNIFE THROW"
const PAUSE_BASE := 300
const PAUSE_SHOT_BASE := 500
const LABEL_PAUSE := "PAUSE"
const LABEL_PAUSE_SHOT := "PAUSE SHOT"
const PAUSE_SHOT_WINDOW_S := 0.35
const WALLBANG_BASE := 900
const LABEL_WALLBANG := "WALLBANG"
const BOUNCE_BASE := 1000
const LABEL_BOUNCE := "BOUNCE"
const LADDER_STALL_BASE := 250
const LABEL_LADDER_STALL := "LADDER STALL"
const LADDER_LURCH_BASE := 500
const LABEL_LADDER_LURCH := "LADDER LURCH"
const FLIP_BASE := 800
const FLIP_TWIST_180_MIN_DEG := 150.0
const FLIP_TWIST_360_MIN_DEG := 330.0
const FLIP_TWIST_180_BONUS := 300
const FLIP_TWIST_360_BONUS := 600
const LABEL_FRONTFLIP := "FRONTFLIP"
const LABEL_BACKFLIP := "BACKFLIP"
const AIM_YAW_DPS := 90.0
const AIM_TIER_INSTANT_S := 0.05
const AIM_TIER_CLEAN_S := 0.20
const AIM_TIER_HOLD_S := 0.50
const AIM_BONUS_INSTANT := 3.0
const AIM_BONUS_CLEAN := 2.0
const AIM_BONUS_HOLD := 1.25
const AIM_BONUS_NONE := 1.0
const AIM_CALLOUT_INSTANT := "NO HESITATION! 3.0x"
const AIM_CALLOUT_CLEAN := "CLEAN! 2.0x"
const DEAD_AIR_GRACE_S := 0.45
const DRAIN_HALVE_S := 0.50

const LABEL_360 := "360"
const LABEL_720 := "720"
const LABEL_1080 := "1080+"
const LABEL_NO_SCOPE := "NO-SCOPE"
const LABEL_QUICKSCOPE := "QUICKSCOPE"
const LABEL_HARD_SCOPE := "HARD-SCOPE"
# FT19A starter value for Box Score, the knife kill is the finisher in place of the scope.
const KNIFE_KILL_BASE := 500
const LABEL_KNIFE_KILL := "KNIFE KILL"

var _chain: PackedStringArray = PackedStringArray()
var _live_idx: int = -1
var _sign: int = 0
var _net: float = 0.0
var _peak: float = 0.0
var _switchback_pending: bool = false
var _airborne: bool = false
var _settled: bool = false
var _scope_id: String = ""
var _scope_base: int = 0
var _kills: int = 0
var _aim_bonus: float = AIM_BONUS_NONE
var _pending_aim_bonus: float = AIM_BONUS_NONE
var _switchback_pulse: bool = false
var _base_lost: float = 0.0
var _mult_steps_lost: int = 0


func set_airborne(airborne: bool) -> void:
	_airborne = airborne


func reseed() -> void:
	pass


func add_yaw_degrees(delta_deg: float) -> void:
	if not _airborne or _settled or is_zero_approx(delta_deg):
		return
	var incoming_sign := 1 if delta_deg > 0.0 else -1
	var amount := absf(delta_deg)
	if _sign == 0:
		_sign = incoming_sign
		_net = amount
		_peak = _net
	else:
		if incoming_sign == _sign:
			_net += amount
		else:
			_net -= amount
		_peak = maxf(_peak, _net)
		var back := _peak - _net
		if back + 0.0001 >= SPIN_REVERSE_DEADZONE_DEG:
			var prior_peak := _peak
			_live_idx = -1
			_sign = -_sign
			_net = back
			_peak = back
			_switchback_pending = prior_peak >= SWITCHBACK_MIN_PRIOR_DEG
	_update_segment()


func classify_scope(held: bool, hold_s: float) -> String:
	if not held:
		return LABEL_NO_SCOPE
	if hold_s <= QUICKSCOPE_WINDOW_S:
		return LABEL_QUICKSCOPE
	return LABEL_HARD_SCOPE


func settle_kill(kills: int, ads_held: bool, ads_hold_s: float) -> void:
	if _settled:
		return
	_live_idx = -1
	_kills = maxi(kills, 0)
	_scope_id = classify_scope(ads_held, ads_hold_s)
	_scope_base = _base_for(_scope_id)
	_aim_bonus = _pending_aim_bonus
	_pending_aim_bonus = AIM_BONUS_NONE
	_settled = true


func settle_knife_kill() -> void:
	if _settled:
		return
	_live_idx = -1
	_kills = 1
	_scope_id = LABEL_KNIFE_KILL
	_scope_base = KNIFE_KILL_BASE
	_aim_bonus = AIM_BONUS_NONE
	_pending_aim_bonus = AIM_BONUS_NONE
	_settled = true


func clear() -> void:
	_chain = PackedStringArray()
	_live_idx = -1
	_sign = 0
	_net = 0.0
	_peak = 0.0
	_switchback_pending = false
	_settled = false
	_scope_id = ""
	_scope_base = 0
	_kills = 0
	_aim_bonus = AIM_BONUS_NONE
	_pending_aim_bonus = AIM_BONUS_NONE
	_switchback_pulse = false
	_base_lost = 0.0
	_mult_steps_lost = 0


func spin_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for label in _chain:
		if _is_spin(label):
			ids.append(label)
	return ids


func chain_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	ids.append_array(_chain)
	return ids


func has_spin() -> bool:
	return spin_ids().size() > 0


func has_trick() -> bool:
	return _chain.size() > 0


func register_yy() -> bool:
	if not _airborne or _settled:
		return false
	_chain.append(LABEL_YY)
	return true


func register_inspect() -> bool:
	if not _airborne or _settled:
		return false
	_chain.append(LABEL_INSPECT)
	return true


func register_gadget_swap() -> bool:
	if not _airborne or _settled:
		return false
	for label in _chain:
		if label == LABEL_GADGET_SWAP or label == LABEL_GADGET_THROW:
			return false
	_chain.append(LABEL_GADGET_SWAP)
	return true


func register_gadget_throw() -> bool:
	if not _airborne or _settled:
		return false
	for label in _chain:
		if label == LABEL_GADGET_THROW:
			return false
	for index in range(_chain.size() - 1, -1, -1):
		if _chain[index] == LABEL_GADGET_SWAP:
			_chain[index] = LABEL_GADGET_THROW
			return true
	_chain.append(LABEL_GADGET_THROW)
	return true


func register_pause() -> bool:
	if not _airborne or _settled:
		return false
	for label in _chain:
		if label == LABEL_PAUSE or label == LABEL_PAUSE_SHOT:
			return false
	_chain.append(LABEL_PAUSE)
	return true


func upgrade_pause_to_shot() -> bool:
	if not _airborne or _settled:
		return false
	for index in range(_chain.size() - 1, -1, -1):
		if _chain[index] == LABEL_PAUSE:
			_chain[index] = LABEL_PAUSE_SHOT
			return true
	return false


func register_pause_shot() -> bool:
	if not _airborne or _settled:
		return false
	_chain.append(LABEL_PAUSE_SHOT)
	return true


func register_wallbang() -> bool:
	if _settled:
		return false
	_chain.append(LABEL_WALLBANG)
	return true


func register_bounce() -> bool:
	if _settled:
		return false
	_chain.append(LABEL_BOUNCE)
	return true


func register_kit_trick(label: String) -> bool:
	if not _airborne or _settled or TrickCatalog.prop_id_for_label(label) == "":
		return false
	_chain.append(label)
	return true


func register_flip(front: bool, twist_deg: float = 0.0) -> bool:
	if not _airborne or _settled:
		return false
	_chain.append(_flip_label(front, twist_deg))
	return true


func register_ladder_stall() -> bool:
	if not _airborne or _settled:
		return false
	_chain.append(LABEL_LADDER_STALL)
	return true


func upgrade_ladder_to_lurch() -> bool:
	if not _airborne or _settled:
		return false
	for index in range(_chain.size() - 1, -1, -1):
		if _chain[index] == LABEL_LADDER_STALL:
			_chain[index] = LABEL_LADDER_LURCH
			return true
	return false


func chain_text() -> String:
	var parts := PackedStringArray()
	parts.append_array(_chain)
	if _settled and _scope_id != "":
		parts.append(_scope_id)
	return " + ".join(parts)


func base_sum() -> int:
	var total := 0
	for index in _chain.size():
		total += _entry_base(index)
	if _settled:
		total += _scope_base
	return total


func unique_mult() -> int:
	var seen: Dictionary = {}
	for label in _chain:
		seen[_category(label)] = true
	var count := seen.size()
	if _settled and _scope_id != "":
		count += 1
	return count


func collateral_mod() -> float:
	if not _settled:
		return 1.0
	return 1.0 + COLLATERAL_EXTRA_MULT * float(maxi(_kills - 1, 0))


func set_drain_loss(base_lost: float, mult_steps: int) -> void:
	_base_lost = maxf(base_lost, 0.0)
	_mult_steps_lost = maxi(mult_steps, 0)


func displayed_base() -> int:
	return maxi(0, roundi(float(base_sum()) - _base_lost))


func displayed_unique() -> int:
	var raw := unique_mult()
	if raw <= 0:
		return 0
	return maxi(1, raw - _mult_steps_lost)


func likes() -> int:
	if not _settled:
		return 0
	return roundi(float(displayed_base()) * float(displayed_unique()) * collateral_mod() * _aim_bonus)


func aim_settle_bonus() -> float:
	return _aim_bonus


func aim_settle_callout() -> String:
	if not _settled:
		return ""
	if is_equal_approx(_aim_bonus, AIM_BONUS_INSTANT):
		return AIM_CALLOUT_INSTANT
	if is_equal_approx(_aim_bonus, AIM_BONUS_CLEAN):
		return AIM_CALLOUT_CLEAN
	return ""


func commit_aim_settle(bonus: float) -> void:
	_pending_aim_bonus = bonus


static func aim_settle_multiplier(had_trick: bool, shot_airborne: bool, t_settle: float) -> float:
	if not had_trick or not shot_airborne:
		return AIM_BONUS_NONE
	if t_settle <= AIM_TIER_INSTANT_S + 0.0001:
		return AIM_BONUS_INSTANT
	if t_settle <= AIM_TIER_CLEAN_S + 0.0001:
		return AIM_BONUS_CLEAN
	if t_settle <= AIM_TIER_HOLD_S + 0.0001:
		return AIM_BONUS_HOLD
	return AIM_BONUS_NONE


func take_switchback_pulse() -> bool:
	var hit := _switchback_pulse
	_switchback_pulse = false
	return hit


func math_text() -> String:
	var text := "%d x %d" % [displayed_base(), displayed_unique()]
	if _settled:
		var mod := collateral_mod()
		if mod > 1.001:
			text += " x %d" % int(round(mod))
		if _aim_bonus > AIM_BONUS_NONE + 0.001:
			text += " x " + _format_aim_bonus(_aim_bonus)
	return text


func _update_segment() -> void:
	if _switchback_pending and _peak + 0.0001 >= SWITCHBACK_REVERSE_DEG:
		_chain.append(LABEL_SWITCHBACK)
		_switchback_pending = false
		_switchback_pulse = true
	var step := _step_id(_peak)
	if step == "":
		return
	if _live_idx == -1:
		_chain.append(step)
		_live_idx = _chain.size() - 1
	else:
		_chain[_live_idx] = step


func _entry_base(index: int) -> int:
	var label := _chain[index]
	var full := _base_for(label)
	if _is_flip(label):
		var earlier := 0
		for cursor in index:
			if _is_flip(_chain[cursor]):
				earlier += 1
		if earlier == 0:
			return full
		return roundi(float(full) * pow(STALE_MULT, float(earlier)))
	var repeats := 0
	var cursor := index - 1
	while cursor >= 0 and _chain[cursor] == label:
		repeats += 1
		cursor -= 1
	if repeats == 0:
		return full
	return roundi(float(full) * pow(STALE_MULT, float(repeats)))


func _is_flip(label: String) -> bool:
	return label.begins_with(LABEL_FRONTFLIP) or label.begins_with(LABEL_BACKFLIP)


func _flip_label(front: bool, twist_deg: float) -> String:
	var stem := LABEL_FRONTFLIP if front else LABEL_BACKFLIP
	var amount := absf(twist_deg)
	if amount >= FLIP_TWIST_360_MIN_DEG:
		return "%s 360" % stem
	if amount >= FLIP_TWIST_180_MIN_DEG:
		return "%s 180" % stem
	return stem


func _is_spin(label: String) -> bool:
	return label == LABEL_360 or label == LABEL_720 or label == LABEL_1080


func _category(label: String) -> String:
	var prop_id := TrickCatalog.prop_id_for_label(label)
	if prop_id != "":
		return prop_id
	if label == LABEL_SWITCHBACK:
		return "switchback"
	if label == LABEL_YY:
		return "yy"
	if label == LABEL_INSPECT:
		return "inspect"
	if label == LABEL_GADGET_SWAP or label == LABEL_GADGET_THROW:
		return "gadget"
	if label == LABEL_PAUSE or label == LABEL_PAUSE_SHOT:
		return "pause"
	if label == LABEL_WALLBANG:
		return "wallbang"
	if label == LABEL_BOUNCE:
		return "bounce"
	if label == LABEL_LADDER_STALL or label == LABEL_LADDER_LURCH:
		return "ladder"
	if _is_flip(label):
		return "flip"
	if _is_spin(label):
		return "spin"
	return "scope"


func _step_id(degrees: float) -> String:
	if degrees >= 1080.0:
		return LABEL_1080
	if degrees >= 720.0:
		return LABEL_720
	if degrees >= 360.0:
		return LABEL_360
	return ""


func _format_aim_bonus(bonus: float) -> String:
	if is_equal_approx(bonus, AIM_BONUS_HOLD):
		return "1.25"
	return "%.1f" % bonus


func _base_for(id: String) -> int:
	var prop_id := TrickCatalog.prop_id_for_label(id)
	if prop_id != "":
		return TrickCatalog.likes(prop_id)
	if _is_flip(id):
		if id.ends_with(" 360"):
			return FLIP_BASE + FLIP_TWIST_360_BONUS
		if id.ends_with(" 180"):
			return FLIP_BASE + FLIP_TWIST_180_BONUS
		return FLIP_BASE
	match id:
		LABEL_360:
			return SPIN_360_BASE
		LABEL_720:
			return SPIN_720_BASE
		LABEL_1080:
			return SPIN_1080_BASE
		LABEL_SWITCHBACK:
			return SWITCHBACK_BASE
		LABEL_YY:
			return YY_BASE
		LABEL_INSPECT:
			return INSPECT_BASE
		LABEL_GADGET_SWAP:
			return GADGET_SWAP_BASE
		LABEL_GADGET_THROW:
			return GADGET_THROW_BASE
		LABEL_PAUSE:
			return PAUSE_BASE
		LABEL_PAUSE_SHOT:
			return PAUSE_SHOT_BASE
		LABEL_WALLBANG:
			return WALLBANG_BASE
		LABEL_BOUNCE:
			return BOUNCE_BASE
		LABEL_LADDER_STALL:
			return LADDER_STALL_BASE
		LABEL_LADDER_LURCH:
			return LADDER_LURCH_BASE
		LABEL_NO_SCOPE:
			return NO_SCOPE_BASE
		LABEL_QUICKSCOPE:
			return QUICKSCOPE_BASE
		LABEL_HARD_SCOPE:
			return HARD_SCOPE_BASE
		LABEL_KNIFE_KILL:
			return KNIFE_KILL_BASE
		_:
			return 0
