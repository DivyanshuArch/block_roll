@tool
class_name EditorLevelBuilder
extends Node3D

## EditorLevelBuilder
## An in-editor level creation and procedural generation suite.
## Provides Inspector controls, customizable seeds, terrain sizing,
## natural slope descending runs, building/tree/foliage scatterers,
## and saving/loading directly to/from JSON level files in res://levels/.
## Zero emojis used anywhere.

enum IslandTheme {
	DIORAMA_PEAK,
	HILLSIDE_VILLAGE,
	STEPPED_CANYON,
	CUSTOM_FLAT
}

@export_group("JSON Level File Settings")
@export var level_file_name: String = "level_custom.json"
@export var level_display_name: String = "Custom Level"
@export_multiline var level_description: String = "Guide the ball down to the goal."

@export_group("Level Generation Controls")
@export var theme: IslandTheme = IslandTheme.DIORAMA_PEAK
@export var island_seed: int = 1337:
	set(v):
		island_seed = v

@export var randomize_seed_on_build: bool = true

@export_group("Island Dimensions")
@export_range(4, 16, 1) var island_width_x: int = 7
@export_range(4, 16, 1) var island_depth_z: int = 7
@export_range(2, 8, 1) var max_height_layers: int = 5
@export_range(0.0, 1.0, 0.05) var coast_roughness: float = 0.35

@export_group("Ball Run Features")
@export var auto_carve_ramp_path: bool = true
@export var auto_position_spawner_and_goal: bool = true

@export_group("Foliage and Environment")
@export var generate_trees: bool = true
@export_range(0, 20, 1) var tree_count: int = 6
@export var generate_foliage: bool = true
@export_range(0, 25, 1) var foliage_count: int = 8
@export var generate_buildings: bool = true
@export_range(0, 6, 1) var building_count: int = 2

@export_group("Inspector Action Buttons")
@export var btn_save_to_json: bool = false:
	set(v):
		if v:
			save_current_to_json()

@export var btn_load_from_json: bool = false:
	set(v):
		if v:
			load_from_json_file()

@export var btn_generate_island: bool = false:
	set(v):
		if v:
			generate_level()

@export var btn_randomize_and_generate: bool = false:
	set(v):
		if v:
			randomize_and_generate()

@export var btn_scatter_trees: bool = false:
	set(v):
		if v:
			scatter_trees_only()

@export var btn_scatter_foliage: bool = false:
	set(v):
		if v:
			scatter_foliage_only()

@export var btn_clear_decorations_only: bool = false:
	set(v):
		if v:
			clear_decorations()

@export var btn_clear_all_blocks: bool = false:
	set(v):
		if v:
			clear_all_blocks()

var _registry: ModuleRegistry = ModuleRegistry.new()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	if Engine.is_editor_hint():
		_registry.initialize()

func randomize_and_generate() -> void:
	var sys_rng := RandomNumberGenerator.new()
	sys_rng.randomize()
	island_seed = sys_rng.randi_range(1, 999999)
	generate_level()

func clear_all_blocks() -> void:
	var target_parent: Node3D = _get_target_blocks_parent()
	var to_remove: Array[Node] = []
	for child in target_parent.get_children():
		if child.name != "GhostPreview" and child != self:
			to_remove.append(child)
	for child in to_remove:
		target_parent.remove_child(child)
		child.queue_free()

func clear_decorations() -> void:
	var target_parent: Node3D = _get_target_blocks_parent()
	var to_remove: Array[Node] = []
	for child in target_parent.get_children():
		var n: String = child.name.to_lower()
		if "tree" in n or "bush" in n or "tuft" in n or "crop" in n or "crate" in n or "fence" in n or "cottage" in n or "tower" in n or "windmill" in n:
			to_remove.append(child)
	for child in to_remove:
		target_parent.remove_child(child)
		child.queue_free()

