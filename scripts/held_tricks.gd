class_name HeldTricks
extends RefCounted

## FT24B: where the hands and the props go for the signature prop tricks.
## Everything here is static data and math in CAMERA space (-Z forward, +Y up, +X right).
## A "fist" is the transform the hand's grip frame (ArmHold.grip_frame) should land on.
## t is the trick's progress, 0 to 1. clock is seconds since the trick started.

const FUSHIGI := "fushigi"
const YOYO := "yoyo"
const SELFIE := "selfie"
const AUTOGRAPH := "autograph"

# 1H tricks held in the LEFT hand. The right hand stays on the rifle.
const LEFT_HAND_TRICKS: Array[String] = [FUSHIGI, YOYO, SELFIE, AUTOGRAPH]

const ROOT_NAMES := {
	"coffee_sip": "CoffeeSipProp",
	"defib_charge": "DefibPaddlesProp",
	FUSHIGI: "FushigiBallProp",
	YOYO: "YoyoProp",
	SELFIE: "SelfiePhoneProp",
	AUTOGRAPH: "AutographMarkerProp",
}

# Same reach and return as COFFEE SIP: the hand leaves the rifle over the first 15%
# and is back on the foregrip over the last 15%. The prop waits off screen meanwhile.
const REACH_END := 0.15
const RISE_END := 0.35
const LOWER_START := 0.70
const RETURN_START := 0.85
const HAND_DOWN := Vector3(-0.10, -0.62, -0.70)
const THUMB_UP_PALM := Vector3(1.0, 0.25, -0.6)

const FUSHIGI_BALL := Vector3(-0.07, -0.07, -0.46)
const FUSHIGI_REACH := 0.085
const FUSHIGI_SWAY_DEG := 40.0

const YOYO_FIST := Vector3(-0.12, 0.03, -0.56)
const YOYO_DROP := 0.20
const YOYO_THROW := [0.35, 0.55, 0.72]
const YOYO_STRING_NODE := "YoyoString"

const SELFIE_FIST := Vector3(-0.15, -0.05, -0.40)
const SELFIE_PALM := Vector3(0.45, 0.0, 1.0)
const SELFIE_SNAP := [0.50, 0.60]

const MARKER_FIST := Vector3(-0.10, -0.05, -0.52)
const MARKER_INDEX := Vector3(0.15, 0.55, -1.0)
const MARKER_UNCAP := [0.20, 0.32]
const MARKER_SIGN := [0.32, 0.78]
const MARKER_RECAP := [0.78, 0.86]
const MARKER_CAP_OFF_Z := -0.07


static func is_left_hand(id: String) -> bool:
	return LEFT_HAND_TRICKS.has(id)


static func root_name(id: String) -> String:
	if ROOT_NAMES_2H.has(id):
		return str(ROOT_NAMES_2H[id])
	return str(ROOT_NAMES.get(id, ""))


# A fist frame: +X = palm out (toward what is held), -Z = the index side of the fist.
static func fist(pos: Vector3, palm_out: Vector3, index_dir: Vector3) -> Transform3D:
	var z := -index_dir.normalized()
	var x := palm_out - z * palm_out.dot(z)
	x = x.normalized()
	var y := z.cross(x).normalized()
	return Transform3D(Basis(x, y, z), pos)


# 0 while the prop waits below the screen, 1 while it is up.
static func lift(t: float) -> float:
	if t <= REACH_END or t >= RETURN_START:
		return 0.0
	if t < RISE_END:
		return smoothstep(REACH_END, RISE_END, t)
	if t > LOWER_START:
		return 1.0 - smoothstep(LOWER_START, RETURN_START, t)
	return 1.0


# How far the left hand is off the rifle (0 = on the foregrip, 1 = fully on the prop).
static func hold_weight(t: float) -> float:
	if t < REACH_END:
		return smoothstep(0.0, REACH_END, t)
	if t > RETURN_START:
		return 1.0 - smoothstep(RETURN_START, 1.0, t)
	return 1.0


static func _window(t: float, a: float, b: float) -> float:
	return clampf((t - a) / (b - a), 0.0, 1.0)


