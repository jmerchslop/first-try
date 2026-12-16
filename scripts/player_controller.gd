class_name PlayerController
extends CharacterBody3D

## First-person body, pinpoint sniper, and drop teleports.

const WALK_SPEED := 6.0
const JUMP_VELOCITY := 6.0
const GROUND_ACCEL := 80.0
const AIR_ACCEL := 10.0
const EYE_HEIGHT := 1.6
const SPREAD := 0.0
const FIRE_RANGE_M := 200.0
const FIRE_INTERVAL_S := 0.70
const PIERCE_MAX_TARGETS := 4
const WALLBANG_MAX_LAYERS := 1
const RICOCHET_MAX_BOUNCES := 1
const RICOCHET_TRACER_SECONDS := 0.30
const COLLATERAL_MIN := 2
const TRACER_SECONDS := 0.10
const PITCH_LIMIT_DEG := 89.0
const WORLD_MASK := 1
const SNIPER_VIEWMODEL_SCENE := preload("res://assets/models/weapons/sniper_viewmodel.glb")
const PISTOL_VIEWMODEL_SCENE := preload("res://assets/models/weapons/pistol_viewmodel.glb")
# Hip viewmodel, in Camera3D space (+X right, +Y up, -Z forward), metres and degrees.
# The glb is already in metres. Scale stays 1. The grip is the root and the barrel points -Z.
const VIEWMODEL_POSITION := Vector3(0.26, -0.28, -0.85)
const VIEWMODEL_ROTATION_DEG := Vector3(4.0, 0.0, 0.0)
const VIEWMODEL_SCALE := 1.0
# The gun draws with its own fixed vertical FOV, so the FOV slider (70-120) never resizes it.
const VIEWMODEL_FOV := 50.0
# Pulls the gun's depth toward the camera so walls never cut through it.
const VIEWMODEL_Z_CLIP_SCALE := 0.50
const PLAYER_BODY_PATH := "res://assets/models/characters/player_body.glb"
const PLAYER_ARMS_PATH := "res://assets/models/characters/player_arms_viewmodel.glb"
const PLAYER_BODY_ROOT_NODE := "PlayerBody"
const PLAYER_ARMS_ROOT_NODE := "PlayerArms"
const PLAYER_ARMS_ANCHOR_NODE := "GunAnchor_Sniper"
# Must stay zero. A downward nudge pulls the gloves off the handguard and the grip.
const PLAYER_ARMS_OFFSET := Vector3.ZERO
# Muzzle empty, in the viewmodel's own space. The bore points down local -Z.
const MUZZLE_LOCAL := Vector3(0.0, 0.092, -0.850)
const SWAP_ANIM_S := 0.30
const SWAP_ONE_WAY_S := 0.15
const SWAP_BOUNCE_S := 0.04
const PISTOL_POSITION := Vector3(0.14, -0.15, -0.52)
const PISTOL_ROTATION_DEG := Vector3(6.0, 12.0, 0.0)
const PISTOL_HOLSTER_DROP_M := 0.40
# Downward drop that takes the rifle off the bottom of the 50 degree viewmodel view.
const SWAP_DIP_Y_M := 0.50
const SWAP_DIP_PITCH_DEG := 32.0
const SWAP_RIFLE_HIDE_DIP := 0.80
const GADGET_RAISE_S := 0.25
const GADGET_LOWER_S := 0.20
const GADGET_HOLD_MAX_S := 2.0
const GADGET_POSITION := Vector3(0.14, -0.12, -0.42)
const GADGET_ROTATION_DEG := Vector3(14.0, 12.0, -10.0)
const GADGET_HOLSTER_DROP_M := 0.40
const GADGET_VIEWMODEL_PATH := "res://assets/models/gadgets/throwing_knife_viewmodel.glb"
const GADGET_ROOT_NODE := "KnifeViewmodel"
const GADGET_THROW_LOCK_S := 0.45
const HIT_STOP_S := 0.50
const REPLAY_SLOW_SPEED := 0.25
const REPLAY_SLOW_BEFORE_FRAMES := 15
const REPLAY_SLOW_AFTER_FRAMES := 30
const KNIFE_CAM_BACK_M := 1.35
const KNIFE_CAM_UP_M := 0.35
const KNIFE_CAM_LOOK_AHEAD_M := 2.0
const KNIFE_CAM_WALL_PAD_M := 0.15
const KNIFE_CAM_BLEND_FRAMES := 6
const KNIFE_CAM_SETTLE_FRAMES := 10

static var force_killcam_auto_for_tests := false
static var force_quota_run_for_tests := false
static var force_progression_for_tests := false
## FT27D: headless cannot capture the mouse, so a test can say it is captured to exercise the fire button.
static var force_captured_for_tests := false
const INSPECT_ANIM_S := 0.60
const INSPECT_FIRE_LOCK_S := 0.25
const INSPECT_POS := Vector3(-0.16, 0.11, -0.04)
const INSPECT_ROT_DEG := Vector3(-6.0, 34.0, -14.0)
const PAUSE_TAP_FLASH_S := 0.15
const LADDER_HANG_MAX_S := 1.2
const LADDER_HANG_OFFSET_M := 0.55
const LADDER_SIDE_CLAMP_M := 0.3
const LADDER_LURCH_LOCK_S := 0.10
const LADDER_LURCH_PUSH_MPS := 5.0
const LADDER_LURCH_UP_MPS := 3.0
const FLIPS_UNLOCKED := true
const DEV_DROP_KEYS := false
const KIT_SLOT_KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4]
const KIT_SLOT_BUTTONS: Array[JoyButton] = [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]
const FLIP_DURATION_S := 0.60
const FLIP_RECOVER_S := 0.25
const FLIP_STEADY_NOD_DEG := 12.0
# Real prop poses. The greybox path ignores these and keeps the old floating motion.
const COFFEE_GLB_UPRIGHT_DEG := 90.0
const COFFEE_GLB_TOP := Vector3(-0.12, -0.06, -0.38)
const DEFIB_GLB_TOUCH_X := 0.0775
const DEFIB_GLB_APART_X := 0.20
const DEFIB_GLB_APART_YAW_DEG := 55.0
const DEFIB_GLB_TOUCH_YAW_DEG := 90.0
const DEFIB_GLB_SPARK_RADIUS := 0.03
const DEFIB_GLB_TOP_Y := -0.14
const DEFIB_GLB_DEPTH := -0.70
# Camera space, from the elbow toward a shoulder that sits off screen.
## FT26C: the killcam camera has to be this far out of the eyes (0 to 1) before the props leave the
## first-person arms and go to the body's hands, so the first-person view is left alone at the very start.
const THIRD_HOLD_FROM := 0.12
const LEFT_SHOULDER_DIR := Vector3(-0.35, -0.75, 0.55)
const RIGHT_SHOULDER_DIR := Vector3(0.35, -0.75, 0.55)
# Coffee Sip, as fractions of the 0.75 s trick.
const COFFEE_REACH_END := 0.15
const COFFEE_RISE_END := 0.40
const COFFEE_TILT_IN := 0.46
const COFFEE_TILT_OUT := 0.60
const COFFEE_LOWER_START := 0.65
const COFFEE_RETURN_START := 0.85
const COFFEE_HAND_DOWN := Vector3(-0.10, -0.62, -0.70)
const COFFEE_HAND_SIP := Vector3(-0.10, -0.10, -0.50)
const COFFEE_HAND_SIDE := Vector3(1.0, 0.25, -0.6)
const COFFEE_CUP_IN_FIST := 0.035
const COFFEE_CUP_ALONG := -0.05
const COFFEE_SIP_TILT_DEG := 38.0
const COFFEE_RIFLE_SAG := Vector3(0.0, -0.03, 0.0)
const COFFEE_RIFLE_ROLL_DEG := -6.0
const DEFIB_LEFT_ROLL_DEG := -60.0
const DEFIB_RIGHT_ROLL_DEG := -60.0
const TRICK_ARMS_NODE := "TrickArms"

signal clip_changed
signal profile_changed
signal warm_up_shot(collider: Object)

var confirmed_hits_serial: int = 0
var last_collider_name: String = ""
var last_shot_kill_names: PackedStringArray = PackedStringArray()
var last_shot_end: Vector3 = Vector3.ZERO
var shot_passed_wallbang: bool = false
var shot_bounced: bool = false
var last_bounce_point: Vector3 = Vector3.ZERO
var last_bounce_dir: Vector3 = Vector3.ZERO
var ladder_release_reason: String = ""
var warm_up_active := false
var warm_up_can_fire := false

var _clip := ClipState.new()
var _camera_pivot: Node3D
var _camera: Camera3D
var _tracer: MeshInstance3D
var _tracer_bounce: MeshInstance3D
var _spawns: Array[Marker3D] = []
var _gravity: float = 9.8
var _pitch: float = 0.0
var _kick: float = 0.0
var _cooldown: float = 0.0
var _tracer_left: float = 0.0
var _ads: bool = false
var _booted: bool = false
var _rifle: Node3D
var _arms: Node3D
var _body: Node3D
var character_id: String = CharacterRoster.DEFAULT_ID
var _pistol: Node3D
var _gadget: Node3D
var _gadget_state := "NONE"
var _gadget_dip_now := 0.0
var _gadget_raise_left := 0.0
var _gadget_hold_s := 0.0
var _gadget_spent := false
var _throw_lock_left := 0.0
var _fire_latched := false
var _thrown: ThrownKnife
var _replay_knife: Node3D
var _live_knife_shown := false
var _knife_cam: Camera3D
var _knife_cam_on := false
var _knife_cam_remembered: Camera3D
var _knife_follow := false
var _knife_follow_first := -1
var _knife_cam_poses: Array[Transform3D] = []
var _pov_cam: Camera3D
var _pov_cam_on := false
var _pov_cam_remembered: Camera3D
var _pov_trick := ""
var _pov_trick_start := -1
var _pov_late_end := -1
var _pov_signature := KillcamPov.POV_FIRST
var _pov_weight := 0.0
var _pov_body_shown := false
var _pov_hidden: Array[Node3D] = []
var _replay_kit_shown := false
var _body_anim: BodyAnimator
var _body_pose := BodyPose.REST
var _lens: LensSignature
var _screens: PropScreens
var _handheld_screen_mat: StandardMaterial3D
var _handheld_live_tex: Texture2D
var _handheld_showing_snap := false
var _selfie_showing_photo := false
var _selfie_was_snapped := false
var _killcam := KillcamRecorder.new()
var _run := LikeQuotaRun.new()
var _profile := CreatorProfile.new()
var profile_path: String = CreatorProfile.LIVE_PATH
var _last_banked := 0
var _hit_stop_left := 0.0
var _replaying := false
var _replay_frames: Array[Dictionary] = []
var _replay_index := 0
var _replay_cursor := 0.0
var _replay_kill_index := -1
var _replay_marked_upto := -1
var _replay_frame: Dictionary = {}
var _live_pose: Dictionary = {}
var _pending_kill_record := false
var _kill_downs: PackedStringArray = PackedStringArray()
var _tricks := TrickTracker.new()
var _combo_sounds: ComboSounds
var _sniper_sounds: SniperSounds
## FT28A: the fire take (1 to 3) of the shot that scored this clip's kill, so the killcam replays the same sound.
## 0 means the kill was not a sniper shot (a thrown knife), and the killcam plays no shot.
var _killcam_shot_take := 0
var _last_shot_take := 0
var _kill_from_knife := false
var _replay_shot_played := false
## FT27D: seconds since the last shot while the recoil is running, -1 when the gun is still.
var _recoil_s: float = -1.0
var _fire_was_down := false
var _bolt: Node3D
var _bolt_rest := Vector3.ZERO
var _right_arm_on_bolt := false
var last_dry_reason := ""
var _combo_seen: int = 0
var _last_yaw: float = 0.0
var _yaw_seeded: bool = false
var _ads_hold_s: float = 0.0
var _swap_clock_s: float = 0.0
var _swap_left_s: float = 0.0
var _swap_first_tap_s: float = -1.0
var _weapon_pistol := false
var _swap_from_dip := 0.0
var _swap_to_dip := 0.0
var _swap_span_s := 0.0
var _yy_arm_clock := -1.0
var _swap_key_down: bool = false
var _swap_last_accept_clock: float = -1.0
var swap_presses_accepted: int = 0
var swap_presses_dropped: int = 0
var _inspect_left_s: float = 0.0
var _hang_ladder: Node3D = null
var _hang_left: float = 0.0
var _used_ladders: Array[String] = []
var _flip_front: bool = true
var _flip_left: float = 0.0
var _flip_offset: float = 0.0
var _flip_steady: bool = false
var _flip_twist_deg: float = 0.0
var _flip_recover_left: float = 0.0
var _kit_trick_id := ""
var _kit_trick_left := 0.0
var _kit_trick_clock := 0.0
var _kit_props: Node3D
var _prop_nodes := {}
var _trick_arms: Node3D
var _trick_arms_path := ""
var _third_parts: Array = []
var _third_rifle: Node3D
var _third_rifle_scale := 1.0
var _left_arm_posed := false
var _selfie_screen: StandardMaterial3D
var _ember_material: StandardMaterial3D
var _handheld_view: SubViewport
var _pause_tap_clock: float = -1.0
var _pause_flash_start: float = -1.0
var _pause_flash_closed: bool = true
var _had_aim_trick: bool = false
var _fast_yaw: bool = false
var _last_trick_clock: float = 0.0
var _air_start_clock: float = 0.0
var _shot_hold: bool = false
var _draining: bool = false
var _drain_origin_raw: float = 0.0
var _drain_origin_shown: float = 0.0
var _frozen_base_lost: float = 0.0
var _frozen_mult_steps: int = 0
var _snap_loss: float = 0.0
var _snap_steps: int = 0
var _snap_draining: bool = false


static func shot_direction(forward: Vector3) -> Vector3:
	# Pinpoint: spread stays 0, so the ray is the camera forward with no random cone.
	if not is_zero_approx(SPREAD):
		push_error("fire_sniper spread must be 0.0")
	return forward.normalized()


static func ads_fov_for(base_fov: float) -> float:
	return maxf(30.0, base_fov * 0.40)


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = WORLD_MASK
	floor_snap_length = 0.25
	floor_max_angle = deg_to_rad(50.0)
	_camera_pivot = get_node("CameraPivot") as Node3D
	_camera = get_node("CameraPivot/Camera3D") as Camera3D
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	_build_rifle()
	_build_arms()
	_build_body()
	_build_pistol()
	_build_gadget()
	_build_kit_props()
	_build_tracer()
	_build_combo_sounds()
	_build_sniper_sounds()
	FirstTrySettings.live.settings_changed.connect(_on_settings_changed)
	_on_settings_changed()


func _build_combo_sounds() -> void:
	_combo_sounds = ComboSounds.new()
	_combo_sounds.name = "ComboSounds"
	add_child(_combo_sounds)


func combo_sounds() -> ComboSounds:
	return _combo_sounds


func _build_sniper_sounds() -> void:
	_sniper_sounds = SniperSounds.new()
	_sniper_sounds.name = "SniperSounds"
	add_child(_sniper_sounds)


func sniper_sounds() -> SniperSounds:
	return _sniper_sounds


## FT27D: a real shot just left the rifle (Warm Up too). Sound first, then the kick. The shot itself was already aimed.
func _on_shot_fired() -> void:
	if _sniper_sounds != null:
		_sniper_sounds.play_fire()
		# FT28A: remember which take this shot used. A kill is recorded on the next step, so the kill shot's take is the last one.
		_last_shot_take = _sniper_sounds.last_fire_take
	_recoil_s = 0.0
	_tick_recoil(0.0)


## FT27D: advances the kick, the settle and the bolt cycle. Called every physics step the player is live.
func _tick_recoil(delta: float) -> void:
	if _recoil_s < 0.0:
		return
	_recoil_s += delta
	if not SniperRecoil.active(_recoil_s):
		_clear_recoil()
		return
	_kick = SniperRecoil.camera_kick_rad(_recoil_s, _ads)
	_apply_camera_pose()
	_pose_rifle()


func recoil_seconds() -> float:
	return _recoil_s


func recoil_active() -> bool:
	return _recoil_s >= 0.0


## Everything back to still: camera, gun, bolt, and no bolt sound waiting.
func _clear_recoil() -> void:
	_recoil_s = -1.0
	_kick = 0.0
	if _sniper_sounds != null:
		_sniper_sounds.cancel_bolt()
	_apply_camera_pose()
	_pose_rifle()


func _ensure_bolt() -> void:
	if _bolt != null and is_instance_valid(_bolt):
		return
	if _rifle == null:
		return
	_bolt = _rifle.find_child("Rifle_Bolt", true, false) as Node3D
	if _bolt != null:
		_bolt_rest = _bolt.position


## The bolt handle lifts (turns about the barrel line), slides back, comes forward and turns down.
func _pose_bolt(t: float) -> void:
	_ensure_bolt()
	if _bolt == null:
		return
	_bolt.position = _bolt_rest + Vector3(0.0, 0.0, SniperRecoil.bolt_slide_m(t))
	_bolt.rotation.z = deg_to_rad(SniperRecoil.bolt_lift_deg(t))


## Where the rifle node goes, kick and bolt work included. Both _apply_swap_pose and the recoil tick use this.
func _pose_rifle() -> void:
	if _rifle == null:
		return
	var dip := _weapon_dip()
	var look := inspect_dip()
	_rifle.position = VIEWMODEL_POSITION + Vector3(0.0, -SWAP_DIP_Y_M * dip, 0.0) + INSPECT_POS * look
	_rifle.rotation_degrees = VIEWMODEL_ROTATION_DEG + Vector3(-SWAP_DIP_PITCH_DEG * dip, 0.0, 0.0) + INSPECT_ROT_DEG * look
	var hold := left_hold_weight()
	_rifle.position += COFFEE_RIFLE_SAG * hold
	_rifle.rotation_degrees.z += COFFEE_RIFLE_ROLL_DEG * hold
	var t := _recoil_s if _recoil_s >= 0.0 else -1.0
	if t >= 0.0:
		_rifle.position += SniperRecoil.view_position(t)
		_rifle.rotation_degrees.x += SniperRecoil.view_pitch_deg(t)
		_rifle.rotation_degrees.z += SniperRecoil.view_roll_deg(t)
	_pose_bolt(t)
	_pose_bolt_hand(t)


## FT27E: the right glove leaves the grip, works the bolt knob, and is back on the grip by the end of the cycle.
## t < 0 (no recoil running) puts the right arm back to its imported pose on the grip.
func _pose_bolt_hand(t: float) -> void:
	var sk := rifle_arms_skeleton()
	if sk == null or not ArmHold.has_arm(sk, "Right"):
		_right_arm_on_bolt = false
		return
	var w := BoltHand.weight(t)
	if w <= 0.0 or _bolt == null:
		if _right_arm_on_bolt:
			ArmHold.reset_arm(sk, "Right")
			_right_arm_on_bolt = false
		return
	var sk_in_rifle := _in_rifle_space(sk)
	var rest_hand := sk.get_bone_global_rest(sk.find_bone("RightHand"))
	var grip := ArmHold.grip_frame(sk, "Right")
	var grip_fist := sk_in_rifle * rest_hand * grip
	var bolt_rest := _in_rifle_space(_bolt.get_parent() as Node3D) * Transform3D(Basis.IDENTITY, _bolt_rest)
	var fist := BoltHand.fist_at(grip_fist, bolt_rest, t)
	var hand := sk_in_rifle.affine_inverse() * fist * grip.affine_inverse()
	var rest_up := sk.get_bone_global_rest(sk.find_bone("RightUpperArm")).origin
	var rest_lo := sk.get_bone_global_rest(sk.find_bone("RightLowerArm")).origin
	ArmHold.place_hand(sk, "Right", hand, (rest_up - rest_lo).normalized())
	_right_arm_on_bolt = true


