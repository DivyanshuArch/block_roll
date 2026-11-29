class_name BallSpawner
extends Node3D

## BallSpawner
## Manages spawning, physics, visual appearance, and splash effects for the rolling ball.
## Supports Build Mode (ball frozen at pad) and Simulation Mode (ball falls & rolls).

signal ball_dropped(ball: BallController)
signal simulation_state_changed(is_simulating: bool)

@export var ball_scene: PackedScene
@export var ball_radius: float = 0.28
@export var spawn_offset: Vector3 = Vector3(1.7, 5.8, -2.0)
@export var initial_push: Vector3 = Vector3(0.0, 0.0, 1.3)
@export var water_level: float = 0.55

var _active_ball: BallController
var _ball_material: StandardMaterial3D
var _splash_material: StandardMaterial3D
var _pad_mesh: MeshInstance3D
var _ring_mesh: MeshInstance3D

func _ready() -> void:
	_setup_materials()
	var existing_pad := get_node_or_null("SpawnPedestal")
	if existing_pad is MeshInstance3D:
		_pad_mesh = existing_pad
	else:
		_create_spawner_pad()
	var existing_ring := get_node_or_null("MarkerRing")
	if existing_ring is MeshInstance3D:
		_ring_mesh = existing_ring
	_ensure_ball_exists()

func _process(delta: float) -> void:
	if _ring_mesh:
		_ring_mesh.rotation.y += delta * 1.5

func get_ball_spawn_position() -> Vector3:
	return spawn_offset + Vector3(0.0, 0.15 + ball_radius, 0.0)

func _setup_materials() -> void:
	_ball_material = StandardMaterial3D.new()
	_ball_material.albedo_color = Color(1.0, 0.45, 0.12)
	_ball_material.metallic = 0.4
	_ball_material.roughness = 0.15
	_ball_material.rim_enabled = true
	_ball_material.rim = 0.6
	_ball_material.rim_tint = 0.5
	
	_splash_material = StandardMaterial3D.new()
	_splash_material.albedo_color = Color(0.85, 0.98, 0.97, 0.8)
	_splash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_splash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

func _create_spawner_pad() -> void:
	# Base pedestal (rests on top of ground surface at spawn_offset.y)
	_pad_mesh = MeshInstance3D.new()
	_pad_mesh.name = "SpawnPedestal"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.45
	cyl.bottom_radius = 0.5
	cyl.height = 0.15
	_pad_mesh.mesh = cyl
	_pad_mesh.position = spawn_offset + Vector3(0.0, 0.075, 0.0)
	
	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.9, 0.82, 0.65)
	pad_mat.roughness = 0.5
	_pad_mesh.material_override = pad_mat
	add_child(_pad_mesh)

	# Glowing indicator ring on top of the pedestal
	_ring_mesh = MeshInstance3D.new()
	_ring_mesh.name = "MarkerRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.38
	torus.outer_radius = 0.46
	_ring_mesh.mesh = torus
	_ring_mesh.position = spawn_offset + Vector3(0.0, 0.155, 0.0)

	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.2, 0.85, 0.75)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(0.15, 0.8, 0.7)
	ring_mat.emission_energy_multiplier = 0.8
	_ring_mesh.material_override = ring_mat
	add_child(_ring_mesh)

func set_spawn_position(pos: Vector3) -> void:
	var final_pos := pos
	if final_pos.y < 0.6:
		final_pos.y = 1.0
	spawn_offset = final_pos
	if _pad_mesh:
		_pad_mesh.position = spawn_offset + Vector3(0.0, 0.075, 0.0)
	if _ring_mesh:
		_ring_mesh.position = spawn_offset + Vector3(0.0, 0.155, 0.0)
	if _active_ball:
		_active_ball.spawn_position = get_ball_spawn_position()
		if not _active_ball.is_simulating:
			_active_ball.reset_to_spawn()

func _ensure_ball_exists() -> void:
	if not _active_ball or not is_instance_valid(_active_ball):
		_active_ball = _instantiate_ball()
		add_child(_active_ball)
	_active_ball.spawn_position = get_ball_spawn_position()
	_active_ball.reset_to_spawn()

func start_simulation() -> void:
	_ensure_ball_exists()
	_active_ball.start_simulation()
	simulation_state_changed.emit(true)
	ball_dropped.emit(_active_ball)

func stop_simulation() -> void:
	if _active_ball:
		_active_ball.stop_simulation()
	simulation_state_changed.emit(false)

func toggle_simulation() -> void:
	if is_simulating():
		stop_simulation()
	else:
		start_simulation()

func is_simulating() -> bool:
	return _active_ball != null and _active_ball.is_simulating

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke: InputEventKey = event
		if ke.pressed and not ke.echo and ke.keycode == KEY_B:
			toggle_simulation()

func _instantiate_ball() -> BallController:
	var b_pos := get_ball_spawn_position()
	if ball_scene:
		var inst: Node = ball_scene.instantiate()
		if inst is BallController:
			inst.spawn_position = b_pos
			inst.initial_impulse = initial_push
			inst.water_level = water_level
			inst.ball_splashed.connect(_on_ball_splash)
			return inst
	
	var ball := BallController.new()
	ball.name = "RollingBall"
	ball.spawn_position = b_pos
	ball.initial_impulse = initial_push
	ball.water_level = water_level
	ball.collision_layer = 1
	ball.collision_mask = 1
	
	var mi := MeshInstance3D.new()
	mi.name = "BallMesh"
	var sphere_mesh := SphereMesh.new()
	sphere_mesh.radius = ball_radius
	sphere_mesh.height = ball_radius * 2.0
	sphere_mesh.radial_segments = 32
	sphere_mesh.rings = 16
	mi.mesh = sphere_mesh
	mi.material_override = _ball_material
	ball.add_child(mi)
	
	var col := CollisionShape3D.new()
	col.name = "Collision"
	var shape := SphereShape3D.new()
	shape.radius = ball_radius
	col.shape = shape
	ball.add_child(col)
	
	ball.ball_splashed.connect(_on_ball_splash)
	return ball


func _on_ball_splash(pos: Vector3) -> void:
	_create_splash_effect(pos)

func _create_splash_effect(pos: Vector3) -> void:
	var particles := CPUParticles3D.new()
	particles.name = "WaterSplash"
	particles.emitting = true
	particles.one_shot = true
	particles.explosiveness = 0.95
	particles.amount = 20
	particles.lifetime = 0.8
	particles.position = Vector3(pos.x, water_level + 0.05, pos.z)
	particles.direction = Vector3.UP
	particles.spread = 70.0
	particles.initial_velocity_min = 2.0
	particles.initial_velocity_max = 3.5
	particles.gravity = Vector3(0.0, -9.8, 0.0)
	particles.scale_amount_min = 0.08
	particles.scale_amount_max = 0.16
	
	var sphere := SphereMesh.new()
	sphere.radius = 0.08
	sphere.height = 0.16
	particles.mesh = sphere
	particles.material_override = _splash_material
	
	add_child(particles)
	get_tree().create_timer(1.2).timeout.connect(particles.queue_free)
