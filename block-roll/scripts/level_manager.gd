class_name LevelManager
extends RefCounted

## LevelManager
## Handles loading, saving, and procedural generation of environments,
## landscapes, villages, buildings, trees, and puzzle levels.

const LEVELS_DIR: String = "res://levels/"

static func get_available_level_scenes() -> Array[String]:
	var scenes: Array[String] = []
	var dir := DirAccess.open(LEVELS_DIR)
	if dir:
		dir.list_dir_begin()
		var file_name: String = dir.get_next()
		while file_name != "":
			if not dir.current_is_dir() and file_name.ends_with(".tscn"):
				scenes.append(file_name)
			file_name = dir.get_next()
		dir.list_dir_end()
	scenes.sort()
	return scenes

static func get_available_levels() -> Array[String]:
	var levels: Array[String] = []
	var dir := DirAccess.open(LEVELS_DIR)
	if dir:
		dir.list_dir_begin()
		var file_name: String = dir.get_next()
		while file_name != "":
			if not dir.current_is_dir() and file_name.ends_with(".json"):
				levels.append(file_name)
			file_name = dir.get_next()
		dir.list_dir_end()
	levels.sort()
	return levels

static func save_level(file_name: String, data: Dictionary) -> bool:
	if not file_name.ends_with(".json"):
		file_name += ".json"
	var path: String = LEVELS_DIR + file_name
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		path = "user://" + file_name
		file = FileAccess.open(path, FileAccess.WRITE)
		if not file:
			push_error("LevelManager: Could not open file for writing: " + path)
			return false
	
	var json_str := JSON.stringify(data, "\t")
	file.store_string(json_str)
	file.close()
	return true

static func load_level(file_name: String) -> Dictionary:
	var path: String = file_name
	if not path.begins_with("res://") and not path.begins_with("user://"):
		path = LEVELS_DIR + file_name
	if not path.ends_with(".json"):
		path += ".json"
	
	if not FileAccess.file_exists(path):
		var user_path: String = "user://" + file_name
		if FileAccess.file_exists(user_path):
			path = user_path
		else:
			push_error("LevelManager: File does not exist: " + path)
			return {}
	
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return {}
	
	var content := file.get_as_text()
	file.close()
	
	var parsed = JSON.parse_string(content)
	if parsed is Dictionary:
		return parsed
	return {}

# ==============================================================================
# ENVIRONMENT & LEVEL GENERATION ENGINES
# ==============================================================================

