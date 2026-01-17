@tool
extends Node3D

@onready var points_node: Node3D = $Points
@onready var camera_pivot: Node3D = $CameraPivot

# How far apart do things "want" to be? If they are farther, gravity increases as the square of
# the distance above D.  If they are less, repulsion increases as the square as they get closer.
const D: float = 12.0
const drag := .05

@onready var point_scene = load("res://point.tscn")
@onready var points: Array = get_tree().get_nodes_in_group("points")

func _ready():
	for point: Point in points:
		print(point.name)
		
func _process(delta: float) -> void:
	camera_pivot.rotate_y(TAU / 8 * delta)
		
func _physics_process(delta: float):
	adjust_springs(delta)
	update_positions(delta)
	if not Engine.is_editor_hint():
		maybe_add_a_point()
	
func update_positions(delta: float):
	for point: Point in points:
		point.velocity *= (1.0 - drag)
		point.position += point.velocity * delta
	
func maybe_add_a_point():
	const min_speed: float = 0.1
	
	if points.is_empty():
		add_a_point()
		return
		
	var total_speed := 0.0
	for point: Point in points:
		total_speed += point.velocity.length()
	total_speed /= points.size()
	if total_speed < min_speed:
		add_a_point()
		return
		
func add_a_point() -> void:
	var p: Point = point_scene.instantiate()
	var max_starting_speed: float = 10.0
	p.velocity = Vector3(randf_range(max_starting_speed * -1, max_starting_speed),
						randf_range(max_starting_speed * -1, max_starting_speed),
						randf_range(max_starting_speed * -1, max_starting_speed))
	points_node.add_child(p)
	points.append(p)
	p.move_to_random_position()
	print("Added %s" % p.name)
	
	
# Find every pair of points and update their positions based on distance (let
# the spring do its thing)
func adjust_springs(delta: float):
	for point1: Point in points:
		var total_force: Vector3 = Vector3.ZERO
		# Find every other point
		for point2: Point in points:
			if point1 == point2:
				continue
			# Now I have a pair of points.  Adjust point1's position based on force from point2
			var direction: Vector3 = apply_spring(point1, point2)
			total_force += direction
		# total_force is now a big old arrow that is the sum of all the pushed on point1.
		point1.velocity += total_force * delta
		
# Return the force that should be applied to point1 by point2.
func apply_spring(point1: Point, point2: Point) -> Vector3:
	var arrow := point1.position - point2.position
	var distance := arrow.length()
	if distance == D:
		return Vector3.ZERO
	else:
		var how_much_bigger := distance - D # Might be negative if closer than D apart
		var force := how_much_bigger * how_much_bigger
		if distance < D:
			force = force * -1 # Get it back to negative
		# pull point1 towards point2 by force amount (or push if negative)
		var pull := -arrow.normalized() * force
		return pull
		
	
	
		