func save_current_to_json() -> void:
	var target_parent: Node3D = _get_target_blocks_parent()
	var blocks_data: Array[Dictionary] = []

	for child in target_parent.get_children():
		if child == self or child.name == "GhostPreview" or not (child is Node3D):
			continue
		
		var node3d: Node3D = child as Node3D
		var cell := Vector3i(
			int(round(node3d.position.x)),
			int(round(node3d.position.y)),
			int(round(node3d.position.z))
		)
		
		var block_type: int = int(node3d.get_meta("block_type", _deduce_block_type_from_name(child.name)))
		var rot_quadrants: int = int(node3d.get_meta("rotation_quadrants", _deduce_rotation_from_node(node3d)))

		blocks_data.append({
			"x": cell.x,
			"y": cell.y,
			"z": cell.z,
			"type": block_type,
			"rot": rot_quadrants
		})

	var spawner_pos := Vector3(1.0, 5.0, -2.0)
	var spawner_push := Vector3(0.0, 0.0, 1.2)
	var spawner: Node = get_node_or_null("../BallSpawner")
	if not spawner:
		spawner = get_node_or_null("../../BallSpawner")
	if spawner:
		if "spawn_offset" in spawner:
			spawner_pos = spawner.spawn_offset
		else:
			spawner_pos = spawner.position
		if "initial_push" in spawner:
			spawner_push = spawner.initial_push

	var goal_pos := Vector3(1.0, 0.0, 4.0)
	var goal: Node = get_node_or_null("../LevelGoal")
	if not goal:
		goal = get_node_or_null("../../LevelGoal")
	if goal:
		goal_pos = goal.position

	var level_data := {
		"name": level_display_name,
		"description": level_description,
		"spawn_pos": [spawner_pos.x, spawner_pos.y, spawner_pos.z],
		"initial_push": [spawner_push.x, spawner_push.y, spawner_push.z],
		"goal_pos": [goal_pos.x, goal_pos.y, goal_pos.z],
		"blocks": blocks_data
	}

	var save_name: String = level_file_name.strip_edges()
	if save_name == "":
		save_name = "level_custom.json"
	if not save_name.ends_with(".json"):
		save_name += ".json"

	var success: bool = LevelManager.save_level(save_name, level_data)
	if success:
		print("EditorLevelBuilder: Successfully saved level to " + save_name + " with " + str(blocks_data.size()) + " blocks.")
	else:
		push_error("EditorLevelBuilder: Failed to save level to " + save_name)

func load_from_json_file() -> void:
	var load_name: String = level_file_name.strip_edges()
	if load_name == "":
		load_name = "level_01.json"
	if not load_name.ends_with(".json"):
		load_name += ".json"

	var data: Dictionary = LevelManager.load_level(load_name)
	if data.is_empty():
		push_error("EditorLevelBuilder: Could not load or find level file: " + load_name)
		return

	_registry.initialize()
	clear_all_blocks()

	if data.has("name"):
		level_display_name = data["name"]
	if data.has("description"):
		level_description = data["description"]

	if data.has("spawn_pos"):
		var sp_arr = data["spawn_pos"]
		var sp_pos := Vector3(float(sp_arr[0]), float(sp_arr[1]), float(sp_arr[2]))
		var spawner: Node = get_node_or_null("../BallSpawner")
		if not spawner:
			spawner = get_node_or_null("../../BallSpawner")
		if spawner:
			if spawner.has_method("set_spawn_position"):
				spawner.set_spawn_position(sp_pos)
			else:
				spawner.position = sp_pos

	if data.has("initial_push"):
		var ip_arr = data["initial_push"]
		var ip := Vector3(float(ip_arr[0]), float(ip_arr[1]), float(ip_arr[2]))
		var spawner: Node = get_node_or_null("../BallSpawner")
		if not spawner:
			spawner = get_node_or_null("../../BallSpawner")
		if spawner and "initial_push" in spawner:
			spawner.initial_push = ip

	if data.has("goal_pos"):
		var gp_arr = data["goal_pos"]
		var gp := Vector3(float(gp_arr[0]), float(gp_arr[1]), float(gp_arr[2]))
		var goal: Node = get_node_or_null("../LevelGoal")
		if not goal:
			goal = get_node_or_null("../../LevelGoal")
		if goal:
			goal.position = gp

	var scene_root: Node = _get_edited_root()
	var target_parent: Node3D = _get_target_blocks_parent()

	var blocks_arr = data.get("blocks", [])
	for b in blocks_arr:
		var d: Dictionary = b as Dictionary
		var cell := Vector3i(int(d.get("x", 0)), int(d.get("y", 0)), int(d.get("z", 0)))
		var b_type: ModuleRegistry.BlockType = int(d.get("type", 0)) as ModuleRegistry.BlockType
		var rot: int = int(d.get("rot", 0))
		var block_node: StaticBody3D = _registry.create_block_instance(b_type, rot)
		block_node.position = Vector3(float(cell.x), float(cell.y), float(cell.z))
		target_parent.add_child(block_node)
		_set_owner_recursive(block_node, scene_root)

	print("EditorLevelBuilder: Successfully loaded " + str(blocks_arr.size()) + " blocks from " + load_name)

