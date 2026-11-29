class_name BallController
extends RigidBody3D

## BallController
## Handles rolling, bouncing physics, water splash detection, and respawning.
## Supports Build Mode (frozen at spawn) and Simulate Mode (rolling physics).

signal ball_splashed(pos: Vector3)
signal ball_reset
signal simulation_started
signal simulation_ended

@export var spawn_position: Vector3 = Vector3(1.7, 5.8, -2.0)
@export var initial_impulse: Vector3 = Vector3(0.0, 0.0, 1.2)
@export var water_level: float = 0.55
@export var auto_respawn_on_water: bool = true
@export var respawn_delay: float = 1.2

var is_simulating: bool = false
var _is_in_water: bool = false
var _respawn_timer: float = 0.0

func _ready() -> void:
	continuous_cd = true
	freeze_mode = FREEZE_MODE_STATIC
	
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.22
	physics_material_override.bounce = 0.48
	linear_damp = 0.05
	angular_damp = 0.15
	
	# Start in build mode (frozen at spawn)
	reset_to_spawn()

func start_simulation() -> void:
	is_simulating = true
	_is_in_water = false
	freeze = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_position = spawn_position
	# Apply initial nudge to start roll
	apply_central_impulse(initial_impulse)
	simulation_started.emit()

func stop_simulation() -> void:
	is_simulating = false
	reset_to_spawn()
	simulation_ended.emit()

func _physics_process(delta: float) -> void:
	if not is_simulating:
		return
		
	# Check if the ball fell into the ocean or off the map
	if not _is_in_water and global_position.y <= water_level:
		_on_hit_water()
	elif not _is_in_water and global_position.y < -5.0:
		reset_to_spawn()
	
	if _is_in_water and auto_respawn_on_water:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			reset_to_spawn()

func _on_hit_water() -> void:
	_is_in_water = true
	_respawn_timer = respawn_delay
	linear_velocity *= 0.3
	angular_velocity *= 0.3
	ball_splashed.emit(global_position)

func reset_to_spawn() -> void:
	_is_in_water = false
	_respawn_timer = 0.0
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_position = spawn_position
	ball_reset.emit()
