extends SceneTree

const WorldScript = preload("res://scripts/world.gd")

func _initialize() -> void:
	call_deferred("_run_tests")

func _has_button(action: String, button: int) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton and event.button_index == button:
			return true
	return false

func _has_key(action: String, key: int) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and (event.physical_keycode == key or event.keycode == key):
			return true
	return false

func _has_axis(action: String, axis: int, sign_value: float) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadMotion and event.axis == axis and signf(event.axis_value) == sign_value:
			return true
	return false

func _run_tests() -> void:
	# PS2-style controller layout.
	var buttons := {
		"jump": JOY_BUTTON_A,              # Cross
		"wall_traverse": JOY_BUTTON_B,     # Circle: wall crawl, or web shot in a fight
		"combat_grab": JOY_BUTTON_RIGHT_SHOULDER,  # R1: grab, R1 again to throw
		"combat_punch": JOY_BUTTON_X,      # Square: punch / speed boost
		"combat_kick": JOY_BUTTON_Y,       # Triangle: kick
		"web_climb": JOY_BUTTON_Y,         # Triangle while swinging
		"swing_jump": JOY_BUTTON_A,
		"pause_menu": JOY_BUTTON_START,     # Start: pause menu
		"move_forward": JOY_BUTTON_DPAD_UP, # D-pad moves too
		"move_left": JOY_BUTTON_DPAD_LEFT,
		"combat_dodge": JOY_BUTTON_LEFT_SHOULDER,  # L1: dodge
		"suit_switch": JOY_BUTTON_LEFT_STICK,      # L3: Flow / Surge form
	}
	for action in buttons:
		if not _has_button(action, buttons[action]):
			_fail("%s is bound to joypad button %d" % [action, buttons[action]])
			return
	# Each of these buttons has exactly one job now.
	var must_not := {
		"wall_traverse": [JOY_BUTTON_RIGHT_SHOULDER],
		"combat_dodge": [JOY_BUTTON_RIGHT_SHOULDER],
		"combat_grab": [JOY_BUTTON_B],
		"rear_web_target": [JOY_BUTTON_LEFT_SHOULDER],  # L1+R2 extra removed
	}
	for action in must_not:
		for button in must_not[action]:
			if _has_button(action, button):
				_fail("%s must not be bound to joypad button %d" % [action, button])
				return
	if not _has_button("input_display_toggle", JOY_BUTTON_DPAD_DOWN) or _has_button("move_backward", JOY_BUTTON_DPAD_DOWN):
		_fail("D-pad down shows/hides the input display (and no longer moves back)")
		return
	if not _has_key("combat_grab", KEY_G) or not _has_key("combat_dodge", KEY_SHIFT):
		_fail("Keyboard keeps G for grab and Shift for dodge")
		return
	if not _has_key("suit_switch", KEY_TAB):
		_fail("Keyboard switches suit with Tab")
		return
	if _has_button("suit_switch", JOY_BUTTON_RIGHT_STICK) or _has_button("camera_reset", JOY_BUTTON_LEFT_STICK):
		_fail("L3 is the suit switch and R3 stays the camera reset")
		return
	if _has_button("reset_player", JOY_BUTTON_BACK):
		_fail("Select is the city map, not reset")
		return
	if not _has_axis("web_swing", JOY_AXIS_TRIGGER_RIGHT, 1.0):
		_fail("R2 swings")
		return
	if not _has_axis("combat_web", JOY_AXIS_TRIGGER_LEFT, 1.0):
		_fail("L2 is the web attack button")
		return
	if not _has_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0) or not _has_axis("move_right", JOY_AXIS_LEFT_X, 1.0):
		_fail("Left stick moves")
		return
	if not _has_axis("camera_right", JOY_AXIS_RIGHT_X, 1.0):
		_fail("Right stick moves the camera")
		return

	var world = WorldScript.new()
	root.add_child(world)
	world.set_using_gamepad(true)
	var view: Vector2 = world.get_viewport().get_visible_rect().size
	var aim: Vector2 = world.get_aim_screen_position()
	if absf(aim.x - view.x * 0.5) > 1.0:
		_fail("Controller aims from screen centre")
		return
	# Web zip with nothing in reach is a forward burst (chainable in the air).
	world.player.global_position = Vector3(0.0, 400.0, 0.0)
	world.player.velocity = Vector3.ZERO
	world.auto_web_zip(aim)
	if world.web_active:
		_fail("Web zip in empty sky should not attach a web")
		return
	if world.player.velocity.length() < world.swing_tuning.web_zip_burst_speed * 0.8:
		_fail("Web zip in empty sky bursts forward")
		return
	var speed_after_first: float = world.player.velocity.length()
	world.auto_web_zip(aim)
	if world.player.velocity.length() > speed_after_first + 0.01:
		_fail("Web zip has a short cooldown")
		return
	print("Controller layout tests passed.")
	quit(0)

func _fail(test_name: String) -> void:
	push_error("Controller layout test failed: " + test_name)
	quit(1)