## A node's transform in the Rifle node's own space, from the local transforms (no global update needed).
func _in_rifle_space(node: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != _rifle:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf


## FT27E: true while the right glove is off the grip working the bolt.
func right_arm_on_bolt() -> bool:
	return _right_arm_on_bolt


## FT27D: why pressing fire right now earns a dry click instead of a shot. "" means no click.
## Only real lock-outs click: the run is over, a flip is running or recovering, or a two-hand trick has the rifle stowed.
## Waiting out the 0.70 s between shots, the pistol, a paused game and a not-yet-booted game stay silent.
func dry_fire_reason() -> String:
	if not _booted or _camera == null:
		return ""
	if get_tree() != null and get_tree().paused:
		return ""
	if warm_up_active:
		if not warm_up_can_fire:
			return "warm_up_closed"
	elif not _clip.can_fire():
		return "clip_over"
	if _cooldown > 0.0:
		return ""
	if _swap_left_s > 0.0 or _weapon_pistol:
		return ""
	if flip_fire_locked():
		return "flip"
	if kit_trick_fire_locked():
		return "trick"
	return ""


## Called when a press of fire was refused. Plays the click once per press.
func _dry_fire_click() -> bool:
	var reason := dry_fire_reason()
	if reason == "" or _sniper_sounds == null:
		return false
	last_dry_reason = reason
	return _sniper_sounds.play_dry()


func _mouse_captured() -> bool:
	return force_captured_for_tests or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


## True only on the physics step where the fire button went down.
func _fire_press_edge() -> bool:
	var down := Input.is_action_pressed("fire")
	var edge := down and not _fire_was_down
	_fire_was_down = down
	return edge


## Used by the Settings menu so I can hear the chosen set and volume.
func play_combo_preview() -> void:
	if _combo_sounds != null:
		_combo_sounds.play_step(1)


## One stinger each time a new trick joins the chain. The same trick twice in a row stays silent.
## This runs before the early returns, so a Bounce or Wallbang that kills on the same frame is heard too.
func _sync_combo_sound() -> void:
	var ids := _tricks.chain_ids()
	var count := ids.size()
	if count > _combo_seen and _combo_sounds != null:
		var is_repeat := count >= 2 and ids[count - 1] == ids[count - 2]
		if not is_repeat:
			_combo_sounds.play_step(count)
	_combo_seen = count


func boot() -> void:
	_cache_spawns()
	_booted = true
	load_profile()
	teleport_to_drop(1)
	_capture_mouse()


func get_clip() -> ClipState:
	return _clip


func clip_status_text() -> String:
	return _clip.status_text()


func clip_kills() -> int:
	return _clip.kills


func clip_shots() -> int:
	return _clip.shots


func drop_label() -> String:
	var index := _clip.active_drop
	if index >= 1 and index <= _spawns.size() and _spawns[index - 1].has_meta("spawn_name"):
		return spawn_title(index)
	return _clip.drop_label()


func spawn_markers() -> Array[Marker3D]:
	return _spawns


func spawn_title(index: int) -> String:
	if index < 1 or index > _spawns.size():
		return "DROP %d" % index
	var marker := _spawns[index - 1]
	if not marker.has_meta("spawn_name"):
		return "DROP %d" % index
	var height := roundi(marker.global_position.y)
	var difficulty := ""
	if marker.has_meta("difficulty"):
		difficulty = str(marker.get_meta("difficulty"))
	return "%d  %s %dM  %s" % [index, str(marker.get_meta("spawn_name")), height, difficulty]


func is_clip_ready() -> bool:
	return _clip.state == ClipState.State.READY


func is_ads() -> bool:
	if _replaying and _replay_frame.has("ads"):
		return bool(_replay_frame["ads"])
	return _ads


func set_ads_held(held: bool) -> void:
	if held and (_weapon_pistol or kit_trick_two_hand()):
		return
	if held != _ads:
		_ads_hold_s = 0.0
	_ads = held
	if held:
		_cancel_inspect()
		_clear_gadget()
	_apply_fov()


func apply_yaw_degrees(delta_deg: float) -> void:
	rotation.y = wrapf(rotation.y + deg_to_rad(delta_deg), -PI, PI)
	_tricks.set_airborne(_clip.state == ClipState.State.AIRBORNE)
	_take_drain_snap()
	_tricks.add_yaw_degrees(delta_deg)
	if _tricks.take_switchback_pulse():
		_commit_trick()
	elif _draining:
		_push_drain()
	_seed_yaw()


func inspect_pressed() -> void:
	if get_tree() != null and get_tree().paused:
		return
	if kit_trick_active():
		return
	if gadget_out():
		return
	if _ads or _inspect_left_s > 0.0 or _swap_left_s > 0.0 or _weapon_pistol:
		return
	if _clip.round_over or _clip.state == ClipState.State.LANDED:
		return
	_inspect_left_s = INSPECT_ANIM_S
	var airborne := _clip.state == ClipState.State.AIRBORNE
	_tricks.set_airborne(airborne)
	if airborne:
		_take_drain_snap()
		if _tricks.register_inspect():
			_commit_trick()
	_apply_swap_pose()


func inspect_running() -> bool:
	return _inspect_left_s > 0.0


func inspect_dip() -> float:
	if _inspect_left_s <= 0.0:
		return 0.0
	var progress := 1.0 - _inspect_left_s / INSPECT_ANIM_S
	return sin(PI * progress)


func gadget_out() -> bool:
	return _gadget_state != "NONE"


func gadget_state() -> String:
	return _gadget_state


func gadget_dip() -> float:
	return _gadget_dip_now


func gadget_node() -> Node3D:
	return _gadget


func gadget_ready() -> bool:
	return _gadget_state == "READY" and is_equal_approx(_gadget_dip_now, 1.0)


func gadget_spent() -> bool:
	return _gadget_spent


func gadget_fire_locked() -> bool:
	return gadget_out() or _throw_lock_left > 0.0


func throw_knife() -> void:
	if not _booted or (get_tree() != null and get_tree().paused):
		return
	if not gadget_ready() or _gadget_spent:
		return
	if _ads or is_flipping() or kit_trick_active():
		return
	if _clip.state == ClipState.State.LANDED or _clip.round_over:
		return
	_gadget_spent = true
	_fire_latched = true
	_throw_lock_left = GADGET_THROW_LOCK_S
	# The hand is empty at once. The rifle still comes back over the usual lower.
	_gadget_state = "LOWERING"
	_spawn_thrown_knife()
	var airborne := _clip.state == ClipState.State.AIRBORNE
	_tricks.set_airborne(airborne)
	if airborne:
		_take_drain_snap()
		if _tricks.register_gadget_throw():
			_commit_trick()
	clip_changed.emit()
	_apply_swap_pose()


func _spawn_thrown_knife() -> void:
	_free_thrown_knife()
	var knife := ThrownKnife.new()
	knife.name = "ThrownKnife"
	get_parent().add_child(knife)
	var forward := -_camera.global_transform.basis.z
	knife.launch(_camera.global_position, forward, _gravity, get_rid())
	knife.thrower = self
	_thrown = knife


func thrown_knife_node() -> ThrownKnife:
	if _thrown != null and is_instance_valid(_thrown):
		return _thrown
	return null


func replay_knife_node() -> Node3D:
	return _replay_knife


func knife_hit_target(dummy: TargetDummy) -> bool:
	if not _booted or dummy == null or dummy.is_down():
		return false
	if _clip.state == ClipState.State.LANDED or _clip.round_over:
		return false
	var airborne := _clip.state == ClipState.State.AIRBORNE
	dummy.mark_hit()
	_clip.register_kill_shot(1)
	_hold_drain()
	_cancel_inspect()
	close_pause_flash()
	_tricks.set_airborne(airborne)
	_tricks.settle_knife_kill()
	_kill_from_knife = true
	_resolve_quota_kill()
	last_shot_kill_names = PackedStringArray([dummy.name])
	confirmed_hits_serial += 1
	_kill_downs = PackedStringArray([dummy.name])
	_pending_kill_record = true
	clip_changed.emit()
	return true


func _free_thrown_knife() -> void:
	if _thrown == null:
		return
	if is_instance_valid(_thrown):
		var parent := _thrown.get_parent()
		if parent != null:
			parent.remove_child(_thrown)
		_thrown.free()
	_thrown = null


func gadget_pressed() -> void:
	if not _booted or (get_tree() != null and get_tree().paused):
		return
	if kit_trick_active():
		return
	if _ads or inspect_running() or _swap_left_s > 0.0 or _weapon_pistol or is_flipping():
		return
	if _clip.state == ClipState.State.LANDED or _clip.round_over:
		return
	# One knife per clip. After a throw, G does nothing until the next spawn.
	if _gadget_spent:
		return
	# A lower already in progress is left alone, so a second G cannot reverse it.
	if _gadget_state == "LOWERING":
		return
	if _gadget_state == "NONE":
		_gadget_state = "RAISING"
		_gadget_raise_left = GADGET_RAISE_S
		_gadget_dip_now = 0.0
		_gadget_hold_s = 0.0
		var airborne := _clip.state == ClipState.State.AIRBORNE
		_tricks.set_airborne(airborne)
		if airborne:
			_take_drain_snap()
			# Once per clip. A later pull-out still shows the knife and pays nothing.
			if _tricks.register_gadget_swap():
				_commit_trick()
				clip_changed.emit()
	else:
		_gadget_state = "LOWERING"
	_apply_swap_pose()


func _tick_gadget(delta: float) -> void:
	if _gadget_state == "RAISING":
		_gadget_raise_left = maxf(_gadget_raise_left - delta, 0.0)
		var progress := 1.0 - _gadget_raise_left / GADGET_RAISE_S
		_gadget_dip_now = smoothstep(0.0, 1.0, progress)
		if _gadget_raise_left <= 0.0:
			_gadget_state = "READY"
			_gadget_dip_now = 1.0
			_gadget_hold_s = 0.0
	elif _gadget_state == "READY":
		_gadget_hold_s += delta
		if _gadget_hold_s + 0.0001 >= GADGET_HOLD_MAX_S:
			_gadget_state = "LOWERING"
	elif _gadget_state == "LOWERING":
		# Full travel takes 0.20 s, so a knife that is only halfway up finishes sooner.
		_gadget_dip_now = maxf(_gadget_dip_now - delta / GADGET_LOWER_S, 0.0)
		if _gadget_dip_now <= 0.0:
			_gadget_state = "NONE"
			_gadget_hold_s = 0.0
			_gadget_raise_left = 0.0


func _clear_gadget() -> void:
	if _gadget_state == "NONE" and _gadget_dip_now <= 0.0:
		return
	_gadget_state = "NONE"
	_gadget_dip_now = 0.0
	_gadget_raise_left = 0.0
	_gadget_hold_s = 0.0
	_apply_swap_pose()


func inspect_fire_locked() -> bool:
	if _inspect_left_s <= 0.0:
		return false
	var elapsed := INSPECT_ANIM_S - _inspect_left_s
	return elapsed + 0.0001 < INSPECT_FIRE_LOCK_S


func _accept_swap_press() -> bool:
	if _swap_key_down:
		swap_presses_dropped += 1
		print("[FT16A] ignored a Q press with no release since the last one")
		return false
	if _swap_last_accept_clock >= 0.0:
		var gap := _swap_clock_s - _swap_last_accept_clock
		if gap + 0.0001 < SWAP_BOUNCE_S:
			swap_presses_dropped += 1
			print("[FT16A] ignored a Q press %.3f s after the last one (bounce)" % gap)
			return false
	var since := "first Q press"
	if _swap_last_accept_clock >= 0.0:
		since = "%.3f s after the last accepted press" % (_swap_clock_s - _swap_last_accept_clock)
	_swap_key_down = true
	print("[FT16A] Q press accepted, %s" % since)
	_swap_last_accept_clock = _swap_clock_s
	swap_presses_accepted += 1
	return true


func swap_pressed() -> void:
	if get_tree() != null and get_tree().paused:
		return
	if kit_trick_active():
		return
	if gadget_out():
		return
	if _inspect_left_s > 0.0:
		return
	if _ads or _clip.state == ClipState.State.LANDED or _clip.round_over:
		return
	var to_pistol := not _weapon_pistol
	if _swap_left_s > 0.0:
		to_pistol = _swap_to_dip < 0.5
	var airborne := _clip.state == ClipState.State.AIRBORNE and not _clip.round_over
	var closing := not to_pistol and _yy_arm_clock >= 0.0 and _swap_clock_s - _yy_arm_clock <= TrickTracker.YY_WINDOW_S + 0.0001
	if to_pistol:
		_yy_arm_clock = _swap_clock_s
	else:
		_yy_arm_clock = -1.0
		if closing:
			_tricks.set_airborne(airborne)
			if airborne:
				_take_drain_snap()
				if _tricks.register_yy():
					_commit_trick()
	_swap_first_tap_s = _swap_clock_s
	_begin_one_way(to_pistol)


func tick_swap(delta: float) -> void:
	var was_running := _swap_left_s > 0.0
	var inspect_was := _inspect_left_s > 0.0
	_swap_clock_s += delta
	if _swap_key_down and not Input.is_action_pressed("swap_weapon"):
		_swap_key_down = false
	_swap_left_s = maxf(_swap_left_s - delta, 0.0)
	if was_running and _swap_left_s <= 0.0:
		_weapon_pistol = _swap_to_dip > 0.5
		_swap_span_s = 0.0
		_swap_first_tap_s = -1.0
		if _weapon_pistol and _ads:
			_ads = false
			_ads_hold_s = 0.0
	_tick_inspect(delta)
	var gadget_was := gadget_out()
	_tick_gadget(delta)
	if _throw_lock_left > 0.0:
		_throw_lock_left = maxf(_throw_lock_left - delta, 0.0)
	if was_running or inspect_was or gadget_was or gadget_out():
		_apply_swap_pose()
	_sync_drain()


func aim_settle_seconds() -> float:
	if not _had_aim_trick or _fast_yaw:
		return 0.0
	return maxf(_swap_clock_s - _last_trick_clock, 0.0)


func had_aim_trick() -> bool:
	return _had_aim_trick


func aim_settle_bonus() -> float:
	return _tricks.aim_settle_bonus()


func aim_settle_callout() -> String:
	return _tricks.aim_settle_callout()


func idle_air_timer() -> float:
	if _clip.state != ClipState.State.AIRBORNE or _clip.round_over:
		return 0.0
	if _fast_yaw or is_flipping():
		return 0.0
	if _had_aim_trick:
		return aim_settle_seconds()
	return maxf(0.0, _swap_clock_s - _air_start_clock)


func drain_warning() -> bool:
	_sync_drain()
	if _shot_hold or _clip.round_over or _clip.state != ClipState.State.AIRBORNE:
		return false
	return idle_air_timer() + 0.0001 >= TrickTracker.DEAD_AIR_GRACE_S


func drain_active() -> bool:
	_sync_drain()
	return _draining


func displayed_base() -> int:
	_sync_drain()
	return _tricks.displayed_base()


func stored_base_sum() -> int:
	return _tricks.base_sum()


func displayed_unique() -> int:
	_sync_drain()
	return _tricks.displayed_unique()


func note_airborne_yaw_speed(deg_per_sec: float) -> void:
	if _clip.state != ClipState.State.AIRBORNE or _clip.round_over:
		return
	if deg_per_sec + 0.0001 >= TrickTracker.AIM_YAW_DPS:
		_take_drain_snap()
		_commit_trick()
	_apply_yaw_speed(deg_per_sec)
	_sync_drain()


func swap_locked() -> bool:
	return _swap_left_s > 0.0


func swap_dip() -> float:
	if _swap_left_s <= 0.0 or _swap_span_s <= 0.0:
		return 1.0 if _weapon_pistol else 0.0
	var along := clampf(1.0 - _swap_left_s / _swap_span_s, 0.0, 1.0)
	return lerpf(_swap_from_dip, _swap_to_dip, sin(PI * 0.5 * along))


func set_scope_for_test(held: bool, hold_s: float) -> void:
	_ads = held
	_ads_hold_s = hold_s
	_apply_fov()


func pitch_radians() -> float:
	return _pitch


func ads_hold_seconds() -> float:
	return _ads_hold_s


func likes() -> int:
	return _tricks.likes()


func tape_visible() -> bool:
	if _replaying and _replay_frame.has("tape_on"):
		return bool(_replay_frame["tape_on"])
	if _clip.state == ClipState.State.LANDED and not _clip.round_over:
		return false
	if _clip.round_over:
		return _tricks.chain_text() != ""
	return _tricks.has_trick()


func tape_chain_text() -> String:
	if _replaying and _replay_frame.has("chain"):
		return str(_replay_frame["chain"])
	return _tricks.chain_text()


func tape_math_text() -> String:
	if _replaying and _replay_frame.has("math"):
		return str(_replay_frame["math"])
	return _tricks.math_text()


func camera_fov() -> float:
	return _camera.fov


func teleport_to_drop(index: int) -> void:
	if index < 1 or index > _spawns.size():
		return
	if quota_run_enabled():
		_run.on_teleport(_clip.state != ClipState.State.READY, _clip.state == ClipState.State.AIRBORNE)
	var spawn := _spawns[index - 1]
	_hang_ladder = null
	_hang_left = 0.0
	_used_ladders.clear()
	ladder_release_reason = ""
	stop_replay()
	_clear_flip()
	_clear_gadget()
	_clear_kit_trick()
	_free_thrown_knife()
	_gadget_spent = false
	_throw_lock_left = 0.0
	_fire_latched = false
	velocity = Vector3.ZERO
	global_transform = spawn.global_transform
	global_position = spawn.global_position + Vector3(0.0, 0.02, 0.0)
	velocity = Vector3.ZERO
	_pitch = 0.0
	_clear_recoil()
	_cooldown = 0.0
	_ads = false
	_ads_hold_s = 0.0
	_swap_left_s = 0.0
	_swap_first_tap_s = -1.0
	_weapon_pistol = false
	_swap_from_dip = 0.0
	_swap_to_dip = 0.0
	_swap_span_s = 0.0
	_yy_arm_clock = -1.0
	_inspect_left_s = 0.0
	clear_pause_tap()
	_apply_swap_pose()
	_tracer_left = 0.0
	_tracer.visible = false
	if _tracer_bounce != null:
		_tracer_bounce.visible = false
	_clip.reset_clip(index)
	_restore_targets()
	_tricks.clear()
	_clear_aim_settle()
	_seed_yaw()
	_apply_camera_pose()
	_apply_fov()
	force_update_transform()
	_pending_kill_record = false
	_kill_downs = PackedStringArray()
	_last_banked = 0
	_killcam.clear()
	clip_changed.emit()


func aim_at_world(point: Vector3) -> void:
	var eye := global_position + Vector3(0.0, EYE_HEIGHT, 0.0)
	var dir := point - eye
	var horizontal := Vector2(dir.x, dir.z).length()
	rotation.y = atan2(-dir.x, -dir.z)
	_pitch = clampf(atan2(dir.y, horizontal), deg_to_rad(-PITCH_LIMIT_DEG), deg_to_rad(PITCH_LIMIT_DEG))
	_clear_recoil()
	_apply_camera_pose()
	force_update_transform()
	_seed_yaw()


func aim_pitch_degrees(degrees: float) -> void:
	_pitch = clampf(deg_to_rad(degrees), deg_to_rad(-PITCH_LIMIT_DEG), deg_to_rad(PITCH_LIMIT_DEG))
	_clear_recoil()
	_apply_camera_pose()


## FT27D: where the crosshair points with the recoil kick taken out, so a shot never goes where the kick pushed the view.
func aim_forward() -> Vector3:
	var basis := _camera.global_transform.basis
	var forward := -basis.z
	if _kick == 0.0:
		return forward
	return (Basis(basis.x.normalized(), -_kick) * forward).normalized()


func fire_sniper() -> bool:
	shot_passed_wallbang = false
	shot_bounced = false
	last_bounce_point = Vector3.ZERO
	last_bounce_dir = Vector3.ZERO
	if not _booted or _camera == null:
		return false
	if get_tree() != null and get_tree().paused:
		return false
	if not warm_up_active and not _clip.can_fire():
		return false
	if _cooldown > 0.0:
		return false
	if _swap_left_s > 0.0 or _weapon_pistol:
		return false
	if inspect_fire_locked():
		return false
	if flip_fire_locked() or gadget_fire_locked() or kit_trick_fire_locked():
		return false
	if warm_up_active:
		return _fire_warm_up()
	_hold_drain()
	_cancel_inspect()
	close_pause_flash()
	var camera_origin := _camera.global_position
	var forward := aim_forward()
	var direction := shot_direction(forward)
	var leg_origin := camera_origin
	var travelled := 0.0
	_cooldown = FIRE_INTERVAL_S
	_clip.register_shot()
	var exclude: Array[RID] = [get_rid()]
	var kills := 0
	var kills_after_bounce := 0
	var kill_names := PackedStringArray()
	var tracer_end := leg_origin + direction * FIRE_RANGE_M
	var first_name := ""
	var saw_first := false
	var wallbang_layers := 0
	var bounces := 0
	while kills < PIERCE_MAX_TARGETS:
		var remaining := FIRE_RANGE_M - travelled
		if remaining <= 0.05:
			break
		var leg_end := leg_origin + direction * remaining
		var query := PhysicsRayQueryParameters3D.create(leg_origin, leg_end)
		query.collision_mask = WORLD_MASK
		query.collide_with_bodies = true
		query.collide_with_areas = false
		query.exclude = exclude.duplicate()
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			tracer_end = leg_end
			break
		var hit_pos := hit.get("position") as Vector3
		tracer_end = hit_pos
		var collider := hit.get("collider") as Object
		var hit_name := ""
		if collider is Node:
			hit_name = (collider as Node).name
		if not saw_first:
			first_name = hit_name
			saw_first = true
		if collider is TargetDummy:
			var dummy := collider as TargetDummy
			exclude.append(dummy.get_rid())
			if dummy.is_down():
				continue
			if dummy.mark_hit():
				kills += 1
				kill_names.append(dummy.name)
				if bounces > 0:
					kills_after_bounce += 1
			continue
		if collider is CollisionObject3D and (collider as Node).is_in_group("ricochet") and bounces < RICOCHET_MAX_BOUNCES and ricochet_unlocked():
			var normal := (hit.get("normal") as Vector3).normalized()
			var bounced := direction.bounce(normal)
			if bounced.length_squared() < 0.0001 or normal.length_squared() < 0.5:
				break
			bounces += 1
			shot_bounced = true
			last_bounce_point = hit_pos
			direction = bounced.normalized()
			last_bounce_dir = direction
			exclude.append((collider as CollisionObject3D).get_rid())
			travelled += leg_origin.distance_to(hit_pos)
			leg_origin = hit_pos + normal * 0.02
			continue
		if collider is CollisionObject3D and (collider as Node).is_in_group("wallbangable") and wallbang_layers < WALLBANG_MAX_LAYERS and wallbang_unlocked():
			wallbang_layers += 1
			shot_passed_wallbang = true
			exclude.append((collider as CollisionObject3D).get_rid())
			continue
		break
	last_collider_name = first_name
	last_shot_kill_names = kill_names
	last_shot_end = tracer_end
	var shot_airborne := _clip.state == ClipState.State.AIRBORNE
	if kills >= 1 and _clip.register_kill_shot(kills):
		if _pause_shot_window_open(shot_airborne):
			_tricks.set_airborne(true)
			if not _tricks.upgrade_pause_to_shot():
				_tricks.register_pause_shot()
		if shot_bounced and kills_after_bounce >= 1:
			_tricks.register_bounce()
		if shot_passed_wallbang:
			_tricks.register_wallbang()
		_tricks.commit_aim_settle(_aim_bonus_for(shot_airborne))
		_tricks.settle_kill(_clip.kills, _ads, _ads_hold_s)
		_kill_from_knife = false
		_resolve_quota_kill()
		confirmed_hits_serial += 1
		_kill_downs = kill_names.duplicate()
		_pending_kill_record = true
		clip_changed.emit()
	_show_shot_tracers(camera_origin, tracer_end)
	# Sound and kick start after the ray, so the kick cannot move the shot that just fired.
	_on_shot_fired()
	return true


func enter_warm_up(spot: Transform3D) -> void:
	stop_replay()
	_hit_stop_left = 0.0
	_pending_kill_record = false
	_clear_flip()
	_clear_gadget()
	_clear_kit_trick()
	_free_thrown_knife()
	_cancel_inspect()
	_weapon_pistol = false
	_swap_left_s = 0.0
	_swap_span_s = 0.0
	_apply_swap_pose()
	velocity = Vector3.ZERO
	_clear_recoil()
	_cooldown = 0.0
	_ads = false
	_ads_hold_s = 0.0
	_fire_latched = true
	global_transform = spot
	_pitch = 0.0
	warm_up_active = true
	warm_up_can_fire = true
	_apply_camera_pose()
	_apply_fov()


func warm_up_allow_fire() -> void:
	warm_up_can_fire = true
	_cooldown = 0.0


func exit_warm_up(restore: Transform3D, pitch: float) -> void:
	warm_up_active = false
	warm_up_can_fire = false
	global_transform = restore
	_pitch = pitch
	velocity = Vector3.ZERO
	_clear_recoil()
	_cooldown = 0.0
	_ads = false
	_ads_hold_s = 0.0
	_fire_latched = true
	_apply_camera_pose()
	_apply_fov()


func _fire_warm_up() -> bool:
	if not warm_up_can_fire or _camera == null:
		return false
	var camera_origin := _camera.global_position
	var forward := aim_forward()
	var direction := shot_direction(forward)
	_cooldown = FIRE_INTERVAL_S
	var end := camera_origin + direction * FIRE_RANGE_M
	var query := PhysicsRayQueryParameters3D.create(camera_origin, end)
	query.collision_mask = WORLD_MASK
	query.collide_with_bodies = true
	query.collide_with_areas = false
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var collider: Object = null
	if not hit.is_empty():
		end = hit.get("position") as Vector3
		collider = hit.get("collider") as Object
	_show_shot_tracers(camera_origin, end)
	warm_up_shot.emit(collider)
	_on_shot_fired()
	return true


func _tick_warm_up(delta: float) -> void:
	velocity = Vector3.ZERO
	_cooldown = maxf(_cooldown - delta, 0.0)
	_tick_recoil(delta)
	if _ads:
		_ads_hold_s += delta
	var fire_edge := _fire_press_edge()
	if _fire_latched:
		if not Input.is_action_pressed("fire"):
			_fire_latched = false
	elif Input.is_action_pressed("fire") and _mouse_captured():
		if not fire_sniper() and fire_edge:
			_dry_fire_click()
	_update_tracer(delta)


func _unhandled_input(event: InputEvent) -> void:
	if not _booted or get_tree().paused:
		return
	if is_frozen():
		return
	_refresh_ads()
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		var sens := FirstTrySettings.live.mouse_sensitivity
		if _ads:
			sens *= FirstTrySettings.live.ads_sensitivity_multiplier
		rotate_y(deg_to_rad(-motion.relative.x * sens))
		_pitch = clampf(
			_pitch - deg_to_rad(motion.relative.y * sens),
			deg_to_rad(-PITCH_LIMIT_DEG),
			deg_to_rad(PITCH_LIMIT_DEG)
		)
		_apply_camera_pose()
		return
	if warm_up_active:
		return
	if event is InputEventKey and (event as InputEventKey).echo:
		return
	for slot in KIT_SLOT_KEYS.size():
		if _is_flip_press(event, KIT_SLOT_KEYS[slot], KIT_SLOT_BUTTONS[slot]):
			kit_slot_pressed(slot)
			return
	# Real play moves the flips onto the kit. Older tests still send E and C.
	if not progression_enabled() and _is_flip_press(event, KEY_E, JOY_BUTTON_DPAD_UP):
		flip_pressed(true)
		return
	if not progression_enabled() and _is_flip_press(event, KEY_C, JOY_BUTTON_DPAD_DOWN):
		flip_pressed(false)
		return
	if _is_flip_press(event, KEY_G, JOY_BUTTON_X):
		gadget_pressed()
		return
	if event.is_action_pressed("fire") and gadget_ready():
		throw_knife()
		get_viewport().set_input_as_handled()
		return
	if DEV_DROP_KEYS and event.is_action_pressed("drop_1"):
		teleport_to_drop(1)
	elif DEV_DROP_KEYS and event.is_action_pressed("drop_2"):
		teleport_to_drop(2)
	elif DEV_DROP_KEYS and event.is_action_pressed("drop_3"):
		teleport_to_drop(3)
	elif DEV_DROP_KEYS and event.is_action_pressed("drop_4"):
		teleport_to_drop(4)
	elif event.is_action_pressed("reset_drop"):
		teleport_to_drop(_clip.active_drop)
	elif event.is_action_pressed("swap_weapon") and _accept_swap_press():
		swap_pressed()
	elif event.is_action_pressed("inspect_weapon"):
		inspect_pressed()


func _process(_delta: float) -> void:
	if not _booted or get_tree().paused or is_frozen():
		return
	_refresh_ads()


func _physics_process(delta: float) -> void:
	if not _booted or get_tree().paused:
		return
	_sync_combo_sound()
	if warm_up_active:
		_tick_warm_up(delta)
		return
	# A kill fired from a test, outside this step, is frozen before the body can move.
	if _pending_kill_record:
		_finish_kill_record()
		return
	if _replaying:
		_tick_replay()
		return
	if _hit_stop_left > 0.0:
		_hit_stop_left -= delta
		if _hit_stop_left <= 0.0:
			_hit_stop_left = 0.0
			if can_replay():
				start_replay()
		return
	tick_swap(delta)
	_tick_flip(delta)
	_tick_kit_trick(delta)
	_track_yaw(delta)
	_cooldown = maxf(_cooldown - delta, 0.0)
	_tick_recoil(delta)
	if _ads:
		_ads_hold_s += delta
	var fire_edge := _fire_press_edge()
	if _fire_latched:
		if not Input.is_action_pressed("fire"):
			_fire_latched = false
	elif Input.is_action_pressed("fire") and _mouse_captured():
		if not fire_sniper() and fire_edge:
			_dry_fire_click()
		if _pending_kill_record:
			_finish_kill_record()
			return
	_tick_hang(delta)
	var clip_before := _clip.state
	_apply_movement(delta)
	if not is_hanging():
		_clip.note_floor(is_on_floor())
	_try_grab_ladder()
	if _clip.state == ClipState.State.AIRBORNE and clip_before != ClipState.State.AIRBORNE:
		_air_start_clock = _swap_clock_s
		_killcam.mark_air_start()
	if is_flipping() and (_clip.state != ClipState.State.AIRBORNE or _clip.round_over):
		_clear_flip()
	if _clip.state == ClipState.State.LANDED and not _clip.round_over:
		_tricks.clear()
		_clear_aim_settle()
		clear_pause_tap()
		if quota_run_enabled() and _run.resolve_no_kill():
			clip_changed.emit()
	if _clip.state == ClipState.State.LANDED or _clip.round_over:
		_clear_gadget()
	_update_tracer(delta)
	var wiped_out := _clip.state == ClipState.State.LANDED and not _clip.round_over
	_killcam.push(_capture_killcam_frame(), wiped_out)
	_kill_downs = PackedStringArray()


func quota_run() -> LikeQuotaRun:
	return _run


func quota_run_enabled() -> bool:
	if force_quota_run_for_tests:
		return true
	var tree := get_tree()
	return tree != null and get_parent() == tree.current_scene


func killcam_auto_enabled() -> bool:
	if force_killcam_auto_for_tests:
		return true
	var tree := get_tree()
	return tree != null and get_parent() == tree.current_scene


func progression_enabled() -> bool:
	if force_progression_for_tests:
		return true
	var tree := get_tree()
	return tree != null and get_parent() == tree.current_scene


func creator_profile() -> CreatorProfile:
	return _profile


func last_banked_likes() -> int:
	return _last_banked


func load_profile() -> bool:
	if not progression_enabled():
		return false
	var loaded := _profile.load_from_path(profile_path)
	profile_changed.emit()
	return loaded


func save_profile() -> bool:
	profile_changed.emit()
	if not progression_enabled():
		return false
	return _profile.save_to_path(profile_path)


func wallbang_unlocked() -> bool:
	# Headless tests leave the branch open. Real play starts locked.
	return not progression_enabled() or _profile.is_wallbang_unlocked()


func ricochet_unlocked() -> bool:
	return not progression_enabled() or _profile.is_ricochet_unlocked()


func fall_gravity_multiplier() -> float:
	if not progression_enabled():
		return 1.0
	return _profile.gravity_multiplier()


func kit_slot_pressed(slot: int) -> bool:
	var trick := _profile.kit_slot(slot)
	if trick == CreatorProfile.TRICK_FRONTFLIP:
		return flip_pressed(true)
	if trick == CreatorProfile.TRICK_BACKFLIP:
		return flip_pressed(false)
	if TrickCatalog.is_prop(trick):
		return kit_trick_pressed(trick)
	return false


func kit_trick_active() -> bool:
	return _kit_trick_id != ""


func kit_trick_id() -> String:
	return _kit_trick_id


func kit_trick_left() -> float:
	return _kit_trick_left


func kit_trick_two_hand() -> bool:
	return kit_trick_active() and TrickCatalog.is_two_hand(_kit_trick_id)


func kit_trick_fire_locked() -> bool:
	return kit_trick_two_hand()


func kit_props_node() -> Node3D:
	return _kit_props


func prop_node(id: String) -> Node3D:
	return _prop_nodes.get(id) as Node3D


func prop_visible(id: String) -> bool:
	var node := prop_node(id)
	return node != null and node.visible


func defib_sparking() -> bool:
	var prop := prop_node(TrickCatalog.DEFIB_CHARGE)
	if prop == null or not prop.visible:
		return false
	var spark := prop.get_node_or_null("Spark") as Node3D
	return spark != null and spark.visible


func rifle_arms_skeleton() -> Skeleton3D:
	return _skeleton_under(_arms)


func trick_arms_node() -> Node3D:
	return _trick_arms


func trick_arms_skeleton() -> Skeleton3D:
	return _skeleton_under(_trick_arms)


func left_arm_posed() -> bool:
	return _left_arm_posed


func coffee_hold_weight() -> float:
	if _kit_trick_id != TrickCatalog.COFFEE_SIP:
		return 0.0
	var cup := prop_node(TrickCatalog.COFFEE_SIP)
	if cup == null or not bool(cup.get_meta("from_glb", false)):
		return 0.0
	if rifle_arms_skeleton() == null:
		return 0.0
	var duration := TrickCatalog.duration(TrickCatalog.COFFEE_SIP)
	var along := 0.0 if duration <= 0.0 else clampf(_kit_trick_clock / duration, 0.0, 1.0)
	if along <= COFFEE_REACH_END:
		return smoothstep(0.0, COFFEE_REACH_END, along) if COFFEE_REACH_END > 0.0 else 1.0
	if along >= COFFEE_RETURN_START:
		return 1.0 - smoothstep(COFFEE_RETURN_START, 1.0, along)
	return 1.0


func left_hold_weight() -> float:
	if _kit_trick_id == TrickCatalog.COFFEE_SIP:
		return coffee_hold_weight()
	if not HeldTricks.is_left_hand(_kit_trick_id) or not ArmHold.has_arm(rifle_arms_skeleton(), "Left"):
		return 0.0
	return HeldTricks.hold_weight(_kit_along(_kit_trick_id))


func selfie_screen_material() -> StandardMaterial3D:
	return _selfie_screen


func coffee_grip(sk: Skeleton3D) -> Transform3D:
	return ArmHold.grip_frame(sk, "Left") * Transform3D(Basis.IDENTITY, Vector3(COFFEE_CUP_IN_FIST, 0.0, COFFEE_CUP_ALONG))


func defib_grip(sk: Skeleton3D, side: String) -> Transform3D:
	var roll := DEFIB_LEFT_ROLL_DEG if side == "Left" else DEFIB_RIGHT_ROLL_DEG
	return ArmHold.grip_frame(sk, side) * Transform3D(Basis(Vector3(0.0, 0.0, 1.0), deg_to_rad(roll)), Vector3.ZERO)


func kit_trick_pressed(id: String) -> bool:
	if not TrickCatalog.is_prop(id):
		return false
	if not _booted or (get_tree() != null and get_tree().paused):
		return false
	if is_frozen() or warm_up_active:
		return false
	if _clip.state != ClipState.State.AIRBORNE or _clip.round_over:
		return false
	if kit_trick_active() or is_flipping() or gadget_out():
		return false
	if inspect_running() or _swap_left_s > 0.0 or _weapon_pistol:
		return false
	_kit_trick_id = id
	_kit_trick_left = TrickCatalog.duration(id)
	_kit_trick_clock = 0.0
	if TrickCatalog.is_two_hand(id):
		_ads = false
		_ads_hold_s = 0.0
		_apply_fov()
	else:
		_pay_kit_trick(id)
	_apply_swap_pose()
	return true


func _resolve_quota_kill() -> void:
	if not quota_run_enabled():
		return
	if not _run.resolve_kill(likes()):
		return
	if _run.result != LikeQuotaRun.Result.CLEARED or not progression_enabled():
		return
	_last_banked = _profile.bank_cleared_clip_likes(_run.clip_likes)
	save_profile()


func is_hit_stopping() -> bool:
	return _hit_stop_left > 0.0


func is_replaying() -> bool:
	return _replaying


func is_frozen() -> bool:
	return is_hit_stopping() or is_replaying()


func hit_stop_left() -> float:
	return _hit_stop_left


func cancel_auto_replay() -> void:
	_hit_stop_left = 0.0


func can_replay() -> bool:
	if not _booted or _replaying or not _clip.round_over:
		return false
	if _killcam.is_recording() or _killcam.frame_count() < 1:
		return false
	return true


func replay_index() -> int:
	if not _replaying or _replay_frames.is_empty():
		return _replay_index
	return clampi(floori(_replay_cursor), 0, _replay_frames.size() - 1)


func replay_speed() -> float:
	if not _replaying:
		return 1.0
	return replay_speed_at(_replay_cursor)


func replay_speed_at(cursor: float) -> float:
	if _replay_kill_index < 0:
		return 1.0
	var window_start := float(_replay_kill_index - REPLAY_SLOW_BEFORE_FRAMES)
	var window_end := float(_replay_kill_index + REPLAY_SLOW_AFTER_FRAMES)
	if cursor >= window_start and cursor < window_end:
		return REPLAY_SLOW_SPEED
	return 1.0


func replay_kill_reached() -> bool:
	return _replaying and _replay_kill_index >= 0 and replay_index() >= _replay_kill_index


func killcam_frame_count() -> int:
	return _killcam.frame_count()


func killcam_recording() -> bool:
	return _killcam.is_recording()


func killcam_start_index() -> int:
	return _killcam.start_index()


func start_replay() -> bool:
	if not can_replay():
		return false
	_hit_stop_left = 0.0
	_live_pose = _capture_killcam_frame()
	_live_pose["velocity"] = velocity
	_clear_recoil()
	_replay_frames = _killcam.ordered()
	_replay_cursor = float(_killcam.start_index())
	_replay_index = floori(_replay_cursor)
	_replay_kill_index = _find_replay_kill_index()
	_replay_marked_upto = -1
	_replay_shot_played = false
	_replaying = true
	_ensure_replay_knife()
	_live_knife_shown = false
	if _thrown != null and is_instance_valid(_thrown):
		_live_knife_shown = _thrown.visible
		_thrown.visible = false
	_restore_targets()
	_plan_knife_follow()
	_plan_pov()
	_plan_lens()
	if _replay_index >= 0 and _replay_index < _replay_frames.size():
		_present_replay_frame(_replay_index)
		_mark_replay_through(_replay_index)
	_replay_shot_sound_if_due()
	return true


func stop_replay() -> void:
	_hit_stop_left = 0.0
	if not _replaying:
		return
	_replaying = false
	_pov_cam_off()
	_pov_trick = ""
	_pov_trick_start = -1
	_pov_late_end = -1
	_pov_weight = 0.0
	_clear_replay_kit()
	_lens_end()
	_show_handheld_snap(false)
	_knife_cam_off()
	_knife_follow = false
	_knife_follow_first = -1
	_knife_cam_poses.clear()
	var played: Array[Dictionary] = []
	played.append_array(_replay_frames)
	_replay_frames.clear()
	_replay_frame = {}
	_replay_cursor = 0.0
	_replay_index = 0
	_replay_kill_index = -1
	_replay_marked_upto = -1
	_apply_replay_frame(_live_pose)
	_replay_frame = {}
	if _live_pose.has("velocity"):
		velocity = _live_pose["velocity"]
	for frame in played:
		_mark_frame_downs(frame)
	_live_pose = {}
	if _replay_knife != null:
		_replay_knife.visible = false
	if _thrown != null and is_instance_valid(_thrown):
		_thrown.visible = _live_knife_shown
	clip_changed.emit()


func _finish_kill_record() -> void:
	# FT28A: a sniper kill keeps its shot's take; a knife kill has no shot.
	_killcam_shot_take = 0 if _kill_from_knife else _last_shot_take
	_clear_kit_trick()
	_pending_kill_record = false
	_killcam.push(_capture_killcam_frame(), false)
	_killcam.mark_kill()
	_take_kill_snapshot()
	_killcam.pad_hold(KillcamRecorder.POST_KILL_FRAMES)
	_kill_downs = PackedStringArray()
	if killcam_auto_enabled() and can_replay():
		_hit_stop_left = HIT_STOP_S


func _tick_replay() -> void:
	if _replay_frames.is_empty():
		stop_replay()
		return
	var last := float(_replay_frames.size() - 1)
	_replay_cursor += replay_speed_at(_replay_cursor)
	if _replay_cursor > last:
		stop_replay()
		return
	_replay_index = replay_index()
	_present_replay_frame(_replay_index)
	_replay_shot_sound_if_due()
	if _body_anim != null and is_instance_valid(_body_anim) and _pov_body_shown:
		_body_anim.advance(replay_speed_at(_replay_cursor) / 60.0, 1.0 / 60.0)
		_place_props_in_hands()
	_mark_replay_through(_replay_index)


func _find_replay_kill_index() -> int:
	for index in _replay_frames.size():
		var frame := _replay_frames[index]
		if not frame.has("downs"):
			continue
		var names: PackedStringArray = frame["downs"]
		if not names.is_empty():
			return index
	return -1


func _present_replay_frame(index: int) -> void:
	if index < 0 or index >= _replay_frames.size():
		return
	var frame: Dictionary = _replay_frames[index]
	_apply_replay_frame(frame)
	var frac := _replay_cursor - float(index)
	if frac > 0.0 and index + 1 < _replay_frames.size():
		_blend_replay_frame(frame, _replay_frames[index + 1], frac)
	if _replay_kill_index >= 0 and index >= _replay_kill_index:
		_apply_kill_tracers()
		_apply_replay_recoil()
	_update_knife_cam(index, frac)
	_apply_replay_kit(frame)
	_update_pov_cam(index, frac)
	_update_lens(frame)
	_update_handheld_replay_screen()
	_apply_replay_gun_kick()


## FT28A: once per replay, when the replay reaches the kill frame of a sniper kill, play that shot's fire take again.
func _replay_shot_sound_if_due() -> void:
	if _replay_shot_played or not _replaying or _replay_kill_index < 0:
		return
	if _replay_cursor < float(_replay_kill_index):
		return
	_replay_shot_played = true
	if _killcam_shot_take < 1 or _sniper_sounds == null:
		return
	_sniper_sounds.play_killcam_fire(_killcam_shot_take)


func killcam_shot_take() -> int:
	return _killcam_shot_take


## FT28A: the Settings sniper volume preview.
func play_sniper_preview() -> void:
	if _sniper_sounds != null:
		_sniper_sounds.play_preview()


## FT27D: the recorded frames hold the gun still at the moment of the kill, so the kill shot's kick is added on top
## from the replay position: the view and gun kick in the eyes, and (below) the body's rifle kicks in third person.
func _replay_kill_seconds() -> float:
	if _replay_kill_index < 0:
		return -1.0
	return (_replay_cursor - float(_replay_kill_index)) / 60.0


func _apply_replay_recoil() -> void:
	var t := _replay_kill_seconds()
	if t < 0.0:
		return
	if _camera_pivot != null:
		_camera_pivot.rotation.x += SniperRecoil.camera_kick_rad(t, bool(_replay_frame.get("ads", false)))


## Last thing on each replay frame, because showing or hiding the third-person camera puts the recorded gun pose back.
func _apply_replay_gun_kick() -> void:
	var t := _replay_kill_seconds()
	if t < 0.0 or _rifle == null or _replay_frame.is_empty():
		return
	_rifle.position += SniperRecoil.kick_position(t)
	_rifle.rotation_degrees.x += SniperRecoil.view_pitch_deg(t)


func _third_kick() -> float:
	return SniperRecoil.body_kick(maxf(_replay_kill_seconds(), -1.0))


func _blend_replay_frame(current: Dictionary, nxt: Dictionary, frac: float) -> void:
	if current.has("body") and nxt.has("body"):
		var from_body: Transform3D = current["body"]
		var to_body: Transform3D = nxt["body"]
		global_transform = from_body.interpolate_with(to_body, frac)
	if _camera_pivot != null and current.has("pivot_x") and nxt.has("pivot_x"):
		_camera_pivot.rotation.x = lerp_angle(float(current["pivot_x"]), float(nxt["pivot_x"]), frac)
	if _camera != null and current.has("fov") and nxt.has("fov"):
		_camera.fov = lerpf(float(current["fov"]), float(nxt["fov"]), frac)
	_blend_recorded_node(_rifle, current, nxt, "rifle", frac)
	_blend_recorded_node(_pistol, current, nxt, "pistol", frac)
	if current.has("gadget") and nxt.has("gadget"):
		_blend_recorded_node(_gadget, current, nxt, "gadget", frac)
	if _replaying and _replay_knife != null and bool(current.get("knife_on", false)) and bool(nxt.get("knife_on", false)):
		var from_knife: Transform3D = current["knife"]
		var to_knife: Transform3D = nxt["knife"]
		_replay_knife.global_transform = from_knife.interpolate_with(to_knife, frac)
	force_update_transform()


func _blend_recorded_node(node: Node3D, current: Dictionary, nxt: Dictionary, key: String, frac: float) -> void:
	if node == null or not current.has(key) or not nxt.has(key):
		return
	var from_xform: Transform3D = current[key]
	var to_xform: Transform3D = nxt[key]
	node.transform = from_xform.interpolate_with(to_xform, frac)


func _apply_kill_tracers() -> void:
	if _replay_kill_index < 0 or _replay_kill_index >= _replay_frames.size():
		return
	var frame: Dictionary = _replay_frames[_replay_kill_index]
	if _tracer != null and frame.has("tracer"):
		_tracer.global_transform = frame["tracer"]
		_tracer.visible = bool(frame["tracer_on"])
	if _tracer_bounce != null and frame.has("tracer_b"):
		_tracer_bounce.global_transform = frame["tracer_b"]
		_tracer_bounce.visible = bool(frame["tracer_b_on"])


func _mark_replay_through(index: int) -> void:
	var first := _replay_marked_upto + 1
	for frame_index in range(first, index + 1):
		if frame_index >= 0 and frame_index < _replay_frames.size():
			_mark_frame_downs(_replay_frames[frame_index])
	if index > _replay_marked_upto:
		_replay_marked_upto = index


func _capture_killcam_frame() -> Dictionary:
	var frame := {
		"body": global_transform,
		"pivot_x": _camera_pivot.rotation.x if _camera_pivot != null else 0.0,
		"fov": _camera.fov if _camera != null else 70.0,
		"rifle": _rifle.transform if _rifle != null else Transform3D.IDENTITY,
		"rifle_on": _rifle.visible if _rifle != null else false,
		"pistol": _pistol.transform if _pistol != null else Transform3D.IDENTITY,
		"pistol_on": _pistol.visible if _pistol != null else false,
		"tracer": _tracer.global_transform if _tracer != null else Transform3D.IDENTITY,
		"tracer_on": _tracer.visible if _tracer != null else false,
		"tracer_b": _tracer_bounce.global_transform if _tracer_bounce != null else Transform3D.IDENTITY,
		"tracer_b_on": _tracer_bounce.visible if _tracer_bounce != null else false,
		"tape_on": false,
		"chain": "",
		"math": "",
		"ads": _ads,
		"downs": _kill_downs.duplicate(),
	}
	if _gadget != null:
		frame["gadget"] = _gadget.transform
		frame["gadget_on"] = _gadget.visible
	# Read the live tape. While a replay is on screen these getters return the frame, so sample tricks directly.
	if _replaying and _replay_frame.has("tape_on"):
		frame["tape_on"] = bool(_replay_frame["tape_on"])
		frame["chain"] = str(_replay_frame["chain"])
		frame["math"] = str(_replay_frame["math"])
	else:
		var landed_wipe := _clip.state == ClipState.State.LANDED and not _clip.round_over
		if landed_wipe:
			frame["tape_on"] = false
		elif _clip.round_over:
			frame["tape_on"] = _tricks.chain_text() != ""
		else:
			frame["tape_on"] = _tricks.has_trick()
		frame["chain"] = _tricks.chain_text()
		frame["math"] = _tricks.math_text()
	var knife_live := _thrown != null and is_instance_valid(_thrown) and _thrown.state() != ThrownKnife.State.LOST and _thrown.is_inside_tree()
	frame["knife_on"] = knife_live
	frame["knife"] = _thrown.global_transform if knife_live else Transform3D.IDENTITY
	# Remember the trick that was running, so the killcam can replay it and pick its camera.
	frame["kit_id"] = _kit_trick_id if TrickCatalog.is_prop(_kit_trick_id) else ""
	frame["kit_clock"] = _kit_trick_clock
	frame["flip_id"] = ("frontflip" if _flip_front else "backflip") if is_flipping() else ""
	frame["flip_offset"] = _flip_offset
	return frame


func _apply_replay_frame(frame: Dictionary) -> void:
	if frame.is_empty():
		return
	_replay_frame = frame
	_reset_pov_body()
	if frame.has("body"):
		global_transform = frame["body"]
	if _camera_pivot != null and frame.has("pivot_x"):
		_camera_pivot.rotation.x = float(frame["pivot_x"])
	if _camera != null and frame.has("fov"):
		_camera.fov = float(frame["fov"])
	_apply_recorded_node(_rifle, frame, "rifle", "rifle_on")
	_apply_recorded_node(_pistol, frame, "pistol", "pistol_on")
	_apply_recorded_node(_gadget, frame, "gadget", "gadget_on")
	if _tracer != null and frame.has("tracer"):
		_tracer.global_transform = frame["tracer"]
		_tracer.visible = bool(frame["tracer_on"])
	if _tracer_bounce != null and frame.has("tracer_b"):
		_tracer_bounce.global_transform = frame["tracer_b"]
		_tracer_bounce.visible = bool(frame["tracer_b_on"])
	if _replaying and _replay_knife != null and frame.has("knife_on"):
		_replay_knife.visible = bool(frame["knife_on"])
		if bool(frame["knife_on"]) and frame.has("knife"):
			_replay_knife.global_transform = frame["knife"]
	force_update_transform()


func _ensure_replay_knife() -> void:
	if _replay_knife != null and is_instance_valid(_replay_knife):
		return
	var parent := get_parent()
	if parent == null:
		return
	_replay_knife = ThrownKnife.model_from(ThrownKnife.WORLD_PATH)
	_replay_knife.name = "ReplayKnife"
	_replay_knife.visible = false
	parent.add_child(_replay_knife)


func knife_cam_node() -> Camera3D:
	return _knife_cam


func knife_cam_active() -> bool:
	return _knife_cam_on


func replay_follows_knife() -> bool:
	return _replaying and _knife_follow


func knife_follow_first_index() -> int:
	if not _knife_follow:
		return -1
	return _knife_follow_first


func replay_kill_frame() -> int:
	if not _replaying:
		return -1
	return _replay_kill_index


static func knife_chase_point(knife_pos: Vector3, direction: Vector3) -> Vector3:
	var dir := direction
	if dir.length_squared() > 0.000001:
		dir = dir.normalized()
	return knife_pos - dir * KNIFE_CAM_BACK_M + Vector3.UP * KNIFE_CAM_UP_M


static func knife_chase_pose(cam_pos: Vector3, look_at_point: Vector3) -> Transform3D:
	var to_look := look_at_point - cam_pos
	if to_look.length_squared() < 0.000001:
		return Transform3D(Basis.IDENTITY, cam_pos)
	var forward := to_look.normalized()
	# A straight up or down look has no unique roll. Pick a stable sideways up.
	var up := Vector3.UP
	if absf(forward.dot(Vector3.UP)) > 0.98:
		up = Vector3.RIGHT
	return Transform3D(Basis.looking_at(to_look, up), cam_pos)


func knife_cam_wall_safe(knife_pos: Vector3, wanted: Vector3) -> Vector3:
	var world := get_world_3d()
	if world == null:
		return wanted
	var query := PhysicsRayQueryParameters3D.create(knife_pos, wanted)
	query.collision_mask = WORLD_MASK
	query.collide_with_bodies = true
	query.collide_with_areas = false
	query.exclude = [get_rid()]
	var hit := world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return wanted
	var hit_pos := hit.get("position") as Vector3
	var from_hit := knife_pos - hit_pos
	if from_hit.length() < KNIFE_CAM_WALL_PAD_M:
		return knife_pos
	return hit_pos + from_hit.normalized() * KNIFE_CAM_WALL_PAD_M


func _plan_knife_follow() -> void:
	_knife_follow = false
	_knife_follow_first = -1
	_knife_cam_poses.clear()
	if _replay_kill_index < 0:
		return
	if _thrown == null or not is_instance_valid(_thrown) or _thrown.killed_name == "":
		return
	var start := killcam_start_index()
	var first := -1
	for index in range(start, _replay_frames.size()):
		if bool(_replay_frames[index].get("knife_on", false)):
			first = index
			break
	if first < 0 or first > _replay_kill_index:
		return
	var direction := Vector3.FORWARD
	var last_origin := Vector3.ZERO
	var seeded := false
	for index in range(first, _replay_frames.size()):
		var frame: Dictionary = _replay_frames[index]
		var origin := last_origin
		if bool(frame.get("knife_on", false)) and frame.has("knife"):
			var knife_xform: Transform3D = frame["knife"]
			origin = knife_xform.origin
			if not seeded:
				direction = -knife_xform.basis.z
				if direction.length_squared() > 0.000001:
					direction = direction.normalized()
				seeded = true
		var next_origin := origin
		if index + 1 < _replay_frames.size():
			var nxt: Dictionary = _replay_frames[index + 1]
			if bool(nxt.get("knife_on", false)) and nxt.has("knife"):
				var next_xform: Transform3D = nxt["knife"]
				next_origin = next_xform.origin
		var step := next_origin - origin
		if step.length() > 0.01:
			direction = step.normalized()
		var wanted := knife_chase_point(origin, direction)
		var cam_pos := knife_cam_wall_safe(origin, wanted)
		var look := origin + direction * KNIFE_CAM_LOOK_AHEAD_M
		if index >= _replay_kill_index:
			var settle := clampf(float(index - _replay_kill_index + 1) / float(KNIFE_CAM_SETTLE_FRAMES), 0.0, 1.0)
			look = look.lerp(origin, settle)
		_knife_cam_poses.append(knife_chase_pose(cam_pos, look))
		last_origin = origin
	if _knife_cam_poses.is_empty():
		return
	_ensure_knife_cam()
	_knife_follow = true
	_knife_follow_first = first


func _ensure_knife_cam() -> void:
	if _knife_cam != null and is_instance_valid(_knife_cam):
		return
	var parent := get_parent()
	if parent == null:
		return
	_knife_cam = Camera3D.new()
	_knife_cam.name = "KnifeCam"
	_knife_cam.near = 0.05
	_knife_cam.current = false
	parent.add_child(_knife_cam)


func _update_knife_cam(index: int, frac: float) -> void:
	if not _knife_follow or index < _knife_follow_first:
		_knife_cam_off()
		return
	var local := index - _knife_follow_first
	if local < 0 or local >= _knife_cam_poses.size():
		_knife_cam_off()
		return
	var pose: Transform3D = _knife_cam_poses[local]
	if frac > 0.0 and local + 1 < _knife_cam_poses.size():
		pose = pose.interpolate_with(_knife_cam_poses[local + 1], frac)
	var settings_fov := FirstTrySettings.live.fov if FirstTrySettings.live != null else 90.0
	var blend := (float(index - _knife_follow_first) + frac) / float(KNIFE_CAM_BLEND_FRAMES)
	if blend < 1.0 and _camera != null:
		var amount := smoothstep(0.0, 1.0, clampf(blend, 0.0, 1.0))
		pose = _camera.global_transform.interpolate_with(pose, amount)
		settings_fov = lerpf(_camera.fov, settings_fov, amount)
	_ensure_knife_cam()
	if _knife_cam == null:
		return
	_knife_cam.global_transform = pose
	_knife_cam.fov = settings_fov
	if not _knife_cam_on:
		var viewport := get_viewport()
		_knife_cam_remembered = viewport.get_camera_3d() if viewport != null else _camera
		_knife_cam.make_current()
		_knife_cam_on = true
	# The recorded frame just showed the gun. Keep it off the knife shot.
	if _rifle != null:
		_rifle.visible = false
	if _pistol != null:
		_pistol.visible = false
	if _gadget != null:
		_gadget.visible = false
	if _kit_props != null:
		_kit_props.visible = false


func prop_screens() -> PropScreens:
	return _screens


func selfie_shows_photo() -> bool:
	return _selfie_showing_photo


func handheld_shows_snapshot() -> bool:
	return _handheld_showing_snap


func _build_prop_screens() -> void:
	_screens = PropScreens.new()
	_screens.name = "PropScreens"
	add_child(_screens)
	var env: Environment = null
	var world := get_world_3d()
	if world != null:
		env = world.environment
	_screens.build_selfie(_body, env)
	_screens.build_snap(world)
	var console := prop_node(TrickCatalog.HANDHELD)
	if console != null:
		var screen := console.get_node_or_null("Screen") as MeshInstance3D
		if screen != null and screen.material_override is StandardMaterial3D:
			_handheld_screen_mat = screen.material_override as StandardMaterial3D
			_handheld_live_tex = _handheld_screen_mat.albedo_texture


func _update_selfie_screen(along: float) -> void:
	if _screens == null or _selfie_screen == null:
		return
	var snapped := along >= HeldTricks.SELFIE_SNAP[0]
	if snapped and not _selfie_was_snapped:
		_screens.take_selfie()
	_selfie_was_snapped = snapped
	if along >= HeldTricks.SELFIE_SNAP[1] and _screens.selfie_taken:
		if not _selfie_showing_photo:
			_selfie_screen.albedo_texture = _screens.selfie_texture()
			_selfie_showing_photo = true
		_selfie_screen.albedo_color = Color(1, 1, 1) if not HeldTricks.selfie_flash(along) else Color(1, 1, 1)
		return
	if _selfie_showing_photo:
		_selfie_screen.albedo_texture = null
		_selfie_showing_photo = false
	_selfie_screen.albedo_color = HeldTricks.selfie_screen_color(along, _kit_trick_clock)


## The phone keeps its photo until the SELFIE trick is over, then goes back to its plain screen.
func _clear_selfie_photo_when_away() -> void:
	if not _selfie_showing_photo or _selfie_screen == null:
		return
	if _kit_trick_id == TrickCatalog.SELFIE and _kit_props != null and _kit_props.visible:
		return
	_selfie_screen.albedo_texture = null
	_selfie_showing_photo = false
	_selfie_was_snapped = false


func _take_kill_snapshot() -> void:
	if _screens == null or _camera == null:
		return
	_screens.take_snap(_camera)


func _update_handheld_replay_screen() -> void:
	var want := _replaying and _screens != null and _screens.snap_taken and replay_kit_id() == TrickCatalog.HANDHELD
	_show_handheld_snap(want)


func _show_handheld_snap(on: bool) -> void:
	if _handheld_screen_mat == null or on == _handheld_showing_snap:
		return
	_handheld_showing_snap = on
	if on:
		_handheld_screen_mat.albedo_texture = _screens.snap_texture()
	else:
		_handheld_screen_mat.albedo_texture = _handheld_live_tex


func lens_signature() -> LensSignature:
	return _lens


func lens_signed() -> bool:
	return _lens != null and _lens.is_showing()


func _ensure_lens() -> void:
	if _lens != null and is_instance_valid(_lens):
		return
	_lens = LensSignature.new()
	_lens.name = "LensSignature"
	add_child(_lens)


func _plan_lens() -> void:
	_ensure_lens()
	if _lens == null:
		return
	if _pov_trick == TrickCatalog.AUTOGRAPH and not _knife_follow:
		_lens.begin()
	else:
		_lens.end()


func _lens_end() -> void:
	if _lens != null and is_instance_valid(_lens):
		_lens.end()


## While the replayed marker is signing and the killcam is in the eyes, the signature is drawn
## onto the lens in time with the marker. Once drawn it stays until the replay ends.
func _update_lens(frame: Dictionary) -> void:
	if _lens == null or not _replaying or _pov_trick != TrickCatalog.AUTOGRAPH:
		return
	# The kill ends the trick, so a signature that was started is finished on the kill frame.
	if _replay_kill_index >= 0 and _replay_index >= _replay_kill_index and _lens.progress() > 0.0:
		_lens.set_progress(1.0)
		return
	if str(frame.get("kit_id", "")) != TrickCatalog.AUTOGRAPH or _pov_weight > 0.05:
		return
	var duration := TrickCatalog.duration(TrickCatalog.AUTOGRAPH)
	if duration <= 0.0:
		return
	var along := clampf(float(frame.get("kit_clock", 0.0)) / duration, 0.0, 1.0)
	if along < HeldTricks.MARKER_SIGN[0]:
		return
	var span: float = HeldTricks.MARKER_SIGN[1] - HeldTricks.MARKER_SIGN[0]
	_lens.set_progress((along - HeldTricks.MARKER_SIGN[0]) / span)


func replay_kit_id() -> String:
	if not _replaying:
		return ""
	return str(_replay_frame.get("kit_id", ""))


func pov_trick() -> String:
	return _pov_trick


func pov_signature() -> String:
	return _pov_signature


func pov_weight() -> float:
	return _pov_weight


func pov_cam_active() -> bool:
	return _pov_cam_on


func pov_cam_node() -> Camera3D:
	return _pov_cam


func third_person_body_shown() -> bool:
	return _pov_body_shown


func _plan_pov() -> void:
	_pov_trick = ""
	_pov_trick_start = -1
	_pov_late_end = -1
	_pov_signature = KillcamPov.POV_FIRST
	_pov_weight = 0.0
	if _knife_follow or _replay_kill_index < 0:
		return
	_pov_trick = KillcamPov.pick_trick(_replay_frames, _replay_kill_index)
	if _pov_trick == "":
		return
	_pov_trick_start = KillcamPov.trick_start(_replay_frames, _replay_kill_index, _pov_trick)
	_pov_signature = KillcamPov.preferred(_pov_trick)
	_pov_late_end = KillcamPov.late_third_end(_replay_frames, _replay_kill_index, _pov_trick)


## Shows the recorded prop trick on this replay frame, the way it looked live.
func _apply_replay_kit(frame: Dictionary) -> void:
	var id := str(frame.get("kit_id", ""))
	if id == "" or not TrickCatalog.is_prop(id):
		_clear_replay_kit()
		return
	_kit_trick_id = id
	_kit_trick_clock = float(frame.get("kit_clock", 0.0))
	_kit_trick_left = 1.0
	_replay_kit_shown = true
	_apply_swap_pose()


func _clear_replay_kit() -> void:
	if not _replay_kit_shown:
		return
	_replay_kit_shown = false
	_kit_trick_id = ""
	_kit_trick_left = 0.0
	_kit_trick_clock = 0.0
	_apply_swap_pose()


func _ensure_pov_cam() -> void:
	if _pov_cam != null and is_instance_valid(_pov_cam):
		return
	var parent := get_parent()
	if parent == null:
		return
	_pov_cam = Camera3D.new()
	_pov_cam.name = "PovCam"
	_pov_cam.near = 0.05
	_pov_cam.current = false
	parent.add_child(_pov_cam)


func _update_pov_cam(index: int, frac: float) -> void:
	if _pov_trick == "" or _knife_follow:
		_pov_cam_off()
		return
	var weight := KillcamPov.third_weight(float(index) + frac, _pov_trick_start, _replay_kill_index, _pov_signature, _pov_late_end)
	_pov_weight = weight
	if weight <= 0.001:
		_pov_cam_off()
		return
	_ensure_pov_cam()
	if _pov_cam == null or _camera == null:
		return
	var eye := _camera.global_transform
	var wanted := _third_person_pose()
	# Swing out to the player's right so the turn never passes through the body.
	var side := global_transform.basis.orthonormalized() * Vector3(KillcamPov.SWING_SIDE_M, KillcamPov.SWING_UP_M, 0.0)
	var control := eye.origin.lerp(wanted.origin, 0.5) + side
	var cam_pos := eye.origin.lerp(control, weight).lerp(control.lerp(wanted.origin, weight), weight)
	var focus := global_position + Vector3.UP * KillcamPov.THIRD_LOOK_UP_M
	var eye_look := eye.origin + (-eye.basis.z).normalized() * KillcamPov.EYE_LOOK_AHEAD_M
	var turn := smoothstep(0.0, KillcamPov.TURN_DONE_AT, weight)
	var look := eye_look.lerp(focus, turn)
	_pov_cam.global_transform = PlayerController.knife_chase_pose(cam_pos, look)
	_pov_cam.fov = lerpf(_camera.fov, KillcamPov.THIRD_FOV, weight)
	if not _pov_cam_on:
		var viewport := get_viewport()
		_pov_cam_remembered = viewport.get_camera_3d() if viewport != null else _camera
		_pov_cam.make_current()
		_pov_cam_on = true
	_show_third_person_body()
	_hide_viewmodel_for_third()
	_apply_body_flip(_replay_frame)
	_update_body_pose(_replay_frame)
	_update_third_hold()


func _third_person_pose() -> Transform3D:
	var basis := global_transform.basis.orthonormalized()
	var focus := global_position + Vector3.UP * KillcamPov.THIRD_LOOK_UP_M
	var wanted := global_position + basis * KillcamPov.third_offset()
	var cam_pos := _pov_wall_safe(focus, wanted)
	return PlayerController.knife_chase_pose(cam_pos, focus)


func _pov_wall_safe(focus: Vector3, wanted: Vector3) -> Vector3:
	var world := get_world_3d()
	if world == null:
		return wanted
	var query := PhysicsRayQueryParameters3D.create(focus, wanted)
	query.collision_mask = WORLD_MASK
	query.collide_with_bodies = true
	query.collide_with_areas = false
	query.exclude = [get_rid()]
	var hit := world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return wanted
	var hit_pos := hit.get("position") as Vector3
	var back := focus - hit_pos
	if back.length() < KillcamPov.WALL_PAD_M:
		return focus
	return hit_pos + back.normalized() * KillcamPov.WALL_PAD_M


func _show_third_person_body() -> void:
	if _body == null or not is_instance_valid(_body):
		return
	_ensure_body_anim()
	_set_body_shadow_mode(_body, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	_pov_body_shown = true


func _set_body_shadow_mode(node: Node, mode: GeometryInstance3D.ShadowCastingSetting) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = mode
	for child in node.get_children():
		_set_body_shadow_mode(child, mode)


## A flip turns the camera in first person. In third person the body turns instead, around its middle.
func _apply_body_flip(frame: Dictionary) -> void:
	if _body == null or not is_instance_valid(_body):
		return
	var angle := float(frame.get("flip_offset", 0.0))
	var center := Vector3(0.0, KillcamPov.BODY_CENTER_Y, 0.0)
	var turn := Basis(Vector3.RIGHT, angle)
	_body.transform = Transform3D(turn, center - turn * center)


func _reset_pov_body() -> void:
	if _body != null and is_instance_valid(_body):
		_body.transform = Transform3D.IDENTITY


func _hide_viewmodel_for_third() -> void:
	for node in [_rifle, _pistol, _gadget]:
		if node != null and node.visible:
			node.visible = false
			if not _pov_hidden.has(node):
				_pov_hidden.append(node)


func _pov_cam_off() -> void:
	if _body_anim != null and is_instance_valid(_body_anim) and (_body_pose != BodyPose.REST or _body_anim.hold_active()):
		_body_anim.reset_now()
	_third_parts = []
	_hide_third_rifle()
	_body_pose = BodyPose.REST
	if _pov_body_shown:
		_pov_body_shown = false
		if _body != null and is_instance_valid(_body):
			_set_shadow_only(_body)
	var was_hidden := not _pov_hidden.is_empty()
	_pov_hidden.clear()
	if was_hidden and _replaying and not _replay_frame.is_empty():
		# Put the recorded visibility back. A two-hand trick keeps the rifle hidden.
		_apply_recorded_node(_rifle, _replay_frame, "rifle", "rifle_on")
		_apply_recorded_node(_pistol, _replay_frame, "pistol", "pistol_on")
		_apply_recorded_node(_gadget, _replay_frame, "gadget", "gadget_on")
		_apply_replay_kit(_replay_frame)
	_reset_pov_body()
	if not _pov_cam_on:
		return
	_pov_cam_on = false
	if _pov_cam != null and is_instance_valid(_pov_cam):
		_pov_cam.current = false
	if _pov_cam_remembered != null and is_instance_valid(_pov_cam_remembered):
		_pov_cam_remembered.make_current()
	elif _camera != null:
		_camera.make_current()
	_pov_cam_remembered = null


func body_animator() -> BodyAnimator:
	return _body_anim


## FT26C: the props placed on the body's hands for the third-person camera, as [node, side, part in fist].
func third_hold_parts() -> Array:
	return _third_parts


## FT26C: while the third-person body shows a prop trick, its arms reach the hold and the prop is
## carried by its hands. The first-person trick arms stay hidden from this camera.
func _update_third_hold() -> void:
	if _body_anim == null or not is_instance_valid(_body_anim) or not _body_anim.ready_ok:
		return
	var id := _kit_trick_id
	var prop_wanted := _replay_kit_shown and TrickCatalog.is_prop(id) and BodyHold.has_map(id)
	var rifle_wanted := BodyRifle.wanted(_replay_frame, id if _replay_kit_shown else "")
	if _pov_weight < THIRD_HOLD_FROM or _camera == null or (not prop_wanted and not rifle_wanted):
		_body_anim.clear_hold()
		_third_parts = []
		_hide_third_rifle()
		return
	var fists := {}
	var shapes := {}
	var parts: Array = []
	if prop_wanted:
		var data := _first_person_hold(id)
		if not data.is_empty():
			if _trick_arms != null and is_instance_valid(_trick_arms):
				_trick_arms.visible = false
			var along := _kit_along(id)
			var cam_fists: Dictionary = data["fists"]
			for side in cam_fists.keys():
				fists[side] = BodyHold.map_fist(id, side, cam_fists[side], along, _body_anim.arm_scale)
				shapes[side] = GripShapes.grip_for(id, side)
			for part in data["parts"]:
				var fist: Transform3D = cam_fists[part[1]]
				parts.append([part[0], part[1], fist.affine_inverse() * (part[2] as Transform3D)])
	# FT27C: the rifle rides the right hand. The left hand joins it on the forend unless a one-hand trick has it.
	var carrying := false
	if rifle_wanted:
		_ensure_third_rifle()
		if _third_rifle != null:
			var place := BodyRifle.placement(_body_anim.arm_scale, _third_kick())
			var rifle_fists: Dictionary = place["fists"]
			fists["Right"] = rifle_fists["Right"]
			shapes["Right"] = GripShapes.grip_for("rifle", "Right")
			if not fists.has("Left"):
				fists["Left"] = rifle_fists["Left"]
				shapes["Left"] = GripShapes.grip_for("rifle", "Left")
			parts.append([_third_rifle, "Right", place["rifle_in_right_fist"]])
			_third_rifle_scale = float(place["scale"])
			carrying = true
	if fists.is_empty():
		_body_anim.clear_hold()
		_third_parts = []
		_hide_third_rifle()
		return
	_body_anim.set_hold(fists, shapes)
	_third_parts = parts
	if _third_rifle != null and is_instance_valid(_third_rifle):
		_third_rifle.visible = carrying


## FT27C: the world copy of the sniper that the third-person body carries. Built the first time it is needed.
func _ensure_third_rifle() -> void:
	if _third_rifle != null and is_instance_valid(_third_rifle):
		return
	var imported := SNIPER_VIEWMODEL_SCENE.instantiate()
	var viewmodel := imported.get_node_or_null("SniperViewmodel") as Node3D
	if viewmodel == null:
		imported.free()
		return
	viewmodel.owner = null
	imported.remove_child(viewmodel)
	imported.free()
	viewmodel.position = Vector3.ZERO
	viewmodel.rotation = Vector3.ZERO
	viewmodel.scale = Vector3.ONE
	var holder := Node3D.new()
	holder.name = "ThirdRifle"
	holder.visible = false
	add_child(holder)
	holder.add_child(viewmodel)
	_prepare_world_rifle_meshes(viewmodel)
	_third_rifle = holder


## Same colours as the first-person gun. It draws like any world object: normal depth, normal FOV, casts a shadow.
func _prepare_world_rifle_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mesh.mesh != null:
			for surface in mesh.mesh.get_surface_count():
				var source := mesh.mesh.surface_get_material(surface)
				if source is BaseMaterial3D:
					var mat := (source as BaseMaterial3D).duplicate() as BaseMaterial3D
					mat.cull_mode = BaseMaterial3D.CULL_DISABLED
					mesh.set_surface_override_material(surface, mat)
	for child in node.get_children():
		_prepare_world_rifle_meshes(child)


func _hide_third_rifle() -> void:
	if _third_rifle != null and is_instance_valid(_third_rifle):
		_third_rifle.visible = false


## The third-person rifle, or null before the first third-person killcam that needs it.
func third_rifle_node() -> Node3D:
	return _third_rifle


## Where the first-person hands hold the active prop, in camera space: {"fists": {side: fist}, "parts": [[node, side, part]]}.
## It reads what the first-person code just placed, so the third-person hold follows the same motion.
func _first_person_hold(id: String) -> Dictionary:
	var prop := prop_node(id)
	if prop == null:
		return {}
	var along := _kit_along(id)
	var cam_inv := _camera.global_transform.affine_inverse()
	var fists := {}
	var parts: Array = []
	if id == TrickCatalog.DEFIB_CHARGE:
		var left := prop.get_node_or_null("PaddleL") as Node3D
		var right := prop.get_node_or_null("PaddleR") as Node3D
		if left == null or right == null:
			return {}
		var left_cam: Transform3D = cam_inv * left.global_transform
		var right_cam: Transform3D = cam_inv * right.global_transform
		var left_roll := Transform3D(Basis(Vector3(0.0, 0.0, 1.0), deg_to_rad(DEFIB_LEFT_ROLL_DEG)), Vector3.ZERO)
		var right_roll := Transform3D(Basis(Vector3(0.0, 0.0, 1.0), deg_to_rad(DEFIB_RIGHT_ROLL_DEG)), Vector3.ZERO)
		fists["Left"] = left_cam * left_roll.affine_inverse()
		fists["Right"] = right_cam * right_roll.affine_inverse()
		parts = [[prop, "Left", cam_inv * prop.global_transform], [left, "Left", left_cam], [right, "Right", right_cam]]
	elif id == TrickCatalog.COFFEE_SIP:
		var cup := _coffee_cup_target(along)
		var in_fist := Transform3D(Basis.IDENTITY, Vector3(COFFEE_CUP_IN_FIST, 0.0, COFFEE_CUP_ALONG))
		fists["Left"] = cup * in_fist.affine_inverse()
		parts = [[prop, "Left", cup]]
	elif HeldTricks.is_left_hand(id):
		var pose := HeldTricks.left_pose(id, along, _kit_trick_clock)
		if pose.is_empty():
			return {}
		fists["Left"] = pose["fist"]
		parts = [[prop, "Left", pose["prop"]]]
	elif HeldTricks.is_two_hand_held(id):
		var pose := HeldTricks.two_hand_pose(id, along, _kit_trick_clock)
		if pose.is_empty():
			return {}
		fists["Left"] = pose["left"]
		fists["Right"] = pose["right"]
		var carrier := "Right" if id == HeldTricks.BLUNT_ROLL else "Left"
		parts = [[prop, carrier, pose["prop"]]]
		var spoon := prop.get_node_or_null("Spoon") as Node3D
		if spoon != null and pose.has("spoon"):
			parts.append([spoon, "Right", pose["spoon"]])
	else:
		return {}
	return {"fists": fists, "parts": parts}


## Runs after the body animator moved the arms: each prop part goes where its hand really is.
func _place_props_in_hands() -> void:
	if _third_parts.is_empty() or _body_anim == null or not is_instance_valid(_body_anim) or _body_anim.skeleton == null:
		return
	var fists: Dictionary = _body_anim.hold_fists
	if fists.is_empty():
		return
	var sk_global := _body_anim.skeleton.global_transform
	for part in _third_parts:
		var node := part[0] as Node3D
		if node == null or not is_instance_valid(node) or not fists.has(part[1]):
			continue
		var placed: Transform3D = sk_global * (fists[part[1]] as Transform3D) * (part[2] as Transform3D)
		if node == _third_rifle:
			placed.basis = placed.basis.scaled_local(Vector3.ONE * _third_rifle_scale)
		node.global_transform = placed


func body_pose() -> String:
	return _body_pose


func _body_key() -> String:
	return CharacterRoster.body_path_for(character_id).get_file().get_basename()


func _setup_body_anim() -> void:
	if _body_anim != null and is_instance_valid(_body_anim):
		_body_anim.queue_free()
	_body_anim = BodyAnimator.new()
	_body_anim.name = "BodyAnimator"
	add_child(_body_anim)
	_body_anim.setup(_body, _body_key())
	_body_pose = BodyPose.REST


func _ensure_body_anim() -> void:
	if _body_anim == null or not is_instance_valid(_body_anim):
		_setup_body_anim()


## While the third-person body shows, pick the pose for this replay frame and blend toward it.
func _update_body_pose(frame: Dictionary) -> void:
	if _body_anim == null or not is_instance_valid(_body_anim) or not _body_anim.ready_ok:
		return
	var want := BodyPose.pose_for_frame(frame)
	if want == _body_pose:
		return
	_body_pose = want
	_body_anim.set_pose(want)


func _knife_cam_off() -> void:
	if not _knife_cam_on:
		return
	_knife_cam_on = false
	if _knife_cam != null and is_instance_valid(_knife_cam):
		_knife_cam.current = false
	if _knife_cam_remembered != null and is_instance_valid(_knife_cam_remembered):
		_knife_cam_remembered.make_current()
	elif _camera != null:
		_camera.make_current()
	_knife_cam_remembered = null


func _apply_recorded_node(node: Node3D, frame: Dictionary, transform_key: String, visible_key: String) -> void:
	if node == null or not frame.has(transform_key):
		return
	node.transform = frame[transform_key]
	if frame.has(visible_key):
		node.visible = bool(frame[visible_key])


func _mark_frame_downs(frame: Dictionary) -> void:
	if not frame.has("downs") or get_tree() == null:
		return
	var names: PackedStringArray = frame["downs"]
	if names.is_empty():
		return
	for node in get_tree().get_nodes_in_group("targets"):
		if node is TargetDummy and names.has(node.name):
			(node as TargetDummy).mark_hit()


func flips_unlocked() -> bool:
	return FLIPS_UNLOCKED


func is_flipping() -> bool:
	return _flip_left > 0.0


func flip_offset_degrees() -> float:
	return rad_to_deg(_flip_offset)


func flip_twist_degrees() -> float:
	return _flip_twist_deg


func flip_fire_locked() -> bool:
	return is_flipping() or _flip_recover_left > 0.0


func flip_pressed(front: bool) -> bool:
	if not flips_unlocked():
		return false
	if kit_trick_active():
		return false
	if _clip.state != ClipState.State.AIRBORNE or _clip.round_over:
		return false
	if is_flipping():
		return false
	if get_tree() != null and get_tree().paused:
		return false
	if _ads:
		return false
	_flip_front = front
	_flip_steady = FirstTrySettings.live != null and FirstTrySettings.live.steady_flips
	_flip_left = FLIP_DURATION_S
	_flip_offset = 0.0
	_flip_twist_deg = 0.0
	_apply_camera_pose()
	return true


func _tick_flip(delta: float) -> void:
	if _flip_recover_left > 0.0:
		_flip_recover_left = maxf(_flip_recover_left - delta, 0.0)
	if not is_flipping():
		return
	if _clip.state != ClipState.State.AIRBORNE or _clip.round_over:
		_clear_flip()
		return
	_flip_left -= delta
	if _flip_left <= 0.0:
		_finish_flip()
		return
	var progress := 1.0 - _flip_left / FLIP_DURATION_S
	var eased := progress * progress * (3.0 - 2.0 * progress)
	var sign := -1.0 if _flip_front else 1.0
	if _flip_steady:
		_flip_offset = sign * deg_to_rad(FLIP_STEADY_NOD_DEG) * sin(PI * progress)
	else:
		_flip_offset = sign * TAU * eased
	_apply_camera_pose()


func _finish_flip() -> void:
	var front := _flip_front
	var twist := _flip_twist_deg
	_flip_left = 0.0
	_flip_offset = 0.0
	_flip_twist_deg = 0.0
	_apply_camera_pose()
	_flip_recover_left = FLIP_RECOVER_S
	_tricks.set_airborne(true)
	_take_drain_snap()
	if _tricks.register_flip(front, twist):
		_commit_trick()
	clip_changed.emit()


func _clear_flip() -> void:
	_flip_left = 0.0
	_flip_offset = 0.0
	_flip_twist_deg = 0.0
	_flip_recover_left = 0.0
	_apply_camera_pose()


func _tick_kit_trick(delta: float) -> void:
	if _kit_trick_id == "":
		return
	if _clip.state != ClipState.State.AIRBORNE or _clip.round_over:
		_clear_kit_trick()
		return
	_kit_trick_left -= delta
	_kit_trick_clock += delta
	if _kit_trick_left <= 0.0:
		_finish_kit_trick()
		return
	_apply_swap_pose()


func _finish_kit_trick() -> void:
	var id := _kit_trick_id
	var two_hand := TrickCatalog.is_two_hand(id)
	_kit_trick_id = ""
	_kit_trick_left = 0.0
	_kit_trick_clock = 0.0
	if two_hand:
		_pay_kit_trick(id)
	_apply_swap_pose()


func _clear_kit_trick() -> void:
	if _kit_trick_id == "":
		return
	_kit_trick_id = ""
	_kit_trick_left = 0.0
	_kit_trick_clock = 0.0
	_apply_swap_pose()


func _pay_kit_trick(id: String) -> void:
	_tricks.set_airborne(true)
	_take_drain_snap()
	if _tricks.register_kit_trick(TrickCatalog.label(id)):
		_commit_trick()
	clip_changed.emit()


func _is_flip_press(event: InputEvent, keycode: Key, button: JoyButton) -> bool:
	if not event.is_pressed() or event.is_echo():
		return false
	if event is InputEventKey:
		return (event as InputEventKey).physical_keycode == keycode
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).button_index == button
	return false


func is_hanging() -> bool:
	return _hang_ladder != null


func hang_time_left() -> float:
	return _hang_left


func ladder_let_go() -> void:
	if not is_hanging():
		return
	_end_hang("let go")


func ladder_lurch() -> bool:
	if not is_hanging():
		return false
	var age := LADDER_HANG_MAX_S - _hang_left
	if age < LADDER_LURCH_LOCK_S:
		return false
	var outward := (_hang_ladder.get_meta("outward") as Vector3).normalized()
	_tricks.set_airborne(true)
	_take_drain_snap()
	if _tricks.upgrade_ladder_to_lurch():
		_commit_trick()
	_end_hang("lurch")
	velocity = outward * LADDER_LURCH_PUSH_MPS + Vector3.UP * LADDER_LURCH_UP_MPS
	clip_changed.emit()
	return true


func _tick_hang(delta: float) -> void:
	if not is_hanging():
		return
	if _clip.round_over:
		_end_hang("round over")
		return
	if Input.is_action_just_pressed("jump") and ladder_lurch():
		return
	_hang_left -= delta
	if _hang_left <= 0.0:
		_end_hang("time")


func _end_hang(reason: String) -> void:
	velocity = Vector3.ZERO
	_hang_ladder = null
	_hang_left = 0.0
	ladder_release_reason = reason


func _try_grab_ladder() -> void:
	if is_hanging() or _clip.state != ClipState.State.AIRBORNE or _clip.round_over:
		return
	if is_on_floor() or velocity.y > 0.0:
		return
	for node in get_tree().get_nodes_in_group("grab_ladder"):
		if not node is Node3D:
			continue
		var ladder := node as Node3D
		if _used_ladders.has(ladder.name):
			continue
		if not _feet_in_grab_zone(ladder):
			continue
		_begin_hang(ladder)
		return


func _feet_in_grab_zone(ladder: Node3D) -> bool:
	var outward := ladder.get_meta("outward") as Vector3
	var y_min := float(ladder.get_meta("y_min"))
	var y_max := float(ladder.get_meta("y_max"))
	var feet := global_position
	if feet.y < y_min or feet.y > y_max:
		return false
	var delta := feet - ladder.global_position
	var along := delta.dot(outward)
	if along < -0.3 or along > 1.3:
		return false
	var side_axis := Vector3.UP.cross(outward)
	if side_axis.length_squared() < 0.0001:
		return false
	side_axis = side_axis.normalized()
	return absf(delta.dot(side_axis)) <= 0.9


func _begin_hang(ladder: Node3D) -> void:
	var outward := (ladder.get_meta("outward") as Vector3).normalized()
	var side_axis := Vector3.UP.cross(outward).normalized()
	var feet := global_position
	var side := (feet - ladder.global_position).dot(side_axis)
	var clamped := clampf(side, -LADDER_SIDE_CLAMP_M, LADDER_SIDE_CLAMP_M)
	var hang_top := float(ladder.get_meta("hang_top_y"))
	global_position = ladder.global_position + outward * LADDER_HANG_OFFSET_M + side_axis * clamped
	global_position.y = minf(feet.y, hang_top)
	velocity = Vector3.ZERO
	_hang_ladder = ladder
	_hang_left = LADDER_HANG_MAX_S
	_used_ladders.append(ladder.name)
	ladder_release_reason = ""
	_tricks.set_airborne(true)
	_take_drain_snap()
	if _tricks.register_ladder_stall():
		_commit_trick()
	force_update_transform()
	clip_changed.emit()


func _apply_movement(delta: float) -> void:
	if is_hanging():
		velocity = Vector3.ZERO
		return
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish := global_transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)
	wish.y = 0.0
	if wish.length() > 0.001:
		wish = wish.normalized()
	if is_on_floor():
		var target := wish * WALK_SPEED
		velocity.x = move_toward(velocity.x, target.x, GROUND_ACCEL * delta)
		velocity.z = move_toward(velocity.z, target.z, GROUND_ACCEL * delta)
		if Input.is_action_just_pressed("jump"):
			velocity.y = JUMP_VELOCITY
		elif velocity.y < 0.0:
			velocity.y = 0.0
	else:
		# Feather Fall only slows the way down. A jump still climbs at full gravity.
		var fall_scale := fall_gravity_multiplier() if velocity.y < 0.0 else 1.0
		velocity.y -= _gravity * fall_scale * delta
		if wish.length() > 0.001:
			var target_air := wish * WALK_SPEED
			velocity.x = move_toward(velocity.x, target_air.x, AIR_ACCEL * delta)
			velocity.z = move_toward(velocity.z, target_air.z, AIR_ACCEL * delta)
	move_and_slide()


