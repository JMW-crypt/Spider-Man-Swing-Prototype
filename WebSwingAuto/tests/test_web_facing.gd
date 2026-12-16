extends SceneTree

# Web targeting favours anchors within 45 degrees of where the hero is
# heading and never picks one behind him.

const WorldScript = preload("res://scripts/world.gd")

func _initialize() -> void:
	call_deferred("_run_tests")

func _frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func _run_tests() -> void:
	var world = WorldScript.new()
	root.add_child(world)
	world.crime_spawner.process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(5)
	var tuning = world.swing_tuning

	# Bonus curve: full inside the cone, fading to minus at 90, never behind.
	if not is_equal_approx(world.web_facing_bonus(0.0), tuning.web_facing_cone_bonus):
		_fail("Straight ahead gets the full cone bonus")
		return
	if not is_equal_approx(world.web_facing_bonus(45.0), tuning.web_facing_cone_bonus):
		_fail("The cone edge (45 deg) still gets the full bonus")
		return
	if world.web_facing_bonus(70.0) >= tuning.web_facing_cone_bonus or world.web_facing_bonus(70.0) <= -tuning.web_facing_cone_bonus:
		_fail("Between 45 and 90 deg the bonus fades")
		return
	if world.web_facing_bonus(120.0) != -INF:
		_fail("Anchors behind (beyond 90 deg) are never picked")
		return

	# Mid-air above streets (x = 24 / 72 run between blocks), heading both ways.
	var spots := [Vector3(24.0, 30.0, -150.0), Vector3(24.0, 40.0, -100.0), Vector3(72.0, 35.0, -120.0), Vector3(24.0, 25.0, 100.0)]
	var picks := 0
	var in_cone := 0
	for spot in spots:
		for direction in [Vector3(0.0, 0.0, -1.0), Vector3(0.0, 0.0, 1.0)]:
			world.release_web()
			world.sticky_web_anchor = Vector3.ZERO
			world.sticky_web_body = null
			world.player.global_position = spot
			world.player.velocity = direction * 30.0
			await _frames(2)
			world.player.global_position = spot
			world.player.velocity = direction * 30.0
			var target: Dictionary = world.find_web_target(world.get_aim_screen_position())
			if target.is_empty():
				continue
			picks += 1
			var angle: float = world.web_facing_angle(target["position"], world.get_web_origin(), world.get_web_facing_direction())
			if angle > tuning.web_facing_max_degrees:
				_fail("At %s heading %s the anchor is not behind him (got %.0f deg)" % [spot, direction, angle])
				return
			if angle <= tuning.web_facing_cone_degrees + 0.5:
				in_cone += 1
	if picks < 6 or in_cone * 3 < picks * 2:
		_fail("Most swings find an anchor inside the 45 deg cone (%d of %d picks, %d found)" % [in_cone, picks, picks])
		return
	print("  %d of %d picks inside the 45 deg cone" % [in_cone, picks])

	# The pick depends on where the body is, not on the animated hand's pose.
	world.player.global_position = spots[0]
	world.player.velocity = Vector3(0.0, 0.0, 30.0)
	var steady_pick := Vector3.INF
	var hand: Node3D = world.hand_attachment
	for offset in [Vector3.ZERO, Vector3(0.6, 0.4, 0.5), Vector3(-0.6, -0.4, -0.5)]:
		if hand == null:
			break
		hand.global_position = world.player.global_position + Vector3.UP + offset
		world.sticky_web_anchor = Vector3.ZERO
		world.sticky_web_body = null
		var pick: Dictionary = world.find_web_target(world.get_aim_screen_position())
		if pick.is_empty():
			_fail("The pose check finds an anchor")
			return
		if steady_pick != Vector3.INF and steady_pick.distance_to(pick["position"]) > 0.01:
			_fail("Moving the hand must not change the anchor")
			return
		steady_pick = pick["position"]
		var pick_angle: float = world.web_facing_angle(pick["position"], world.get_rope_physics_origin(), world.get_web_facing_direction())
		if pick_angle > tuning.web_facing_cone_degrees:
			_fail("An anchor outside the cone is only used when the cone is empty (got %.1f deg)" % pick_angle)
			return
	print("  pose check ran: %s" % (steady_pick != Vector3.INF))
	var start := Vector3(24.0, 40.0, -100.0)

	# A sticky target that is now behind him is dropped.
	world.player.global_position = start
	world.player.velocity = Vector3(0.0, 0.0, -30.0)
	var behind: Dictionary = {}
	for candidate in world.web_candidates:
		if world.web_facing_angle(candidate["position"], world.get_web_origin(), Vector3(0, 0, -1)) > 120.0:
			behind = candidate
			break
	if not behind.is_empty():
		world.sticky_web_anchor = behind["position"]
		world.sticky_web_body = behind["body"]
		var pick: Dictionary = world.find_web_target(world.get_aim_screen_position())
		if not pick.is_empty() and Vector3(pick["position"]).distance_to(behind["position"]) < 1.5:
			_fail("A sticky anchor you've swung past is let go")
			return

	print("Web facing tests passed.")
	quit(0)

func _fail(message: String) -> void:
	push_error("Web facing test failed: " + message)
	quit(1)
