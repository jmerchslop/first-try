class_name BodyAnimator
extends Node

## FT26A: drives one body's skeleton through the FT26A poses during the third-person killcam.
## Procedural poses by default. If pose clips are found for this body (see BodyPose.CLIP_PATHS),
## a pose that has a clip plays that clip instead. Clips are sampled directly onto the skeleton,
## so it does not matter which node the clip's track paths were written for.

var skeleton: Skeleton3D
var base: Array[Quaternion] = []
var poses: Dictionary = {}       # pose name -> Array[Quaternion]
var clips: Dictionary = {}       # pose name -> Animation
var current := BodyPose.REST
var ready_ok := false

var _from: Array[Quaternion] = []
var _to: Array[Quaternion] = []
var _blend_t := 1.0
var _blend_len := BodyPose.BLEND_SEC

var clip_time := 0.0
var _clip_tracks: Dictionary = {}   # pose name -> {bone name: track index}
var _clip_from: Dictionary = {}     # bone name -> rotation when this clip started (crossfade)
var _clip_fade := 1.0
var _clip_fade_len := BodyPose.BLEND_SEC
var clip_pose := ""                 # pose whose clip is playing, "" when none

# FT26B: idle breathing, weight shift and head drift laid on top of the pose.
var idle_enabled := true
var idle_time := 0.0                # seconds of idle motion so far (real seconds, not slow motion)
var idle_phase := 0.0               # where in its cycle this body starts (0..1)
var idle_weight := 0.0              # 0..1, fades toward the current pose's idle amount
var _idle_undo: Dictionary = {}     # bone index -> rotation before the idle turn was added

# FT26C: hands that really hold the trick prop. The arms reach a fist target and the fingers close.
const HOLD_SETTLE_STEPS := 3        # the pose must have stopped blending this many steps before the arms start to move
var hold_enabled := true
var hold_weight := 0.0              # 0..1, how much of the hold is on the arms right now
var hold_fists: Dictionary = {}     # side -> where the fist really is (skeleton space) after the last advance
var arm_scale := 1.0                # this body's arm length compared with the Arcade Ace body
var _hold_want: Dictionary = {}     # side -> fist target in hold space (see BodyHold)
var _hold_last: Dictionary = {}     # the last hold asked for, kept while the arms ease back out of it
var _settled := 0                   # advance steps in a row with no pose blend running
var _hold_undo: Dictionary = {}     # bone index -> rotation before the hold was added
var _hold_sides: Array = []         # sides the hold is moving this frame
var _fist_rot: Dictionary = {}      # finger bone index -> closed-fist rotation
var _shape_rot: Dictionary = {}     # FT27E: grip shape name -> {finger and thumb bone index -> rotation}
var _hold_shapes: Dictionary = {}   # FT27E: side -> grip shape name for the hold asked for (missing = fist)
var _shapes_last: Dictionary = {}   # FT27E: the shapes of the last hold, kept while the arms ease back out
var applied_shapes: Dictionary = {} # FT27E: side -> the grip shape the hand made on the last advance
var _grip: Dictionary = {}          # side -> fist frame in the hand bone's space (fingers closed)


func setup(body: Node3D, body_key: String) -> void:
	ready_ok = false
	skeleton = null
	clips = {}
	_clip_tracks = {}
	clip_pose = ""
	current = BodyPose.REST
	_idle_undo = {}
	idle_time = 0.0
	idle_weight = 0.0
	idle_phase = BodyIdle.phase_for(body_key)
	hold_weight = 0.0
	hold_fists = {}
	applied_shapes = {}
	_hold_want = {}
	_hold_last = {}
	_settled = 0
	_hold_undo = {}
	_hold_sides = []
	_fist_rot = {}
	_shape_rot = {}
	_hold_shapes = {}
	_shapes_last = {}
	_grip = {}
	if body == null:
		return
	skeleton = body.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		return
	base = BodyPose.read_pose(skeleton)
	poses = {}
	for p in BodyPose.POSES:
		poses[p] = BodyPose.build_pose(skeleton, base, p)
	BodyPose.write_pose(skeleton, base)
	_setup_hold()
	clips = BodyPose.load_clips(body_key)
	for p in clips.keys():
		var tracks := _rotation_tracks(clips[p])
		if tracks.is_empty():
			clips.erase(p)
		else:
			_clip_tracks[p] = tracks
	_from = base.duplicate()
	_to = base.duplicate()
	_blend_t = 1.0
	ready_ok = true