func _begin_one_way(to_pistol: bool) -> void:
	var origin := swap_dip()
	var span := SWAP_ONE_WAY_S
	if _swap_left_s > 0.0 and _swap_span_s > 0.0:
		span = maxf(_swap_span_s - _swap_left_s, 0.0)
	_swap_from_dip = origin
	_swap_to_dip = 1.0 if to_pistol else 0.0
	_swap_span_s = span
	_swap_left_s = span
	if span <= 0.0001:
		_swap_left_s = 0.0
		_swap_span_s = 0.0
		_weapon_pistol = to_pistol
	_apply_swap_pose()


func _refresh_ads() -> void:
	var held := Input.is_action_pressed("ads") and not get_tree().paused and not _weapon_pistol and not kit_trick_two_hand()
	if held == _ads:
		return
	_ads_hold_s = 0.0
	_ads = held
	if held:
		_cancel_inspect()
	_apply_fov()


func _track_yaw(frame_delta: float) -> void:
	var yaw := rotation.y
	if not _yaw_seeded:
		_seed_yaw()
		return
	var delta := wrapf(yaw - _last_yaw, -PI, PI)
	_last_yaw = yaw
	var spinning := _clip.state == ClipState.State.AIRBORNE and not _clip.round_over
	_tricks.set_airborne(spinning)
	if not spinning:
		_fast_yaw = false
		return
	var degrees := rad_to_deg(delta)
	if is_flipping():
		_flip_twist_deg += degrees
	_take_drain_snap()
	_tricks.add_yaw_degrees(degrees)
	var switched := _tricks.take_switchback_pulse()
	var speed := 0.0
	if frame_delta > 0.0:
		speed = absf(degrees) / frame_delta
	var fast := speed + 0.0001 >= TrickTracker.AIM_YAW_DPS
	if switched or fast:
		_commit_trick()
	_apply_yaw_speed(speed)
	if _draining:
		_push_drain()