func _deduce_block_type_from_name(n: String) -> ModuleRegistry.BlockType:
	var lower: String = n.to_lower()
	if "grass_slope" in lower or "slope" in lower:
		return ModuleRegistry.BlockType.GRASS_SLOPE
	if "slab" in lower:
		return ModuleRegistry.BlockType.HALF_SLAB
	if "bedrock" in lower:
		return ModuleRegistry.BlockType.BEDROCK_BLOCK
	if "stone" in lower:
		return ModuleRegistry.BlockType.STONE_BLOCK
	if "dirt" in lower:
		return ModuleRegistry.BlockType.DIRT_BLOCK
	if "cottage" in lower:
		return ModuleRegistry.BlockType.BUILDING_COTTAGE
	if "tower" in lower:
		return ModuleRegistry.BlockType.BUILDING_TOWER
	if "windmill" in lower:
		return ModuleRegistry.BlockType.BUILDING_WINDMILL
	if "tree_tall" in lower:
		return ModuleRegistry.BlockType.TREE_TALL
	if "tree_medium" in lower:
		return ModuleRegistry.BlockType.TREE_MEDIUM
	if "tree" in lower:
		return ModuleRegistry.BlockType.TREE_SMALL
	if "bush" in lower:
		return ModuleRegistry.BlockType.BUSH_CLUSTER
	if "crop" in lower:
		return ModuleRegistry.BlockType.CROP_FIELD
	if "tuft" in lower:
		return ModuleRegistry.BlockType.GRASS_TUFT
	if "crate" in lower:
		return ModuleRegistry.BlockType.PROP_CRATE_STACK
	if "fence" in lower:
		return ModuleRegistry.BlockType.PROP_FENCE_STRAIGHT
	return ModuleRegistry.BlockType.GRASS_BLOCK

func _deduce_rotation_from_node(node3d: Node3D) -> int:
	var rot_y: float = node3d.rotation.y
	var step: float = PI * 0.5
	var quadrants: int = int(round(rot_y / step)) % 4
	if quadrants < 0:
		quadrants += 4
	return quadrants