## Left-hand pose for a 1H trick: {"fist": Transform3D, "prop": Transform3D}, both camera space.
static func left_pose(id: String, t: float, clock: float) -> Dictionary:
	var up := lift(t)
	match id:
		FUSHIGI:
			var ball := (HAND_DOWN + Vector3(0.0, FUSHIGI_REACH, 0.0)).lerp(FUSHIGI_BALL, up)
			var sway := 0.0
			if t > RISE_END and t < LOWER_START:
				sway = sin(TAU * (t - RISE_END) / (LOWER_START - RISE_END))
			var angle := deg_to_rad(-90.0 + FUSHIGI_SWAY_DEG * sway)
			var dir := Vector3(cos(angle), sin(angle), -0.2).normalized()
			var hand := fist(ball + dir * FUSHIGI_REACH, -dir, Vector3(0.0, 0.0, -1.0))
			var spin := Basis(Vector3.UP, 0.6 * sin(clock * 6.0)) * Basis(Vector3.RIGHT, 0.25 * sin(clock * 4.0))
			return {"fist": hand, "prop": Transform3D(spin, ball)}
		YOYO:
			var pos := HAND_DOWN.lerp(YOYO_FIST, up)
			pos.y -= 0.03 * sin(PI * smoothstep(0.33, 0.45, t))
			var hand := fist(pos, THUMB_UP_PALM, Vector3.UP)
			var hang := Transform3D(Basis(Vector3(0.0, 0.0, 1.0), PI * 0.5), Vector3(0.0, 0.0, 0.05 + yoyo_drop(t)))
			return {"fist": hand, "prop": hand * hang}
		SELFIE:
			var pos := HAND_DOWN.lerp(SELFIE_FIST, up)
			var snap := _window(t, SELFIE_SNAP[0], SELFIE_SNAP[1])
			var hand := fist(pos, SELFIE_PALM, Vector3(0.05 * sin(PI * snap), 1.0, 0.15))
			# The phone sits in the palm, screen toward me (+Z), long side up.
			var phone := Transform3D(Basis(Vector3(0.0, -1.0, 0.0), Vector3(0.0, 0.0, -1.0), Vector3(1.0, 0.0, 0.0)), Vector3(0.012, 0.0, -0.035))
			return {"fist": hand, "prop": hand * phone}
		AUTOGRAPH:
			var pos := HAND_DOWN.lerp(MARKER_FIST, up)
			var u := _window(t, MARKER_SIGN[0], MARKER_SIGN[1])
			if u > 0.0 and u < 1.0:
				pos += Vector3(0.07 * u - 0.035 + 0.02 * sin(TAU * 3.0 * u), 0.022 * sin(TAU * 2.0 * u + 0.5), 0.0)
			elif u >= 1.0:
				pos += Vector3(0.035, 0.022 * sin(TAU * 2.0 + 0.5), 0.0)
			var hand := fist(pos, Vector3(1.0, 0.2, 0.2), MARKER_INDEX)
			return {"fist": hand, "prop": hand}
	return {}


static func yoyo_drop(t: float) -> float:
	if t <= YOYO_THROW[0] or t >= YOYO_THROW[2]:
		return 0.0
	if t < YOYO_THROW[1]:
		return YOYO_DROP * smoothstep(YOYO_THROW[0], YOYO_THROW[1], t)
	return YOYO_DROP * (1.0 - smoothstep(YOYO_THROW[1], YOYO_THROW[2], t))


# Cap offset along the marker (local Z). 0.002 = on, MARKER_CAP_OFF_Z = off.
static func marker_cap_z(t: float) -> float:
	if t < MARKER_UNCAP[0] or t >= MARKER_RECAP[1]:
		return 0.002
	if t < MARKER_UNCAP[1]:
		return lerpf(0.002, MARKER_CAP_OFF_Z, smoothstep(MARKER_UNCAP[0], MARKER_UNCAP[1], t))
	if t < MARKER_RECAP[0]:
		return MARKER_CAP_OFF_Z
	return lerpf(MARKER_CAP_OFF_Z, 0.002, smoothstep(MARKER_RECAP[0], MARKER_RECAP[1], t))