func _apply_yaw_speed(deg_per_sec: float) -> void:
	if deg_per_sec + 0.0001 >= TrickTracker.AIM_YAW_DPS:
		_had_aim_trick = true
		_fast_yaw = true
		_last_trick_clock = _swap_clock_s
		return
	if _fast_yaw:
		_last_trick_clock = _swap_clock_s
	_fast_yaw = false


func _mark_trick_input() -> void:
	_had_aim_trick = true
	_last_trick_clock = _swap_clock_s


func _clear_aim_settle() -> void:
	_had_aim_trick = false
	_fast_yaw = false
	_last_trick_clock = _swap_clock_s
	_air_start_clock = _swap_clock_s
	_shot_hold = false
	_draining = false
	_frozen_base_lost = 0.0
	_frozen_mult_steps = 0
	_drain_origin_raw = 0.0
	_drain_origin_shown = 0.0
	_tricks.set_drain_loss(0.0, 0)


func _take_drain_snap() -> void:
	_snap_loss = _live_base_lost()
	_snap_steps = _live_mult_steps()
	_snap_draining = _draining


## Trick inputs are fast airborne yaw, a scored Switchback, a scored Y-Y, a scored inspect, or a ladder grab.
## A pause tap is not a trick input: it does not reset idle, drain, or aim-settle.
func _commit_trick() -> void:
	if _snap_draining:
		_frozen_base_lost = _snap_loss
		_frozen_mult_steps = _snap_steps
		_draining = false
	_shot_hold = false
	_mark_trick_input()
	_push_drain()


