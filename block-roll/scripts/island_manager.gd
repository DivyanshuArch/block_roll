class_name IslandManager
extends Node3D

## IslandManager
## Scans pre-existing island mesh nodes in the scene, attaches StaticBody3D
## collisions so the physics ball can roll and bounce over them, and registers
## them with GridBuilder for interactive building and destruction.

@export var grid_builder: GridBuilder
@export var ball_spawner: Node3D

func _ready() -> void:
	# Wait for grid_builder to initialize its registry
	await get_tree().process_frame
	_setup_existing_island_collisions()

func _setup_existing_island_collisions() -> void:
	var children_to_process: Array[Node] = []
	for child in get_children():
		if child is MeshInstance3D and child.name != "GhostPreview":
			children_to_process.append(child)

	for child in children_to_process:
		var mi: MeshInstance3D = child as MeshInstance3D
		_convert_mesh_to_grid_block(mi)

func _convert_mesh_to_grid_block(mi: MeshInstance3D) -> void:
	if not mi or not mi.mesh:
		return

	var original_pos: Vector3 = mi.position
	var original_rot: Vector3 = mi.rotation
	var node_name: String = mi.name.to_lower()

	# Create StaticBody3D wrapper
	var body := StaticBody3D.new()
	body.name = "Body_" + mi.name
	body.position = original_pos
	body.rotation = original_rot
	body.collision_layer = 1
	body.collision_mask = 1

	# Determine block type from node name
	var block_type: ModuleRegistry.BlockType = ModuleRegistry.BlockType.STONE_BLOCK
	var is_slope: bool = false
	var is_slab: bool = false

	if "grass" in node_name:
		block_type = ModuleRegistry.BlockType.GRASS_BLOCK
	elif "slope" in node_name:
		block_type = ModuleRegistry.BlockType.GRASS_SLOPE
		is_slope = true
	elif "slab" in node_name:
		block_type = ModuleRegistry.BlockType.HALF_SLAB
		is_slab = true
	elif "bedrock" in node_name:
		block_type = ModuleRegistry.BlockType.BEDROCK_BLOCK
	elif "stone" in node_name:
		block_type = ModuleRegistry.BlockType.STONE_BLOCK
	elif "cottage" in node_name:
		block_type = ModuleRegistry.BlockType.BUILDING_COTTAGE
	elif "tower" in node_name:
		block_type = ModuleRegistry.BlockType.BUILDING_TOWER
	elif "windmill" in node_name:
		block_type = ModuleRegistry.BlockType.BUILDING_WINDMILL
	elif "tree" in node_name:
		block_type = ModuleRegistry.BlockType.TREE_MEDIUM
	elif "bush" in node_name:
		block_type = ModuleRegistry.BlockType.BUSH_CLUSTER

	body.set_meta("block_type", block_type)

	# Generate collision shape
	var col := CollisionShape3D.new()
	col.name = "Collision"

	if is_slope:
		var convex := mi.mesh.create_convex_shape(true, false)
		if convex:
			col.shape = convex
		else:
			var box := BoxShape3D.new()
			box.size = Vector3(1.0, 1.0, 1.0)
			col.shape = box
			col.position = Vector3(0.0, 0.5, 0.0)
	elif is_slab:
		var box := BoxShape3D.new()
		box.size = Vector3(1.0, 0.5, 1.0)
		col.shape = box
		col.position = Vector3(0.0, 0.25, 0.0)
	elif "building" in node_name or "mod_" in node_name:
		var aabb := mi.mesh.get_aabb()
		var box := BoxShape3D.new()
		box.size = Vector3(max(aabb.size.x, 0.4), max(aabb.size.y, 0.4), max(aabb.size.z, 0.4))
		col.shape = box
		col.position = Vector3(0.0, aabb.position.y + aabb.size.y * 0.5, 0.0)
	else:
		var box := BoxShape3D.new()
		box.size = Vector3(1.0, 1.0, 1.0)
		col.shape = box
		col.position = Vector3(0.0, 0.5, 0.0)

	body.add_child(col)

	# Reparent mesh under body
	remove_child(mi)
	mi.position = Vector3.ZERO
	mi.rotation = Vector3.ZERO
	body.add_child(mi)

	add_child(body)

	# Register into GridBuilder
	if grid_builder:
		var cell := Vector3i(
			int(round(original_pos.x)),
			int(floor(original_pos.y)),
			int(round(original_pos.z))
		)
		grid_builder.grid_blocks[cell] = body
