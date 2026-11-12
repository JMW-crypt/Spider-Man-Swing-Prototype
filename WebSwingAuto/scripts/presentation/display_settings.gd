extends Node

# TV / big-screen display handling. Gameplay is untouched; this only decides how
# the frame gets to the screen.
#
#   F11 / Alt+Enter  fullscreen on/off
#   F8               3D render resolution: AUTO (<=85%) -> 100% -> 85% -> 75% -> 60% -> 50%
#   F9               TV safe-area margin (for TVs that crop the picture edges)
#   Pause menu       3D resolution and FPS cap (60 / 30 / unlimited)
#
# The HUD is laid out for 1280x720; project.godot's canvas_items stretch scales it
# up crisply on a 1080p/4K screen. 3D is the expensive part on the Iris Plus, so
# AUTO renders the 3D view at ~720p cost and upscales it, leaving the HUD sharp.
#
# Launch with `-- --tv` to start fullscreen on the last connected screen (the TV
# when it is set as an extended display) with AUTO render scale.

const CONFIG_PATH := "user://display.cfg"
const AUTO_TARGET_HEIGHT := 720.0
# AUTO never renders 3D above 85%: in the 720p laptop window that measured +7%
# average FPS and +15% on 1% lows for a barely visible softening. 1.0 restores
# native 3D at 720p.
const AUTO_MAX_SCALE := 0.85
# FPS cap options (0 = unlimited). 60 keeps the laptop from running hot and
# throttling; vsync still applies on top.
const FPS_CAP_STEPS: Array[int] = [60, 30, 0]
const SCALE_STEPS: Array[float] = [0.0, 1.0, 0.85, 0.75, 0.6, 0.5]  # 0 = AUTO
const SAFE_MARGIN := 0.04

var fullscreen := false
var render_scale := 0.0          # 0 = AUTO
var safe_area := false
var fps_cap := 60
var config_path := CONFIG_PATH   # tests point this somewhere disposable
var save_enabled := true

var toast: Label
var toast_time := 0.0

func _ready() -> void:
	name = "DisplaySettings"
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_config()
	var tv_mode: bool = "--tv" in OS.get_cmdline_user_args()
	if tv_mode:
		fullscreen = true
		render_scale = 0.0
		var screens: int = DisplayServer.get_screen_count()
		if screens > 1 and DisplayServer.get_name() != "headless":
			get_window().current_screen = screens - 1
	_create_toast()
	get_viewport().size_changed.connect(apply_render_scale)
	apply_all()

func _create_toast() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	toast = Label.new()
	toast.position = Vector2(14.0, 690.0)
	toast.add_theme_font_size_override("font_size", 16)
	toast.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.08))
	toast.add_theme_constant_override("outline_size", 4)
	toast.visible = false
	layer.add_child(toast)

func _process(delta: float) -> void:
	if toast_time > 0.0:
		toast_time -= delta
		if toast_time <= 0.0:
			toast.visible = false

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.is_echo():
		return
	var key: int = event.keycode
	if key == KEY_F11 or (key == KEY_ENTER and event.alt_pressed):
		set_fullscreen(not fullscreen)
		get_viewport().set_input_as_handled()
	elif key == KEY_F8:
		cycle_render_scale()
		get_viewport().set_input_as_handled()
	elif key == KEY_F9:
		set_safe_area(not safe_area)
		get_viewport().set_input_as_handled()

# ------------------------------------------------------------------ settings

func set_fullscreen(enabled: bool) -> void:
	fullscreen = enabled
	apply_window_mode()
	save_config()
	show_toast("FULLSCREEN" if enabled else "WINDOWED")

func cycle_render_scale() -> void:
	var index: int = SCALE_STEPS.find(render_scale)
	render_scale = SCALE_STEPS[(index + 1) % SCALE_STEPS.size()]
	apply_render_scale()
	save_config()
	show_toast("3D RENDER %s" % describe_render_scale())

func set_safe_area(enabled: bool) -> void:
	safe_area = enabled
	apply_safe_area()
	save_config()
	show_toast("TV SAFE AREA ON" if enabled else "TV SAFE AREA OFF")

func apply_all() -> void:
	apply_window_mode()
	apply_render_scale()
	apply_safe_area()
	apply_fps_cap()

func cycle_fps_cap() -> void:
	var index: int = FPS_CAP_STEPS.find(fps_cap)
	fps_cap = FPS_CAP_STEPS[(index + 1) % FPS_CAP_STEPS.size()]
	apply_fps_cap()
	save_config()
	show_toast("FPS CAP %s" % describe_fps_cap())

func apply_fps_cap() -> void:
	Engine.max_fps = fps_cap

func describe_fps_cap() -> String:
	return "UNLIMITED" if fps_cap <= 0 else str(fps_cap)

func apply_window_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	get_window().mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED

# The 3D scale actually used, given the window's pixel height.
static func effective_scale(setting: float, window_height: float) -> float:
	if setting > 0.0:
		return clampf(setting, 0.5, 1.0)
	if window_height <= 0.0:
		return AUTO_MAX_SCALE
	return clampf(AUTO_TARGET_HEIGHT / window_height, 0.5, AUTO_MAX_SCALE)

func apply_render_scale() -> void:
	var viewport := get_viewport()
	var height: float = float(get_window().size.y)
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = effective_scale(render_scale, height)

func describe_render_scale() -> String:
	var height: float = float(get_window().size.y)
	var scale: float = effective_scale(render_scale, height)
	var label: String = "AUTO" if render_scale <= 0.0 else "%d%%" % int(round(render_scale * 100.0))
	return "%s (%dp)" % [label, int(round(height * scale))]

# Shrinks every HUD layer toward the centre so nothing sits in the cropped edge.
func apply_safe_area() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var factor: float = 1.0 - SAFE_MARGIN * 2.0 if safe_area else 1.0
	var offset: Vector2 = view * (1.0 - factor) * 0.5
	for layer in _hud_layers(get_tree().root):
		layer.transform = Transform2D(0.0, Vector2(factor, factor), 0.0, offset)

func _hud_layers(node: Node) -> Array:
	var found: Array = []
	for child in node.get_children():
		if child is CanvasLayer and child.get_parent() != self:
			found.append(child)
		found.append_array(_hud_layers(child))
	return found

func show_toast(text: String) -> void:
	if toast == null:
		return
	toast.text = text
	toast.visible = true
	toast_time = 2.0

# ------------------------------------------------------------------ persistence

func load_config() -> void:
	var config := ConfigFile.new()
	if config.load(config_path) != OK:
		return
	fullscreen = bool(config.get_value("display", "fullscreen", fullscreen))
	render_scale = float(config.get_value("display", "render_scale", render_scale))
	if not SCALE_STEPS.has(render_scale):
		render_scale = 0.0
	safe_area = bool(config.get_value("display", "safe_area", safe_area))
	fps_cap = int(config.get_value("display", "fps_cap", fps_cap))
	if not FPS_CAP_STEPS.has(fps_cap):
		fps_cap = 60

func save_config() -> void:
	if not save_enabled:
		return
	var config := ConfigFile.new()
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("display", "render_scale", render_scale)
	config.set_value("display", "safe_area", safe_area)
	config.set_value("display", "fps_cap", fps_cap)
	config.save(config_path)
