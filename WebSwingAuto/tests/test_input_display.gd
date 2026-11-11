extends SceneTree

const WorldScript = preload("res://scripts/world.gd")
const InputDisplayScript = preload("res://scripts/presentation/input_display.gd")

func _initialize() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	var world := WorldScript.new()
	root.add_child(world)
	var display = world.input_display
	if display == null or not display.visible:
		_fail("The controller input display is created and visible by default")
		return
	if not InputMap.has_action("input_display_toggle"):
		_fail("F7 input display toggle action exists")
		return
	var f7 := InputEventKey.new()
	f7.keycode = KEY_F7
	f7.pressed = true
	world._input(f7)
	if display.visible:
		_fail("F7 hides the input display")
		return
	world._input(f7)
	if not display.visible:
		_fail("F7 shows the input display again")
		return

	# USM meanings shown in the press log.
	var expected := {
		"jump": [display.describe_button(JOY_BUTTON_A, false), "X  JUMP"],
		"punch": [display.describe_button(JOY_BUTTON_X, false), "SQUARE  PUNCH / BOOST"],
		"yank bash": [display.describe_button(JOY_BUTTON_X, true), "L2+SQUARE  YANK & BASH"],
		"web dive": [display.describe_button(JOY_BUTTON_B, true), "L2+O  WEB DIVE"],
		"dodge": [display.describe_button(JOY_BUTTON_RIGHT_SHOULDER, false), "R1  DODGE"],
		"swing": [display.describe_r2_press(false, false), "R2  SWING"],
		"zip": [display.describe_r2_press(true, false), "L2+R2  WEB ZIP"],
		"web behind": [display.describe_r2_press(false, true), "L1+R2  WEB BEHIND"],
	}
	for key in expected:
		if expected[key][0] != expected[key][1]:
			_fail("%s is labelled '%s', got '%s'" % [key, expected[key][1], expected[key][0]])
			return

	# The log keeps only the newest few entries, newest first.
	for i in range(InputDisplayScript.LOG_SIZE + 3):
		display.add_log("entry %d" % i)
	if display.press_log.size() != InputDisplayScript.LOG_SIZE:
		_fail("Press log is capped at %d entries" % InputDisplayScript.LOG_SIZE)
		return
	if display.press_log[0]["text"] != "entry %d" % (InputDisplayScript.LOG_SIZE + 2):
		_fail("Newest press is shown first")
		return

	print("Input display tests passed.")
	quit(0)

func _fail(message: String) -> void:
	push_error("Input display test failed: " + message)
	quit(1)
