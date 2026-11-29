@tool
class_name ModuleRegistry
extends RefCounted

## ModuleRegistry
## Loads and indexes all 19 modular pieces from island1_modules.glb
## Provides clean mesh instantiation, collision shape generation, and metadata.

const GLB_PATH: String = "res://assets/map_models/island1_modules.glb"

enum BlockType {
	GRASS_BLOCK,
	STONE_BLOCK,
	DIRT_BLOCK,
	BEDROCK_BLOCK,
	GRASS_SLOPE,
	HALF_SLAB,
	DEBRIS_CHUNK,
	TREE_SMALL,
	TREE_MEDIUM,
	TREE_TALL,
	BUSH_CLUSTER,
	CROP_FIELD,
	GRASS_TUFT,
	PROP_CRATE_STACK,
	PROP_FENCE_STRAIGHT,
	PROP_FENCE_CORNER,
	BUILDING_COTTAGE,
	BUILDING_TOWER,
	BUILDING_WINDMILL
}

const TYPE_CONFIG = {
	BlockType.GRASS_BLOCK: {
		"id": "grass",
		"name": "Grass Block",
		"node_name": "Terrain_Grass_Block",
		"is_full_block": true,
		"height": 1.0,
		"shape_type": "box",
		"hotbar_key": 1
	},
	BlockType.STONE_BLOCK: {
		"id": "stone",
		"name": "Stone Block",
		"node_name": "Terrain_Stone_Block",
		"is_full_block": true,
		"height": 1.0,
		"shape_type": "box",
		"hotbar_key": 2
	},
	BlockType.DIRT_BLOCK: {
		"id": "dirt",
		"name": "Dirt Block",
		"node_name": "Terrain_Dirt_Block",
		"is_full_block": true,
		"height": 1.0,
		"shape_type": "box",
		"hotbar_key": 3
	},
	BlockType.GRASS_SLOPE: {
		"id": "slope",
		"name": "Grass Slope",
		"node_name": "Terrain_Grass_Slope",
		"is_full_block": false,
		"height": 1.0,
		"shape_type": "slope",
		"hotbar_key": 4
	},
	BlockType.HALF_SLAB: {
		"id": "slab",
		"name": "Half Slab",
		"node_name": "Terrain_Half_Slab",
		"is_full_block": false,
		"height": 0.5,
		"shape_type": "slab",
		"hotbar_key": 5
	},
	BlockType.BEDROCK_BLOCK: {
		"id": "bedrock",
		"name": "Bedrock Block",
		"node_name": "Terrain_Bedrock_Block",
		"is_full_block": true,
		"height": 1.0,
		"shape_type": "box",
		"hotbar_key": 6
	},
	BlockType.TREE_SMALL: {
		"id": "tree_small",
		"name": "Small Tree",
		"node_name": "Mod_Tree_Small",
		"is_full_block": false,
		"height": 1.2,
		"shape_type": "prop",
		"hotbar_key": 7
	},
	BlockType.TREE_MEDIUM: {
		"id": "tree_med",
		"name": "Medium Tree",
		"node_name": "Mod_Tree_Medium",
		"is_full_block": false,
		"height": 1.6,
		"shape_type": "prop",
		"hotbar_key": -1
	},
	BlockType.TREE_TALL: {
		"id": "tree_tall",
		"name": "Tall Tree",
		"node_name": "Mod_Tree_Tall",
		"is_full_block": false,
		"height": 2.0,
		"shape_type": "prop",
		"hotbar_key": -1
	},
	BlockType.BUSH_CLUSTER: {
		"id": "bush",
		"name": "Bush Cluster",
		"node_name": "Mod_Bush_Cluster",
		"is_full_block": false,
		"height": 0.4,
		"shape_type": "prop",
		"hotbar_key": 8
	},
	BlockType.PROP_CRATE_STACK: {
		"id": "crates",
		"name": "Crates Stack",
		"node_name": "Mod_Prop_Crate_Stack",
		"is_full_block": false,
		"height": 0.5,
		"shape_type": "prop",
		"hotbar_key": -1
	},
	BlockType.PROP_FENCE_STRAIGHT: {
		"id": "fence",
		"name": "Straight Fence",
		"node_name": "Mod_Prop_Fence_Straight",
		"is_full_block": false,
		"height": 0.4,
		"shape_type": "prop",
		"hotbar_key": -1
	},
	BlockType.BUILDING_COTTAGE: {
		"id": "cottage",
		"name": "Cottage",
		"node_name": "Mod_Building_Cottage",
		"is_full_block": false,
		"height": 1.1,
		"shape_type": "building",
		"hotbar_key": 9
	},
	BlockType.BUILDING_TOWER: {
		"id": "tower",
		"name": "Tower",
		"node_name": "Mod_Building_Tower",
		"is_full_block": false,
		"height": 1.6,
		"shape_type": "building",
		"hotbar_key": -1
	},
	BlockType.BUILDING_WINDMILL: {
		"id": "windmill",
		"name": "Windmill",
		"node_name": "Mod_Building_Windmill",
		"is_full_block": false,
		"height": 1.7,
		"shape_type": "building",
		"hotbar_key": -1
	},
	BlockType.DEBRIS_CHUNK: {
		"id": "debris",
		"name": "Debris Chunk",
		"node_name": "Terrain_Debris_Chunk",
		"is_full_block": false,
		"height": 0.25,
		"shape_type": "prop",
		"hotbar_key": -1
	},
	BlockType.CROP_FIELD: {
		"id": "crop",
		"name": "Crop Field",
		"node_name": "Mod_Crop_Field",
		"is_full_block": false,
		"height": 0.4,
		"shape_type": "prop",
		"hotbar_key": -1
	},
	BlockType.GRASS_TUFT: {
		"id": "tuft",
		"name": "Grass Tuft",
		"node_name": "Mod_Grass_Tuft",
		"is_full_block": false,
		"height": 0.3,
		"shape_type": "prop",
		"hotbar_key": -1
	},
	BlockType.PROP_FENCE_CORNER: {
		"id": "fence_corner",
		"name": "Corner Fence",
		"node_name": "Mod_Prop_Fence_Corner",
		"is_full_block": false,
		"height": 0.4,
		"shape_type": "prop",
		"hotbar_key": -1
	}
}

