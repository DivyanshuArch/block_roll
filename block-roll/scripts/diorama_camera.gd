class_name DioramaCamera
extends Node3D

## DioramaCamera
## Isometric and perspective diorama camera with smooth orbit, pan, and zoom navigation.
## Pre-configured to match the voxel island diorama reference angle.

@export_group("Reference Transform")
@export var default_target: Vector3 = Vector3(1.5, 2.0, 1.0)
@export var default_yaw_deg: float = 45.0
@export var default_pitch_deg: float = -33.0
@export var default_distance: float = 18.0

@export_group("Limits & Sensitivity")
@export var min_distance: float = 6.0
@export var max_distance: float = 35.0
@export var min_pitch_deg: float = -80.0
@export var max_pitch_deg: float = -10.0
@export var orbit_sensitivity: float = 0.25
@export var pan_sensitivity: float = 0.02
@export var zoom_step: float = 1.5
@export var smooth_speed: float = 12.0

@onready var camera: Camera3D = $Camera3D

var _target_focus: Vector3
var _current_focus: Vector3

var _target_yaw: float
var _current_yaw: float

var _target_pitch: float
var _current_pitch: float

var _target_dist: float
var _current_dist: float

var _is_orbiting: bool = false
var _is_panning: bool = false
var _last_mouse_pos: Vector2 = Vector2.ZERO

func _ready() -> void:
	reset_to_default()
	# Fast-forward smoothing on initial frame
	_current_focus = _target_focus
	_current_yaw = _target_yaw
	_current_pitch = _target_pitch
	_current_dist = _target_dist
	_update_camera_transform()

func reset_to_default() -> void:
	_target_focus = default_target
	_target_yaw = deg_to_rad(default_yaw_deg)
	_target_pitch = deg_to_rad(default_pitch_deg)
	_target_dist = default_distance

func _unhandled_input(event: InputEvent) -> void:
	# Mouse button presses
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_is_orbiting = true
				_last_mouse_pos = mb.position
			else:
				_is_orbiting = false
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			if mb.pressed:
				_is_panning = true
				_last_mouse_pos = mb.position
			else:
				_is_panning = false
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_target_dist = clamp(_target_dist - zoom_step, min_distance, max_distance)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_target_dist = clamp(_target_dist + zoom_step, min_distance, max_distance)

	# Mouse motion
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		if _is_orbiting:
			var delta_mouse: Vector2 = mm.relative
			_target_yaw -= deg_to_rad(delta_mouse.x * orbit_sensitivity)
			_target_pitch -= deg_to_rad(delta_mouse.y * orbit_sensitivity)
			_target_pitch = clamp(_target_pitch, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
		elif _is_panning:
			var delta_mouse: Vector2 = mm.relative
			# Calculate right and forward vectors in horizontal ground plane
			var cam_basis: Basis = camera.global_transform.basis
			var right: Vector3 = cam_basis.x
			right.y = 0.0
			right = right.normalized()
			var forward: Vector3 = -cam_basis.z
			forward.y = 0.0
			forward = forward.normalized()
			
			var move: Vector3 = (-right * delta_mouse.x + forward * delta_mouse.y) * pan_sensitivity * (_current_dist / 15.0)
			_target_focus += move

	# Keyboard shortcuts for camera navigation
	elif event is InputEventKey:
		var ke: InputEventKey = event
		if ke.pressed:
			if ke.keycode == KEY_SPACE or ke.keycode == KEY_HOME:
				reset_to_default()
			elif ke.keycode == KEY_EQUAL or ke.keycode == KEY_KP_ADD:
				_target_dist = clamp(_target_dist - zoom_step * 1.5, min_distance, max_distance)
			elif ke.keycode == KEY_MINUS or ke.keycode == KEY_KP_SUBTRACT:
				_target_dist = clamp(_target_dist + zoom_step * 1.5, min_distance, max_distance)

func _process(delta: float) -> void:
	# Continuous keyboard navigation (WASD for pan, Q/E for yaw)
	_handle_keyboard_motion(delta)

	# Smooth damping
	var t: float = clamp(delta * smooth_speed, 0.0, 1.0)
	_current_focus = _current_focus.lerp(_target_focus, t)
	_current_yaw = lerp_angle(_current_yaw, _target_yaw, t)
	_current_pitch = lerp(_current_pitch, _target_pitch, t)
	_current_dist = lerp(_current_dist, _target_dist, t)

	_update_camera_transform()

func _handle_keyboard_motion(delta: float) -> void:
	var pan_speed: float = 8.0 * (_current_dist / 15.0) * delta
	var yaw_speed: float = 2.0 * delta
	
	if Input.is_key_pressed(KEY_Q):
		_target_yaw += yaw_speed
	if Input.is_key_pressed(KEY_E):
		_target_yaw -= yaw_speed
	
	var input_vec := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		input_vec.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		input_vec.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		input_vec.y += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		input_vec.y -= 1.0
	
	if input_vec != Vector2.ZERO:
		input_vec = input_vec.normalized()
		var cam_basis: Basis = camera.global_transform.basis
		var right: Vector3 = cam_basis.x
		right.y = 0.0
		right = right.normalized()
		var forward: Vector3 = -cam_basis.z
		forward.y = 0.0
		forward = forward.normalized()
		_target_focus += (right * input_vec.x + forward * input_vec.y) * pan_speed

func _update_camera_transform() -> void:
	global_position = _current_focus
	
	# Compute camera offset relative to focus point
	var rot_basis := Basis.from_euler(Vector3(_current_pitch, _current_yaw, 0.0), EULER_ORDER_YXZ)
	var offset: Vector3 = rot_basis * Vector3(0.0, 0.0, _current_dist)
	
	camera.global_position = _current_focus + offset
	camera.look_at(_current_focus, Vector3.UP)
