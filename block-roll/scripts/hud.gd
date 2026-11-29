class_name GameHUD
extends CanvasLayer

## GameHUD
## Main In-Game User Interface.
## Visual design matches the stylized 3D Chunky Action Button bar:
## - [ BUILD ] (Green Hammer)
## - [ DESTROY ] (Red TNT)
## - [ PLAY ] (Yellow Play)
## - [ RESTART ] (Blue Refresh Arrow)
##
## Easily customizable and editable directly in Godot Editor via res://prefab/game_hud.tscn.
## Zero emojis used anywhere.

@export var grid_builder: GridBuilder
@export var ball_spawner: BallSpawner
@export var diorama_camera: DioramaCamera
@export var level_goal: LevelGoal

# UI Scene node references
@onready var _root_ui: Control = $RootUI
@onready var _top_bar: Control = $RootUI/TopBar
@onready var _menu_button: BaseButton = $RootUI/TopBar/TopHBox/MenuButton
@onready var _cam_reset_button: BaseButton = $RootUI/TopBar/TopHBox/ResetCamButton
@onready var _rotate_label: Label = $RootUI/TopBar/TopHBox/RotationBadge

@onready var _build_button: BaseButton = $RootUI/MainActionButtonsBar/BuildButton
@onready var _destroy_button: BaseButton = $RootUI/MainActionButtonsBar/DestroyButton
@onready var _play_button: BaseButton = $RootUI/MainActionButtonsBar/PlayButton
@onready var _restart_button: BaseButton = $RootUI/MainActionButtonsBar/RestartButton

@onready var _hotbar_dock: Control = $RootUI/HotbarDock
@onready var _hotbar_hbox: HBoxContainer = $RootUI/HotbarDock/HotbarScroll/HotbarHBox
@onready var _victory_overlay: Control = $RootUI/VictoryOverlay
@onready var _play_again_btn: Button = $RootUI/VictoryOverlay/VBox/ButtonsHBox/PlayAgainBtn
@onready var _next_level_btn: Button = $RootUI/VictoryOverlay/VBox/ButtonsHBox/NextLevelBtn

var _hotbar_buttons: Array[Button] = []

const HOTBAR_ITEMS = [
	{"key": 1, "name": "GRASS", "type": ModuleRegistry.BlockType.GRASS_BLOCK, "color": Color(0.45, 0.7, 0.25)},
	{"key": 2, "name": "STONE", "type": ModuleRegistry.BlockType.STONE_BLOCK, "color": Color(0.65, 0.62, 0.48)},
	{"key": 3, "name": "DIRT", "type": ModuleRegistry.BlockType.DIRT_BLOCK, "color": Color(0.48, 0.32, 0.18)},
	{"key": 4, "name": "SLOPE", "type": ModuleRegistry.BlockType.GRASS_SLOPE, "color": Color(0.4, 0.65, 0.2)},
	{"key": 5, "name": "SLAB", "type": ModuleRegistry.BlockType.HALF_SLAB, "color": Color(0.72, 0.7, 0.55)},
	{"key": 6, "name": "BEDROCK", "type": ModuleRegistry.BlockType.BEDROCK_BLOCK, "color": Color(0.35, 0.35, 0.3)},
	{"key": 7, "name": "TREE", "type": ModuleRegistry.BlockType.TREE_SMALL, "color": Color(0.25, 0.58, 0.22)},
	{"key": 8, "name": "BUSH", "type": ModuleRegistry.BlockType.BUSH_CLUSTER, "color": Color(0.2, 0.5, 0.25)},
	{"key": 9, "name": "COTTAGE", "type": ModuleRegistry.BlockType.BUILDING_COTTAGE, "color": Color(0.8, 0.78, 0.7)}
]

func _ready() -> void:
	_setup_button_signals()
	_populate_hotbar()
	_connect_game_signals()
	_update_mode_buttons(false)
	_update_play_state(false)

func _setup_button_signals() -> void:
	if _build_button:
		_build_button.pressed.connect(func(): _set_mode(false))
	if _destroy_button:
		_destroy_button.pressed.connect(func(): _set_mode(true))
	if _play_button:
		_play_button.pressed.connect(_on_play_pressed)
	if _restart_button:
		_restart_button.pressed.connect(_on_restart_pressed)
	
	if _menu_button:
		_menu_button.pressed.connect(_on_menu_pressed)
	if _cam_reset_button:
		_cam_reset_button.pressed.connect(_on_camera_pressed)

	if _play_again_btn:
		_play_again_btn.pressed.connect(_on_restart_pressed)
	if _next_level_btn:
		_next_level_btn.pressed.connect(_on_next_level_pressed)

func _populate_hotbar() -> void:
	if not _hotbar_hbox:
		return
	
	for child in _hotbar_hbox.get_children():
		child.queue_free()
	_hotbar_buttons.clear()

	for item in HOTBAR_ITEMS:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(58, 42)
		btn.text = "[%d]\n%s" % [item["key"], item["name"]]
		btn.add_theme_font_size_override("font_size", 9)
		_style_slot_button(btn, item["color"])
		
		var block_type: ModuleRegistry.BlockType = item["type"]
		btn.pressed.connect(func(): _on_hotbar_slot_selected(block_type))
		_hotbar_hbox.add_child(btn)
		_hotbar_buttons.append(btn)

	_highlight_active_slot(0)

