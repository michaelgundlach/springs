@tool
extends Node3D

# --- Constants ---
const D: float = 12.0               # Target distance between points
const DRAG: float = 0.02            # Air resistance
const MAX_POINTS: int = 101         # Points allowed before explosion
const COLOR_SENSITIVITY: float = 4.0

const WIGGLE: float = 0.0          # How hard points wiggle when new one added
const NEW_WIGGLE: float = 10.0      # How hard the new point wiggles when added
const BLAST_FORCE: float = 100.0    # How hard points fly away
const EXPLOSION_DELAY: float = 2.0  # Time spent flying at high speed
const FADE_DURATION: float = 2.0    # Time spent fading out
const MIN_SETTLE_SPEED: float = 0.1 # Speed threshold to add a new point

# --- Nodes & Resources ---
@onready var points_node: Node3D = $Points
@onready var camera_pivot: Node3D = $CameraPivot
@onready var point_scene = load("res://point.tscn")

# --- Variables ---
enum State {SIMULATING, BLOWING_UP, RESETTING}
var current_state = State.SIMULATING
var reset_timer: float = 0.0

var mesh_instance: MeshInstance3D
var immediate_mesh: ImmediateMesh
var count_label: Label
var ui_panel: PanelContainer
var points: Array = []

func _ready():
	points = get_tree().get_nodes_in_group("points")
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
		ui_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 30)
		ui_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		
		var style = StyleBoxFlat.new()
		style.bg_color = Color(0, 0, 0, 0.4)
		style.set_corner_radius_all(15)
		style.set_content_margin_all(20)
		ui_panel.add_theme_stylebox_override("panel", style)

	count_label = ui_panel.get_node_or_null("CountLabel")
	if not count_label:
		count_label = Label.new()
		count_label.name = "CountLabel"
		ui_panel.add_child(count_label)
		count_label.add_theme_font_size_override("font_size", 72 * 4)
		count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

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
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh_instance.material_override = mat

func _process(delta: float) -> void:
	if camera_pivot:
		camera_pivot.rotate_y(TAU / 8 * delta)
	if count_label:
		count_label.text = str(points.size())
		
func _physics_process(delta: float):
	if not immediate_mesh: return
	
	match current_state:
		State.SIMULATING:
			adjust_springs(delta)
			update_positions(delta)
			draw_lines(1.0)
			
			if points.size() >= MAX_POINTS:
				trigger_explosion()
			elif not Engine.is_editor_hint():
				maybe_add_a_point()
				
		State.BLOWING_UP:
			update_positions(delta)
			draw_lines(1.0)
			reset_timer -= delta
			if reset_timer <= 0:
				current_state = State.RESETTING
				reset_timer = FADE_DURATION
				
		State.RESETTING:
			update_positions(delta)
			reset_timer -= delta
			# Calculate fading alpha
			var alpha = clamp(reset_timer / FADE_DURATION, 0.0, 1.0)
			draw_lines(alpha)
			
			if reset_timer <= 0:
				cleanup_and_restart()

func trigger_explosion():
	current_state = State.BLOWING_UP
	reset_timer = EXPLOSION_DELAY
	
	var center = Vector3.ZERO
	for p in points: center += p.global_position
	center /= points.size()
	
	# Skip index 0 to keep the original anchor point
	for i in range(1, points.size()):
		var p = points[i]
		var dir = (p.global_position - center).normalized()
		# Add randomness if center is perfectly stacked
		if dir.length() < 0.1:
			dir = Vector3(randf(), randf(), randf()).normalized()
		p.velocity += dir * BLAST_FORCE

func cleanup_and_restart():
	var original_point = points[0]
	
	for i in range(1, points.size()):
		points[i].queue_free()
		
	points = [original_point]
	original_point.velocity = Vector3.ZERO
	original_point.position = Vector3.ZERO
	
	current_state = State.SIMULATING

func update_positions(delta: float):
	for point: Point in points:
		point.velocity *= (1.0 - DRAG)
		point.position += point.velocity * delta
	
func draw_lines(alpha: float):
	immediate_mesh.clear_surfaces()
	if points.size() < 2 or alpha <= 0: return

	immediate_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in range(points.size()):
		for j in range(i + 1, points.size()):
			var dist = points[i].global_position.distance_to(points[j].global_position)
			var diff = dist - D
			var intensity = pow(clamp(abs(diff) / COLOR_SENSITIVITY, 0.0, 1.0), 0.7) 

			var line_color = Color.WHITE
			if diff > 0: # Red for tension
				line_color = Color(1.0, 1.0 - intensity, 1.0 - intensity, alpha)
			else: # Blue for compression
				line_color = Color(1.0 - intensity, 1.0 - intensity, 1.0, alpha)
			
			immediate_mesh.surface_set_color(line_color)
			immediate_mesh.surface_add_vertex(mesh_instance.to_local(points[i].global_position))
			immediate_mesh.surface_set_color(line_color)
			immediate_mesh.surface_add_vertex(mesh_instance.to_local(points[j].global_position))
	immediate_mesh.surface_end()

func maybe_add_a_point():
	if points.is_empty(): 
		add_a_point()
		return
	
	var total_speed := 0.0
	for p in points: total_speed += p.velocity.length()
	var avg_speed = total_speed / points.size()
	
	if avg_speed < MIN_SETTLE_SPEED:
		add_a_point()

func add_a_point() -> void:
	var p: Point = point_scene.instantiate()
	points_node.add_child(p)
	points.append(p)
	p.move_to_random_position()
	for point: Point in points:
		var spd := WIGGLE if point != p else NEW_WIGGLE
		point.velocity += Vector3(randf_range(-spd, spd), randf_range(-spd, spd), randf_range(-spd, spd))

func adjust_springs(delta: float):
	for point1: Point in points:
		var total_force: Vector3 = Vector3.ZERO
		for point2 in points:
			if point1 == point2: continue
			total_force += apply_spring(point1, point2)
		point1.velocity += total_force * delta
		
func apply_spring(p1: Point, p2: Point) -> Vector3:
	var arrow := p1.position - p2.position
	var dist := arrow.length()
	if dist < 0.001: return Vector3.ZERO
	var force := pow(dist - D, 2.0)
	if dist < D: force = -force
	return -arrow.normalized() * force
