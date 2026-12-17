class_name CreatorProfile
extends RefCounted

## Banked Likes, the skill tree, and the trick kit. No nodes. The player owns one.

const LIVE_PATH := "user://profile.cfg"
const SECTION := "creator"
# Box Score starter. A player can never buy every node.
const POINT_CAP := 6
# Box Score starter. Cost of skill point 1, then 2, through 6.
const POINT_COSTS: Array[int] = [1500, 3000, 5000, 7500, 10000, 15000]
# Box Score starter. Full reset costs this many Likes for each point already spent.
const RESET_FEE_PER_POINT := 500
# Box Score starter. Gravity scale while falling after Feather Fall.
const FEATHER_FALL_GRAVITY := 0.85
const SLOT_COUNT := 4
const TRICK_FRONTFLIP := "frontflip"
const TRICK_BACKFLIP := "backflip"
const TRICK_COFFEE_SIP := "coffee_sip"
const TRICK_DEFIB_CHARGE := "defib_charge"
const KIT_TRICKS: Array[String] = ["frontflip", "backflip", "coffee_sip", "defib_charge", "fushigi", "yoyo", "selfie", "autograph", "cereal_eat", "handheld", "blunt_roll"]
const DEFAULT_KIT: Array[String] = ["frontflip", "backflip", "coffee_sip", "defib_charge"]
# A profile saved before the prop tricks. Upgraded once, and only when it is still this kit.
const FT20A_DEFAULT_KIT: Array[String] = ["frontflip", "backflip", "", ""]
const KIT_VERSION := 2
const NODE_WALLBANG_1 := "wallbang_1"
const NODE_RICOCHET_1 := "ricochet_1"
const NODE_HANGTIME_1 := "hangtime_1"
const BRANCHES: Array[String] = ["wallbang", "ricochet", "hangtime"]
const BRANCH_TITLES: Array[String] = ["WALLBANG BULLET", "RICOCHET BULLET", "HANGTIME"]
const NODES := {
	NODE_WALLBANG_1: {
		"branch": "wallbang",
		"tier": 1,
		"cost": 1,
		"title": "Unlock Wallbang",
		"info": "Sniper pierces 1 amber panel",
	},
	NODE_RICOCHET_1: {
		"branch": "ricochet",
		"tier": 1,
		"cost": 1,
		"title": "Unlock Ricochet",
		"info": "Sniper bounces once off cyan plates",
	},
	NODE_HANGTIME_1: {
		"branch": "hangtime",
		"tier": 1,
		"cost": 1,
		"title": "Feather Fall",
		"info": "Fall about 15% slower",
	},
}
# Later tiers are text only. They cannot be bought in this step.
const PREVIEWS := {
	"wallbang": [
		"T2 Heavy Caliber (pierce 2 panels)",
		"T3 Pick 1: Mid-Air X-Ray or Shredder",
		"T4 Full Metal (3 panels + bonus)",
	],
	"ricochet": [
		"T2 Double Bounce (up to 2 bounces)",
		"T3 Pick 1: Bank Magnet or Trick Bank",
		"T4 Pinball (3 bounces, wider bank)",
	],
	"hangtime": [
		"T2 Extra Trick Slot (Slot 5)",
		"T3 Pick 1: Air Brake or Another Slot",
		"T4 Zero-G Apex (float at the top)",
	],
}

var banked_likes := 0
var skill_points_bought := 0
var unlocked_nodes: Array[String] = []
var equipped_kit: Array[String] = []


func _init() -> void:
	equipped_kit = _copy_default_kit()


func bank_cleared_clip_likes(likes: int) -> int:
	var amount := maxi(likes, 0)
	banked_likes += amount
	return amount


func spent_points() -> int:
	return _spent_of(unlocked_nodes)


func available_skill_points() -> int:
	return maxi(skill_points_bought - spent_points(), 0)


func next_point_cost() -> int:
	if skill_points_bought < 0 or skill_points_bought >= POINT_CAP or skill_points_bought >= POINT_COSTS.size():
		return -1
	return POINT_COSTS[skill_points_bought]


func can_buy_skill_point() -> bool:
	var cost := next_point_cost()
	return cost >= 0 and banked_likes >= cost


func buy_skill_point() -> bool:
	if not can_buy_skill_point():
		return false
	banked_likes -= next_point_cost()
	skill_points_bought += 1
	return true


func is_unlocked(id: String) -> bool:
	return unlocked_nodes.has(id)


func can_unlock_node(id: String) -> bool:
	if not NODES.has(id) or is_unlocked(id):
		return false
	return available_skill_points() >= int(NODES[id]["cost"])


func unlock_node(id: String) -> bool:
	if not can_unlock_node(id):
		return false
	unlocked_nodes.append(id)
	return true


func reset_tree_cost() -> int:
	return spent_points() * RESET_FEE_PER_POINT