static func marker_signing(t: float) -> bool:
	return t >= MARKER_SIGN[0] and t < MARKER_SIGN[1]


static func selfie_flash(t: float) -> bool:
	return t >= SELFIE_SNAP[0] and t < SELFIE_SNAP[1]


# A cheap "live camera" look for the phone screen: a slow teal-to-violet pulse, white on the snap.
static func selfie_screen_color(t: float, clock: float) -> Color:
	if selfie_flash(t):
		return Color(1.0, 1.0, 1.0)
	return Color("#0EA5E9").lerp(Color("#A855F7"), 0.5 + 0.5 * sin(clock * 5.0))


## Moves the prop's own parts (yoyo spin and string, marker cap). Call after placing the prop.
static func animate_parts(id: String, prop: Node3D, t: float, clock: float) -> void:
	if prop == null:
		return
	if id == YOYO:
		var body := prop.get_node_or_null("YoyoBody") as Node3D
		if body != null:
			body.rotation = Vector3(clock * TAU * 6.0, 0.0, 0.0)
		var string := prop.get_node_or_null(YOYO_STRING_NODE) as Node3D
		if string != null:
			var length := 0.05 + yoyo_drop(t)
			string.position = Vector3(0.0, 0.0, -length * 0.5)
			string.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			string.scale = Vector3(1.0, length, 1.0)
	elif id == AUTOGRAPH:
		var cap := prop.get_node_or_null("Cap") as Node3D
		if cap != null:
			cap.position = Vector3(0.0, 0.0, marker_cap_z(t))
			cap.visible = not (t >= MARKER_UNCAP[1] and t < MARKER_RECAP[0])


## Extra nodes the game adds to a glb (or greybox) prop: the yoyo's string.
static func dress(id: String, prop: Node3D) -> void:
	if id == YOYO and prop.get_node_or_null(YOYO_STRING_NODE) == null:
		var string := MeshInstance3D.new()
		string.name = YOYO_STRING_NODE
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.0012
		mesh.bottom_radius = 0.0012
		mesh.height = 1.0
		mesh.radial_segments = 6
		mesh.rings = 1
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("#F8FAFC")
		mat.roughness = 1.0
		mesh.material = mat
		string.mesh = mesh
		prop.add_child(string)


## Greybox stand-ins with the same node names, used only if a glb is missing.
static func greybox(id: String) -> Node3D:
	if is_two_hand_held(id):
		return greybox_2h(id)
	var root: Node3D = Node3D.new()
	root.name = root_name(id)
	match id:
		FUSHIGI:
			root.add_child(PlayerController._kit_sphere("Ball", 0.05, Color("#BFDBFE"), Vector3.ZERO))
		YOYO:
			var body := PlayerController._kit_cylinder("YoyoBody", 0.028, 0.028, 0.04, "#EF4444", Vector3.ZERO)
			body.rotation_degrees = Vector3(0.0, 0.0, 90.0)
			var holder := Node3D.new()
			holder.name = "YoyoBody"
			body.name = "Disc"
			holder.add_child(body)
			root.add_child(holder)
			var attach := Node3D.new()
			attach.name = "StringAttach"
			root.add_child(attach)
		SELFIE:
			root.add_child(PlayerController._knife_box("Body", Vector3(0.072, 0.15, 0.008), "#1F2937", Vector3(0.0, 0.0375, 0.0)))
			var screen := PlayerController._knife_box("Screen", Vector3(0.066, 0.14, 0.001), "#0EA5E9", Vector3(0.0, 0.0375, 0.0045))
			root.add_child(screen)
		AUTOGRAPH:
			root.add_child(PlayerController._knife_box("Body", Vector3(0.013, 0.013, 0.13), "#111827", Vector3(0.0, 0.0, 0.025)))
			root.add_child(PlayerController._knife_box("Cap", Vector3(0.015, 0.015, 0.047), "#111827", Vector3(0.0, 0.0, -0.022)))
			var tip := Node3D.new()
			tip.name = "MarkerTip"
			tip.position = Vector3(0.0, 0.0, -0.0405)
			root.add_child(tip)
	dress(id, root)
	return root