## Generates a complete voxel island with stepped cliffs, village buildings,
## and tree foliage matching the diorama aesthetic.
static func generate_voxel_island_environment() -> Dictionary:
	var blocks: Array[Dictionary] = []
	
	# 1. Base Layer (Bedrock & submerged stone foundation: Y = 0)
	for x in range(-2, 5):
		for z in range(-3, 4):
			# Leave natural jagged coastline
			if (abs(x) == 2 and abs(z) == 3) or (x == 4 and z == -3):
				blocks.append({"x": x, "y": 0, "z": z, "type": ModuleRegistry.BlockType.BEDROCK_BLOCK, "rot": 0})
			else:
				blocks.append({"x": x, "y": 0, "z": z, "type": ModuleRegistry.BlockType.STONE_BLOCK, "rot": 0})

	# 2. Lower Terrace Plateau (Y = 1)
	for x in range(-2, 4):
		for z in range(-2, 3):
			blocks.append({"x": x, "y": 1, "z": z, "type": ModuleRegistry.BlockType.GRASS_BLOCK, "rot": 0})

	# 3. Mid Terrace Plateau (Y = 2 & 3)
	for x in range(-1, 3):
		for z in range(-2, 1):
			blocks.append({"x": x, "y": 2, "z": z, "type": ModuleRegistry.BlockType.STONE_BLOCK, "rot": 0})
			blocks.append({"x": x, "y": 3, "z": z, "type": ModuleRegistry.BlockType.GRASS_BLOCK, "rot": 0})

	# 4. Summit Mountain Peak (Y = 4 & 5)
	for x in range(0, 2):
		for z in range(-2, 0):
			blocks.append({"x": x, "y": 4, "z": z, "type": ModuleRegistry.BlockType.STONE_BLOCK, "rot": 0})
			blocks.append({"x": x, "y": 5, "z": z, "type": ModuleRegistry.BlockType.GRASS_BLOCK, "rot": 0})

	# 5. Descending Ball Run Path (Slopes connecting summit to lower terrace)
	# Summit slope from (1, 5, -1) down to (1, 4, 0)
	blocks.append({"x": 1, "y": 5, "z": 0, "type": ModuleRegistry.BlockType.GRASS_SLOPE, "rot": 2}) # South
	blocks.append({"x": 1, "y": 4, "z": 1, "type": ModuleRegistry.BlockType.GRASS_BLOCK, "rot": 0})
	
	# Mid slope down to (1, 2, 2)
	blocks.append({"x": 1, "y": 3, "z": 1, "type": ModuleRegistry.BlockType.GRASS_SLOPE, "rot": 2})
	blocks.append({"x": 1, "y": 2, "z": 2, "type": ModuleRegistry.BlockType.HALF_SLAB, "rot": 0})
	
	# Lower slope into front grid
	blocks.append({"x": 1, "y": 1, "z": 3, "type": ModuleRegistry.BlockType.GRASS_SLOPE, "rot": 2})
	blocks.append({"x": 1, "y": 0, "z": 4, "type": ModuleRegistry.BlockType.GRASS_BLOCK, "rot": 0})

	# 6. Structures & Buildings
	blocks.append({"x": -1, "y": 4, "z": -1, "type": ModuleRegistry.BlockType.BUILDING_COTTAGE, "rot": 0})
	blocks.append({"x": -2, "y": 2, "z": 1, "type": ModuleRegistry.BlockType.BUILDING_WINDMILL, "rot": 1})
	blocks.append({"x": 0, "y": 6, "z": -2, "type": ModuleRegistry.BlockType.BUILDING_TOWER, "rot": 0})

	# 7. Environment Trees & Foliage
	blocks.append({"x": -2, "y": 2, "z": -1, "type": ModuleRegistry.BlockType.TREE_TALL, "rot": 0})
	blocks.append({"x": 2, "y": 4, "z": -1, "type": ModuleRegistry.BlockType.TREE_MEDIUM, "rot": 0})
	blocks.append({"x": 2, "y": 4, "z": 0, "type": ModuleRegistry.BlockType.TREE_SMALL, "rot": 0})
	blocks.append({"x": -1, "y": 2, "z": 2, "type": ModuleRegistry.BlockType.TREE_MEDIUM, "rot": 0})
	blocks.append({"x": 3, "y": 2, "z": 1, "type": ModuleRegistry.BlockType.TREE_SMALL, "rot": 0})

	# Bushes, Tufts, and Fences
	blocks.append({"x": 0, "y": 4, "z": 0, "type": ModuleRegistry.BlockType.BUSH_CLUSTER, "rot": 0})
	blocks.append({"x": -1, "y": 4, "z": 0, "type": ModuleRegistry.BlockType.PROP_FENCE_STRAIGHT, "rot": 0})
	blocks.append({"x": 2, "y": 2, "z": 2, "type": ModuleRegistry.BlockType.GRASS_TUFT, "rot": 0})
	blocks.append({"x": 3, "y": 1, "z": -2, "type": ModuleRegistry.BlockType.PROP_CRATE_STACK, "rot": 0})
	blocks.append({"x": -2, "y": 2, "z": 2, "type": ModuleRegistry.BlockType.CROP_FIELD, "rot": 0})

	return {
		"name": "Voxel Island Diorama",
		"description": "Full island landscape with stepped cliffs, cottages, windmill, and tree groves.",
		"spawn_pos": [1.0, 6.2, -1.0],
		"initial_push": [0.0, 0.0, 1.3],
		"goal_pos": [1.0, 0.0, 5.0],
		"blocks": blocks
	}