func generate_level() -> void:
	_registry.initialize()
	if randomize_seed_on_build:
		var sys_rng := RandomNumberGenerator.new()
		sys_rng.randomize()
		island_seed = sys_rng.randi_range(1, 999999)

	_rng.seed = island_seed
	clear_all_blocks()

	var placed_cells: Dictionary = {}
	var half_w: int = island_width_x / 2
	var half_d: int = island_depth_z / 2

	# 1. Base submerged layer Y = 0
	for x in range(-half_w, half_w + 1):
		for z in range(-half_d, half_d + 1):
			var dist_norm: float = Vector2(float(x) / float(half_w), float(z) / float(half_d)).length()
			if dist_norm > 1.3:
				continue
			var noise_val: float = _rng.randf()
			if dist_norm > 0.85 and noise_val < coast_roughness:
				continue
			
			var base_type: ModuleRegistry.BlockType = ModuleRegistry.BlockType.STONE_BLOCK
			if dist_norm > 0.8:
				base_type = ModuleRegistry.BlockType.BEDROCK_BLOCK
			placed_cells[Vector3i(x, 0, z)] = {"type": base_type, "rot": 0}

	# 2. Elevated Terraces
	var max_y: int = max_height_layers
	for y in range(1, max_y + 1):
		var layer_shrink_w: int = int(float(half_w) * (float(y) / float(max_y + 1)))
		var layer_shrink_d: int = int(float(half_d) * (float(y) / float(max_y + 1)))
		var min_x: int = -half_w + layer_shrink_w
		var max_x: int = half_w - layer_shrink_w
		var min_z: int = -half_d + layer_shrink_d
		var max_z: int = half_d - layer_shrink_d

		var z_offset: int = -int(float(y) * 0.4)
		min_z += z_offset
		max_z += z_offset

		for x in range(min_x, max_x + 1):
			for z in range(min_z, max_z + 1):
				var cell_under := Vector3i(x, y - 1, z)
				if not placed_cells.has(cell_under):
					continue
				
				var is_top_layer: bool = (y == max_y)
				var block_type: ModuleRegistry.BlockType = ModuleRegistry.BlockType.GRASS_BLOCK
				if not is_top_layer and _rng.randf() < 0.4:
					block_type = ModuleRegistry.BlockType.STONE_BLOCK
				
				placed_cells[Vector3i(x, y, z)] = {"type": block_type, "rot": 0}

	# 3. Descending Ramp / Slope Run
	var summit_pos: Vector3 = Vector3(0.0, float(max_y) + 0.8, -float(half_d) * 0.5)
	var goal_pos: Vector3 = Vector3(0.0, 1.0, float(half_d))

	if auto_carve_ramp_path:
		var run_x: int = 0
		var current_y: int = max_y
		var current_z: int = -half_d / 2
		summit_pos = Vector3(float(run_x), float(current_y) + 1.2, float(current_z) - 1.0)
		
		placed_cells[Vector3i(run_x, current_y, current_z - 1)] = {"type": ModuleRegistry.BlockType.GRASS_BLOCK, "rot": 0}
		placed_cells[Vector3i(run_x - 1, current_y, current_z - 1)] = {"type": ModuleRegistry.BlockType.STONE_BLOCK, "rot": 0}

		while current_y > 0 and current_z < half_d:
			placed_cells[Vector3i(run_x, current_y, current_z)] = {"type": ModuleRegistry.BlockType.GRASS_SLOPE, "rot": 2}
			current_y -= 1
			current_z += 1
			placed_cells[Vector3i(run_x, current_y, current_z)] = {"type": ModuleRegistry.BlockType.GRASS_BLOCK, "rot": 0}
			current_z += 1

		while current_z <= half_d + 1:
			placed_cells[Vector3i(run_x, 0, current_z)] = {"type": ModuleRegistry.BlockType.GRASS_BLOCK, "rot": 0}
			current_z += 1
		
		goal_pos = Vector3(float(run_x), 1.0, float(current_z - 1))

	# 4. Buildings
	if generate_buildings:
		var building_types = [
			ModuleRegistry.BlockType.BUILDING_COTTAGE,
			ModuleRegistry.BlockType.BUILDING_TOWER,
			ModuleRegistry.BlockType.BUILDING_WINDMILL
		]
		var candidate_spots: Array[Vector3i] = []
		for cell in placed_cells.keys():
			var above := Vector3i(cell.x, cell.y + 1, cell.z)
			if not placed_cells.has(above) and cell.y >= 2 and cell.x != 0:
				candidate_spots.append(above)
		
		_shuffle_array(candidate_spots)
		var b_placed: int = 0
		for spot in candidate_spots:
			if b_placed >= building_count:
				break
			var b_type: ModuleRegistry.BlockType = building_types[_rng.randi_range(0, building_types.size() - 1)]
			placed_cells[spot] = {"type": b_type, "rot": _rng.randi_range(0, 3)}
			b_placed += 1

	# 5. Trees
	if generate_trees:
		var tree_types = [
			ModuleRegistry.BlockType.TREE_SMALL,
			ModuleRegistry.BlockType.TREE_MEDIUM,
			ModuleRegistry.BlockType.TREE_TALL
		]
		var valid_tree_spots: Array[Vector3i] = []
		for cell in placed_cells.keys():
			var above := Vector3i(cell.x, cell.y + 1, cell.z)
			var base_info: Dictionary = placed_cells[cell]
			if not placed_cells.has(above) and base_info["type"] == ModuleRegistry.BlockType.GRASS_BLOCK:
				if cell.x != 0:
					valid_tree_spots.append(above)
		
		_shuffle_array(valid_tree_spots)
		var t_placed: int = 0
		for spot in valid_tree_spots:
			if t_placed >= tree_count:
				break
			var t_type: ModuleRegistry.BlockType = tree_types[_rng.randi_range(0, tree_types.size() - 1)]
			placed_cells[spot] = {"type": t_type, "rot": _rng.randi_range(0, 3)}
			t_placed += 1

	# 6. Foliage & Props
	if generate_foliage:
		var fol_types = [
			ModuleRegistry.BlockType.BUSH_CLUSTER,
			ModuleRegistry.BlockType.GRASS_TUFT,
			ModuleRegistry.BlockType.CROP_FIELD,
			ModuleRegistry.BlockType.PROP_CRATE_STACK,
			ModuleRegistry.BlockType.PROP_FENCE_STRAIGHT
		]
		var valid_fol_spots: Array[Vector3i] = []
		for cell in placed_cells.keys():
			var above := Vector3i(cell.x, cell.y + 1, cell.z)
			if not placed_cells.has(above):
				if cell.x != 0 or cell.y == 0:
					valid_fol_spots.append(above)
		
		_shuffle_array(valid_fol_spots)
		var f_placed: int = 0
		for spot in valid_fol_spots:
			if f_placed >= foliage_count:
				break
			var f_type: ModuleRegistry.BlockType = fol_types[_rng.randi_range(0, fol_types.size() - 1)]
			placed_cells[spot] = {"type": f_type, "rot": _rng.randi_range(0, 3)}
			f_placed += 1

	var scene_root: Node = _get_edited_root()
	var target_parent: Node3D = _get_target_blocks_parent()

	for cell in placed_cells.keys():
		var info: Dictionary = placed_cells[cell]
		var b_type: ModuleRegistry.BlockType = info["type"]
		var rot: int = info["rot"]
		var block_node: StaticBody3D = _registry.create_block_instance(b_type, rot)
		block_node.position = Vector3(float(cell.x), float(cell.y), float(cell.z))
		target_parent.add_child(block_node)
		_set_owner_recursive(block_node, scene_root)

	if auto_position_spawner_and_goal:
		var spawner: Node = get_node_or_null("../BallSpawner")
		if not spawner:
			spawner = get_node_or_null("../../BallSpawner")
		if spawner and spawner.has_method("set_spawn_position"):
			spawner.set_spawn_position(summit_pos)
			spawner.initial_push = Vector3(0.0, 0.0, 1.2)
		elif spawner:
			spawner.position = summit_pos
		
		var goal: Node = get_node_or_null("../LevelGoal")
		if not goal:
			goal = get_node_or_null("../../LevelGoal")
		if goal:
			if goal.has_method("set_goal_position"):
				goal.set_goal_position(goal_pos)
			else:
				goal.position = goal_pos

