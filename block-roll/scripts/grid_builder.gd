class_name GridBuilder
extends Node3D

## GridBuilder
## 3D Grid-based block placement, destruction, rotation, and preview system.

signal block_placed(cell: Vector3i, type: ModuleRegistry.BlockType)
signal block_destroyed(cell: Vector3i)
signal cell_clicked(cell: Vector3i, is_existing: bool)
signal selected_block_changed(type: ModuleRegistry.BlockType)
signal rotation_changed(quadrants: int)
signal mode_changed(is_delete_mode: bool)

enum InteractionMode {
	PLACE,
	DELETE
}

@export var camera: Camera3D
@export var current_mode: InteractionMode = InteractionMode.PLACE
@export var selected_type: ModuleRegistry.BlockType = ModuleRegistry.BlockType.GRASS_BLOCK
@export var default_ground_y: int = 0
@export var is_input_suspended: bool = false

var registry: ModuleRegistry = ModuleRegistry.new()
var grid_blocks: Dictionary = {} # Vector3i -> StaticBody3D

var _rotation_quadrants: int = 0 # 0, 1, 2, 3 (0°, 90°, 180°, 270°)
var _ghost_root: Node3D
var _ghost_mesh_instance: MeshInstance3D
var _ghost_material_place: StandardMaterial3D
var _ghost_material_delete: StandardMaterial3D

var _hovered_place_cell: Vector3i = Vector3i.ZERO
var _hovered_delete_cell: Vector3i = Vector3i.ZERO
var _has_valid_target: bool = false
var _is_hovering_existing_block: bool = false

# Mouse tracking
var _mouse_drag_threshold: float = 8.0
var _mouse_down_pos: Vector2 = Vector2.ZERO
var _is_mouse_down_left: bool = false
var _is_mouse_down_right: bool = false

func _ready() -> void:
	registry.initialize()
	_create_ghost_preview()
	set_selected_type(selected_type)

func _create_ghost_preview() -> void:
	_ghost_root = Node3D.new()
	_ghost_root.name = "GhostPreview"
	add_child(_ghost_root)
	
	_ghost_mesh_instance = MeshInstance3D.new()
	_ghost_mesh_instance.name = "GhostMesh"
	_ghost_root.add_child(_ghost_mesh_instance)
	
	_ghost_material_place = StandardMaterial3D.new()
	_ghost_material_place.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_material_place.albedo_color = Color(0.2, 0.9, 0.5, 0.45)
	_ghost_material_place.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	
	_ghost_material_delete = StandardMaterial3D.new()
	_ghost_material_delete.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_material_delete.albedo_color = Color(0.95, 0.25, 0.2, 0.55)
	_ghost_material_delete.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	
	_update_ghost_mesh()

func set_selected_type(type: ModuleRegistry.BlockType) -> void:
	selected_type = type
	_update_ghost_mesh()
	selected_block_changed.emit(type)

func set_mode(mode: InteractionMode) -> void:
	current_mode = mode
	mode_changed.emit(current_mode == InteractionMode.DELETE)
	_update_ghost_mesh()

func rotate_block() -> void:
	_rotation_quadrants = (_rotation_quadrants + 1) % 4
	_ghost_root.rotation.y = float(_rotation_quadrants) * (PI * 0.5)
	rotation_changed.emit(_rotation_quadrants)

func _update_ghost_mesh() -> void:
	if not _ghost_mesh_instance:
		return
	
	var mesh: Mesh = registry.get_mesh(selected_type)
	_ghost_mesh_instance.mesh = mesh
	var mat: StandardMaterial3D = _ghost_material_delete if current_mode == InteractionMode.DELETE else _ghost_material_place
	_ghost_mesh_instance.material_override = mat

func _unhandled_input(event: InputEvent) -> void:
	# Block selection shortcuts (Keys 1-9)
	if event is InputEventKey:
		var ke: InputEventKey = event
		if ke.pressed and not ke.echo:
			if ke.keycode >= KEY_1 and ke.keycode <= KEY_9:
				var key_idx: int = ke.keycode - KEY_1 + 1
				for type in ModuleRegistry.TYPE_CONFIG.keys():
					if ModuleRegistry.TYPE_CONFIG[type].get("hotbar_key") == key_idx:
						set_selected_type(type)
						if current_mode == InteractionMode.DELETE:
							set_mode(InteractionMode.PLACE)
						break
			elif ke.keycode == KEY_R:
				rotate_block()
			elif ke.keycode == KEY_X or ke.keycode == KEY_DELETE:
				set_mode(InteractionMode.DELETE if current_mode == InteractionMode.PLACE else InteractionMode.PLACE)

	# Mouse clicks for placing and destroying blocks
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_is_mouse_down_left = true
				_mouse_down_pos = mb.position
			else:
				if _is_mouse_down_left and mb.position.distance_to(_mouse_down_pos) < _mouse_drag_threshold:
					if _has_valid_target:
						cell_clicked.emit(_hovered_place_cell, _is_hovering_existing_block)
					if not is_input_suspended:
						if current_mode == InteractionMode.DELETE:
							_destroy_targeted_block()
						else:
							_place_block_at_target()

				_is_mouse_down_left = false
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_is_mouse_down_right = true
				_mouse_down_pos = mb.position
			else:
				# Right click without drag acts as instant delete block!
				if _is_mouse_down_right and mb.position.distance_to(_mouse_down_pos) < _mouse_drag_threshold:
					if not is_input_suspended:
						_destroy_targeted_block()
				_is_mouse_down_right = false