func can_reset_tree() -> bool:
	return spent_points() > 0 and banked_likes >= reset_tree_cost()


func reset_tree() -> bool:
	if not can_reset_tree():
		return false
	banked_likes -= reset_tree_cost()
	unlocked_nodes.clear()
	return true


func kit_slot(index: int) -> String:
	if index < 0 or index >= equipped_kit.size():
		return ""
	return equipped_kit[index]


func set_kit_slot(index: int, trick_id: String) -> bool:
	if index < 0 or index >= SLOT_COUNT:
		return false
	if trick_id != "" and not KIT_TRICKS.has(trick_id):
		return false
	while equipped_kit.size() < SLOT_COUNT:
		equipped_kit.append("")
	# One copy of a trick. The slot that already holds it takes what this slot had.
	if trick_id != "":
		for other in SLOT_COUNT:
			if other == index or equipped_kit[other] != trick_id:
				continue
			equipped_kit[other] = equipped_kit[index]
			equipped_kit[index] = trick_id
			return true
	equipped_kit[index] = trick_id
	return true


func cycle_kit_slot(index: int) -> bool:
	var order: Array[String] = []
	order.assign(TrickCatalog.ids())
	order.append("")
	var current := kit_slot(index)
	var next_id := order[0]
	for step in order.size():
		if order[step] == current:
			next_id = order[(step + 1) % order.size()]
			break
	return set_kit_slot(index, next_id)


static func trick_title(id: String) -> String:
	return TrickCatalog.title(id)


func is_wallbang_unlocked() -> bool:
	return is_unlocked(NODE_WALLBANG_1)


func is_ricochet_unlocked() -> bool:
	return is_unlocked(NODE_RICOCHET_1)


func gravity_multiplier() -> float:
	if is_unlocked(NODE_HANGTIME_1):
		return FEATHER_FALL_GRAVITY
	return 1.0


func save_to_path(path: String) -> bool:
	var file := ConfigFile.new()
	file.set_value(SECTION, "banked_likes", banked_likes)
	file.set_value(SECTION, "skill_points_bought", skill_points_bought)
	file.set_value(SECTION, "unlocked_nodes", PackedStringArray(unlocked_nodes))
	file.set_value(SECTION, "equipped_kit", PackedStringArray(equipped_kit))
	file.set_value(SECTION, "kit_version", KIT_VERSION)
	return file.save(path) == OK


func load_from_path(path: String) -> bool:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return false
	banked_likes = maxi(int(file.get_value(SECTION, "banked_likes", 0)), 0)
	skill_points_bought = clampi(int(file.get_value(SECTION, "skill_points_bought", 0)), 0, POINT_CAP)
	unlocked_nodes = _clean_nodes(_as_strings(file.get_value(SECTION, "unlocked_nodes", PackedStringArray())))
	equipped_kit = _clean_kit(_as_strings(file.get_value(SECTION, "equipped_kit", PackedStringArray(DEFAULT_KIT))))
	var version := int(file.get_value(SECTION, "kit_version", 0))
	if version < KIT_VERSION and _same_kit(equipped_kit, FT20A_DEFAULT_KIT):
		equipped_kit = _copy_default_kit()
	return true


func _spent_of(ids: Array) -> int:
	var total := 0
	for id in ids:
		if NODES.has(id):
			total += int(NODES[id]["cost"])
	return total


func _clean_nodes(raw: PackedStringArray) -> Array[String]:
	var cleaned: Array[String] = []
	for id in raw:
		var node_id := str(id)
		if NODES.has(node_id) and not cleaned.has(node_id):
			cleaned.append(node_id)
	while _spent_of(cleaned) > skill_points_bought and not cleaned.is_empty():
		cleaned.pop_back()
	return cleaned


func _clean_kit(raw: PackedStringArray) -> Array[String]:
	var kit: Array[String] = ["", "", "", ""]
	var seen := {}
	var count := mini(SLOT_COUNT, raw.size())
	for index in count:
		var trick := str(raw[index])
		if trick != "" and not KIT_TRICKS.has(trick):
			trick = ""
		if trick != "" and seen.has(trick):
			trick = ""
		if trick != "":
			seen[trick] = true
		kit[index] = trick
	return kit


func _as_strings(value: Variant) -> PackedStringArray:
	if value is PackedStringArray:
		return value
	var packed := PackedStringArray()
	if value is Array:
		for item in value:
			packed.append(str(item))
	return packed


func _same_kit(kit: Array, expected: Array) -> bool:
	if kit.size() != expected.size():
		return false
	for index in kit.size():
		if str(kit[index]) != str(expected[index]):
			return false
	return true


func _copy_default_kit() -> Array[String]:
	var kit: Array[String] = []
	kit.assign(DEFAULT_KIT)
	return kit
