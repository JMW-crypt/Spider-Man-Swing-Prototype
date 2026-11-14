extends SceneTree

# Camera shake: hard landings and heavy hits jolt the camera briefly; normal
# jumps don't, it always dies away, and it never touches the camera's yaw.

const WorldScript = preload("res://scripts/world.gd")
const CombatScript = preload("res://scripts/combat/combat_controller.gd")
const ThugScript = preload("res://scripts/combat/thug.gd")

func _initialize() -> void:
	call_deferred("_run_tests")

func _frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func _run_tests() -> void:
	var world = WorldScript.new()
	root.add_child(world)
	world.crime_spawner.process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(90)
	var tuning = world.swing_tuning

	world.on_player_landed(22.0)  # a normal jump
	if world.camera_trauma > 0.0:
		_fail("Landing from a normal jump doesn't shake the camera")
		return
	world.on_player_landed(55.0)  # a long drop
	if world.camera_trauma < 0.5:
		_fail("A hard landing shakes the camera (trauma %.2f)" % world.camera_trauma)
		return

	# It dies away, and the camera's yaw (movement basis) is untouched.
	var yaw_before: float = world.camera_yaw
	await _frames(90)
	if world.camera_trauma > 0.0:
		_fail("Camera shake decays to nothing within 1.5 s (trauma %.2f)" % world.camera_trauma)
		return
	if absf(wrapf(world.camera_yaw - yaw_before, -PI, PI)) > 0.01:
		_fail("Shake never changes the camera yaw")
		return

	# A real fall: drop from 60 m onto the ground.
	world.player.global_position = Vector3(0.0, 60.0, 0.0)
	world.player.velocity = Vector3.ZERO
	var peak := 0.0
	for i in range(200):
		await physics_frame
		peak = maxf(peak, world.camera_trauma)
		if world.player.is_on_floor() and i > 10:
			break
	if peak < 0.5:
		_fail("Falling from 60 m and landing shakes the camera (peak %.2f, fall %.1f m/s)" % [peak, world.last_landing_fall_speed])
		return

	# Heavy hits shake; the setting can switch it all off.
	world.camera_trauma = 0.0
	var thug = ThugScript.new()
	world.crime_spawner.add_child(thug)
	thug.setup(world.combat, ThugScript.Kind.BRAWLER, world.crime_spawner.shared, world.player.global_position + Vector3(0, 0, -1.5))
	world.combat._apply_hits(CombatScript.GROUND_STRING[3], [thug])
	if world.camera_trauma <= 0.0:
		_fail("A heavy hit shakes the camera")
		return
	world.camera_trauma = 0.0
	tuning.camera_shake_enabled = false
	world.on_player_landed(60.0)
	if world.camera_trauma > 0.0:
		_fail("camera_shake_enabled = false turns shake off")
		return
	tuning.camera_shake_enabled = true

	print("Camera shake tests passed. (60 m drop landed at %.1f m/s, peak trauma %.2f)" % [world.last_landing_fall_speed, peak])
	quit(0)

func _fail(message: String) -> void:
	push_error("Camera shake test failed: " + message)
	quit(1)