func _process(_delta: float) -> void:
	_update_raycast()

func _update_raycast() -> void:
	if not camera:
		camera = get_viewport().get_camera_3d()
	if not camera:
		_ghost_root.visible = false
		return

	var mouse_pos: Vector2 = get_viewport().get_mouse_position()
	var ray_origin: Vector3 = camera.project_ray_origin(mouse_pos)
	var ray_dir: Vector3 = camera.project_ray_normal(mouse_pos)

	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + ray_dir * 100.0)
	query.collision_mask = 1 # Terrain blocks layer
	var hit: Dictionary = space_state.intersect_ray(query)

	if not hit.is_empty():
		_is_hovering_existing_block = true
		var hit_pos: Vector3 = hit.position
		var hit_normal: Vector3 = hit.normal
		
		# Find the block we hit
		var hit_collider: Object = hit.collider
		var found_cell: Vector3i = Vector3i.ZERO
		var has_found: bool = false
		
		for cell in grid_blocks.keys():
			if grid_blocks[cell] == hit_collider:
				found_cell = cell
				has_found = true
				break
		
		if not has_found:
			# Calculate grid cell from hit position
			found_cell = Vector3i(
				int(round(hit_pos.x - hit_normal.x * 0.4)),
				int(floor(hit_pos.y - hit_normal.y * 0.4)),
				int(round(hit_pos.z - hit_normal.z * 0.4))
			)

		_hovered_delete_cell = found_cell
		
		# Determine normal orientation in grid space
		var norm_step := Vector3i(
			int(round(hit_normal.x)),
			int(round(hit_normal.y)),
			int(round(hit_normal.z))
		)
		_hovered_place_cell = found_cell + norm_step
		_has_valid_target = true
	else:
		# Check virtual ground plane intersection at Y = default_ground_y
		_is_hovering_existing_block = false
		var plane := Plane(Vector3.UP, float(default_ground_y))
		var hit_ground = plane.intersects_ray(ray_origin, ray_dir)
		if hit_ground != null:
			var gp: Vector3 = hit_ground
			_hovered_place_cell = Vector3i(int(round(gp.x)), default_ground_y, int(round(gp.z)))
			_hovered_delete_cell = _hovered_place_cell
			_has_valid_target = true
		else:
			_has_valid_target = false

	# Position the ghost preview block
	if _has_valid_target:
		_ghost_root.visible = true
		var target_cell: Vector3i = _hovered_delete_cell if current_mode == InteractionMode.DELETE else _hovered_place_cell
		_ghost_root.position = Vector3(float(target_cell.x), float(target_cell.y), float(target_cell.z))
		_ghost_root.rotation.y = float(_rotation_quadrants) * (PI * 0.5)
	else:
		_ghost_root.visible = false

func _place_block_at_target() -> void:
	if not _has_valid_target:
		return
	
	var cell: Vector3i = _hovered_place_cell
	if grid_blocks.has(cell):
		return # Spot already occupied
	
	spawn_block(cell, selected_type, _rotation_quadrants)
	block_placed.emit(cell, selected_type)

func _destroy_targeted_block() -> void:
	if not _has_valid_target or not _is_hovering_existing_block:
		return
	
	var cell: Vector3i = _hovered_delete_cell
	if not grid_blocks.has(cell):
		return
	
	remove_block(cell)
	block_destroyed.emit(cell)

func spawn_block(cell: Vector3i, type: ModuleRegistry.BlockType, rotation_quadrants: int = 0) -> StaticBody3D:
	if grid_blocks.has(cell):
		remove_block(cell)
	
	var block_inst: StaticBody3D = registry.create_block_instance(type, rotation_quadrants)
	block_inst.position = Vector3(float(cell.x), float(cell.y), float(cell.z))
	add_child(block_inst)
	grid_blocks[cell] = block_inst
	return block_inst

func remove_block(cell: Vector3i) -> void:
	if grid_blocks.has(cell):
		var block: StaticBody3D = grid_blocks[cell]
		grid_blocks.erase(cell)
		if is_instance_valid(block):
			block.queue_free()

func clear_all_blocks() -> void:
	var cells: Array = grid_blocks.keys().duplicate()
	for cell in cells:
		remove_block(cell)

func set_place_mode() -> void:
	set_mode(InteractionMode.PLACE)

func set_delete_mode() -> void:
	set_mode(InteractionMode.DELETE)

func is_place_mode() -> bool:
	return current_mode == InteractionMode.PLACE

func is_delete_mode() -> bool:
	return current_mode == InteractionMode.DELETE

func get_blocks_data() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for cell in grid_blocks.keys():
		var block: StaticBody3D = grid_blocks[cell]
		if is_instance_valid(block):
			var b_type: int = int(block.get_meta("block_type", ModuleRegistry.BlockType.GRASS_BLOCK))
			var b_rot: int = int(block.get_meta("rotation_quadrants", 0))
			result.append({
				"x": cell.x,
				"y": cell.y,
				"z": cell.z,
				"type": b_type,
				"rot": b_rot
			})
	return result

func load_blocks_data(data: Array) -> void:
	clear_all_blocks()
	for item in data:
		var d: Dictionary = item as Dictionary
		var cell := Vector3i(int(d.get("x", 0)), int(d.get("y", 0)), int(d.get("z", 0)))
		var b_type: ModuleRegistry.BlockType = int(d.get("type", 0)) as ModuleRegistry.BlockType
		var b_rot: int = int(d.get("rot", 0))
		spawn_block(cell, b_type, b_rot)

