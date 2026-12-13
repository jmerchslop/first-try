class_name WarmUpTarget
extends StaticBody3D

## A teal sphere the warm-up ray can hit. Retiring it takes it out of the lane.

const COLOR := Color("#22D3EE")

var cell := -1
var spawn_elapsed := 0.0
var retired := false
var waiting_born := false

var _shape: SphereShape3D
var _mesh: SphereMesh


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	var shape_node := CollisionShape3D.new()
	_shape = SphereShape3D.new()
	_shape.radius = 0.45
	shape_node.shape = _shape
	add_child(shape_node)
	var mesh_node := MeshInstance3D.new()
	_mesh = SphereMesh.new()
	_mesh.radius = 0.45
	_mesh.height = 0.9
	mesh_node.mesh = _mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = COLOR
	mat.emission_enabled = true
	mat.emission = COLOR
	mat.emission_energy_multiplier = 1.6
	mesh_node.material_override = mat
	mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_node)


func configure(at: Vector3, radius: float, cell_index: int, from_waiting: bool) -> void:
	cell = cell_index
	waiting_born = from_waiting
	spawn_elapsed = 0.0
	retired = false
	global_position = at
	if _shape != null:
		_shape.radius = radius
	if _mesh != null:
		_mesh.radius = radius
		_mesh.height = radius * 2.0


func retire() -> void:
	if retired:
		return
	retired = true
	visible = false
	collision_layer = 0
	queue_free()
