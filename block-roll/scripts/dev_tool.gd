class_name DevTool
extends PanelContainer

## DevTool
## In-game level editor and developer utility to generate environments,
## place buildings and trees, test, save, and load levels.

signal level_loaded(data: Dictionary)
signal level_saved(filename: String)

@export var grid_builder: GridBuilder
@export var ball_spawner: BallSpawner
@export var level_goal: LevelGoal

var _level_name_edit: LineEdit
var _level_dropdown: OptionButton
var _status_label: Label
var _content_box: VBoxContainer
var _is_collapsed: bool = false
var _toggle_btn: Button

var _spawn_btn: Button
var _goal_btn: Button
enum PickTarget { NONE, SPAWN, GOAL }
var _pick_target: PickTarget = PickTarget.NONE

func _ready() -> void:
	visible = false
	_build_ui()
	_refresh_level_list()
	if grid_builder:
		grid_builder.cell_clicked.connect(_on_grid_cell_clicked)



func _build_ui() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.07, 0.10, 0.13, 0.94)
	panel_style.border_color = Color(0.25, 0.45, 0.55, 0.8)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(10)
	panel_style.set_content_margin_all(12)
	add_theme_stylebox_override("panel", panel_style)
	
	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 8)
	add_child(main_vbox)

	# Header
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "LEVEL DEV TOOL"
	title.add_theme_color_override("font_color", Color(0.4, 0.85, 0.82))
	title.add_theme_font_size_override("font_size", 13)
	header.add_child(title)
	
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	
	_toggle_btn = Button.new()
	_toggle_btn.text = "HIDE"
	_toggle_btn.pressed.connect(_toggle_collapsed)
	_style_small_button(_toggle_btn, Color(0.2, 0.28, 0.35))
	header.add_child(_toggle_btn)
	main_vbox.add_child(header)

	_content_box = VBoxContainer.new()
	_content_box.add_theme_constant_override("separation", 6)
	main_vbox.add_child(_content_box)

	# Status message
	_status_label = Label.new()
	_status_label.text = "Press F1 to toggle panel"
	_status_label.add_theme_color_override("font_color", Color(0.65, 0.80, 0.88, 0.8))
	_status_label.add_theme_font_size_override("font_size", 11)
	_content_box.add_child(_status_label)

	# --- LEVEL STORAGE ---
	_add_section_header("LEVEL STORAGE")

	_level_name_edit = LineEdit.new()
	_level_name_edit.placeholder_text = "level_name"
	_level_name_edit.text = "custom_level_01"
	_content_box.add_child(_level_name_edit)

	var file_btns := HBoxContainer.new()
	file_btns.add_theme_constant_override("separation", 6)
	
	var save_btn := Button.new()
	save_btn.text = "SAVE"
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.pressed.connect(_on_save_pressed)
	_style_button(save_btn, Color(0.18, 0.52, 0.35))
	file_btns.add_child(save_btn)

	var clear_btn := Button.new()
	clear_btn.text = "CLEAR ALL"
	clear_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear_btn.pressed.connect(_on_clear_pressed)
	_style_button(clear_btn, Color(0.55, 0.22, 0.24))
	file_btns.add_child(clear_btn)
	_content_box.add_child(file_btns)

	var load_row := HBoxContainer.new()
	load_row.add_theme_constant_override("separation", 6)
	_level_dropdown = OptionButton.new()
	_level_dropdown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_row.add_child(_level_dropdown)

	var load_btn := Button.new()
	load_btn.text = "LOAD"
	load_btn.pressed.connect(_on_load_pressed)
	_style_button(load_btn, Color(0.2, 0.42, 0.6))
	load_row.add_child(load_btn)
	_content_box.add_child(load_row)

	# --- ENVIRONMENT GENERATORS ---
	_add_section_header("ENVIRONMENT GENERATOR")

	var env_grid := GridContainer.new()
	env_grid.columns = 2
	env_grid.add_theme_constant_override("h_separation", 6)
	env_grid.add_theme_constant_override("v_separation", 6)

	var btn_env_island := _create_grid_button("VOXEL ISLAND", Color(0.18, 0.45, 0.55))
	btn_env_island.pressed.connect(func(): _load_preset(LevelManager.generate_voxel_island_environment()))
	env_grid.add_child(btn_env_island)

	var btn_env_village := _create_grid_button("VILLAGE", Color(0.5, 0.4, 0.2))
	btn_env_village.pressed.connect(func(): _load_preset(LevelManager.generate_mountain_village()))
	env_grid.add_child(btn_env_village)

	var btn_gen_ramp := _create_grid_button("RAMP RUN", Color(0.25, 0.45, 0.35))
	btn_gen_ramp.pressed.connect(func(): _load_preset(LevelManager.generate_tutorial_ramp()))
	env_grid.add_child(btn_gen_ramp)

	var btn_gen_gap := _create_grid_button("GAP JUMP", Color(0.35, 0.35, 0.55))
	btn_gen_gap.pressed.connect(func(): _load_preset(LevelManager.generate_gap_jump()))
	env_grid.add_child(btn_gen_gap)

	_content_box.add_child(env_grid)

	# --- DECORATION BRUSHES ---
	_add_section_header("DECORATION TOOLS")

	var decor_row1 := HBoxContainer.new()
	decor_row1.add_theme_constant_override("separation", 6)

	var btn_trees := Button.new()
	btn_trees.text = "+ SCATTER TREES"
	btn_trees.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_trees.pressed.connect(_on_scatter_trees)
	_style_button(btn_trees, Color(0.2, 0.45, 0.28))
	decor_row1.add_child(btn_trees)

	var btn_foliage := Button.new()
	btn_foliage.text = "+ SCATTER FOLIAGE"
	btn_foliage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_foliage.pressed.connect(_on_scatter_foliage)
	_style_button(btn_foliage, Color(0.28, 0.48, 0.32))
	decor_row1.add_child(btn_foliage)
	_content_box.add_child(decor_row1)

	var decor_row2 := HBoxContainer.new()
	decor_row2.add_theme_constant_override("separation", 6)

	var btn_strip := Button.new()
	btn_strip.text = "STRIP DECORATIONS"
	btn_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_strip.pressed.connect(_on_strip_decorations)
	_style_button(btn_strip, Color(0.42, 0.3, 0.25))
	decor_row2.add_child(btn_strip)

	var btn_platform := Button.new()
	btn_platform.text = "FLAT 5x5"
	btn_platform.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_platform.pressed.connect(_generate_flat_platform)
	_style_button(btn_platform, Color(0.28, 0.35, 0.42))
	decor_row2.add_child(btn_platform)
	_content_box.add_child(decor_row2)

	# --- SPAWN & GOAL ---
	_add_section_header("SPAWN & GOAL POSITIONS")

	var pos_btns := HBoxContainer.new()
	pos_btns.add_theme_constant_override("separation", 6)
	
	_spawn_btn = Button.new()
	_spawn_btn.text = "SET SPAWN"
	_spawn_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spawn_btn.pressed.connect(_on_set_spawn_toggle)
	_style_button(_spawn_btn, Color(0.55, 0.35, 0.15))
	pos_btns.add_child(_spawn_btn)

	_goal_btn = Button.new()
	_goal_btn.text = "SET GOAL"
	_goal_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_goal_btn.pressed.connect(_on_set_goal_toggle)
	_style_button(_goal_btn, Color(0.65, 0.52, 0.15))
	pos_btns.add_child(_goal_btn)
	_content_box.add_child(pos_btns)