func using_clips() -> bool:
	return not clips.is_empty()


func clip_names() -> Array:
	return clips.keys()


## Bone rotation tracks only, keyed by bone name. Track paths look like "...Skeleton3D:BoneName".
func _rotation_tracks(anim: Animation) -> Dictionary:
	var out := {}
	for t in anim.get_track_count():
		if anim.track_get_type(t) != Animation.TYPE_ROTATION_3D:
			continue
		var path := str(anim.track_get_path(t))
		if not path.contains(":"):
			continue
		var bone := path.get_slice(":", path.get_slice_count(":") - 1)
		if skeleton.find_bone(bone) >= 0:
			out[bone] = t
	return out


func _sample_clip(pose_name: String, time: float) -> Dictionary:
	var out := {}
	var anim: Animation = clips[pose_name]
	var t := time
	if anim.loop_mode != Animation.LOOP_NONE and anim.length > 0.0:
		t = fmod(time, anim.length)
	else:
		t = clampf(time, 0.0, anim.length)
	for bone in _clip_tracks[pose_name].keys():
		out[bone] = anim.rotation_track_interpolate(_clip_tracks[pose_name][bone], t)
	return out


func _bone_rotations_now() -> Dictionary:
	var out := {}
	for i in skeleton.get_bone_count():
		out[skeleton.get_bone_name(i)] = skeleton.get_bone_pose_rotation(i)
	return out


func target_pose(pose_name: String) -> Array[Quaternion]:
	if poses.has(pose_name):
		return poses[pose_name]
	return base


## Ask for a pose. Changing pose starts a short blend. "rest" goes back to the imported A-pose.
func set_pose(pose_name: String, blend_sec: float = BodyPose.BLEND_SEC) -> void:
	if not ready_ok or pose_name == current:
		return
	_remove_hold()
	_remove_idle()
	current = pose_name
	if clips.has(pose_name):
		_clip_from = _bone_rotations_now()
		clip_pose = pose_name
		clip_time = 0.0
		_clip_fade = 0.0 if blend_sec > 0.0 else 1.0
		_clip_fade_len = maxf(blend_sec, 0.0001)
		_blend_t = 1.0
		return
	clip_pose = ""
	_from = BodyPose.read_pose(skeleton)
	_to = target_pose(pose_name)
	_blend_t = 0.0 if blend_sec > 0.0 else 1.0
	_blend_len = maxf(blend_sec, 0.0001)
	if _blend_t >= 1.0:
		BodyPose.write_pose(skeleton, _to)


## Move the blend or the clip forward. delta is in replay seconds (slow motion slows the blend too).
## idle_delta is real seconds for the idle motion and its fades, so breathing keeps its pace in slow motion.
## Leave it out and the idle motion uses delta.
func advance(delta: float, idle_delta: float = -1.0) -> void:
	if not ready_ok:
		return
	_remove_hold()
	_remove_idle()
	_advance_pose(delta)
	var real := delta if idle_delta < 0.0 else idle_delta
	_advance_idle(real)
	_advance_hold(real)


