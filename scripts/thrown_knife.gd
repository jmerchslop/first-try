class_name ThrownKnife
extends Node3D

## A thrown knife. It arcs, sticks in the first thing it hits, and never hurts anything.

enum State { FLYING, STUCK, LOST }

const SPEED_MPS := 28.0
const STICK_DEPTH_M := 0.06
const MAX_FLIGHT_S := 4.0
const MAX_RANGE_M := 150.0
const WORLD_PATH := "res://assets/models/gadgets/throwing_knife_world.glb"
const ROOT_NODE := "KnifeWorld"
const WORLD_MASK := 1

var velocity := Vector3.ZERO
var hit_point := Vector3.ZERO
var hit_name := ""
var _state: State = State.FLYING
var _flight_s := 0.0
var _travelled := 0.0
var _gravity := 9.8
var _exclude := RID()


func _ready() -> void:
	if get_child_count() == 0:
		var model := model_from(WORLD_PATH)
		add_child(model)


func is_flying() -> bool:
	return _state == State.FLYING


func is_stuck() -> bool:
	return _state == State.STUCK


func state() -> State:
	return _state


func launch(origin: Vector3, direction: Vector3, gravity: float, exclude: RID) -> void:
	global_position = origin
	var aim := direction.normalized()
	velocity = aim * SPEED_MPS
	_gravity = gravity
	_exclude = exclude
	_state = State.FLYING
	_flight_s = 0.0
	_travelled = 0.0
	visible = true
	_aim_along(velocity)


func step(delta: float) -> void:
	if _state != State.FLYING:
		return
	# Hit-stop and the killcam hold the world still, including a knife already in the air.
	var player := get_tree().get_first_node_in_group("player") if get_tree() != null else null
	if player is PlayerController and (player as PlayerController).is_frozen():
		return
	velocity.y -= _gravity * delta
	var start := global_position
	var motion := velocity * delta
	var end := start + motion
	var world := get_world_3d()
	if world != null and motion.length() > 0.0001:
		var query := PhysicsRayQueryParameters3D.create(start, end)
		query.collision_mask = WORLD_MASK
		query.collide_with_bodies = true
		query.collide_with_areas = false
		if _exclude.is_valid():
			query.exclude = [_exclude]
		var hit := world.direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			_stick(hit)
			return
	global_position = end
	_flight_s += delta
	_travelled += motion.length()
	_aim_along(velocity)
	if _flight_s + 0.0001 >= MAX_FLIGHT_S or _travelled + 0.0001 >= MAX_RANGE_M:
		_lose()


func _physics_process(delta: float) -> void:
	step(delta)


func _stick(hit: Dictionary) -> void:
	var direction := velocity.normalized()
	hit_point = hit.get("position") as Vector3
	var collider := hit.get("collider") as Object
	hit_name = (collider as Node).name if collider is Node else ""
	global_position = hit_point + direction * STICK_DEPTH_M
	_aim_along(direction)
	velocity = Vector3.ZERO
	_state = State.STUCK


func _lose() -> void:
	_state = State.LOST
	visible = false
	velocity = Vector3.ZERO


func _aim_along(direction: Vector3) -> void:
	var aim := direction.normalized()
	if aim.length_squared() < 0.0001:
		return
	var up := Vector3.UP
	if absf(aim.dot(Vector3.UP)) > 0.98:
		up = Vector3.RIGHT
	# The blade tip is the model's -Z, which is where looking_at points.
	basis = Basis.looking_at(aim, up)


static func model_from(path: String) -> Node3D:
	if path != "" and ResourceLoader.exists(path):
		var packed := load(path) as PackedScene
		if packed != null:
			var imported := packed.instantiate()
			var viewmodel := imported.get_node_or_null(ROOT_NODE) as Node3D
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
	return PlayerController._greybox_knife(ROOT_NODE, true)
