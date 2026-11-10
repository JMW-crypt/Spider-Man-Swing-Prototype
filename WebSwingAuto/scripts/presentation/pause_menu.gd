extends CanvasLayer

# Start (PS2) / Esc (PC): pause the game and show the controls, as in USM's
# pause menu. Runs while the tree is paused so it can unpause itself.

var panel: PanelContainer
var controls_label: Label
var controls_provider: Callable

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
		var view: Vector2 = get_viewport().get_visible_rect().size
		panel.reset_size()
		panel.position = (view - panel.size) * 0.5