# ---------------------------------------------------------------- FT24B2: 2H tricks
# The rifle is put away and the TrickArms copy (FT24P) holds the prop with both hands.

const CEREAL_EAT := "cereal_eat"
const HANDHELD := "handheld"
const BLUNT_ROLL := "blunt_roll"
const TWO_HAND_TRICKS: Array[String] = [CEREAL_EAT, HANDHELD, BLUNT_ROLL]
const ROOT_NAMES_2H := {
	CEREAL_EAT: "CerealBowlProp",
	HANDHELD: "HandheldConsoleProp",
	BLUNT_ROLL: "BluntProp",
}
const TWO_RISE_END := 0.20
const TWO_FALL_START := 0.85
const TWO_LOW := Vector3(0.0, -0.50, 0.0)

const BOWL_FIST := Vector3(-0.10, -0.25, -0.44)
const SPOON_GRIP := 0.035
const SPOON_HEAD := 0.125
const SPOON_MOUTH := Vector3(0.0, -0.08, -0.24)
const SPOON_SCOOPS := [[0.20, 0.52], [0.52, 0.84]]

const CONSOLE_CENTER := Vector3(0.0, -0.15, -0.40)
const CONSOLE_TILT_DEG := 25.0
const CONSOLE_GRIP_X := 0.092
const CONSOLE_SHOT := [0.25, 0.80]

const BLUNT_FIST := Vector3(0.10, -0.15, -0.48)
const BLUNT_INDEX := Vector3(-1.0, 0.1, -0.15)
const BLUNT_MOUTH := Vector3(0.05, -0.15, -0.34)
const BLUNT_ROLL_END := 0.55
const BLUNT_HIT := [0.55, 0.70, 0.80]


static func is_two_hand_held(id: String) -> bool:
	return TWO_HAND_TRICKS.has(id)


# 0 while the blunt is being rolled, 1 while it is at my mouth for the hit.
static func blunt_hit(t: float) -> float:
	if t < BLUNT_HIT[0]:
		return 0.0
	var into := smoothstep(BLUNT_HIT[0], BLUNT_HIT[1], t)
	var out := 1.0 - smoothstep(BLUNT_HIT[2], TWO_FALL_START, t)
	return into * out


static func two_lift(t: float) -> float:
	if t < TWO_RISE_END:
		return smoothstep(0.0, TWO_RISE_END, t)
	if t > TWO_FALL_START:
		return 1.0 - smoothstep(TWO_FALL_START, 1.0, t)
	return 1.0


# 0 = spoon in the bowl, 1 = spoon at my mouth.
static func spoon_up(t: float) -> float:
	for scoop in SPOON_SCOOPS:
		var u := _window(t, scoop[0], scoop[1])
		if u > 0.0 and u < 1.0:
			if u < 0.35:
				return smoothstep(0.0, 0.35, u)
			if u < 0.55:
				return 1.0
			return 1.0 - smoothstep(0.55, 1.0, u)
	return 0.0


static func ember_glow(t: float) -> float:
	if t < BLUNT_HIT[0] or t > BLUNT_HIT[2] + 0.1:
		return 0.15
	if t < BLUNT_HIT[1]:
		return lerpf(0.15, 1.0, smoothstep(BLUNT_HIT[0], BLUNT_HIT[1], t))
	if t < BLUNT_HIT[2]:
		return 1.0
	return lerpf(1.0, 0.15, smoothstep(BLUNT_HIT[2], BLUNT_HIT[2] + 0.1, t))


