extends CanvasLayer

# Start (PS2) / Esc (PC): pause the game and show the controls, as in USM's
# pause menu. Runs while the tree is paused so it can unpause itself.

var panel: PanelContainer
var controls_label: Label
var controls_provider: Callable
# display_settings.gd node; untyped so its custom methods compile.
var display_settings
var resolution_button: Button
var fps_button: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.03, 0.10, 0.88)
	style.set_border_width_all(4)
	style.border_color = Color(0.85, 0.1, 0.14)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	var column := VBoxContainer.new()
	panel.add_child(column)
	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.15))
	title.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.08))
	title.add_theme_constant_override("outline_size", 8)
	column.add_child(title)
	controls_label = Label.new()
	controls_label.add_theme_font_size_override("font_size", 17)
	column.add_child(controls_label)
	# Performance settings: D-pad / arrows to pick, X / Enter to change.
	var settings_row := HBoxContainer.new()
	settings_row.alignment = BoxContainer.ALIGNMENT_CENTER
	settings_row.add_theme_constant_override("separation", 16)
	column.add_child(settings_row)
	resolution_button = _make_button(settings_row, _on_resolution_pressed)
	fps_button = _make_button(settings_row, _on_fps_pressed)
	var hint := Label.new()
	hint.text = "START / Esc: resume"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", Color(0.75, 0.8, 0.9))
	column.add_child(hint)
	add_child(panel)
	panel.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_menu"):
		set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()

func set_paused(paused: bool) -> void:
	get_tree().paused = paused
	panel.visible = paused
	if paused and controls_provider.is_valid():
		controls_label.text = controls_provider.call()
	if panel.visible:
		_refresh_buttons()
		var view: Vector2 = get_viewport().get_visible_rect().size
		panel.reset_size()
		panel.position = (view - panel.size) * 0.5
		if display_settings != null:
			resolution_button.grab_focus()
	elif resolution_button.has_focus() or fps_button.has_focus():
		get_viewport().gui_release_focus()

func _make_button(parent: Control, on_pressed: Callable) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", 17)
	button.custom_minimum_size = Vector2(250.0, 0.0)
	button.pressed.connect(on_pressed)
	parent.add_child(button)
	return button

func _on_resolution_pressed() -> void:
	if display_settings != null:
		display_settings.cycle_render_scale()
	_refresh_buttons()

func _on_fps_pressed() -> void:
	if display_settings != null:
		display_settings.cycle_fps_cap()
	_refresh_buttons()

func _refresh_buttons() -> void:
	var available: bool = display_settings != null
	resolution_button.visible = available
	fps_button.visible = available
	if not available:
		return
	resolution_button.text = "3D RESOLUTION: %s" % display_settings.describe_render_scale()
	fps_button.text = "FPS CAP: %s" % display_settings.describe_fps_cap()
