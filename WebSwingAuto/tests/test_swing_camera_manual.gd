extends SceneTree

# While swinging, the right stick gets the on-foot camera feel: the base yaw stops
# chasing the swing, the stick offset doesn't drift back, and the turn uses the
# on-foot smoothing. Untouched, the swing camera still auto-follows as before.

const WorldScript = preload("res://scripts/world.gd")
const DT := 1.0 / 60.0

func _initialize() -> void:
	call_deferred("_run_tests")

func _camera(world, seconds: float) -> void:
	for i in range(int(seconds / DT)):
		world.update_camera(DT)

func _run_tests() -> void:
	var world = WorldScript.new()
	root.add_child(world)
	var hold: float = world.swing_tuning.camera_swing_manual_hold
	world.web_active = true
	world.player.velocity = Vector3(14.0, 0.0, 0.0)
	world.camera_follow_yaw = 0.0
	world.camera_orbit_offset = 0.0
	world.camera_manual_timer = 0.0

	# Untouched: auto-follow toward the swing direction, as before.
	_camera(world, 0.5)
	var follow_dir: float = atan2(-14.0, 0.0)
	if absf(wrapf(world.camera_follow_yaw - follow_dir, -PI, PI)) > 0.01:
		_fail("Untouched swing camera still follows the swing direction")
		return

	# Stick in use: follow freezes, the stick turns the camera like on foot.
	world.camera_follow_yaw = 0.0
	world.player.velocity = Vector3(0.0, 0.0, 14.0)
	Input.action_press("camera_right", 1.0)
	_camera(world, 0.5)
	Input.action_release("camera_right")
	if absf(world.camera_follow_yaw) > 0.0001:
		_fail("Using the right stick mid-swing stops the base yaw chasing the swing")
		return
	var expected_offset: float = -world.swing_tuning.camera_stick_yaw_speed * 0.5
	if absf(world.camera_orbit_offset - expected_offset) > 0.05:
		_fail("Right stick turns the camera at the on-foot rate while swinging (%.3f vs %.3f)" % [world.camera_orbit_offset, expected_offset])
		return
	var offset_after_turn: float = world.camera_orbit_offset

	# Released, inside the hold: the camera stays where you put it.
	_camera(world, hold * 0.6)
	if absf(world.camera_orbit_offset - offset_after_turn) > 0.0001 or absf(world.camera_follow_yaw) > 0.0001:
		_fail("After letting go mid-swing the camera stays put during the hold")
		return

	# After the hold: auto-follow resumes and the offset eases back.
	_camera(world, hold * 0.6 + 1.0)
	if absf(world.camera_orbit_offset) >= absf(offset_after_turn) * 0.9:
		_fail("After the hold the swing camera eases back behind the swing")
		return
	if absf(wrapf(world.camera_follow_yaw - atan2(0.0, -14.0), -PI, PI)) > 0.01:
		_fail("After the hold the base yaw follows the swing again")
		return

	# On foot is unchanged: no follow, no drift back.
	world.web_active = false
	world.camera_orbit_offset = 0.4
	world.camera_follow_yaw = 1.0
	_camera(world, 3.0)
	if absf(world.camera_orbit_offset - 0.4) > 0.0001 or absf(world.camera_follow_yaw - 1.0) > 0.0001:
		_fail("On-foot camera behaviour is unchanged")
		return
	print("Swing camera manual tests passed.")
	quit(0)

func _fail(test_name: String) -> void:
	push_error("Swing camera manual test failed: " + test_name)
	quit(1)