func scatter_trees_only() -> void:
	_registry.initialize()
	_rng.randomize()
	var target_parent: Node3D = _get_target_blocks_parent()
	var scene_root: Node = _get_edited_root()
	
	var occupied: Dictionary = {}
	for child in target_parent.get_children():
		if child is Node3D and child != self:
			var c := Vector3i(int(round(child.position.x)), int(round(child.position.y)), int(round(child.position.z)))
			occupied[c] = child

	var candidates: Array[Vector3i] = []
	for c in occupied.keys():
		var child: Node = occupied[c]
		var n: String = child.name.to_lower()
		if "grass" in n:
			var above := Vector3i(c.x, c.y + 1, c.z)
			if not occupied.has(above) and above.x != 0:
				candidates.append(above)

	_shuffle_array(candidates)
	var tree_types = [
		ModuleRegistry.BlockType.TREE_SMALL,
		ModuleRegistry.BlockType.TREE_MEDIUM,
		ModuleRegistry.BlockType.TREE_TALL
	]
	var to_place: int = min(tree_count, candidates.size())
	for i in range(to_place):
		var spot: Vector3i = candidates[i]
		var t_type: ModuleRegistry.BlockType = tree_types[_rng.randi_range(0, tree_types.size() - 1)]
		var block_node: StaticBody3D = _registry.create_block_instance(t_type, _rng.randi_range(0, 3))
		block_node.position = Vector3(float(spot.x), float(spot.y), float(spot.z))
		target_parent.add_child(block_node)
		_set_owner_recursive(block_node, scene_root)