var _cached_meshes: Dictionary = {}
var _cached_shapes: Dictionary = {}
var _is_initialized: bool = false

func initialize() -> void:
	if _is_initialized:
		return
	_load_modules()
	_is_initialized = true

func _load_modules() -> void:
	var target_path := GLB_PATH
	if not ResourceLoader.exists(target_path):
		var alt_path := "res://assets/map_models/island1_modules.gltf"
		if ResourceLoader.exists(alt_path):
			target_path = alt_path
		else:
			push_error("ModuleRegistry: Cannot find GLB or GLTF at " + GLB_PATH)
			return
	
	var scene: PackedScene = load(target_path)
	if not scene:
		push_error("ModuleRegistry: Failed to load PackedScene from " + GLB_PATH)
		return
	
	var root: Node = scene.instantiate()
	_extract_meshes_recursive(root)
	root.queue_free()

func _extract_meshes_recursive(node: Node) -> void:
	var clean_name: String = node.name.strip_edges()
	for type in TYPE_CONFIG.keys():
		var target_name: String = TYPE_CONFIG[type]["node_name"]
		if clean_name.begins_with(target_name):
			var mi: MeshInstance3D = null
			if node is MeshInstance3D:
				mi = node
			else:
				for child in node.get_children():
					if child is MeshInstance3D:
						mi = child
						break
			if mi and mi.mesh:
				_cached_meshes[type] = mi.mesh
				_build_collision_shape(type, mi.mesh)
	
	for child in node.get_children():
		_extract_meshes_recursive(child)

func _build_collision_shape(type: BlockType, mesh: Mesh) -> void:
	var cfg: Dictionary = TYPE_CONFIG.get(type, {})
	var shape_type: String = cfg.get("shape_type", "box")
	
	match shape_type:
		"box":
			var box := BoxShape3D.new()
			box.size = Vector3(1.0, 1.0, 1.0)
			_cached_shapes[type] = {
				"shape": box,
				"offset": Vector3(0.0, 0.5, 0.0)
			}
		"slab":
			var box := BoxShape3D.new()
			box.size = Vector3(1.0, 0.5, 1.0)
			_cached_shapes[type] = {
				"shape": box,
				"offset": Vector3(0.0, 0.25, 0.0)
			}
		"slope":
			# Use convex shape generated directly from slope mesh for seamless ramp physics
			var convex := mesh.create_convex_shape(true, false)
			if convex:
				_cached_shapes[type] = {
					"shape": convex,
					"offset": Vector3.ZERO
				}
			else:
				var box := BoxShape3D.new()
				box.size = Vector3(1.0, 1.0, 1.0)
				_cached_shapes[type] = {
					"shape": box,
					"offset": Vector3(0.0, 0.5, 0.0)
				}
		"prop", "building":
			var aabb := mesh.get_aabb()
			var box := BoxShape3D.new()
			box.size = Vector3(max(aabb.size.x, 0.2), max(aabb.size.y, 0.2), max(aabb.size.z, 0.2))
			var center_y := aabb.position.y + aabb.size.y * 0.5
			_cached_shapes[type] = {
				"shape": box,
				"offset": Vector3(0.0, center_y, 0.0)
			}

func get_mesh(type: BlockType) -> Mesh:
	if not _is_initialized:
		initialize()
	return _cached_meshes.get(type, null)

func get_shape_info(type: BlockType) -> Dictionary:
	if not _is_initialized:
		initialize()
	return _cached_shapes.get(type, {})

func create_block_instance(type: BlockType, rotation_quadrants: int = 0) -> StaticBody3D:
	if not _is_initialized:
		initialize()
	
	var body := StaticBody3D.new()
	body.name = "Block_" + TYPE_CONFIG[type]["id"]
	body.set_meta("block_type", type)
	body.set_meta("rotation_quadrants", rotation_quadrants)
	
	# Mesh
	var mesh: Mesh = get_mesh(type)
	if mesh:
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = mesh
		body.add_child(mi)
	
	# Collision
	var shape_info: Dictionary = get_shape_info(type)
	if not shape_info.is_empty():
		var col := CollisionShape3D.new()
		col.name = "Collision"
		col.shape = shape_info["shape"]
		col.position = shape_info["offset"]
		body.add_child(col)
	
	# Apply Y-axis rotation in 90-degree steps
	var angle := float(rotation_quadrants % 4) * (PI * 0.5)
	body.rotation.y = angle
	
	return body