func _hold_drain() -> void:
	if _draining:
		_frozen_base_lost = _live_base_lost()
		_frozen_mult_steps = _live_mult_steps()
		_draining = false
	_shot_hold = true
	_push_drain()


func _sync_drain() -> void:
	var open := _clip.state == ClipState.State.AIRBORNE and not _clip.round_over
	if _shot_hold or not open:
		if _draining:
			_frozen_base_lost = _live_base_lost()
			_frozen_mult_steps = _live_mult_steps()
			_draining = false
		_push_drain()
		return
	var idle := idle_air_timer()
	if idle + 0.0001 < TrickTracker.DEAD_AIR_GRACE_S:
		if _draining:
			_frozen_base_lost = _live_base_lost()
			_frozen_mult_steps = _live_mult_steps()
			_draining = false
		_push_drain()
		return
	if not _draining:
		_draining = true
		_drain_origin_raw = float(_tricks.base_sum())
		_drain_origin_shown = maxf(0.0, _drain_origin_raw - _frozen_base_lost)
	_push_drain()


func _push_drain() -> void:
	_tricks.set_drain_loss(_live_base_lost(), _live_mult_steps())


func _live_base_lost() -> float:
	if not _draining:
		return _frozen_base_lost
	var drain_t := maxf(0.0, idle_air_timer() - TrickTracker.DEAD_AIR_GRACE_S)
	var decay := pow(0.5, drain_t / TrickTracker.DRAIN_HALVE_S)
	var extra := maxf(0.0, float(_tricks.base_sum()) - _drain_origin_raw)
	var shown := _drain_origin_shown * decay + extra
	return maxf(0.0, float(_tricks.base_sum()) - shown)