func scatter_foliage_only() -> void:
	_registry.initialize()
	_rng.randomize()
	var target_parent: Node3D = _get_target_blocks_parent()
	var scene_root: Node = _get_edited_root()
	
	var occupied: Dictionary = {}
	for child in target_parent.get_children():
		if child is Node3D and child != self:
			var c := Vector3i(int(round(child.position.x)), int(round(child.position.y)), int(round(child.position.z)))
			occupied[c] = child

	var candidates: Array[Vector3i] = []
	for c in occupied.keys():
		var above := Vector3i(c.x, c.y + 1, c.z)
		if not occupied.has(above):
			candidates.append(above)

	_shuffle_array(candidates)
	var fol_types = [
		ModuleRegistry.BlockType.BUSH_CLUSTER,
		ModuleRegistry.BlockType.GRASS_TUFT,
		ModuleRegistry.BlockType.CROP_FIELD,
		ModuleRegistry.BlockType.PROP_CRATE_STACK,
		ModuleRegistry.BlockType.PROP_FENCE_STRAIGHT
	]
	var to_place: int = min(foliage_count, candidates.size())
	for i in range(to_place):
		var spot: Vector3i = candidates[i]
		var f_type: ModuleRegistry.BlockType = fol_types[_rng.randi_range(0, fol_types.size() - 1)]
		var block_node: StaticBody3D = _registry.create_block_instance(f_type, _rng.randi_range(0, 3))
		block_node.position = Vector3(float(spot.x), float(spot.y), float(spot.z))
		target_parent.add_child(block_node)
		_set_owner_recursive(block_node, scene_root)

func _get_target_blocks_parent() -> Node3D:
	if get_parent() is Node3D and get_parent().name == "LevelBlocks":
		return get_parent() as Node3D
	var sibling := get_node_or_null("../LevelBlocks")
	if sibling is Node3D:
		return sibling as Node3D
	return self

func _get_edited_root() -> Node:
	if Engine.is_editor_hint():
		var tree := get_tree()
		if tree and tree.edited_scene_root:
			return tree.edited_scene_root
	var cur: Node = self
	while cur.get_parent() and cur.get_parent() != get_tree().root:
		cur = cur.get_parent()
	return cur

func _set_owner_recursive(node: Node, new_owner: Node) -> void:
	if not new_owner or not Engine.is_editor_hint():
		return
	if node != new_owner:
		node.owner = new_owner
	for child in node.get_children():
		_set_owner_recursive(child, new_owner)

func _shuffle_array(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var temp = arr[i]
		arr[i] = arr[j]
		arr[j] = temp
