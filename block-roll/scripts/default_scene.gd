class_name DefaultSceneController
extends Node3D

## DefaultSceneController
## Connects GridBuilder, BallSpawner, LevelGoal, and automatically loads the pending level if set.

@export var grid_builder: GridBuilder
@export var ball_spawner: BallSpawner
@export var level_goal: LevelGoal
@export var dev_tool: DevTool

func _ready() -> void:
	await get_tree().process_frame
	_check_pending_level()

func _check_pending_level() -> void:
	var pending_level: String = str(ProjectSettings.get_setting("game/pending_level", ""))
	if pending_level != "":
		# Reset pending level
		ProjectSettings.set_setting("game/pending_level", "")
		var data: Dictionary = LevelManager.load_level(pending_level)
		if not data.is_empty():
			_apply_level(data)
	else:
		# If no pending level, check if level_01 exists and load it as default
		var data: Dictionary = LevelManager.load_level("level_01.json")
		if not data.is_empty():
			_apply_level(data)

func _apply_level(data: Dictionary) -> void:
	var level_blocks := get_node_or_null("LevelBlocks")
	if level_blocks:
		for child in level_blocks.get_children():
			if child.name != "EditorLevelBuilder":
				level_blocks.remove_child(child)
				child.queue_free()

	var sp: Array = data.get("spawn_pos", [1.0, 5.0, -2.0])
	if ball_spawner and sp.size() >= 3:
		ball_spawner.set_spawn_position(Vector3(sp[0], sp[1], sp[2]))
		ball_spawner.stop_simulation()

	var gp: Array = data.get("goal_pos", [1.0, 1.0, 3.0])
	if level_goal and gp.size() >= 3:
		level_goal.set_goal_position(Vector3(gp[0], gp[1], gp[2]))
		level_goal.reset_goal()

	var blocks: Array = data.get("blocks", [])
	if grid_builder:
		grid_builder.load_blocks_data(blocks)
