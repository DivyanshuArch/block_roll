class_name LevelGoal
extends Area3D

## LevelGoal
## Target zone where the ball must land or roll into to complete the level.

signal goal_completed(ball: BallController)

@export var goal_radius: float = 0.8
@export var auto_celebrate: bool = true

var _is_triggered: bool = false
var _pad_mesh: MeshInstance3D
var _ring_mesh: MeshInstance3D
var _particles: CPUParticles3D

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1 # Detect ball on layer 1
	body_entered.connect(_on_body_entered)
	_build_visuals()
	# Auto-elevate if placed at integer block base level (y < 0.6)
	if position.y < 0.6:
		position.y = 1.0

func _build_visuals() -> void:
	# Base pedestal (rests on top of ground surface at y = 0.0)
	_pad_mesh = MeshInstance3D.new()
	_pad_mesh.name = "GoalPad"
	var cyl := CylinderMesh.new()
	cyl.top_radius = goal_radius
	cyl.bottom_radius = goal_radius * 1.1
	cyl.height = 0.12
	_pad_mesh.mesh = cyl
	_pad_mesh.position.y = 0.06
	
	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.95, 0.78, 0.15) # Gold
	pad_mat.metallic = 0.8
	pad_mat.roughness = 0.2
	pad_mat.emission_enabled = true
	pad_mat.emission = Color(0.95, 0.75, 0.1)
	pad_mat.emission_energy_multiplier = 0.4
	_pad_mesh.material_override = pad_mat
	add_child(_pad_mesh)

	# Target ring indicator (hovers just above the pedestal)
	_ring_mesh = MeshInstance3D.new()
	_ring_mesh.name = "GoalRing"
	var torus := TorusMesh.new()
	torus.inner_radius = goal_radius * 0.75
	torus.outer_radius = goal_radius * 0.95
	_ring_mesh.mesh = torus
	_ring_mesh.position.y = 0.14
	
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(1.0, 0.9, 0.3)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(1.0, 0.85, 0.2)
	ring_mat.emission_energy_multiplier = 1.0
	_ring_mesh.material_override = ring_mat
	add_child(_ring_mesh)

	# Collision shape for Area3D (covers rolling ball height above surface)
	var col := CollisionShape3D.new()
	col.name = "GoalCollision"
	var shape := CylinderShape3D.new()
	shape.radius = goal_radius
	shape.height = 0.9
	col.shape = shape
	col.position.y = 0.45
	add_child(col)

	# Celebration confetti particles
	_particles = CPUParticles3D.new()
	_particles.name = "CelebrationParticles"
	_particles.emitting = false
	_particles.one_shot = true
	_particles.explosiveness = 0.9
	_particles.amount = 40
	_particles.lifetime = 1.5
	_particles.direction = Vector3.UP
	_particles.spread = 45.0
	_particles.initial_velocity_min = 4.0
	_particles.initial_velocity_max = 7.0
	_particles.scale_amount_min = 0.1
	_particles.scale_amount_max = 0.2
	_particles.color = Color(1.0, 0.85, 0.1)
	
	var p_mesh := BoxMesh.new()
	p_mesh.size = Vector3(0.12, 0.12, 0.12)
	_particles.mesh = p_mesh
	add_child(_particles)

func _process(delta: float) -> void:
	# Gentle rotating target ring
	if _ring_mesh:
		_ring_mesh.rotation.y += delta * 1.5

func set_goal_position(pos: Vector3) -> void:
	var final_pos := pos
	# If Y coordinate was specified as grid block base (e.g. 0.0 or below water level 0.55),
	# elevate to block top surface (Y = 1.0).
	if final_pos.y < 0.6:
		final_pos.y = 1.0
	global_position = final_pos

func reset_goal() -> void:
	_is_triggered = false
	if _particles:
		_particles.emitting = false

func _on_body_entered(body: Node3D) -> void:
	if _is_triggered:
		return
	if body is BallController or body.name == "RollingBall" or "ball" in body.name.to_lower():
		_is_triggered = true
		if auto_celebrate and _particles:
			_particles.restart()
			_particles.emitting = true
		goal_completed.emit(body as BallController)
