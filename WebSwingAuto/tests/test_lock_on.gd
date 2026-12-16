extends SceneTree

# Lock-on: acquired on hold, frozen while held, dropped when the target is
# defeated or out of range, switchable by direction, and the camera only turns
# for a hard lock (never while swinging, never for L2+R2).

const WorldScript = preload("res://scripts/world.gd")
const ThugScript = preload("res://scripts/combat/thug.gd")
const Facing = preload("res://scripts/presentation/presentation_facing.gd")
const LockOnScript = preload("res://scripts/combat/lock_on.gd")

const DT := 1.0 / 60.0

var world

func _initialize() -> void:
	call_deferred("_run_tests")

func _frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func _spawn_thug(offset: Vector3):
	var thug = ThugScript.new()
	world.crime_spawner.add_child(thug)
	thug.setup(world.combat, ThugScript.Kind.BRAWLER, world.crime_spawner.shared, world.player.global_position + offset)
	thug.process_mode = Node.PROCESS_MODE_DISABLED
	return thug

func _ahead(distance: float) -> Vector3:
	return Facing.forward_for_yaw(world.character_heading_yaw) * distance

func _release_all() -> void:
	for action in ["combat_web", "web_swing", "camera_right", "camera_left"]:
		Input.action_release(action)

func _run_tests() -> void:
	# ---- Pure helpers.
	if not is_equal_approx(LockOnScript.yaw_to_target(Vector3.ZERO, Vector3(0, 0, -5)), 0.0):
		_fail("Yaw to a target straight ahead (-Z) is 0")
		return
	if not is_equal_approx(LockOnScript.yaw_to_target(Vector3.ZERO, Vector3(-5, 0, 0)), PI * 0.5):
		_fail("Yaw to a target on -X is a quarter turn")
		return
	var step: float = LockOnScript.yaw_step(0.0, 2.0, 1.5, 100.0, 0.1)
	if not is_equal_approx(step, 0.15):
		_fail("Camera yaw step is limited to the yaw rate (got %f)" % step)
		return
	if LockOnScript.yaw_step(0.0, 0.0, 1.5, 6.0, 0.1) != 0.0 or LockOnScript.yaw_step(0.5, 0.5, 1.5, 6.0, 0.1) != 0.0:
		_fail("No camera step when already aligned")
		return
	if LockOnScript.yaw_step(3.0, -3.0, 5.0, 100.0, 0.1) <= 0.0:
		_fail("Camera yaw takes the short way round")
		return
	if not LockOnScript.flick_fires(0.7, true, 0.6) or LockOnScript.flick_fires(0.5, true, 0.6) or LockOnScript.flick_fires(0.9, false, 0.6):
		_fail("Flick fires past the threshold only while armed")
		return
	if LockOnScript.flick_rearmed(0.5, false, 0.3) or not LockOnScript.flick_rearmed(0.2, false, 0.3):
		_fail("Flick re-arms only below the re-arm level")
		return

	# ---- In the world.
	world = WorldScript.new()
	root.add_child(world)
	world.wall_crawl_tuning.enabled = false
	world.crime_spawner.process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(60)
	var combat = world.combat
	var lock = combat.lock_on
	var tuning = world.combat_tuning

	var near = _spawn_thug(_ahead(8.0))
	# Right of `near` as the camera sees it.
	var camera_right := Vector3(cos(world.camera_yaw), 0.0, -sin(world.camera_yaw))
	var right_thug = _spawn_thug(_ahead(8.0) + camera_right * 7.0)

	# Soft lock shows a reticle on what a Web Strike would pick.
	lock.soft_timer = 0.0
	lock.update(DT, false, Vector2.ZERO)
	if lock.hard or lock.soft_target == null or not lock.reticle.visible:
		_fail("Soft lock marks the enemy a strike would pick")
		return

	# Hard lock on hold.
	lock.update(DT, true, Vector2.ZERO)
	if not lock.hard or lock.target == null:
		_fail("Holding L2 acquires a hard lock")
		return
	var locked = lock.target
	if combat.pick_strike_target() != locked:
		_fail("Targeted moves use the locked enemy")
		return

	# Frozen while held: a closer enemy does not steal it.
	var closer = _spawn_thug(_ahead(3.0))
	for i in range(10):
		lock.update(DT, true, Vector2.ZERO)
	if lock.target != locked or closer == lock.target:
		_fail("The lock stays on its target while held")
		return

	# A flick switches in that screen direction; holding the flick does not repeat.
	locked = lock.target
	var other = near if locked == right_thug else right_thug
	var flick_direction := Vector2(1.0, 0.0) if other == right_thug else Vector2(-1.0, 0.0)
	lock.update(DT, true, flick_direction)
	if lock.target != other:
		_fail("A right-stick flick switches to the next enemy that way")
		return
	var after_switch = lock.target
	lock.update(DT, true, -flick_direction)
	if lock.target != after_switch:
		_fail("A held flick does not switch again until re-armed")
		return
	lock.update(DT, true, Vector2.ZERO)
	lock.update(DT, true, -flick_direction)
	if lock.target == after_switch:
		_fail("After re-arming, a flick back switches again")
		return

	# Releasing L2 drops the lock.
	lock.update(DT, false, Vector2.ZERO)
	if lock.hard or lock.target != null:
		_fail("Releasing L2 drops the lock")
		return

	# Defeated target: lock drops and stays dropped until L2 is pressed again.
	lock.update(DT, true, Vector2.ZERO)
	var victim = lock.target
	if victim == null:
		_fail("Lock can be re-acquired")
		return
	victim._defeat()
	lock.update(DT, true, Vector2.ZERO)
	if lock.hard or lock.target != null:
		_fail("The lock drops when the target is defeated")
		return
	lock.update(DT, true, Vector2.ZERO)
	if lock.hard:
		_fail("A dropped lock does not re-acquire while L2 is still held")
		return
	lock.update(DT, false, Vector2.ZERO)
	lock.update(DT, true, Vector2.ZERO)
	if not lock.hard or lock.target == victim:
		_fail("Pressing L2 again locks a living enemy")
		return

	# Out of range: lock drops.
	var far_target = lock.target
	far_target.global_position += Vector3(0.0, 0.0, 1.0) * (tuning.lock_break_range + 10.0)
	lock.update(DT, true, Vector2.ZERO)
	if lock.hard:
		_fail("The lock drops beyond lock_break_range")
		return
	far_target.global_position = world.player.global_position + _ahead(6.0)
	lock.update(DT, false, Vector2.ZERO)

	# Camera: a hard lock eases the yaw toward the target at a limited rate.
	for thug in [near, right_thug, closer]:
		if is_instance_valid(thug):
			thug.queue_free()
	await _frames(2)
	var side = _spawn_thug(Vector3(-12.0, 0.0, 0.0))
	lock.update(DT, true, Vector2.ZERO)
	if lock.target != side:
		_fail("Camera test locks the only enemy")
		return
	var yaw_before: float = world.camera_follow_yaw + world.camera_orbit_offset
	world.update_camera(DT)
	var moved: float = absf(wrapf(world.camera_follow_yaw + world.camera_orbit_offset - yaw_before, -PI, PI))
	if moved <= 0.0 or moved > tuning.lock_camera_yaw_rate * DT + 0.0001:
		_fail("Lock-on camera turns, no faster than lock_camera_yaw_rate (moved %f)" % moved)
		return
	for i in range(240):
		world.update_camera(DT)
	var wanted: float = LockOnScript.yaw_to_target(world.player.global_position, side.global_position)
	if absf(wrapf(world.camera_follow_yaw + world.camera_orbit_offset - wanted, -PI, PI)) > 0.05:
		_fail("The lock-on camera ends up looking at the target")
		return
	# Right-stick yaw is ignored while locked (it switches targets instead).
	var locked_offset: float = world.camera_orbit_offset
	Input.action_press("camera_right", 1.0)
	world.update_camera(DT)
	Input.action_release("camera_right")
	if absf(wrapf(world.camera_orbit_offset - locked_offset, -PI, PI)) > 0.01:
		_fail("Right-stick yaw does not fight the lock-on camera")
		return
	# Never while swinging.
	world.camera_orbit_offset = 0.0
	world.web_active = true
	world.player.velocity = Vector3.ZERO
	for i in range(10):
		world.update_camera(DT)
	world.web_active = false
	if absf(world.camera_orbit_offset) > 0.001:
		_fail("The lock-on camera does not turn while swinging")
		return
	# No lock, no automatic yaw.
	lock.update(DT, false, Vector2.ZERO)
	var free_offset: float = world.camera_orbit_offset
	for i in range(30):
		world.update_camera(DT)
	if absf(world.camera_orbit_offset - free_offset) > 0.0001:
		_fail("Without a lock the camera yaw does not move on its own")
		return

	# ---- Real input: hold L2 locks, tap L2 is still a web shot, L2+R2 neither.
	side.queue_free()
	await _frames(2)
	var target = _spawn_thug(_ahead(7.0))
	await _frames(1)
	Input.action_press("combat_web")
	await _frames(4)
	if not lock.hard or lock.target != target:
		_fail("Holding L2 (combat_web) locks the enemy in front")
		_release_all()
		return
	Input.action_release("combat_web")
	await _frames(3)
	if lock.hard:
		_fail("Letting go of L2 releases the lock")
		return
	# Holding it long enough means the release is not a tap-shot problem: the web
	# shot still fires on release because no combo was used.
	if target.web_amount <= 0.0:
		_fail("Tap L2 still fires a line shot in Flow")
		return
	target.web_amount = 0.0
	combat.web_cooldown = 0.0
	Input.action_press("combat_web")
	Input.action_press("web_swing")
	await _frames(4)
	var zip_locked: bool = lock.hard
	Input.action_release("combat_web")
	Input.action_release("web_swing")
	await _frames(3)
	if zip_locked:
		_fail("L2+R2 (line zip) does not start a lock-on")
		return
	if target.web_amount > 0.0:
		_fail("L2+R2 (line zip) does not fires a line shot")
		return

	print("Lock on tests passed.")
	quit(0)

func _fail(message: String) -> void:
	_release_all()
	Engine.time_scale = 1.0
	push_error("Lock on test failed: " + message)
	quit(1)