func _add_section_header(title_text: String) -> void:
	var lbl := Label.new()
	lbl.text = title_text
	lbl.add_theme_color_override("font_color", Color(0.75, 0.85, 0.9, 0.9))
	lbl.add_theme_font_size_override("font_size", 11)
	_content_box.add_child(lbl)

func _create_grid_button(text: String, color: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(btn, color)
	return btn

func _style_button(btn: Button, base_color: Color) -> void:
	var normal_sb := StyleBoxFlat.new()
	normal_sb.bg_color = base_color
	normal_sb.set_corner_radius_all(6)
	normal_sb.set_content_margin_all(6)
	btn.add_theme_stylebox_override("normal", normal_sb)
	
	var hover_sb := StyleBoxFlat.new()
	hover_sb.bg_color = base_color.lightened(0.18)
	hover_sb.set_corner_radius_all(6)
	hover_sb.set_content_margin_all(6)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_font_size_override("font_size", 11)

func _style_small_button(btn: Button, base_color: Color) -> void:
	_style_button(btn, base_color)
	btn.custom_minimum_size = Vector2(48, 24)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke: InputEventKey = event
		if ke.pressed and not ke.echo and ke.keycode == KEY_F1:
			visible = not visible

func _toggle_collapsed() -> void:
	_is_collapsed = not _is_collapsed
	_content_box.visible = not _is_collapsed
	_toggle_btn.text = "SHOW" if _is_collapsed else "HIDE"

func _refresh_level_list() -> void:
	_level_dropdown.clear()
	var files: Array[String] = LevelManager.get_available_levels()
	for f in files:
		_level_dropdown.add_item(f)

func _on_save_pressed() -> void:
	if not grid_builder:
		return
	var raw_name: String = _level_name_edit.text.strip_edges()
	if raw_name == "":
		raw_name = "custom_level"
	
	var spawn_pos: Vector3 = ball_spawner.spawn_offset if ball_spawner else Vector3(1, 5, -2)
	var goal_pos: Vector3 = level_goal.global_position if level_goal else Vector3(1, 1, 4)
	
	var data := {
		"name": raw_name.capitalize(),
		"description": "Custom built puzzle level.",
		"spawn_pos": [spawn_pos.x, spawn_pos.y, spawn_pos.z],
		"initial_push": [0.0, 0.0, 1.2],
		"goal_pos": [goal_pos.x, goal_pos.y, goal_pos.z],
		"blocks": grid_builder.get_blocks_data()
	}
	
	var ok: bool = LevelManager.save_level(raw_name, data)
	if ok:
		_status_label.text = "Saved: %s.json" % raw_name
		_refresh_level_list()
		level_saved.emit(raw_name)
	else:
		_status_label.text = "Failed to save level."

func _on_load_pressed() -> void:
	if _level_dropdown.item_count == 0:
		return
	var selected_file: String = _level_dropdown.get_item_text(_level_dropdown.selected)
	var data: Dictionary = LevelManager.load_level(selected_file)
	if data.is_empty():
		_status_label.text = "Could not read %s" % selected_file
		return
	_load_preset(data)
	_status_label.text = "Loaded: %s" % selected_file

func _on_clear_pressed() -> void:
	if grid_builder:
		grid_builder.clear_all_blocks()
	if ball_spawner:
		ball_spawner.stop_simulation()
	if level_goal:
		level_goal.reset_goal()
	_status_label.text = "Cleared all blocks."

func _load_preset(data: Dictionary) -> void:
	if data.is_empty():
		return
	
	var sp_arr: Array = data.get("spawn_pos", [1.0, 5.0, -2.0])
	if ball_spawner and sp_arr.size() >= 3:
		ball_spawner.set_spawn_position(Vector3(sp_arr[0], sp_arr[1], sp_arr[2]))
		ball_spawner.stop_simulation()
	
	var gp_arr: Array = data.get("goal_pos", [1.0, 1.0, 4.0])
	if level_goal and gp_arr.size() >= 3:
		var target_g := Vector3(gp_arr[0], gp_arr[1], gp_arr[2])
		if level_goal.has_method("set_goal_position"):
			level_goal.set_goal_position(target_g)
		else:
			level_goal.global_position = target_g
		level_goal.reset_goal()
	
	var blocks: Array = data.get("blocks", [])
	if grid_builder:
		grid_builder.load_blocks_data(blocks)
	
	_status_label.text = "Loaded: %s" % data.get("name", "Preset")
	level_loaded.emit(data)

func _on_scatter_trees() -> void:
	if not grid_builder:
		return
	var current_data: Array[Dictionary] = grid_builder.get_blocks_data()
	var decorated: Array[Dictionary] = LevelManager.scatter_trees(current_data, 5)
	grid_builder.load_blocks_data(decorated)
	_status_label.text = "Scattered trees on grass."

func _on_scatter_foliage() -> void:
	if not grid_builder:
		return
	var current_data: Array[Dictionary] = grid_builder.get_blocks_data()
	var decorated: Array[Dictionary] = LevelManager.scatter_foliage(current_data, 6)
	grid_builder.load_blocks_data(decorated)
	_status_label.text = "Scattered foliage and bushes."

func _on_strip_decorations() -> void:
	if not grid_builder:
		return
	var current_data: Array[Dictionary] = grid_builder.get_blocks_data()
	var stripped: Array[Dictionary] = LevelManager.filter_terrain_only(current_data)
	grid_builder.load_blocks_data(stripped)
	_status_label.text = "Stripped props; terrain kept."

func _generate_flat_platform() -> void:
	if not grid_builder:
		return
	grid_builder.clear_all_blocks()
	for x in range(-2, 3):
		for z in range(-2, 3):
			grid_builder.spawn_block(Vector3i(x, 0, z), ModuleRegistry.BlockType.GRASS_BLOCK, 0)
	if ball_spawner:
		ball_spawner.set_spawn_position(Vector3(0.0, 1.0, -2.0))
	if level_goal:
		if level_goal.has_method("set_goal_position"):
			level_goal.set_goal_position(Vector3(0.0, 1.0, 2.0))
		else:
			level_goal.global_position = Vector3(0.0, 1.0, 2.0)
	_status_label.text = "Generated 5x5 platform."

func _on_set_spawn_toggle() -> void:
	if _pick_target == PickTarget.SPAWN:
		_cancel_picking()
	else:
		_pick_target = PickTarget.SPAWN
		if grid_builder:
			grid_builder.is_input_suspended = true
		_spawn_btn.text = "CLICK BLOCK..."
		_style_button(_spawn_btn, Color(0.9, 0.45, 0.1))
		_style_button(_goal_btn, Color(0.65, 0.52, 0.15))
		_goal_btn.text = "SET GOAL"
		_status_label.text = "Click any block on the map to place Spawn."

func _on_set_goal_toggle() -> void:
	if _pick_target == PickTarget.GOAL:
		_cancel_picking()
	else:
		_pick_target = PickTarget.GOAL
		if grid_builder:
			grid_builder.is_input_suspended = true
		_goal_btn.text = "CLICK BLOCK..."
		_style_button(_goal_btn, Color(0.95, 0.8, 0.15))
		_style_button(_spawn_btn, Color(0.55, 0.35, 0.15))
		_spawn_btn.text = "SET SPAWN"
		_status_label.text = "Click any block on the map to place Goal."

func _cancel_picking() -> void:
	_pick_target = PickTarget.NONE
	if grid_builder:
		grid_builder.is_input_suspended = false
	if _spawn_btn:
		_spawn_btn.text = "SET SPAWN"
		_style_button(_spawn_btn, Color(0.55, 0.35, 0.15))
	if _goal_btn:
		_goal_btn.text = "SET GOAL"
		_style_button(_goal_btn, Color(0.65, 0.52, 0.15))
	_status_label.text = "Position picking cancelled."


func _on_grid_cell_clicked(cell: Vector3i, is_existing: bool) -> void:
	if _pick_target == PickTarget.NONE:
		return
	
	if _pick_target == PickTarget.SPAWN:
		if ball_spawner:
			var target_y: float = float(cell.y) + (1.0 if is_existing else 0.5)
			var spawn_v := Vector3(float(cell.x), target_y, float(cell.z))
			ball_spawner.set_spawn_position(spawn_v)
			_status_label.text = "Spawn placed at (%d, %.1f, %d)" % [cell.x, target_y, cell.z]
		_cancel_picking()
	elif _pick_target == PickTarget.GOAL:
		if level_goal:
			var target_y: float = float(cell.y) + (0.5 if is_existing else 0.0)
			var goal_v := Vector3(float(cell.x), target_y, float(cell.z))
			level_goal.global_position = goal_v
			_status_label.text = "Goal placed at (%d, %.1f, %d)" % [cell.x, target_y, cell.z]
		_cancel_picking()