func _live_mult_steps() -> int:
	if not _draining:
		return _frozen_mult_steps
	var drain_t := maxf(0.0, idle_air_timer() - TrickTracker.DEAD_AIR_GRACE_S)
	var added := int(floor((drain_t + 0.0001) / TrickTracker.DRAIN_HALVE_S))
	return _frozen_mult_steps + added


func menu_tap_pressed() -> void:
	_pause_tap_clock = _swap_clock_s
	_pause_flash_start = _swap_clock_s
	_pause_flash_closed = false
	if _clip.state == ClipState.State.AIRBORNE and not _clip.round_over:
		_tricks.set_airborne(true)
		if _tricks.register_pause():
			clip_changed.emit()


func close_pause_flash() -> void:
	_pause_flash_closed = true


func clear_pause_tap() -> void:
	_pause_tap_clock = -1.0
	_pause_flash_start = -1.0
	_pause_flash_closed = true


func pause_tap_armed() -> bool:
	return _pause_tap_clock >= 0.0


func pause_tap_age() -> float:
	if _pause_tap_clock < 0.0:
		return -1.0
	return _swap_clock_s - _pause_tap_clock


func pause_flash_active() -> bool:
	if _pause_flash_closed or _pause_flash_start < 0.0:
		return false
	return (_swap_clock_s - _pause_flash_start) + 0.0001 < PAUSE_TAP_FLASH_S


func _pause_shot_window_open(shot_airborne: bool) -> bool:
	if not shot_airborne or _pause_tap_clock < 0.0:
		return false
	return pause_tap_age() <= TrickTracker.PAUSE_SHOT_WINDOW_S + 0.0001


func _aim_bonus_for(shot_airborne: bool) -> float:
	return TrickTracker.aim_settle_multiplier(_had_aim_trick, shot_airborne, aim_settle_seconds())


