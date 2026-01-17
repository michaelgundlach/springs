@tool
extends Node3D

@onready var points_node: Node3D = $Points
@onready var camera_pivot: Node3D = $CameraPivot

# Drawing variables
var mesh_instance: MeshInstance3D
var immediate_mesh: ImmediateMesh

# UI variables
var count_label: Label
var ui_panel: PanelContainer

# Physics Constants
const D: float = 9.0
const drag := .02
const min_speed: float = .3
const max_added_speed: float = 10.0

# Color Constants
const COLOR_SENSITIVITY: float = 4.0 

@onready var point_scene = load("res://point.tscn")
@onready var points: Array = get_tree().get_nodes_in_group("points")

func _ready():
	setup_mesh()
	setup_ui()

func setup_ui():
	var canvas = get_node_or_null("UIOverlay")
	if not canvas:
		canvas = CanvasLayer.new()
		canvas.name = "UIOverlay"
		add_child(canvas)
	
	ui_panel = canvas.get_node_or_null("UIPanel")
	if not ui_panel:
		ui_panel = PanelContainer.new()
		ui_panel.name = "UIPanel"
		canvas.add_child(ui_panel)
		
		# Position the panel in the top right with some padding
		ui_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 30)
		ui_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		
		# Create a sleek dark semi-transparent style
		var style = StyleBoxFlat.new()
		style.bg_color = Color(0, 0, 0, 0.4) # Transparent black
		style.set_corner_radius_all(15)
		style.set_content_margin_all(20)
		style.shadow_color = Color(0, 0, 0, 0.3)
		style.shadow_size = 10
		ui_panel.add_theme_stylebox_override("panel", style)

	count_label = ui_panel.get_node_or_null("CountLabel")
	if not count_label:
		count_label = Label.new()
		count_label.name = "CountLabel"
		ui_panel.add_child(count_label)
		
		# Big, bold display font settings
		count_label.add_theme_font_size_override("font_size", 72*8)
		count_label.add_theme_color_override("font_color", Color.WHITE)
		count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		
		# Adding a subtle glow/outline for that "premium" look
		count_label.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.2))
		count_label.add_theme_constant_override("outline_size", 4)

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
	
	if count_label:
		# Using a cleaner format for the display
		count_label.text = str(points.size())
		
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
			
			var intensity = clamp(abs(diff) / COLOR_SENSITIVITY, 0.0, 1.0)
			intensity = pow(intensity, 0.7) 

			if diff > 0: # Tension (Red)
				line_color = Color(1.0, 1.0 - intensity, 1.0 - intensity)
			else: # Compression (Blue)
				line_color = Color(1.0 - intensity, 1.0 - intensity, 1.0)
			
			immediate_mesh.surface_set_color(line_color)
			immediate_mesh.surface_add_vertex(mesh_instance.to_local(p1_global))
			
			immediate_mesh.surface_set_color(line_color)
			immediate_mesh.surface_add_vertex(mesh_instance.to_local(p2_global))
			
	immediate_mesh.surface_end()
	
func maybe_add_a_point():
	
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
	points_node.add_child(p)
	points.append(p)
	p.move_to_random_position()
	$Boink.play()
	apply_random_velocity_to_all_points()
	print("Added %s" % p.name)
	
func apply_random_velocity_to_all_points():
	for point: Point in points:
		point.velocity += Vector3(
			randf_range(-max_added_speed, max_added_speed),
			randf_range(-max_added_speed, max_added_speed),
			randf_range(-max_added_speed, max_added_speed),
		)
	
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