## Generates a mountain village setting with houses, fences, and winding road
static func generate_mountain_village() -> Dictionary:
	var blocks: Array[Dictionary] = []
	
	# Foundation
	for x in range(-3, 4):
		for z in range(-3, 4):
			blocks.append({"x": x, "y": 0, "z": z, "type": ModuleRegistry.BlockType.STONE_BLOCK, "rot": 0})
			blocks.append({"x": x, "y": 1, "z": z, "type": ModuleRegistry.BlockType.GRASS_BLOCK, "rot": 0})

	# Elevated residential terrace
	for x in range(-3, 1):
		for z in range(-3, 1):
			blocks.append({"x": x, "y": 2, "z": z, "type": ModuleRegistry.BlockType.STONE_BLOCK, "rot": 0})
			blocks.append({"x": x, "y": 3, "z": z, "type": ModuleRegistry.BlockType.GRASS_BLOCK, "rot": 0})

	# Cottages & Windmill
	blocks.append({"x": -2, "y": 4, "z": -2, "type": ModuleRegistry.BlockType.BUILDING_COTTAGE, "rot": 0})
	blocks.append({"x": 0, "y": 4, "z": -2, "type": ModuleRegistry.BlockType.BUILDING_TOWER, "rot": 0})
	blocks.append({"x": 2, "y": 2, "z": -2, "type": ModuleRegistry.BlockType.BUILDING_WINDMILL, "rot": 1})

	# Fences around village
	blocks.append({"x": -1, "y": 4, "z": 0, "type": ModuleRegistry.BlockType.PROP_FENCE_STRAIGHT, "rot": 0})
	blocks.append({"x": -2, "y": 4, "z": 0, "type": ModuleRegistry.BlockType.PROP_FENCE_STRAIGHT, "rot": 0})
	blocks.append({"x": 1, "y": 2, "z": 0, "type": ModuleRegistry.BlockType.CROP_FIELD, "rot": 0})

	# Trees & Bushes
	blocks.append({"x": -3, "y": 4, "z": -1, "type": ModuleRegistry.BlockType.TREE_TALL, "rot": 0})
	blocks.append({"x": 2, "y": 2, "z": 0, "type": ModuleRegistry.BlockType.TREE_MEDIUM, "rot": 0})
	blocks.append({"x": -3, "y": 2, "z": 2, "type": ModuleRegistry.BlockType.TREE_SMALL, "rot": 0})
	blocks.append({"x": 3, "y": 2, "z": 2, "type": ModuleRegistry.BlockType.BUSH_CLUSTER, "rot": 0})
	blocks.append({"x": 2, "y": 2, "z": 2, "type": ModuleRegistry.BlockType.PROP_CRATE_STACK, "rot": 0})

	# Path slopes
	blocks.append({"x": 0, "y": 3, "z": 0, "type": ModuleRegistry.BlockType.GRASS_SLOPE, "rot": 2})
	blocks.append({"x": 0, "y": 2, "z": 1, "type": ModuleRegistry.BlockType.HALF_SLAB, "rot": 0})
	blocks.append({"x": 0, "y": 1, "z": 2, "type": ModuleRegistry.BlockType.GRASS_SLOPE, "rot": 2})

	return {
		"name": "Mountain Village",
		"description": "Scenic hillside village with cottages, crop fields, and tree groves.",
		"spawn_pos": [0.0, 4.5, -2.0],
		"initial_push": [0.0, 0.0, 1.2],
		"goal_pos": [0.0, 1.0, 3.0],
		"blocks": blocks
	}

## Scatter environment trees across suitable grass blocks in existing layout
static func scatter_trees(existing_blocks: Array[Dictionary], count: int = 4) -> Array[Dictionary]:
	var result: Array[Dictionary] = existing_blocks.duplicate()
	var occupied: Dictionary = {}
	for b in existing_blocks:
		occupied[Vector3i(b["x"], b["y"], b["z"])] = true

	# Find valid grass tops
	var valid_spots: Array[Vector3i] = []
	for b in existing_blocks:
		if b["type"] == ModuleRegistry.BlockType.GRASS_BLOCK:
			var spot := Vector3i(b["x"], b["y"] + 1, b["z"])
			if not occupied.has(spot):
				valid_spots.append(spot)

	valid_spots.shuffle()
	var to_place: int = min(count, valid_spots.size())
	var tree_types = [
		ModuleRegistry.BlockType.TREE_SMALL,
		ModuleRegistry.BlockType.TREE_MEDIUM,
		ModuleRegistry.BlockType.TREE_TALL
	]

	for i in range(to_place):
		var spot: Vector3i = valid_spots[i]
		var tree_t: ModuleRegistry.BlockType = tree_types[randi() % tree_types.size()]
		result.append({"x": spot.x, "y": spot.y, "z": spot.z, "type": tree_t, "rot": 0})
		occupied[spot] = true

	return result

## Scatter bushes, grass tufts, and crops across available ground
static func scatter_foliage(existing_blocks: Array[Dictionary], count: int = 5) -> Array[Dictionary]:
	var result: Array[Dictionary] = existing_blocks.duplicate()
	var occupied: Dictionary = {}
	for b in existing_blocks:
		occupied[Vector3i(b["x"], b["y"], b["z"])] = true

	var valid_spots: Array[Vector3i] = []
	for b in existing_blocks:
		if b["type"] == ModuleRegistry.BlockType.GRASS_BLOCK or b["type"] == ModuleRegistry.BlockType.STONE_BLOCK:
			var spot := Vector3i(b["x"], b["y"] + 1, b["z"])
			if not occupied.has(spot):
				valid_spots.append(spot)

	valid_spots.shuffle()
	var to_place: int = min(count, valid_spots.size())
	var foliage_types = [
		ModuleRegistry.BlockType.BUSH_CLUSTER,
		ModuleRegistry.BlockType.GRASS_TUFT,
		ModuleRegistry.BlockType.PROP_FENCE_STRAIGHT,
		ModuleRegistry.BlockType.CROP_FIELD,
		ModuleRegistry.BlockType.DEBRIS_CHUNK
	]

	for i in range(to_place):
		var spot: Vector3i = valid_spots[i]
		var fol_t: ModuleRegistry.BlockType = foliage_types[randi() % foliage_types.size()]
		result.append({"x": spot.x, "y": spot.y, "z": spot.z, "type": fol_t, "rot": randi() % 4})
		occupied[spot] = true

	return result

