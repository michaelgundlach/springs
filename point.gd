@tool
class_name Point
extends Node3D
@onready var mesh_instance_3d: MeshInstance3D = $MeshInstance3D

var velocity: Vector3

func _ready():
	# Place me randomly in the editor
	mesh_instance_3d.material_override.albedo_color = Color(randf(), randf(), randf())
	if Engine.is_editor_hint():
		move_to_random_position()
		
	add_to_group("points")
	
func move_to_random_position():
	position = Vector3(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0),  randf_range(-10.0, 10.0))
	
