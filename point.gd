@tool
class_name Point
extends Node3D

var velocity: Vector3

func _ready():
	# Place me randomly in the editor
	if Engine.is_editor_hint():
		position = Vector3(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0),  randf_range(-10.0, 10.0))
		
	add_to_group("points")
