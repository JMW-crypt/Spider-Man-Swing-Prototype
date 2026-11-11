extends SceneTree

# Circle = web shot in a fight (wall traversal otherwise, never grab);
# R1 = grab, R1 again = throw toward the left stick or camera-forward.

const WorldScript = preload("res://scripts/world.gd")
const ThugScript = preload("res://scripts/combat/thug.gd")
const Facing = preload("res://scripts/presentation/presentation_facing.gd")

var world

func _initialize() -> void:
	call_deferred("_run_tests")

func _frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func _tap(action: String) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)
	await _frames(1)

func _spawn_thug(offset: Vector3):
	var thug = ThugScript.new()
	world.crime_spawner.add_child(thug)
	thug.setup(world.combat, ThugScript.Kind.BRAWLER, world.crime_spawner.shared, world.player.global_position + offset)
	return thug

func _ahead(distance: float) -> Vector3:
	return Facing.forward_for_yaw(world.character_heading_yaw) * distance

func _run_tests() -> void:
	world = WorldScript.new()
	root.add_child(world)
	world.wall_crawl_tuning.enabled = false
	world.crime_spawner.process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(60)
	var combat = world.combat

	# No thugs around: Circle is not a web shot.
	if world.is_circle_combat_context():
		_fail("Circle stays wall traversal with no thugs nearby")
		return

	# Circle in a fight fires a web shot at the thug in front.
	var thug = _spawn_thug(_ahead(5.0))
	thug.process_mode = Node.PROCESS_MODE_DISABLED  # Hold still for the test.
	await _frames(1)
	if not world.is_circle_combat_context():
		_fail("A thug in range makes Circle a web shot")
		return
	await _tap("wall_traverse")
	if thug.web_amount <= 0.0:
		_fail("Circle webs the targeted thug")
		return
	if combat.control_mode == "grab":
		_fail("Circle never grabs")
		return
	combat.web_cooldown = 0.0
	await _tap("wall_traverse")
	combat.web_cooldown = 0.0
	await _tap("wall_traverse")
	if thug.state != ThugScript.State.WEBBED:
		_fail("Three Circle web shots web up a standing thug")
		return
	thug.queue_free()
	await _frames(2)

	# Circle right next to a thug still does not grab.
	var close = _spawn_thug(_ahead(1.5))
	close.process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(1)
	combat.web_cooldown = 0.0
	await _tap("wall_traverse")
	if combat.control_mode == "grab" or close.state == ThugScript.State.HELD:
		_fail("Circle next to a thug does not grab him")
		return

	# R1 grabs and holds (no auto-throw).
	close.process_mode = Node.PROCESS_MODE_INHERIT
	close.web_amount = 0.0
	close._set_state(ThugScript.State.IDLE)
	await _tap("combat_grab")
	if combat.control_mode != "grab" or close.state != ThugScript.State.HELD:
		_fail("R1 grabs the nearest thug")
		return
	await _frames(60)
	if close.state != ThugScript.State.HELD:
		_fail("A grabbed thug stays held until you throw him")
		return

	# R1 again with the stick pushed right throws him that way.
	var expected: Vector3 = world.camera_relative_direction(Vector2(1.0, 0.0)).normalized()
	Input.action_press("move_right", 1.0)
	await _frames(2)
	await _tap("combat_grab")
	Input.action_release("move_right")
	if close.state != ThugScript.State.THROWN:
		_fail("R1 again throws the held thug")
		return
	var flat := Vector3(close.velocity.x, 0.0, close.velocity.z).normalized()
	if flat.dot(expected) < 0.95:
		_fail("Throw goes toward the left stick (got %s, expected %s)" % [flat, expected])
		return
	if combat.control_mode == "grab":
		_fail("Throwing ends the grab")
		return

	# Neutral stick: throw goes camera-forward.
	var third = _spawn_thug(_ahead(1.5))
	await _frames(1)
	await _tap("combat_grab")
	await _frames(15)
	await _tap("combat_grab")
	var forward: Vector3 = world.camera_relative_direction(Vector2(0.0, 1.0)).normalized()
	var third_flat := Vector3(third.velocity.x, 0.0, third.velocity.z).normalized()
	if third.state != ThugScript.State.THROWN or third_flat.dot(forward) < 0.95:
		_fail("Neutral-stick throw goes camera-forward")
		return

	print("Combat controls tests passed.")
	quit(0)

func _fail(message: String) -> void:
	for action in ["wall_traverse", "combat_grab", "move_right"]:
		Input.action_release(action)
	push_error("Combat controls test failed: " + message)
	quit(1)
