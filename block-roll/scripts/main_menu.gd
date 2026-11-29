class_name MainMenu
extends Control


## MainMenu
## Title screen, level select dialog, and navigation to Play, Editor, and Sandbox.
## Clean typography with zero emojis.

@export var default_scene_path: String = "res://scenes/default_scene.tscn"
@export var island_scene_path: String = "res://demo.tscn"

var _level_select_dialog: PanelContainer
var _level_list_container: VBoxContainer
var _camera_pivot: Node3D

func _ready() -> void:
	_camera_pivot = get_node_or_null("CameraPivot")
	_build_ui()

func _process(delta: float) -> void:
	if _camera_pivot:
		_camera_pivot.rotation.y += delta * 0.12

func _build_ui() -> void:
	var center_container := CenterContainer.new()
	center_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center_container)

	var menu_panel := PanelContainer.new()
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.06, 0.08, 0.12, 0.9)
	panel_style.border_color = Color(0.2, 0.45, 0.58, 0.8)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(14)
	panel_style.set_content_margin_all(32)
	menu_panel.add_theme_stylebox_override("panel", panel_style)
	center_container.add_child(menu_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	menu_panel.add_child(vbox)

	# Title
	var title_lbl := Label.new()
	title_lbl.text = "BLOCK ROLL"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 36)
	title_lbl.add_theme_color_override("font_color", Color(0.95, 0.82, 0.25))
	vbox.add_child(title_lbl)

	# Subtitle
	var sub_lbl := Label.new()
	sub_lbl.text = "Voxel Marble Puzzle & Level Builder"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_size_override("font_size", 13)
	sub_lbl.add_theme_color_override("font_color", Color(0.65, 0.82, 0.88, 0.85))
	vbox.add_child(sub_lbl)

	vbox.add_child(HSeparator.new())

	# Menu Buttons
	var btn_play := _create_menu_button("PLAY LEVELS", Color(0.18, 0.58, 0.38))
	btn_play.pressed.connect(_on_play_levels_pressed)
	vbox.add_child(btn_play)

	var btn_editor := _create_menu_button("LEVEL EDITOR / DEV TOOL", Color(0.2, 0.45, 0.65))
	btn_editor.pressed.connect(_on_editor_pressed)
	vbox.add_child(btn_editor)

	var btn_sandbox := _create_menu_button("FREE PLAY ISLAND", Color(0.72, 0.46, 0.18))
	btn_sandbox.pressed.connect(_on_sandbox_pressed)
	vbox.add_child(btn_sandbox)

	var btn_quit := _create_menu_button("QUIT", Color(0.38, 0.2, 0.22))
	btn_quit.pressed.connect(_on_quit_pressed)
	vbox.add_child(btn_quit)

	# --- LEVEL SELECT DIALOG (Hidden by default) ---
	_build_level_select_dialog()

func _create_menu_button(btn_text: String, base_color: Color) -> Button:
	var btn := Button.new()
	btn.text = btn_text
	btn.custom_minimum_size = Vector2(240, 42)
	btn.add_theme_font_size_override("font_size", 13)
	
	var norm_sb := StyleBoxFlat.new()
	norm_sb.bg_color = base_color
	norm_sb.set_corner_radius_all(8)
	norm_sb.set_content_margin_all(8)
	btn.add_theme_stylebox_override("normal", norm_sb)
	
	var hover_sb := StyleBoxFlat.new()
	hover_sb.bg_color = base_color.lightened(0.18)
	hover_sb.set_corner_radius_all(8)
	hover_sb.set_content_margin_all(8)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_color_override("font_color", Color.WHITE)
	return btn

func _build_level_select_dialog() -> void:
	_level_select_dialog = PanelContainer.new()
	_level_select_dialog.set_anchors_preset(Control.PRESET_CENTER)
	_level_select_dialog.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_level_select_dialog.grow_vertical = Control.GROW_DIRECTION_BOTH
	_level_select_dialog.visible = false
	
	var d_style := StyleBoxFlat.new()
	d_style.bg_color = Color(0.06, 0.08, 0.12, 0.96)
	d_style.border_color = Color(0.25, 0.55, 0.65)
	d_style.set_border_width_all(1)
	d_style.set_corner_radius_all(12)
	d_style.set_content_margin_all(24)
	_level_select_dialog.add_theme_stylebox_override("panel", d_style)

	var d_vbox := VBoxContainer.new()
	d_vbox.add_theme_constant_override("separation", 12)
	_level_select_dialog.add_child(d_vbox)

	var d_title := Label.new()
	d_title.text = "SELECT LEVEL"
	d_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d_title.add_theme_font_size_override("font_size", 18)
	d_title.add_theme_color_override("font_color", Color(0.95, 0.82, 0.25))
	d_vbox.add_child(d_title)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(300, 200)
	d_vbox.add_child(scroll)

	_level_list_container = VBoxContainer.new()
	_level_list_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_level_list_container.add_theme_constant_override("separation", 6)
	scroll.add_child(_level_list_container)

	var close_btn := Button.new()
	close_btn.text = "BACK TO MENU"
	close_btn.pressed.connect(func(): _level_select_dialog.visible = false)
	_style_button(close_btn, Color(0.28, 0.35, 0.42))
	d_vbox.add_child(close_btn)

	add_child(_level_select_dialog)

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
	btn.add_theme_font_size_override("font_size", 12)

func _on_play_levels_pressed() -> void:
	_populate_levels()
	_level_select_dialog.visible = true

func _populate_levels() -> void:
	for child in _level_list_container.get_children():
		child.queue_free()
	
	var levels: Array[String] = LevelManager.get_available_levels()
	if levels.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No levels found in levels/ folder."
		_level_list_container.add_child(empty_lbl)
		return

	for f in levels:
		var lvl_title: String = f.get_basename().replace("_", " ").capitalize()
		if f.ends_with(".json"):
			var data: Dictionary = LevelManager.load_level(f)
			if data.has("name"):
				lvl_title = data["name"]
		
		var btn := Button.new()
		btn.text = lvl_title + " (" + f + ")"
		btn.custom_minimum_size = Vector2(0, 36)
		_style_button(btn, Color(0.18, 0.38, 0.55))
		btn.pressed.connect(func(): _start_level(f))
		_level_list_container.add_child(btn)

func _start_level(file_name: String) -> void:
	ProjectSettings.set_setting("game/pending_level", file_name)
	ProjectSettings.set_setting("game/current_level", file_name)
	get_tree().change_scene_to_file(default_scene_path)

func _on_editor_pressed() -> void:
	ProjectSettings.set_setting("game/pending_level", "")
	get_tree().change_scene_to_file(default_scene_path)

func _on_sandbox_pressed() -> void:
	get_tree().change_scene_to_file(island_scene_path)

func _on_quit_pressed() -> void:
	get_tree().quit()