## FT26B: fade the idle weight toward this pose's amount, then add the idle turns on top.
func _advance_idle(delta: float) -> void:
	var target := BodyIdle.weight_for_pose(current) if idle_enabled else 0.0
	if target > idle_weight:
		# Fading in: wait until the pose has finished blending, so the pose settles first.
		if not blending():
			idle_weight = move_toward(idle_weight, target, delta / BodyIdle.FADE_IN_SEC)
	else:
		idle_weight = move_toward(idle_weight, target, delta / BodyIdle.FADE_OUT_SEC)
	idle_time += delta
	if idle_weight <= 0.0:
		return
	var offs := BodyIdle.offsets(idle_time, idle_phase)
	_idle_undo = BodyIdle.apply(skeleton, offs, smoothstep(0.0, 1.0, idle_weight))


## Take last frame's idle turns off, so the pose underneath is exactly the pose again.
func _remove_idle() -> void:
	if skeleton == null:
		_idle_undo = {}
		return
	for i in _idle_undo.keys():
		skeleton.set_bone_pose_rotation(int(i), _idle_undo[i])
	_idle_undo = {}


## True while any idle turn is on the skeleton.
func idle_active() -> bool:
	return not _idle_undo.is_empty()


## FT26C: measure the closed fist once per body, from the imported pose.
func _setup_hold() -> void:
	if not BodyHold.has_hands(skeleton):
		return
	_fist_rot = BodyHold.fist_rotations(skeleton, base)
	for side in BodyHold.SIDES:
		for i in _fist_rot.keys():
			skeleton.set_bone_pose_rotation(int(i), _fist_rot[i])
		_grip[side] = BodyHold.grip_frame(skeleton, side)
	BodyPose.write_pose(skeleton, base)
	# FT27E: the other grip shapes. The grip frame above stays the fist's, so props sit where they always did.
	if GripShapes.has_thumbs(skeleton):
		for shape in GripShapes.NAMES:
			if shape != GripShapes.FIST:
				_shape_rot[shape] = GripShapes.shape_rotations(skeleton, base, shape)
	arm_scale = BodyHold.arm_reach(skeleton, "Left") / BodyHold.REFERENCE_REACH


## Ask the hands to hold. fists is {"Left": Transform3D, "Right": Transform3D} in hold space
## (see BodyHold: origin between the shoulders, camera-style axes). A side left out keeps its pose.
## FT27E: shapes is {side: GripShapes name}. A side left out makes the FT26C fist.
func set_hold(fists: Dictionary, shapes: Dictionary = {}) -> void:
	_hold_want = fists
	_hold_shapes = shapes
	if not fists.is_empty():
		_hold_last = fists
		_shapes_last = shapes


func clear_hold() -> void:
	_hold_want = {}


func hold_active() -> bool:
	return hold_weight > 0.0 or not _hold_undo.is_empty()


## Take last frame's hold off, so the pose underneath is exactly the pose again.
func _remove_hold() -> void:
	if skeleton == null:
		_hold_undo = {}
		return
	for i in _hold_undo.keys():
		skeleton.set_bone_pose_rotation(int(i), _hold_undo[i])
	_hold_undo = {}
	_hold_sides = []


## The shoulders' middle point, which is the origin of hold space.
func shoulder_center() -> Vector3:
	var a := skeleton.get_bone_global_pose(skeleton.find_bone("LeftUpperArm")).origin
	var b := skeleton.get_bone_global_pose(skeleton.find_bone("RightUpperArm")).origin
	return (a + b) * 0.5