## Both hands for a 2H trick: {"left", "right", "prop"} (+ "spoon" for CEREAL EAT), camera space.
static func two_hand_pose(id: String, t: float, clock: float) -> Dictionary:
	var low := TWO_LOW * (1.0 - two_lift(t))
	match id:
		CEREAL_EAT:
			var left := fist(BOWL_FIST + low, Vector3(0.0, 1.0, 0.2), Vector3(0.3, 0.0, -1.0))
			var bowl_off := Transform3D(Basis(Vector3(0.0, -1.0, 0.0), Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0)), Vector3(0.035, 0.0, 0.0))
			var bowl := left * bowl_off
			var in_bowl := bowl.origin + Vector3(0.0, 0.045, 0.0)
			var lift_amount := spoon_up(t)
			var head := in_bowl.lerp(SPOON_MOUTH, lift_amount)
			var index_dir := Vector3(-0.6, -0.6, -0.25).lerp(Vector3(-0.5, 0.35, 0.8), lift_amount).normalized()
			var right := fist(head - index_dir * SPOON_HEAD, Vector3(0.0, 1.0, 0.1), index_dir)
			# Spoon: its handle end is its origin and it runs along its local -X.
			var spoon_off := Transform3D(Basis(Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0)), Vector3(0.0, 0.0, SPOON_GRIP))
			return {"left": left, "right": right, "prop": bowl, "spoon": right * spoon_off}
		HANDHELD:
			var c := CONSOLE_CENTER + low + Vector3(0.0, 0.004 * sin(clock * TAU * 5.0), 0.0)
			var basis := Basis(Vector3.RIGHT, deg_to_rad(-CONSOLE_TILT_DEG))
			var console := Transform3D(basis, c)
			var up := basis * Vector3.UP
			var fwd := basis * Vector3(0.0, 0.0, -1.0)
			var lpos := console * Vector3(-CONSOLE_GRIP_X, -0.012, -0.004)
			var rpos := console * Vector3(CONSOLE_GRIP_X, -0.012, -0.004)
			var left := fist(lpos, basis * Vector3.RIGHT + fwd * 0.3, up)
			var right := fist(rpos, basis * Vector3.LEFT + fwd * 0.3, up)
			return {"left": left, "right": right, "prop": console}
		BLUNT_ROLL:
			var hit := blunt_hit(t)
			var pos := BLUNT_FIST.lerp(BLUNT_MOUTH, hit) + low
			var index_dir := BLUNT_INDEX.lerp(Vector3(-0.15, -0.1, -1.0), hit).normalized()
			var right := fist(pos, Vector3(0.0, 1.0, 0.3), index_dir)
			var blunt := right * Transform3D(Basis(Vector3(0.0, 0.0, 1.0), clock * TAU * 3.0 if t < BLUNT_ROLL_END else 0.0), Vector3(0.0, 0.0, -0.03))
			# The left fist cups the middle of the blunt and rubs back and forth, then drops away for the hit.
			var mid := right * Vector3(0.0, 0.0, -0.07)
			var rub := 0.02 * sin(clock * TAU * 3.0)
			var away := smoothstep(BLUNT_ROLL_END - 0.05, BLUNT_ROLL_END + 0.1, t)
			var lpos := mid + Vector3(0.0, -0.04, 0.0) + index_dir * rub + TWO_LOW * away
			var left := fist(lpos, Vector3(0.3, 1.0, 0.0), Vector3(-0.2, 0.0, -1.0))
			return {"left": left, "right": right, "prop": blunt}
	return {}


static func two_root_name(id: String) -> String:
	return str(ROOT_NAMES_2H.get(id, ""))


static func greybox_2h(id: String) -> Node3D:
	var root := Node3D.new()
	root.name = two_root_name(id)
	match id:
		CEREAL_EAT:
			root.add_child(PlayerController._kit_cylinder("Bowl", 0.075, 0.05, 0.06, "#F8FAFC", Vector3(0.0, 0.03, 0.0)))
			var spoon := PlayerController._knife_box("Spoon", Vector3(0.16, 0.01, 0.025), "#CBD5E1", Vector3(0.12, 0.066, 0.0))
			root.add_child(spoon)
		HANDHELD:
			root.add_child(PlayerController._knife_box("Body", Vector3(0.17, 0.08, 0.022), "#7C3AED", Vector3.ZERO))
			root.add_child(PlayerController._knife_box("Screen", Vector3(0.064, 0.046, 0.001), "#111827", Vector3(0.0, 0.005, 0.0115)))
		BLUNT_ROLL:
			root.add_child(PlayerController._knife_box("Wrap", Vector3(0.012, 0.012, 0.107), "#78350F", Vector3(0.0, 0.0, -0.024)))
			root.add_child(PlayerController._kit_sphere("Ember", 0.005, Color("#F97316"), Vector3(0.0, 0.0, -0.0779)))
	return root
