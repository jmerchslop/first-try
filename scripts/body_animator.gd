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
	_remove_idle()
	_advance_pose(delta)
	_advance_idle(delta if idle_delta < 0.0 else idle_delta)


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
	_remove_idle()
	idle_weight = 0.0
	idle_time = 0.0
	BodyPose.write_pose(skeleton, base)
	current = BodyPose.REST
	clip_pose = ""
	_blend_t = 1.0
	_clip_fade = 1.0
