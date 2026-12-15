class_name PropScreens
extends Node

## FT24C3: real pictures on the prop screens.
## Selfie: a small SubViewport with its own world holds a copy of the player's body.
## A camera in front of the face takes one picture at the snap, and the phone screen shows it.
## Handheld: one small SubViewport shares the game world. At the kill it takes one picture
## from the player's eyes, and during the killcam the console screen shows that picture.

const SELFIE_SIZE := Vector2i(144, 256)
const SNAP_SIZE := Vector2i(256, 184)
const SELFIE_CAM_AHEAD_M := 0.85
const SELFIE_CAM_UP_M := 1.50
const SELFIE_LOOK_UP_M := 1.42
const SELFIE_FOV := 42.0

var selfie_view: SubViewport
var selfie_cam: Camera3D
var selfie_body: Node3D
var snap_view: SubViewport
var snap_cam: Camera3D
var selfie_taken := false
var snap_taken := false


func build_selfie(source_body: Node3D, world_env: Environment) -> void:
	if selfie_view != null or source_body == null:
		return
	selfie_view = SubViewport.new()
	selfie_view.name = "SelfieView"
	selfie_view.size = SELFIE_SIZE
	selfie_view.own_world_3d = true
	selfie_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	selfie_view.msaa_3d = Viewport.MSAA_DISABLED
	add_child(selfie_view)
	var env := WorldEnvironment.new()
	env.name = "SelfieEnv"
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#7FB6E6")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#DCE8F5")
	e.ambient_light_energy = 0.9
	if world_env != null and world_env.sky != null:
		e.background_mode = Environment.BG_SKY
		e.sky = world_env.sky
		e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.environment = e
	selfie_view.add_child(env)
	selfie_body = source_body.duplicate() as Node3D
	selfie_body.name = "SelfieBody"
	selfie_body.transform = Transform3D.IDENTITY
	_make_visible(selfie_body)
	selfie_view.add_child(selfie_body)
	selfie_cam = Camera3D.new()
	selfie_cam.name = "SelfieCam"
	selfie_cam.fov = SELFIE_FOV
	selfie_cam.near = 0.05
	selfie_view.add_child(selfie_cam)
	# The body faces -Z, so the selfie camera stands in front of the face.
	var cam_pos := Vector3(0.0, SELFIE_CAM_UP_M, -SELFIE_CAM_AHEAD_M)
	selfie_cam.position = cam_pos
	selfie_cam.look_at(Vector3(0.0, SELFIE_LOOK_UP_M, 0.0), Vector3.UP)
	selfie_cam.current = true


## After a character change, swap the selfie copy for the new body.
func refresh_selfie_body(source_body: Node3D) -> void:
	if selfie_view == null or source_body == null:
		return
	if selfie_body != null and is_instance_valid(selfie_body):
		selfie_view.remove_child(selfie_body)
		selfie_body.free()
	selfie_body = source_body.duplicate() as Node3D
	selfie_body.name = "SelfieBody"
	selfie_body.transform = Transform3D.IDENTITY
	_make_visible(selfie_body)
	selfie_view.add_child(selfie_body)
	selfie_taken = false


func build_snap(world: World3D) -> void:
	if snap_view != null:
		return
	snap_view = SubViewport.new()
	snap_view.name = "KillSnapView"
	snap_view.size = SNAP_SIZE
	snap_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	snap_view.msaa_3d = Viewport.MSAA_DISABLED
	if world != null:
		snap_view.world_3d = world
	add_child(snap_view)
	snap_cam = Camera3D.new()
	snap_cam.name = "KillSnapCam"
	snap_view.add_child(snap_cam)
	snap_cam.current = true


## Takes the selfie picture. body_basis turns the copy the way the player faced.
func take_selfie() -> void:
	if selfie_view == null:
		return
	selfie_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	selfie_taken = true


func take_snap(from: Camera3D) -> void:
	if snap_view == null or from == null:
		return
	snap_cam.global_transform = from.global_transform
	snap_cam.fov = from.fov
	snap_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	snap_taken = true


func selfie_texture() -> Texture2D:
	return selfie_view.get_texture() if selfie_view != null else null


func snap_texture() -> Texture2D:
	return snap_view.get_texture() if snap_view != null else null


func _make_visible(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for child in node.get_children():
		_make_visible(child)