func _style_slot_button(btn: Button, base_color: Color) -> void:
	var normal_sb := StyleBoxFlat.new()
	normal_sb.bg_color = Color(base_color.r, base_color.g, base_color.b, 0.75)
	normal_sb.border_color = Color(1.0, 1.0, 1.0, 0.45)
	normal_sb.set_border_width_all(1)
	normal_sb.set_corner_radius_all(6)
	normal_sb.set_content_margin_all(3)
	btn.add_theme_stylebox_override("normal", normal_sb)
	
	var hover_sb := StyleBoxFlat.new()
	hover_sb.bg_color = base_color.lightened(0.2)
	hover_sb.border_color = Color(1.0, 1.0, 1.0, 0.8)
	hover_sb.set_border_width_all(2)
	hover_sb.set_corner_radius_all(6)
	hover_sb.set_content_margin_all(3)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_color_override("font_color", Color.WHITE)

func _connect_game_signals() -> void:
	if grid_builder:
		grid_builder.selected_block_changed.connect(_on_builder_block_changed)
		grid_builder.rotation_changed.connect(_on_builder_rotation_changed)
		grid_builder.mode_changed.connect(_update_mode_buttons)

	if ball_spawner:
		ball_spawner.simulation_state_changed.connect(_update_play_state)

	if level_goal:
		level_goal.goal_completed.connect(_on_goal_completed)

func _set_mode(is_delete: bool) -> void:
	if grid_builder:
		grid_builder.set_mode(GridBuilder.InteractionMode.DELETE if is_delete else GridBuilder.InteractionMode.PLACE)
	_update_mode_buttons(is_delete)

func _update_mode_buttons(is_delete: bool) -> void:
	if is_delete:
		if _build_button:
			_build_button.modulate = Color(0.7, 0.7, 0.7, 0.85)
		if _destroy_button:
			_destroy_button.modulate = Color(1.25, 1.25, 1.25, 1.0)
	else:
		if _build_button:
			_build_button.modulate = Color(1.25, 1.25, 1.25, 1.0)
		if _destroy_button:
			_destroy_button.modulate = Color(0.7, 0.7, 0.7, 0.85)

func _on_play_pressed() -> void:
	if not ball_spawner:
		return
	if _victory_overlay:
		_victory_overlay.visible = false
	if level_goal:
		level_goal.reset_goal()
	ball_spawner.start_simulation()

func _on_restart_pressed() -> void:
	if ball_spawner:
		ball_spawner.stop_simulation()
	if level_goal:
		level_goal.reset_goal()
	if _victory_overlay:
		_victory_overlay.visible = false

func _update_play_state(is_simulating: bool) -> void:
	if is_simulating:
		if _play_button:
			_play_button.modulate = Color(1.4, 1.2, 0.4, 1.0)
		if _hotbar_dock:
			_hotbar_dock.modulate = Color(1, 1, 1, 0.25)
	else:
		if _play_button:
			_play_button.modulate = Color(1.0, 1.0, 1.0, 1.0)
		if _hotbar_dock:
			_hotbar_dock.modulate = Color(1.0, 1.0, 1.0, 1.0)

func _on_goal_completed(_ball: BallController) -> void:
	if _victory_overlay:
		_victory_overlay.visible = true

func _on_next_level_pressed() -> void:
	if _victory_overlay:
		_victory_overlay.visible = false
	var levels: Array[String] = LevelManager.get_available_levels()
	if levels.size() > 0:
		var current_pending: String = str(ProjectSettings.get_setting("game/current_level", "level_01.json"))
		var next_idx: int = 0
		var found_idx: int = levels.find(current_pending)
		if found_idx != -1 and found_idx + 1 < levels.size():
			next_idx = found_idx + 1
		else:
			next_idx = 0
		var next_lvl: String = levels[next_idx]
		ProjectSettings.set_setting("game/pending_level", next_lvl)
		ProjectSettings.set_setting("game/current_level", next_lvl)
		get_tree().change_scene_to_file("res://scenes/default_scene.tscn")

func _on_hotbar_slot_selected(type: ModuleRegistry.BlockType) -> void:
	if grid_builder:
		grid_builder.set_selected_type(type)
		_set_mode(false)

func _on_builder_block_changed(type: ModuleRegistry.BlockType) -> void:
	for i in range(HOTBAR_ITEMS.size()):
		if HOTBAR_ITEMS[i]["type"] == type:
			_highlight_active_slot(i)
			break

func _highlight_active_slot(active_idx: int) -> void:
	for i in range(_hotbar_buttons.size()):
		var btn: Button = _hotbar_buttons[i]
		if i == active_idx:
			btn.modulate = Color(1.5, 1.5, 1.5, 1.0)
		else:
			btn.modulate = Color(0.85, 0.85, 0.9, 0.85)

func _on_builder_rotation_changed(quadrants: int) -> void:
	var deg := quadrants * 90
	if _rotate_label:
		_rotate_label.text = "ROT: %d [R]" % deg

func _on_camera_pressed() -> void:
	if diorama_camera:
		diorama_camera.reset_to_default()

func _on_menu_pressed() -> void:
	if ResourceLoader.exists("res://scenes/main_menu.tscn"):
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
