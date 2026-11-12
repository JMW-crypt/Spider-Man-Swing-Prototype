extends SceneTree

const DisplaySettingsScript = preload("res://scripts/presentation/display_settings.gd")
const WorldScript = preload("res://scripts/world.gd")

func _initialize() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	# The HUD is laid out for 1280x720 and must scale up on a TV.
	if String(ProjectSettings.get_setting("display/window/stretch/mode", "")) != "canvas_items":
		_fail("canvas_items stretch keeps the 720p HUD layout crisp at TV resolutions")
		return
	if String(ProjectSettings.get_setting("display/window/stretch/aspect", "")) != "expand":
		_fail("expand aspect avoids letterboxing on non-16:9 screens")
		return
	if int(ProjectSettings.get_setting("display/window/size/viewport_height", 0)) != 720:
		_fail("Base HUD height stays 720")
		return

	# AUTO keeps 3D at ~720p cost; manual steps clamp to 50..100%.
	if not is_equal_approx(DisplaySettingsScript.effective_scale(0.0, 1080.0), 720.0 / 1080.0):
		_fail("AUTO renders 3D at 720p on a 1080p screen")
		return
	if not is_equal_approx(DisplaySettingsScript.effective_scale(0.0, 2160.0), 0.5):
		_fail("AUTO never drops below 50% (4K)")
		return
	if not is_equal_approx(DisplaySettingsScript.effective_scale(0.0, 720.0), DisplaySettingsScript.AUTO_MAX_SCALE):
		_fail("AUTO caps 3D at AUTO_MAX_SCALE (85%) in a 720p window")
		return
	if not is_equal_approx(DisplaySettingsScript.effective_scale(0.75, 1080.0), 0.75):
		_fail("Manual render scale is respected")
		return
	if not is_equal_approx(DisplaySettingsScript.effective_scale(0.2, 1080.0), 0.5):
		_fail("Manual render scale clamps to 50%")
		return

	# Settings persist and reload.
	var path := "user://test_display.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var settings = DisplaySettingsScript.new()
	settings.config_path = path
	settings.fullscreen = true
	settings.render_scale = 0.75
	settings.safe_area = true
	settings.fps_cap = 30
	settings.save_config()
	var reloaded = DisplaySettingsScript.new()
	reloaded.config_path = path
	reloaded.load_config()
	if not reloaded.fullscreen or not is_equal_approx(reloaded.render_scale, 0.75) or not reloaded.safe_area:
		_fail("Display settings save and reload")
		return
	if reloaded.fps_cap != 30:
		_fail("FPS cap saves and reloads")
		return
	settings.free()
	reloaded.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	# The game creates the display node and render scale cycling works on it.
	var world := WorldScript.new()
	root.add_child(world)
	var display = world.display_settings
	if display == null:
		_fail("World creates the display settings node")
		return
	display.save_enabled = false
	display.render_scale = 0.0
	display.cycle_render_scale()
	if not is_equal_approx(display.render_scale, 1.0):
		_fail("F8 cycles AUTO -> 100%")
		return
	if not is_equal_approx(root.scaling_3d_scale, 1.0):
		_fail("Render scale is applied to the viewport")
		return
	var fresh = DisplaySettingsScript.new()
	if fresh.fps_cap != 60:
		_fail("FPS cap defaults to 60")
		return
	fresh.free()
	# The live node may have loaded a saved cap from user://display.cfg.
	display.fps_cap = 60
	display.apply_fps_cap()
	if Engine.max_fps != 60:
		_fail("FPS cap is applied to the engine")
		return
	display.cycle_fps_cap()
	if display.fps_cap != 30 or Engine.max_fps != 30:
		_fail("FPS cap cycles 60 -> 30")
		return
	display.cycle_fps_cap()
	if display.fps_cap != 0 or Engine.max_fps != 0:
		_fail("FPS cap cycles 30 -> unlimited")
		return
	display.set_safe_area(true)
	var interface := world.get_node("Interface") as CanvasLayer
	if interface == null or interface.transform.get_scale().x >= 1.0:
		_fail("Safe area shrinks the HUD layers")
		return
	display.set_safe_area(false)
	if not is_equal_approx(interface.transform.get_scale().x, 1.0):
		_fail("Safe area off restores the HUD")
		return
	print("Display settings tests passed.")
	quit(0)

func _fail(test_name: String) -> void:
	push_error("Display settings test failed: " + test_name)
	quit(1)
