extends SceneTree

# On foot the left stick moves the character only (camera-relative) and the
# camera yaw belongs to the right stick.

const WorldScript = preload("res://scripts/world.gd")
const Facing = preload("res://scripts/presentation/presentation_facing.gd")

const MOVE_FRAMES := 60  # ~1 s at 60 Hz physics
const YAW_TOLERANCE := 0.01

func _initialize() -> void:
	call_deferred("_run_tests")

func _frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func _release_all() -> void:
	for action in ["move_forward", "move_backward", "move_left", "move_right",
			"camera_left", "camera_right", "camera_up", "camera_down"]:
		Input.action_release(action)

func _run_tests() -> void:
	var world = WorldScript.new()
	root.add_child(world)
	# Running into a building starts a wall crawl, which has its own camera.
	# This test is about the on-foot camera, so keep the player off walls.
	world.wall_crawl_tuning.enabled = false
	if world.crime_spawner != null:
		world.crime_spawner.process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(90)  # Land and let the camera settle.
	if not world.player.is_on_floor():
		_fail("Player starts on the ground")
		return
	var start_position: Vector3 = world.player.global_position
	var start_yaw: float = world.camera_yaw

	# Up = away from the camera, down = toward it, left/right = across the screen.
	var directions := {
		"move_forward": Vector2(0.0, 1.0),
		"move_right": Vector2(1.0, 0.0),
		"move_backward": Vector2(0.0, -1.0),
		"move_left": Vector2(-1.0, 0.0),
	}
	for action in directions:
		world.player.global_position = start_position
		world.player.velocity = Vector3.ZERO
		var expected: Vector3 = world.camera_relative_direction(directions[action]).normalized()
		Input.action_press(action, 1.0)
		await _frames(MOVE_FRAMES)
		Input.action_release(action)
		var yaw_drift: float = absf(wrapf(world.camera_yaw - start_yaw, -PI, PI))
		if yaw_drift > YAW_TOLERANCE:
			_fail("%s left the camera yaw alone (drifted %.4f rad)" % [action, yaw_drift])
			return
		var facing: Vector3 = Facing.forward_for_yaw(world.character_heading_yaw)
		if facing.dot(expected) < 0.98:
			_fail("%s turns the player to face that way (facing %s, expected %s)" % [action, facing, expected])
			return
		var moved: Vector3 = world.player.global_position - start_position
		moved.y = 0.0
		if moved.length() > 1.0 and moved.normalized().dot(expected) < 0.9:
			_fail("%s moves the player relative to the camera" % action)
			return
		await _frames(30)  # Coast to a stop; the camera must still not turn.
		if absf(wrapf(world.camera_yaw - start_yaw, -PI, PI)) > YAW_TOLERANCE:
			_fail("Camera yaw does not recentre on its own after %s" % action)
			return

	# The right stick does turn the camera.
	_release_all()
	Input.action_press("camera_right", 1.0)
	await _frames(30)
	Input.action_release("camera_right")
	await _frames(10)
	if absf(wrapf(world.camera_yaw - start_yaw, -PI, PI)) < 0.1:
		_fail("Right stick turns the camera")
		return

	print("Camera independence tests passed.")
	quit(0)

func _fail(message: String) -> void:
	_release_all()
	push_error("Camera independence test failed: " + message)
	quit(1)