## Removes props and foliage while keeping terrain blocks
static func filter_terrain_only(existing_blocks: Array[Dictionary]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for b in existing_blocks:
		var t: int = b.get("type", 0)
		if t <= ModuleRegistry.BlockType.DEBRIS_CHUNK:
			result.append(b)
	return result

# ==============================================================================
# SAMPLE PUZZLE PRESETS
# ==============================================================================

static func generate_tutorial_ramp() -> Dictionary:
	var blocks: Array[Dictionary] = []
	blocks.append({"x": 1, "y": 4, "z": -2, "type": 0, "rot": 0})
	blocks.append({"x": 2, "y": 4, "z": -2, "type": 0, "rot": 0})
	blocks.append({"x": 1, "y": 3, "z": -1, "type": 3, "rot": 2})
	blocks.append({"x": 1, "y": 2, "z": 0, "type": 0, "rot": 0})
	blocks.append({"x": 1, "y": 1, "z": 1, "type": 3, "rot": 2})
	blocks.append({"x": 1, "y": 0, "z": 2, "type": 0, "rot": 0})
	blocks.append({"x": 1, "y": 0, "z": 3, "type": 0, "rot": 0})
	blocks.append({"x": 2, "y": 1, "z": 2, "type": 7, "rot": 0}) # Tree
	blocks.append({"x": 0, "y": 1, "z": 2, "type": 10, "rot": 0}) # Bush
	
	return {
		"name": "Level 1: The First Roll",
		"description": "Place slopes to guide the rolling ball into the golden goal.",
		"spawn_pos": [1.0, 5.0, -2.0],
		"initial_push": [0.0, 0.0, 1.2],
		"goal_pos": [1.0, 0.0, 4.0],
		"blocks": blocks
	}

static func generate_gap_jump() -> Dictionary:
	var blocks: Array[Dictionary] = []
	for y in range(4):
		blocks.append({"x": 0, "y": y, "z": -2, "type": 1, "rot": 0})
		blocks.append({"x": 0, "y": y, "z": -1, "type": 1, "rot": 0})
	blocks.append({"x": 0, "y": 4, "z": -2, "type": 0, "rot": 0})
	blocks.append({"x": 0, "y": 4, "z": -1, "type": 3, "rot": 2})
	
	blocks.append({"x": 0, "y": 0, "z": 3, "type": 0, "rot": 0})
	blocks.append({"x": 0, "y": 0, "z": 4, "type": 0, "rot": 0})
	blocks.append({"x": -1, "y": 0, "z": 4, "type": 0, "rot": 0})
	blocks.append({"x": 1, "y": 0, "z": 4, "type": 0, "rot": 0})
	blocks.append({"x": -1, "y": 1, "z": 4, "type": 7, "rot": 0})
	
	return {
		"name": "Level 2: Leap of Faith",
		"description": "Bridge the gap across the water so the ball does not splash.",
		"spawn_pos": [0.0, 5.2, -2.0],
		"initial_push": [0.0, 0.0, 2.2],
		"goal_pos": [0.0, 0.0, 4.0],
		"blocks": blocks
	}

static func generate_zigzag_descent() -> Dictionary:
	var blocks: Array[Dictionary] = []
	blocks.append({"x": 2, "y": 4, "z": -2, "type": 0, "rot": 0})
	blocks.append({"x": 1, "y": 3, "z": -2, "type": 3, "rot": 1})
	blocks.append({"x": 0, "y": 2, "z": -2, "type": 0, "rot": 0})
	blocks.append({"x": -1, "y": 3, "z": -2, "type": 1, "rot": 0})
	blocks.append({"x": 0, "y": 2, "z": -1, "type": 3, "rot": 2})
	blocks.append({"x": 0, "y": 1, "z": 0, "type": 0, "rot": 0})
	blocks.append({"x": 1, "y": 0, "z": 0, "type": 3, "rot": 3})
	blocks.append({"x": 2, "y": 0, "z": 0, "type": 0, "rot": 0})
	blocks.append({"x": 2, "y": 0, "z": 1, "type": 0, "rot": 0})
	blocks.append({"x": 2, "y": 1, "z": -1, "type": 8, "rot": 0})
	
	return {
		"name": "Level 3: Zig-Zag Canyon",
		"description": "Build corners and guide the ball through winding turns.",
		"spawn_pos": [2.0, 5.0, -2.0],
		"initial_push": [-1.0, 0.0, 0.0],
		"goal_pos": [2.0, 0.0, 2.0],
		"blocks": blocks
	}
