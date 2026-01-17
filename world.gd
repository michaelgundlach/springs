@tool
extends Node3D

@onready var points_node: Node3D = $Points
@onready var camera_pivot: Node3D = $CameraPivot

# Drawing variables
var mesh_instance: MeshInstance3D
var immediate_mesh: ImmediateMesh

# Physics Constants
const D: float = 12.0
const drag := .05

# Color Constants
const COLOR_SENSITIVITY: float = 4.0 # Distance from D where color becomes 100% intense

@onready var point_scene = load("res://point.tscn")
@onready var points: Array = get_tree().get_nodes_in_group("points")

func _ready():
	setup_mesh()

func setup_mesh():
	mesh_instance = get_node_or_null("WireframeMesh")
	
	if not mesh_instance:
		mesh_instance = MeshInstance3D.new()
		mesh_instance.name = "WireframeMesh"
		add_child(mesh_instance)
	
	immediate_mesh = ImmediateMesh.new()
	mesh_instance.mesh = immediate_mesh
	
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true 
	mesh_instance.material_override = mat

func _process(delta: float) -> void:
	if camera_pivot:
		camera_pivot.rotate_y(TAU / 8 * delta)
		
func _physics_process(delta: float):
	if not immediate_mesh:
		return
		
	adjust_springs(delta)
	update_positions(delta)
	draw_lines()
	
	if not Engine.is_editor_hint():
		maybe_add_a_point()
	
func update_positions(delta: float):
	for point: Point in points:
		point.velocity *= (1.0 - drag)
		point.position += point.velocity * delta
	
func draw_lines():
	if not immediate_mesh:
		return
		
	immediate_mesh.clear_surfaces()
	
	if points.size() < 2:
		return

	immediate_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	
	for i in range(points.size()):
		for j in range(i + 1, points.size()):
			var p1_global = points[i].global_position
			var p2_global = points[j].global_position
			
			var dist = p1_global.distance_to(p2_global)
			var diff = dist - D
			var line_color = Color.WHITE
			
			# Calculate intensity (0.0 to 1.0) based on how far from D we are
			# Using a power of 0.5 makes the color pop in very quickly
			var intensity = clamp(abs(diff) / COLOR_SENSITIVITY, 0.0, 1.0)
			intensity = pow(intensity, 0.7) 

			if diff > 0: # Tension (Red)
				# Fade Green and Blue out to leave only Red
				line_color = Color(1.0, 1.0 - intensity, 1.0 - intensity)
			else: # Compression (Blue)
				# Fade Red and Green out to leave only Blue
				line_color = Color(1.0 - intensity, 1.0 - intensity, 1.0)
			
			immediate_mesh.surface_set_color(line_color)
			immediate_mesh.surface_add_vertex(mesh_instance.to_local(p1_global))
			
			immediate_mesh.surface_set_color(line_color)
			immediate_mesh.surface_add_vertex(mesh_instance.to_local(p2_global))
			
	immediate_mesh.surface_end()
	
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
	p.velocity = Vector3(
		randf_range(-max_starting_speed, max_starting_speed),
		randf_range(-max_starting_speed, max_starting_speed),
		randf_range(-max_starting_speed, max_starting_speed)
	)
	points_node.add_child(p)
	points.append(p)
	p.move_to_random_position()
	print("Added %s" % p.name)
	
func adjust_springs(delta: float):
	for point1: Point in points:
		var total_force: Vector3 = Vector3.ZERO
		for point2: Point in points:
			if point1 == point2:
				continue
			var direction: Vector3 = apply_spring(point1, point2)
			total_force += direction
		point1.velocity += total_force * delta
		
func apply_spring(point1: Point, point2: Point) -> Vector3:
	var arrow := point1.position - point2.position
	var distance := arrow.length()
	
	if distance < 0.001:
		return Vector3.ZERO
		
	var how_much_bigger := distance - D 
	var force := how_much_bigger * how_much_bigger
	
	if distance < D:
		force = -force
		
	var pull := -arrow.normalized() * force
	return pull