## Reach the fist targets with the arms, close the fingers, and remember where the fists really are.
## The arms only start to move once the pose has been settled for a few steps (like the idle breathing,
## the pose gets to finish blending first). Until then the fists are just wherever the hands are, so a
## prop carried by them never hangs in the air.
func _advance_hold(delta: float) -> void:
	_settled = 0 if blending() else _settled + 1
	var wanted := hold_enabled and not _hold_want.is_empty() and not _grip.is_empty()
	var go := wanted and (hold_weight > 0.0 or _settled >= HOLD_SETTLE_STEPS)
	hold_weight = move_toward(hold_weight, 1.0 if go else 0.0, delta / BodyHold.BLEND_SEC)
	hold_fists = {}
	applied_shapes = {}
	if _grip.is_empty():
		return
	if hold_weight <= 0.0:
		if wanted:
			for side in _hold_want.keys():
				hold_fists[side] = skeleton.get_bone_global_pose(skeleton.find_bone(str(side) + "Hand")) * (_grip[side] as Transform3D)
		else:
			_hold_last = {}
		return
	var targets := _hold_want if wanted else _hold_last
	var w := smoothstep(0.0, 1.0, hold_weight)
	var center := shoulder_center()
	for side in targets.keys():
		var names := BodyHold.hold_bone_names(side)
		var before := {}
		for n in names:
			var i := skeleton.find_bone(n)
			before[i] = skeleton.get_bone_pose_rotation(i)
			_hold_undo[i] = before[i]
		_hold_sides.append(side)
		var shape := str((_hold_shapes if wanted else _shapes_last).get(side, GripShapes.FIST))
		if not _shape_rot.has(shape):
			shape = GripShapes.FIST
		applied_shapes[side] = shape
		if shape != GripShapes.FIST:
			var rots: Dictionary = _shape_rot[shape]
			for i in rots.keys():
				if not before.has(i):
					before[i] = skeleton.get_bone_pose_rotation(int(i))
					_hold_undo[i] = before[i]
				skeleton.set_bone_pose_rotation(int(i), rots[i])
		else:
			for n in BodyHold.finger_bone_names(side):
				var i := skeleton.find_bone(n)
				skeleton.set_bone_pose_rotation(i, _fist_rot[i])
		var target := targets[side] as Transform3D
		var fist := Transform3D(target.basis, center + target.origin)
		var hand_target: Transform3D = fist * (_grip[side] as Transform3D).affine_inverse()
		BodyHold.reach(skeleton, side, hand_target)
		if w < 1.0:
			# Parent first, so every bone blends from where the pose had it.
			for i in before.keys():
				var full := skeleton.get_bone_pose_rotation(int(i))
				skeleton.set_bone_pose_rotation(int(i), (before[i] as Quaternion).slerp(full, w))
		hold_fists[side] = skeleton.get_bone_global_pose(skeleton.find_bone(side + "Hand")) * (_grip[side] as Transform3D)


func _advance_pose(delta: float) -> void:
	if clip_pose != "":
		clip_time += delta
		_clip_fade = minf(1.0, _clip_fade + delta / _clip_fade_len)
		var fade := smoothstep(0.0, 1.0, _clip_fade)
		var sampled := _sample_clip(clip_pose, clip_time)
		for bone in sampled.keys():
			var i := skeleton.find_bone(bone)
			var from: Quaternion = _clip_from.get(bone, skeleton.get_bone_pose_rotation(i))
			skeleton.set_bone_pose_rotation(i, from.slerp(sampled[bone], fade))
		return
	if _blend_t >= 1.0:
		return
	_blend_t = minf(1.0, _blend_t + delta / _blend_len)
	var t := smoothstep(0.0, 1.0, _blend_t)
	BodyPose.write_pose(skeleton, BodyPose.blend(_from, _to, t))


func blending() -> bool:
	if clip_pose != "":
		return _clip_fade < 1.0
	return _blend_t < 1.0


## Put the imported pose back at once (end of replay, skip, character change).
func reset_now() -> void:
	if not ready_ok:
		return
	_remove_hold()
	_remove_idle()
	hold_weight = 0.0
	hold_fists = {}
	applied_shapes = {}
	_hold_want = {}
	_hold_last = {}
	_hold_shapes = {}
	_shapes_last = {}
	_settled = 0
	idle_weight = 0.0
	idle_time = 0.0
	BodyPose.write_pose(skeleton, base)
	current = BodyPose.REST
	clip_pose = ""
	_blend_t = 1.0
	_clip_fade = 1.0