func _seed_yaw() -> void:
	_last_yaw = rotation.y
	_yaw_seeded = true


func _tick_inspect(delta: float) -> void:
	if _inspect_left_s <= 0.0:
		return
	_inspect_left_s = maxf(_inspect_left_s - delta, 0.0)


func _cancel_inspect() -> void:
	if _inspect_left_s <= 0.0:
		return
	_inspect_left_s = 0.0
	_apply_swap_pose()


func _weapon_dip() -> float:
	var dip := maxf(swap_dip(), gadget_dip())
	if kit_trick_two_hand():
		dip = maxf(dip, 1.0)
	return dip


func _apply_swap_pose() -> void:
	if _rifle == null:
		return
	_pose_rifle()
	_apply_rifle_visibility()
	_apply_pistol_pose(swap_dip())
	_apply_gadget_pose()
	_apply_kit_prop_pose()
	_clear_selfie_photo_when_away()


func _apply_fov() -> void:
	if _camera == null:
		return
	var base := FirstTrySettings.live.fov
	if _ads:
		_camera.fov = ads_fov_for(base)
	else:
		_camera.fov = base
	_apply_rifle_visibility()
	_apply_pistol_pose(swap_dip())
	_apply_gadget_pose()
	_apply_kit_prop_pose()


func _apply_camera_pose() -> void:
	if _camera_pivot == null:
		return
	var pivot_x := _pitch + _kick + _flip_offset
	if _flip_steady and is_flipping():
		var limit := deg_to_rad(PITCH_LIMIT_DEG)
		pivot_x = clampf(pivot_x, -limit, limit)
	_camera_pivot.rotation.x = pivot_x


func _on_settings_changed() -> void:
	_apply_fov()


func _cache_spawns() -> void:
	_spawns.clear()
	var points := get_parent().get_node("DropPoints") as Node3D
	for index in 4:
		_spawns.append(points.get_node("Spawn_%d" % (index + 1)) as Marker3D)


func _restore_targets() -> void:
	for node in get_tree().get_nodes_in_group("targets"):
		if node is TargetDummy:
			(node as TargetDummy).restore()


func _capture_mouse() -> void:
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _show_shot_tracers(from: Vector3, to: Vector3) -> void:
	if shot_bounced:
		_place_tracer(_tracer, from, last_bounce_point, true)
		_place_tracer(_tracer_bounce, last_bounce_point, to, false)
		_tracer_left = RICOCHET_TRACER_SECONDS
	else:
		_place_tracer(_tracer, from, to, true)
		if _tracer_bounce != null:
			_tracer_bounce.visible = false
		_tracer_left = TRACER_SECONDS


func _place_tracer(tracer: MeshInstance3D, from: Vector3, to: Vector3, lead_in: bool) -> void:
	if tracer == null:
		return
	var delta := to - from
	var full := delta.length()
	if full < 0.05:
		tracer.visible = false
		return
	var start := from
	# The camera leg starts ahead of the eye so the segment stays a thin line.
	if lead_in and full > 1.0:
		start = from + delta * (0.9 / full)
	var span := to - start
	var length := span.length()
	if length < 0.02:
		tracer.visible = false
		return
	tracer.visible = true
	tracer.global_position = start + span * 0.5
	var dir := span / length
	if absf(dir.dot(Vector3.UP)) > 0.98:
		tracer.look_at(to, Vector3.RIGHT)
	else:
		tracer.look_at(to, Vector3.UP)
	tracer.scale = Vector3(1.0, 1.0, length)


func _update_tracer(delta: float) -> void:
	if _tracer_left <= 0.0:
		return
	_tracer_left -= delta
	if _tracer_left <= 0.0:
		_tracer.visible = false
		if _tracer_bounce != null:
			_tracer_bounce.visible = false


func _make_tracer(tracer_name: String, color: Color) -> MeshInstance3D:
	var tracer := MeshInstance3D.new()
	tracer.name = tracer_name
	tracer.top_level = true
	tracer.visible = false
	tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box := BoxMesh.new()
	box.size = Vector3(0.025, 0.025, 1.0)
	tracer.mesh = box
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	tracer.material_override = mat
	return tracer


func _build_tracer() -> void:
	_tracer = _make_tracer("Tracer", Color("#FDE68A"))
	add_child(_tracer)
	_tracer_bounce = _make_tracer("TracerBounce", Color("#22D3EE"))
	add_child(_tracer_bounce)


func _build_rifle() -> void:
	var rifle := Node3D.new()
	rifle.name = "Rifle"
	rifle.position = VIEWMODEL_POSITION
	rifle.rotation_degrees = VIEWMODEL_ROTATION_DEG
	rifle.scale = Vector3.ONE * VIEWMODEL_SCALE
	_camera.add_child(rifle)
	var imported := SNIPER_VIEWMODEL_SCENE.instantiate()
	var viewmodel := imported.get_node("SniperViewmodel") as Node3D
	viewmodel.owner = null
	imported.remove_child(viewmodel)
	viewmodel.position = Vector3.ZERO
	viewmodel.rotation = Vector3.ZERO
	viewmodel.scale = Vector3.ONE
	rifle.add_child(viewmodel)
	imported.free()
	_prepare_viewmodel_meshes(viewmodel)
	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = MUZZLE_LOCAL
	rifle.add_child(muzzle)
	_rifle = rifle


# The arms are tied to the Rifle node on purpose, so they dip, hide and inspect with the rifle.
func apply_character(id: String) -> String:
	var resolved := CharacterRoster.resolve_id(id)
	if resolved == character_id and _body != null and is_instance_valid(_body):
		return resolved
	_drop_trick_arms()
	_left_arm_posed = false
	character_id = resolved
	_drop_character_node(_arms)
	_arms = null
	_right_arm_on_bolt = false
	_drop_character_node(_body)
	_body = null
	_build_arms()
	_build_body()
	_setup_body_anim()
	if _screens != null:
		_screens.refresh_selfie_body(_body)
	return resolved


