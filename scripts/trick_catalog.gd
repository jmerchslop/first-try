class_name TrickCatalog
extends RefCounted

## Every trick that can sit in a kit slot. Static data, no nodes.

const ONE_HAND := "ONE_HAND"
const TWO_HAND := "TWO_HAND"
const KIND_FLIP := "flip"
const KIND_PROP := "prop"
const POV_FIRST := "first_person"
const POV_THIRD := "third_person"
# Box Score starter. A longer trick, and a 2H trick, pays more.
const LIKES_PER_SECOND := 800.0
const ONE_HAND_MULT := 1.0
const TWO_HAND_MULT := 1.7
const LIKES_ROUND_TO := 50
const BADGE_ONE_HAND := "1H · CAN SHOOT"
const BADGE_TWO_HAND := "2H · STOWS GUN"
const FRONTFLIP := "frontflip"
const BACKFLIP := "backflip"
const COFFEE_SIP := "coffee_sip"
const DEFIB_CHARGE := "defib_charge"
const FUSHIGI := "fushigi"
const YOYO := "yoyo"
const SELFIE := "selfie"
const AUTOGRAPH := "autograph"
const CEREAL_EAT := "cereal_eat"
const HANDHELD := "handheld"
const BLUNT_ROLL := "blunt_roll"
const ORDER: Array[String] = [FRONTFLIP, BACKFLIP, COFFEE_SIP, DEFIB_CHARGE, FUSHIGI, YOYO, SELFIE, AUTOGRAPH, CEREAL_EAT, HANDHELD, BLUNT_ROLL]

const TRICKS := {
	FRONTFLIP: {
		"title": "FRONTFLIP",
		"label": "FRONTFLIP",
		"kind": KIND_FLIP,
		"hand_mode": TWO_HAND,
		"duration_sec": 0.60,
		"preferred_killcam_pov": POV_THIRD,
		"prop_glb_path": "",
	},
	BACKFLIP: {
		"title": "BACKFLIP",
		"label": "BACKFLIP",
		"kind": KIND_FLIP,
		"hand_mode": TWO_HAND,
		"duration_sec": 0.60,
		"preferred_killcam_pov": POV_THIRD,
		"prop_glb_path": "",
	},
	COFFEE_SIP: {
		"title": "COFFEE SIP",
		"label": "COFFEE SIP",
		"kind": KIND_PROP,
		"hand_mode": ONE_HAND,
		"duration_sec": 0.75,
		"preferred_killcam_pov": POV_FIRST,
		"prop_glb_path": "res://assets/models/props/coffee_sip_prop.glb",
	},
	DEFIB_CHARGE: {
		"title": "DEFIB CHARGE",
		"label": "DEFIB CHARGE",
		"kind": KIND_PROP,
		"hand_mode": TWO_HAND,
		"duration_sec": 1.15,
		"preferred_killcam_pov": POV_THIRD,
		"prop_glb_path": "res://assets/models/props/defib_paddles_prop.glb",
	},
	FUSHIGI: {
		"title": "FUSHIGI",
		"label": "FUSHIGI",
		"kind": KIND_PROP,
		"hand_mode": ONE_HAND,
		"duration_sec": 1.00,
		"preferred_killcam_pov": POV_THIRD,
		"prop_glb_path": "res://assets/models/props/fushigi_ball_prop.glb",
	},
	YOYO: {
		"title": "YOYO",
		"label": "YOYO",
		"kind": KIND_PROP,
		"hand_mode": ONE_HAND,
		"duration_sec": 0.90,
		"preferred_killcam_pov": POV_THIRD,
		"prop_glb_path": "res://assets/models/props/yoyo_prop.glb",
	},
	SELFIE: {
		"title": "SELFIE",
		"label": "SELFIE",
		"kind": KIND_PROP,
		"hand_mode": ONE_HAND,
		"duration_sec": 0.80,
		"preferred_killcam_pov": POV_THIRD,
		"prop_glb_path": "res://assets/models/props/selfie_phone_prop.glb",
	},
	AUTOGRAPH: {
		"title": "AUTOGRAPH",
		"label": "AUTOGRAPH",
		"kind": KIND_PROP,
		"hand_mode": ONE_HAND,
		"duration_sec": 0.90,
		"preferred_killcam_pov": POV_FIRST,
		"prop_glb_path": "res://assets/models/props/autograph_marker_prop.glb",
	},
	CEREAL_EAT: {
		"title": "CEREAL EAT",
		"label": "CEREAL EAT",
		"kind": KIND_PROP,
		"hand_mode": TWO_HAND,
		"duration_sec": 1.20,
		"preferred_killcam_pov": POV_FIRST,
		"prop_glb_path": "res://assets/models/props/cereal_bowl_prop.glb",
	},
	HANDHELD: {
		"title": "HANDHELD",
		"label": "HANDHELD",
		"kind": KIND_PROP,
		"hand_mode": TWO_HAND,
		"duration_sec": 1.30,
		"preferred_killcam_pov": POV_FIRST,
		"prop_glb_path": "res://assets/models/props/handheld_console_prop.glb",
	},
	BLUNT_ROLL: {
		"title": "BLUNT ROLL",
		"label": "BLUNT ROLL",
		"kind": KIND_PROP,
		"hand_mode": TWO_HAND,
		"duration_sec": 1.10,
		"preferred_killcam_pov": POV_THIRD,
		"prop_glb_path": "res://assets/models/props/blunt_prop.glb",
	},
}


static func has(id: String) -> bool:
	return TRICKS.has(id)


static func get_trick(id: String) -> Dictionary:
	if not has(id):
		return {}
	return TRICKS[id]


static func ids() -> Array[String]:
	var copy: Array[String] = []
	copy.assign(ORDER)
	return copy


static func title(id: String) -> String:
	if not has(id):
		return "EMPTY"
	return str(TRICKS[id]["title"])


static func label(id: String) -> String:
	if not has(id):
		return ""
	return str(TRICKS[id]["label"])


static func kind(id: String) -> String:
	if not has(id):
		return ""
	return str(TRICKS[id]["kind"])


static func is_prop(id: String) -> bool:
	return kind(id) == KIND_PROP


static func hand_mode(id: String) -> String:
	if not has(id):
		return ""
	return str(TRICKS[id]["hand_mode"])


static func is_one_hand(id: String) -> bool:
	return hand_mode(id) == ONE_HAND


static func is_two_hand(id: String) -> bool:
	return hand_mode(id) == TWO_HAND


static func duration(id: String) -> float:
	if not has(id):
		return 0.0
	return float(TRICKS[id]["duration_sec"])


static func killcam_pov(id: String) -> String:
	if not has(id):
		return ""
	return str(TRICKS[id]["preferred_killcam_pov"])


static func prop_glb_path(id: String) -> String:
	if not has(id):
		return ""
	return str(TRICKS[id]["prop_glb_path"])


static func likes_for(duration_sec: float, mode: String) -> int:
	var mult := TWO_HAND_MULT if mode == TWO_HAND else ONE_HAND_MULT
	var raw := LIKES_PER_SECOND * duration_sec * mult / float(LIKES_ROUND_TO)
	return roundi(raw) * LIKES_ROUND_TO


static func likes(id: String) -> int:
	if not has(id):
		return 0
	return likes_for(duration(id), hand_mode(id))


static func hand_badge(id: String) -> String:
	if is_one_hand(id):
		return BADGE_ONE_HAND
	if is_two_hand(id):
		return BADGE_TWO_HAND
	return ""


static func duration_text(id: String) -> String:
	return "%.2f s" % duration(id)


static func prop_id_for_label(trick_label: String) -> String:
	for id in ids():
		if is_prop(id) and label(id) == trick_label:
			return id
	return ""
