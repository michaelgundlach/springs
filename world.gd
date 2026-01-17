@tool
extends Node3D

# How far apart do things "want" to be? If they are farther, gravity increases as the square of
# the distance above D.  If they are less, repulsion increases as the square as they get closer.
const D: float = 12.0
const drag := .01

@onready var points: Array = get_tree().get_nodes_in_group("points")

func _ready():
	for point: Point in points:
		print(point.name)
		
func _physics_process(delta: float):
	adjust_springs(delta)
	update_positions(delta)
	
func update_positions(delta: float):
	for point: Point in points:
		point.velocity *= (1.0 - drag)
		point.position += point.velocity * delta
	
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
		
	
	
		