func _drop_character_node(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	var parent := node.get_parent()
	if parent != null:
		parent.remove_child(node)
	node.free()


func _build_arms() -> void:
	if _rifle == null:
		return
	var arms := player_arms_from(CharacterRoster.arms_path_for(character_id))
	if arms == null and character_id != CharacterRoster.DEFAULT_ID:
		arms = player_arms_from(PLAYER_ARMS_PATH)
	if arms == null:
		return
	arms.name = "PlayerArms"
	arms.position += PLAYER_ARMS_OFFSET
	_rifle.add_child(arms)
	_prepare_viewmodel_meshes(arms)
	_arms = arms


func _ensure_trick_arms() -> Skeleton3D:
	if _kit_props == null:
		return null
	var path := CharacterRoster.arms_path_for(character_id)
	if path == "" or not ResourceLoader.exists(path):
		path = PLAYER_ARMS_PATH
	if _trick_arms != null and is_instance_valid(_trick_arms) and _trick_arms_path != path:
		_drop_trick_arms()
	if _trick_arms == null or not is_instance_valid(_trick_arms):
		var arms := player_arms_from(path)
		if arms == null and path != PLAYER_ARMS_PATH:
			path = PLAYER_ARMS_PATH
			arms = player_arms_from(path)
		if arms == null:
			return null
		arms.name = TRICK_ARMS_NODE
		var euler := Vector3(
			deg_to_rad(VIEWMODEL_ROTATION_DEG.x),
			deg_to_rad(VIEWMODEL_ROTATION_DEG.y),
			deg_to_rad(VIEWMODEL_ROTATION_DEG.z)
		)
		arms.transform = Transform3D(Basis.from_euler(euler), VIEWMODEL_POSITION) * arms.transform
		arms.visible = false
		_kit_props.add_child(arms)
		_prepare_viewmodel_meshes(arms)
		_trick_arms = arms
		_trick_arms_path = path
	return trick_arms_skeleton()


func _drop_trick_arms() -> void:
	if _trick_arms != null and is_instance_valid(_trick_arms):
		var parent := _trick_arms.get_parent()
		if parent != null:
			parent.remove_child(_trick_arms)
		_trick_arms.free()
	_trick_arms = null
	_trick_arms_path = ""


func _hold_paddles(prop: Node3D) -> bool:
	if prop == null or not bool(prop.get_meta("from_glb", false)) or _camera == null:
		return false
	var left := prop.get_node_or_null("PaddleL") as Node3D
	var right := prop.get_node_or_null("PaddleR") as Node3D
	if left == null or right == null:
		return false
	var sk := _ensure_trick_arms()
	if sk == null or not ArmHold.has_arm(sk, "Left") or not ArmHold.has_arm(sk, "Right"):
		return false
	prop.force_update_transform()
	left.force_update_transform()
	right.force_update_transform()
	var sk_from_cam := sk.global_transform.affine_inverse() * _camera.global_transform
	for side in ["Left", "Right"]:
		var paddle := left if side == "Left" else right
		var grip := defib_grip(sk, side)
		var hand := sk.global_transform.affine_inverse() * paddle.global_transform * grip.affine_inverse()
		var shoulder := LEFT_SHOULDER_DIR if side == "Left" else RIGHT_SHOULDER_DIR
		ArmHold.place_hand(sk, side, hand, (sk_from_cam.basis * shoulder).normalized())
	return true


func _skeleton_under(root_node: Node) -> Skeleton3D:
	if root_node == null or not is_instance_valid(root_node):
		return null
	return root_node.find_child("Skeleton3D", true, false) as Skeleton3D


func _build_body() -> void:
	var body := player_body_from(CharacterRoster.body_path_for(character_id))
	body.name = "PlayerBodyShadow"
	body.position = Vector3.ZERO
	add_child(body)
	_set_shadow_only(body)
	_body = body
	_setup_body_anim()


func player_arms_node() -> Node3D:
	return _arms


func player_body_node() -> Node3D:
	return _body


static func player_arms_from(path: String) -> Node3D:
	if path == "" or not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var imported := packed.instantiate()
	var arms := imported.get_node_or_null(PLAYER_ARMS_ROOT_NODE) as Node3D
	if arms == null and imported.name == PLAYER_ARMS_ROOT_NODE and imported is Node3D:
		arms = imported
	if arms == null:
		imported.free()
		return null
	var anchor := arms.get_node_or_null(PLAYER_ARMS_ANCHOR_NODE) as Node3D
	var anchor_xform := Transform3D.IDENTITY
	if anchor != null:
		anchor_xform = anchor.transform
		anchor.free()
	if arms != imported:
		arms.owner = null
		var parent := arms.get_parent()
		if parent != null:
			parent.remove_child(arms)
		imported.free()
	# The inverse puts the baked rifle grip on the Rifle node's origin.
	arms.transform = anchor_xform.affine_inverse()
	return arms


static func player_body_from(path: String) -> Node3D:
	if path != "" and ResourceLoader.exists(path):
		var packed := load(path) as PackedScene
		if packed != null:
			var imported := packed.instantiate()
			var body := imported.get_node_or_null(PLAYER_BODY_ROOT_NODE) as Node3D
			if body == null and imported.name == PLAYER_BODY_ROOT_NODE and imported is Node3D:
				body = imported
			if body != null:
				if body != imported:
					body.owner = null
					var parent := body.get_parent()
					if parent != null:
						parent.remove_child(body)
					imported.free()
				body.transform = Transform3D.IDENTITY
				return body
			imported.free()
	return _greybox_body()


static func _greybox_body() -> Node3D:
	var body := Node3D.new()
	body.name = "PlayerBody"
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "Body_Capsule"
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.3
	capsule.height = 1.85
	mesh_instance.mesh = capsule
	mesh_instance.position = Vector3(0.0, 0.925, 0.0)
	body.add_child(mesh_instance)
	return body


func _set_shadow_only(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for child in node.get_children():
		_set_shadow_only(child)


func _build_pistol() -> void:
	var pistol := Node3D.new()
	pistol.name = "Pistol"
	pistol.visible = false
	pistol.scale = Vector3.ONE
	_camera.add_child(pistol)
	var imported := PISTOL_VIEWMODEL_SCENE.instantiate()
	var viewmodel := imported.get_node("PistolViewmodel") as Node3D
	viewmodel.owner = null
	imported.remove_child(viewmodel)
	viewmodel.position = Vector3.ZERO
	viewmodel.rotation = Vector3.ZERO
	viewmodel.scale = Vector3.ONE
	pistol.add_child(viewmodel)
	imported.free()
	_prepare_viewmodel_meshes(viewmodel)
	_pistol = pistol
	_apply_pistol_pose(0.0)


func _build_gadget() -> void:
	var gadget := Node3D.new()
	gadget.name = "Gadget"
	gadget.visible = false
	_camera.add_child(gadget)
	var knife := gadget_viewmodel_from(GADGET_VIEWMODEL_PATH)
	gadget.add_child(knife)
	_prepare_viewmodel_meshes(knife)
	_gadget = gadget
	_apply_gadget_pose()


func _build_kit_props() -> void:
	var props := Node3D.new()
	props.name = "KitProps"
	props.visible = false
	_camera.add_child(props)
	_kit_props = props
	_prop_nodes = {}
	for id in TrickCatalog.ids():
		if not TrickCatalog.is_prop(id):
			continue
		var prop := kit_prop_viewmodel_from(id)
		prop.visible = false
		props.add_child(prop)
		_prepare_viewmodel_meshes(prop)
		_prop_nodes[id] = prop
		if id == TrickCatalog.SELFIE:
			_selfie_screen = _screen_material(prop)
		elif id == TrickCatalog.HANDHELD:
			_build_handheld_screen(prop)
		elif id == TrickCatalog.BLUNT_ROLL:
			_ember_material = _glow_material(prop)
	_build_prop_screens()


func _apply_kit_prop_pose() -> void:
	if _kit_props == null:
		return
	var active := _kit_trick_id if TrickCatalog.is_prop(_kit_trick_id) else ""
	var show := active != "" and not _ads
	_kit_props.visible = show
	for id in _prop_nodes.keys():
		var node := _prop_nodes[id] as Node3D
		if node == null:
			continue
		node.visible = show and str(id) == active
	var holding_left := false
	var holding_paddles := false
	if active == TrickCatalog.COFFEE_SIP:
		var cup := prop_node(active)
		if _pose_coffee_in_hand(cup):
			holding_left = true
		else:
			_pose_coffee(cup)
	elif active == TrickCatalog.DEFIB_CHARGE:
		var paddles := prop_node(active)
		_pose_defib(paddles)
		holding_paddles = _hold_paddles(paddles)
	elif HeldTricks.is_left_hand(active):
		holding_left = _pose_left_held(active, prop_node(active))
	elif HeldTricks.is_two_hand_held(active):
		holding_paddles = _hold_two_hand(active, prop_node(active))
	if _left_arm_posed and not holding_left:
		ArmHold.reset_arm(rifle_arms_skeleton(), "Left")
		_left_arm_posed = false
	if _trick_arms != null:
		_trick_arms.visible = holding_paddles and show
		if not holding_paddles:
			ArmHold.reset_arm(trick_arms_skeleton(), "Left")
			ArmHold.reset_arm(trick_arms_skeleton(), "Right")


func _pose_left_held(id: String, prop: Node3D) -> bool:
	var sk := rifle_arms_skeleton()
	if prop == null or _camera == null or not ArmHold.has_arm(sk, "Left"):
		return false
	var along := _kit_along(id)
	var weight := HeldTricks.hold_weight(along)
	var pose := HeldTricks.left_pose(id, along, _kit_trick_clock)
	var cam := _camera.global_transform
	var sk_from_cam := sk.global_transform.affine_inverse() * cam
	var grip := ArmHold.grip_frame(sk, "Left")
	var hold_hand: Transform3D = sk_from_cam * (pose["fist"] as Transform3D) * grip.affine_inverse()
	var rest_hand := sk.get_bone_global_rest(sk.find_bone("LeftHand"))
	var rest_up := sk.get_bone_global_rest(sk.find_bone("LeftUpperArm")).origin
	var rest_lo := sk.get_bone_global_rest(sk.find_bone("LeftLowerArm")).origin
	var hand := hold_hand
	var shoulder_dir := (sk_from_cam.basis * LEFT_SHOULDER_DIR).normalized()
	if weight < 1.0:
		var spin := rest_hand.basis.get_rotation_quaternion().slerp(hold_hand.basis.get_rotation_quaternion(), weight)
		hand = Transform3D(Basis(spin), rest_hand.origin.lerp(hold_hand.origin, weight))
		shoulder_dir = (rest_up - rest_lo).normalized().slerp(shoulder_dir, weight).normalized()
	ArmHold.place_hand(sk, "Left", hand, shoulder_dir)
	_left_arm_posed = true
	prop.global_transform = cam * (pose["prop"] as Transform3D)
	HeldTricks.animate_parts(id, prop, along, _kit_trick_clock)
	if id == TrickCatalog.SELFIE and _selfie_screen != null:
		_update_selfie_screen(along)
	return true


func _hold_two_hand(id: String, prop: Node3D) -> bool:
	if prop == null or _camera == null:
		return false
	var along := _kit_along(id)
	var pose := HeldTricks.two_hand_pose(id, along, _kit_trick_clock)
	var cam := _camera.global_transform
	prop.global_transform = cam * (pose["prop"] as Transform3D)
	var spoon := prop.get_node_or_null("Spoon") as Node3D
	if spoon != null and pose.has("spoon"):
		spoon.global_transform = cam * (pose["spoon"] as Transform3D)
	if id == TrickCatalog.HANDHELD:
		_tick_handheld_screen(along)
	elif id == TrickCatalog.BLUNT_ROLL and _ember_material != null:
		_ember_material.emission_energy_multiplier = 4.0 * HeldTricks.ember_glow(along)
	var sk := _ensure_trick_arms()
	if not ArmHold.has_arm(sk, "Left") or not ArmHold.has_arm(sk, "Right"):
		return false
	var sk_from_cam := sk.global_transform.affine_inverse() * cam
	for side in ["Left", "Right"]:
		var target: Transform3D = pose["left"] if side == "Left" else pose["right"]
		var dir := LEFT_SHOULDER_DIR if side == "Left" else RIGHT_SHOULDER_DIR
		var hand: Transform3D = sk_from_cam * target * ArmHold.grip_frame(sk, side).affine_inverse()
		ArmHold.place_hand(sk, side, hand, (sk_from_cam.basis * dir).normalized())
	return true


func _build_handheld_screen(prop: Node3D) -> void:
	var screen := prop.get_node_or_null("Screen") as MeshInstance3D
	if screen == null:
		return
	var view := SubViewport.new()
	view.name = "HandheldView"
	view.size = Vector2i(128, 92)
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	view.disable_3d = true
	var sky := ColorRect.new()
	sky.name = "Sky"
	sky.color = Color("#1E3A8A")
	sky.size = Vector2(128, 92)
	view.add_child(sky)
	var target := ColorRect.new()
	target.name = "Target"
	target.color = Color("#F43F5E")
	target.size = Vector2(14, 22)
	target.position = Vector2(100, 50)
	view.add_child(target)
	var shot := ColorRect.new()
	shot.name = "Shot"
	shot.color = Color("#FDE68A")
	shot.size = Vector2(6, 6)
	view.add_child(shot)
	var hit := Label.new()
	hit.name = "Hit"
	hit.text = "HIT!"
	hit.position = Vector2(40, 8)
	hit.add_theme_color_override("font_color", Color("#FDE68A"))
	view.add_child(hit)
	prop.add_child(view)
	_handheld_view = view
	var base := StandardMaterial3D.new()
	base.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	base.albedo_texture = view.get_texture()
	screen.material_override = _viewmodel_material(base)
	_tick_handheld_screen(0.0)


func _tick_handheld_screen(along: float) -> void:
	if _handheld_view == null:
		return
	var span := HeldTricks.CONSOLE_SHOT[1] - HeldTricks.CONSOLE_SHOT[0]
	var u := clampf((along - HeldTricks.CONSOLE_SHOT[0]) / span, 0.0, 1.0)
	var flown := minf(u / 0.7, 1.0)
	var arc := Vector2(8, 60).lerp(Vector2(102, 58), flown)
	arc.y -= 30.0 * sin(PI * flown)
	var shot := _handheld_view.get_node("Shot") as ColorRect
	shot.position = arc
	shot.visible = u < 0.7
	(_handheld_view.get_node("Hit") as Label).visible = u >= 0.7
	(_handheld_view.get_node("Target") as ColorRect).rotation = PI * 0.5 if u >= 0.7 else 0.0


func handheld_shows_hit() -> bool:
	return _handheld_view != null and (_handheld_view.get_node("Hit") as Label).visible


func handheld_view() -> SubViewport:
	return _handheld_view


func ember_material() -> StandardMaterial3D:
	return _ember_material


func _glow_material(prop: Node3D) -> StandardMaterial3D:
	var ember := prop.get_node_or_null("Ember") as MeshInstance3D
	if ember == null:
		return null
	var base := StandardMaterial3D.new()
	base.albedo_color = Color("#F97316")
	base.emission_enabled = true
	base.emission = Color("#FB923C")
	base.emission_energy_multiplier = 0.6
	var mat := _viewmodel_material(base) as StandardMaterial3D
	ember.material_override = mat
	return mat


func _screen_material(prop: Node3D) -> StandardMaterial3D:
	var screen := prop.get_node_or_null("Screen") as MeshInstance3D
	if screen == null:
		return null
	var base := StandardMaterial3D.new()
	base.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	base.albedo_color = Color("#0EA5E9")
	var mat := _viewmodel_material(base) as StandardMaterial3D
	screen.material_override = mat
	return mat


func _kit_along(id: String) -> float:
	var duration := TrickCatalog.duration(id)
	return 0.0 if duration <= 0.0 else clampf(_kit_trick_clock / duration, 0.0, 1.0)


func _pose_coffee(prop: Node3D) -> void:
	if prop == null:
		return
	var lift := _kit_lift(TrickCatalog.COFFEE_SIP, 0.25, 0.75)
	var from := Vector3(-0.24, -0.46, -0.44)
	var to := Vector3(-0.13, -0.11, -0.36)
	prop.position = from.lerp(to, lift)
	prop.rotation = Vector3(deg_to_rad(38.0 * lift), 0.0, 0.0)
	var steam := prop.get_node_or_null("Steam") as Node3D
	if steam != null:
		steam.position = Vector3(0.0, 0.09 + _kit_trick_clock * 0.12, 0.0)


func _pose_defib(prop: Node3D) -> void:
	if prop == null:
		return
	var lift := _kit_lift(TrickCatalog.DEFIB_CHARGE, 0.20, 0.85)
	var from_glb := bool(prop.get_meta("from_glb", false))
	if from_glb:
		prop.position = Vector3(0.0, lerpf(-0.70, DEFIB_GLB_TOP_Y, lift), DEFIB_GLB_DEPTH)
	else:
		prop.position = Vector3(0.0, lerpf(-0.46, -0.15, lift), -0.42)
	prop.rotation = Vector3.ZERO
	var together := _defib_together()
	var rub := 0.0
	if together > 0.0:
		rub = sin(TAU * 9.0 * _kit_trick_clock) * 0.018
	if from_glb:
		_pose_defib_glb(prop, together, rub)
	else:
		var spread := lerpf(0.20, 0.055, together)
		var left := prop.get_node_or_null("Paddle_Left") as Node3D
		var right := prop.get_node_or_null("Paddle_Right") as Node3D
		if left != null:
			left.position = Vector3(-spread, rub, 0.0)
			left.rotation_degrees = Vector3(0.0, 70.0, 0.0)
		if right != null:
			right.position = Vector3(spread, -rub, 0.0)
			right.rotation_degrees = Vector3(0.0, -70.0, 0.0)
	var spark := prop.get_node_or_null("Spark") as Node3D
	if spark != null:
		var tick := int(floor(_kit_trick_clock * 30.0))
		spark.visible = together > 0.9 and (tick % 3) != 2


func _pose_defib_glb(prop: Node3D, together: float, rub: float) -> void:
	var spread := lerpf(DEFIB_GLB_APART_X, DEFIB_GLB_TOUCH_X, together)
	var yaw := lerpf(DEFIB_GLB_APART_YAW_DEG, DEFIB_GLB_TOUCH_YAW_DEG, together)
	var meet := prop.get_node_or_null("SparkPoint") as Node3D
	var meet_z := 0.0 if meet == null else meet.position.z
	var depth := lerpf(0.0, meet_z, together)
	var left := prop.get_node_or_null("PaddleL") as Node3D
	var right := prop.get_node_or_null("PaddleR") as Node3D
	if left != null:
		left.position = Vector3(-spread, rub, depth)
		left.rotation_degrees = Vector3(0.0, -yaw, 0.0)
	if right != null:
		right.position = Vector3(spread, -rub, depth)
		right.rotation_degrees = Vector3(0.0, yaw, 0.0)


func _defib_together() -> float:
	var duration := TrickCatalog.duration(TrickCatalog.DEFIB_CHARGE)
	var along := 0.0 if duration <= 0.0 else clampf(_kit_trick_clock / duration, 0.0, 1.0)
	if along <= 0.30:
		return 0.0
	if along >= 0.80:
		return 1.0
	return smoothstep(0.30, 0.80, along)


func _pose_coffee_in_hand(prop: Node3D) -> bool:
	if prop == null or not bool(prop.get_meta("from_glb", false)) or _camera == null:
		return false
	var sk := rifle_arms_skeleton()
	if sk == null or not ArmHold.has_arm(sk, "Left"):
		return false
	var duration := TrickCatalog.duration(TrickCatalog.COFFEE_SIP)
	var along := 0.0 if duration <= 0.0 else clampf(_kit_trick_clock / duration, 0.0, 1.0)
	var cup_target := _coffee_cup_target(along)
	var sk_from_cam := sk.global_transform.affine_inverse() * _camera.global_transform
	var hand_target := sk_from_cam * cup_target * coffee_grip(sk).affine_inverse()
	var weight := coffee_hold_weight()
	var hand_index := sk.find_bone("LeftHand")
	var rest_hand := sk.get_bone_global_rest(hand_index)
	var hand := hand_target
	var upper := sk.get_bone_global_rest(sk.find_bone("LeftUpperArm")).origin
	var lower := sk.get_bone_global_rest(sk.find_bone("LeftLowerArm")).origin
	var rest_dir := (upper - lower).normalized()
	var want_dir := (sk_from_cam.basis * LEFT_SHOULDER_DIR).normalized()
	var shoulder_dir := want_dir
	if weight < 1.0:
		var spin := rest_hand.basis.get_rotation_quaternion().slerp(hand_target.basis.get_rotation_quaternion(), weight)
		hand = Transform3D(Basis(spin), rest_hand.origin.lerp(hand_target.origin, weight))
		shoulder_dir = rest_dir.lerp(want_dir, weight).normalized()
	ArmHold.place_hand(sk, "Left", hand, shoulder_dir)
	_left_arm_posed = true
	if along < COFFEE_REACH_END or along > COFFEE_RETURN_START:
		prop.global_transform = _camera.global_transform * cup_target
	else:
		prop.global_transform = sk.global_transform * ArmHold.hand_pose(sk, "Left") * coffee_grip(sk)
	var steam := prop.get_node_or_null("Steam") as Node3D
	if steam != null:
		steam.position = Vector3(0.0, 0.0, -(0.09 + _kit_trick_clock * 0.12))
	return true


func _coffee_cup_target(along: float) -> Transform3D:
	var pos := COFFEE_HAND_DOWN
	if along < COFFEE_REACH_END:
		pos = COFFEE_HAND_DOWN
	elif along < COFFEE_RISE_END:
		pos = COFFEE_HAND_DOWN.lerp(COFFEE_HAND_SIP, smoothstep(COFFEE_REACH_END, COFFEE_RISE_END, along))
	elif along < COFFEE_LOWER_START:
		pos = COFFEE_HAND_SIP
	elif along < COFFEE_RETURN_START:
		pos = COFFEE_HAND_SIP.lerp(COFFEE_HAND_DOWN, smoothstep(COFFEE_LOWER_START, COFFEE_RETURN_START, along))
	var tilt_in := smoothstep(COFFEE_RISE_END, COFFEE_TILT_IN, along)
	var tilt_out := 1.0 - smoothstep(COFFEE_TILT_OUT, COFFEE_LOWER_START, along)
	var tilt := deg_to_rad(COFFEE_SIP_TILT_DEG) * tilt_in * tilt_out
	var lid := Vector3(0.0, cos(tilt), sin(tilt))
	var z_axis := -lid
	var x_raw := Vector3(COFFEE_HAND_SIDE.x, COFFEE_HAND_SIDE.y, 0.0)
	if x_raw.length_squared() < 0.0001:
		x_raw = Vector3.RIGHT
	x_raw = x_raw.normalized()
	var y_axis := z_axis.cross(x_raw).normalized()
	var x_axis := y_axis.cross(z_axis).normalized()
	return Transform3D(Basis(x_axis, y_axis, z_axis), pos)


func _kit_lift(id: String, rise_end: float, fall_start: float) -> float:
	var duration := TrickCatalog.duration(id)
	var along := 0.0 if duration <= 0.0 else clampf(_kit_trick_clock / duration, 0.0, 1.0)
	if along <= rise_end:
		return smoothstep(0.0, rise_end, along) if rise_end > 0.0 else 1.0
	if along >= fall_start:
		if fall_start >= 1.0:
			return 1.0
		return 1.0 - smoothstep(fall_start, 1.0, along)
	return 1.0


static func kit_prop_viewmodel_from(id: String) -> Node3D:
	var root_name := HeldTricks.root_name(id)
	var path := TrickCatalog.prop_glb_path(id)
	if path != "" and ResourceLoader.exists(path):
		var packed := load(path) as PackedScene
		if packed != null:
			var imported := packed.instantiate()
			var inner := imported.get_node_or_null(root_name) as Node3D
			if inner == null and imported.name == root_name and imported is Node3D:
				inner = imported as Node3D
			if inner == null:
				inner = imported.find_child(root_name, true, false) as Node3D
			if inner != null:
				if inner != imported:
					inner.owner = null
					var parent := inner.get_parent()
					if parent != null:
						parent.remove_child(inner)
					imported.free()
				inner.transform = Transform3D.IDENTITY
				inner.set_meta("from_glb", true)
				_dress_glb_prop(id, inner)
				return inner
			if imported is Node3D:
				(imported as Node3D).name = root_name
				return imported as Node3D
			imported.free()
	if id == TrickCatalog.COFFEE_SIP:
		return _greybox_coffee()
	if id == TrickCatalog.DEFIB_CHARGE:
		return _greybox_defib()
	return HeldTricks.greybox(id)


static func _dress_glb_prop(id: String, prop: Node3D) -> void:
	if id == TrickCatalog.COFFEE_SIP:
		var steam := _coffee_steam()
		steam.rotation_degrees.x = -90.0
		steam.position = Vector3(0.0, 0.0, -0.09)
		prop.add_child(steam)
		return
	if id != TrickCatalog.DEFIB_CHARGE:
		HeldTricks.dress(id, prop)
		return
	var point := prop.get_node_or_null("SparkPoint") as Node3D
	var at := Vector3.ZERO if point == null else point.position
	var spark := _kit_sphere("Spark", DEFIB_GLB_SPARK_RADIUS, Color("#22D3EE"), at)
	spark.visible = false
	prop.add_child(spark)


static func _greybox_coffee() -> Node3D:
	var root := Node3D.new()
	root.name = "CoffeeSipProp"
	root.add_child(_kit_cylinder("Cup", 0.046, 0.036, 0.13, "#F5F0E6", Vector3.ZERO))
	root.add_child(_kit_cylinder("Sleeve", 0.048, 0.040, 0.05, "#8B5A2B", Vector3(0.0, -0.01, 0.0)))
	var lid := _kit_cylinder("Lid", 0.048, 0.048, 0.012, "#2B2420", Vector3(0.0, 0.07, 0.0))
	lid.add_child(_kit_cylinder("Lid_Spout", 0.012, 0.012, 0.018, "#2B2420", Vector3(0.02, 0.012, 0.0)))
	root.add_child(lid)
	var steam := _coffee_steam()
	steam.position = Vector3(0.0, 0.09, 0.0)
	root.add_child(steam)
	return root


static func _coffee_steam() -> Node3D:
	var steam := Node3D.new()
	steam.name = "Steam"
	var puff := Color(1.0, 1.0, 1.0, 0.35)
	steam.add_child(_kit_sphere("Steam_1", 0.012, puff, Vector3(0.0, 0.02, 0.0)))
	steam.add_child(_kit_sphere("Steam_2", 0.010, Color(1.0, 1.0, 1.0, 0.28), Vector3(0.012, 0.05, 0.0)))
	steam.add_child(_kit_sphere("Steam_3", 0.008, Color(1.0, 1.0, 1.0, 0.22), Vector3(-0.01, 0.08, 0.0)))
	return steam


static func _greybox_defib() -> Node3D:
	var root := Node3D.new()
	root.name = "DefibPaddlesProp"
	root.add_child(_defib_paddle("Paddle_Left"))
	root.add_child(_defib_paddle("Paddle_Right"))
	var spark := _kit_sphere("Spark", 0.035, Color("#22D3EE"), Vector3(0.0, 0.0, -0.04))
	spark.visible = false
	root.add_child(spark)
	return root


static func _defib_paddle(paddle_name: String) -> Node3D:
	var paddle := Node3D.new()
	paddle.name = paddle_name
	paddle.add_child(_knife_box("Plate", Vector3(0.10, 0.10, 0.022), "#B8C2CC", Vector3.ZERO))
	paddle.add_child(_knife_box("Pad", Vector3(0.07, 0.07, 0.008), "#E5E7EB", Vector3(0.0, 0.0, -0.014)))
	paddle.add_child(_knife_box("Handle", Vector3(0.028, 0.11, 0.028), "#F59E0B", Vector3(0.0, -0.10, 0.01)))
	paddle.add_child(_knife_box("Button", Vector3(0.016, 0.012, 0.010), "#DC2626", Vector3(0.0, -0.06, -0.01)))
	return paddle


static func _kit_cylinder(node_name: String, top_r: float, bottom_r: float, height: float, color_html: String, at: Vector3) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	mesh_instance.position = at
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bottom_r
	mesh.height = height
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color_html)
	mesh.material = mat
	mesh_instance.mesh = mesh
	return mesh_instance


static func _kit_sphere(node_name: String, radius: float, color: Color, at: Vector3) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	mesh_instance.position = at
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	mesh_instance.mesh = mesh
	return mesh_instance


func _apply_gadget_pose() -> void:
	if _gadget == null:
		return
	var dip := gadget_dip()
	_gadget.position = GADGET_POSITION + Vector3(0.0, -GADGET_HOLSTER_DROP_M * (1.0 - dip), 0.0)
	_gadget.rotation_degrees = GADGET_ROTATION_DEG
	_gadget.visible = dip > 0.0 and not _ads and not inspect_running() and not _gadget_spent


static func gadget_viewmodel_from(path: String) -> Node3D:
	if path != "" and ResourceLoader.exists(path):
		var packed := load(path) as PackedScene
		if packed != null:
			var imported := packed.instantiate()
			var viewmodel := imported.get_node_or_null(GADGET_ROOT_NODE) as Node3D
			if viewmodel != null:
				viewmodel.owner = null
				var parent := viewmodel.get_parent()
				if parent != null:
					parent.remove_child(viewmodel)
				viewmodel.position = Vector3.ZERO
				viewmodel.rotation = Vector3.ZERO
				viewmodel.scale = Vector3.ONE
				imported.free()
				return viewmodel
			imported.free()
	return _greybox_knife()


static func _greybox_knife(root_name: String = GADGET_ROOT_NODE, pivot_at_tip: bool = false) -> Node3D:
	var knife := Node3D.new()
	knife.name = root_name
	# The blade tip sits 0.1835 m in front of the grip. A world knife pivots there.
	var shift := Vector3(0.0, 0.0, 0.1835) if pivot_at_tip else Vector3.ZERO
	knife.add_child(_knife_box("Knife_Handle", Vector3(0.018, 0.018, 0.085), "#1A1C1E", Vector3(0.0, 0.0, 0.0) + shift))
	knife.add_child(_knife_box("Knife_Guard", Vector3(0.032, 0.008, 0.006), "#2E343B", Vector3(0.0, 0.0, -0.0455) + shift))
	knife.add_child(_knife_box("Knife_Blade", Vector3(0.032, 0.006, 0.140), "#8A94A0", Vector3(0.0, 0.0, -0.1135) + shift))
	return knife


static func _knife_box(box_name: String, box_size: Vector3, color_html: String, at: Vector3) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = box_name
	mesh_instance.position = at
	var box := BoxMesh.new()
	box.size = box_size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color_html)
	box.material = mat
	mesh_instance.mesh = box
	return mesh_instance


func _apply_rifle_visibility() -> void:
	if _rifle == null:
		return
	_rifle.visible = not _ads and _weapon_dip() < SWAP_RIFLE_HIDE_DIP


func _apply_pistol_pose(dip: float) -> void:
	if _pistol == null:
		return
	_pistol.position = PISTOL_POSITION + Vector3(0.0, -PISTOL_HOLSTER_DROP_M * (1.0 - dip), 0.0)
	_pistol.rotation_degrees = PISTOL_ROTATION_DEG
	_pistol.visible = dip > 0.0 and not _ads and not inspect_running()


func _prepare_viewmodel_meshes(root: Node) -> void:
	if root is MeshInstance3D:
		var mesh := root as MeshInstance3D
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mesh.mesh != null:
			for surface in mesh.mesh.get_surface_count():
				var source := mesh.mesh.surface_get_material(surface)
				if source is BaseMaterial3D:
					mesh.set_surface_override_material(surface, _viewmodel_material(source))
	for child in root.get_children():
		_prepare_viewmodel_meshes(child)


func _viewmodel_material(source: Material) -> BaseMaterial3D:
	# Same colours as the import. Only the viewmodel draw flags change.
	var mat := (source as BaseMaterial3D).duplicate() as BaseMaterial3D
	mat.use_fov_override = true
	mat.fov_override = VIEWMODEL_FOV
	mat.use_z_clip_scale = true
	mat.z_clip_scale = VIEWMODEL_Z_CLIP_SCALE
	# Some scope and lens faces in the glb are wound backwards; without this the scope looks hollow.
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat
