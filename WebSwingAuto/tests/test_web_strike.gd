extends SceneTree

# Web Strike: pure math (bounce window, chain, target switching, bounce
# velocity) plus the in-world rules: a timed press bounces and chains, an early
# or missing press does not, and bruisers guard an unbounced strike only.

const WorldScript = preload("res://scripts/world.gd")
const ThugScript = preload("res://scripts/combat/thug.gd")
const Facing = preload("res://scripts/presentation/presentation_facing.gd")
const StrikeMath = preload("res://scripts/combat/web_strike_math.gd")

const DT := 1.0 / 60.0

var world

func _initialize() -> void:
	call_deferred("_run_tests")

func _frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func _spawn_thug(offset: Vector3, kind: int = ThugScript.Kind.BRAWLER):
	var thug = ThugScript.new()
	world.crime_spawner.add_child(thug)
	thug.setup(world.combat, kind, world.crime_spawner.shared, world.player.global_position + offset)
	thug.process_mode = Node.PROCESS_MODE_DISABLED  # Hold still for the test.
	return thug

func _ahead(distance: float) -> Vector3:
	return Facing.forward_for_yaw(world.character_heading_yaw) * distance

# Flies one Web Strike by calling the controller directly. `presses` are
# seconds-to-contact at which Space is pressed; -1 presses during the contact hold.
func _fly(thug, presses: Array) -> void:
	var combat = world.combat
	combat.start_web_strike(thug)
	var remaining: Array = presses.duplicate()
	var guard := 0
	while combat.control_mode == "web_dive" and guard < 900:
		guard += 1
		if not remaining.is_empty():
			var when: float = remaining[0]
			if when >= 0.0 and combat.strike_phase == "flight" and combat._strike_seconds_to_contact() <= when:
				combat.try_bounce()
				remaining.pop_front()
			elif when < 0.0 and combat.strike_phase == "contact":
				combat.try_bounce()
				remaining.pop_front()
		combat.apply_controlled_movement(DT)
		world.player.global_position += world.player.velocity * DT

func _run_tests() -> void:
	# ---- Pure math.
	if not is_equal_approx(StrikeMath.time_to_contact(40.0, 20.0), 2.0):
		_fail("time_to_contact is distance over speed")
		return
	if StrikeMath.time_to_contact(-1.0, 20.0) != 0.0 or StrikeMath.time_to_contact(5.0, 0.0) != INF:
		_fail("time_to_contact clamps negative distance and handles zero speed")
		return
	if not StrikeMath.is_in_bounce_window(0.1, 0.18, 0.08) or not StrikeMath.is_in_bounce_window(0.18, 0.18, 0.08):
		_fail("A press inside the window bounces")
		return
	if StrikeMath.is_in_bounce_window(0.3, 0.18, 0.08):
		_fail("A press earlier than the window does not bounce")
		return
	if not StrikeMath.is_in_bounce_window(-0.05, 0.18, 0.08) or StrikeMath.is_in_bounce_window(-0.12, 0.18, 0.08):
		_fail("The grace period after contact still bounces, then expires")
		return
	if not is_equal_approx(StrikeMath.chain_damage_multiplier(0, 0.25, 4), 1.0):
		_fail("No chain, no bonus")
		return
	if not is_equal_approx(StrikeMath.chain_damage_multiplier(2, 0.25, 4), 1.5):
		_fail("Each bounce adds the chain bonus")
		return
	if not is_equal_approx(StrikeMath.chain_damage_multiplier(9, 0.25, 4), 2.0):
		_fail("The chain bonus is capped at chain_max")
		return
	var bounce: Vector3 = StrikeMath.bounce_velocity(Vector3(0, 1, 0), Vector3(0, 1, -5), 20.0, 8.0)
	if not is_equal_approx(bounce.y, 20.0) or bounce.z <= 0.0 or not is_equal_approx(Vector2(bounce.x, bounce.z).length(), 8.0):
		_fail("Bounce launches up and away from the target")
		return
	# Camera yaw 0 looks down -Z: screen right is +X.
	var origin := Vector3.ZERO
	var candidates: Array = [Vector3(6, 0, 0), Vector3(-6, 0, 0), Vector3(0, 0, -8)]
	if StrikeMath.pick_switch_target(origin, candidates, Vector2(1, 0), 0.0) != 0:
		_fail("Flick right picks the enemy on the right")
		return
	if StrikeMath.pick_switch_target(origin, candidates, Vector2(-1, 0), 0.0) != 1:
		_fail("Flick left picks the enemy on the left")
		return
	if StrikeMath.pick_switch_target(origin, candidates, Vector2(0, 1), 0.0) != 2:
		_fail("Flick up picks the enemy further away")
		return
	if StrikeMath.pick_switch_target(origin, [Vector3(-6, 0, 0)], Vector2(1, 0), 0.0) != -1:
		_fail("No enemy in that direction means no switch")
		return
	# Turning the camera 90 degrees left (yaw +PI/2) puts -Z on the screen's right.
	if StrikeMath.pick_switch_target(origin, [Vector3(0, 0, -6), Vector3(6, 0, 0)], Vector2(1, 0), PI * 0.5) != 0:
		_fail("Target switching follows the camera yaw")
		return

	# ---- In the world.
	world = WorldScript.new()
	root.add_child(world)
	world.wall_crawl_tuning.enabled = false
	world.crime_spawner.process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(60)
	var combat = world.combat
	var tuning = world.combat_tuning

	# A timed press bounces: chain +1, jumps restored, launched up, thug knocked down.
	var first = _spawn_thug(_ahead(14.0))
	var health_before: float = first.health
	world.jumps_remaining = 0
	_fly(first, [0.08])
	combat.hitstop_end_msec = 0
	combat.slowmo_end_msec = 0
	if combat.strike_chain != 1:
		_fail("A bounced strike increments the chain (got %d)" % combat.strike_chain)
		return
	if first.state != ThugScript.State.THROWN:
		_fail("A bounced strike knocks the thug down")
		return
	var bounced_damage: float = health_before - first.health
	if not is_equal_approx(bounced_damage, tuning.web_strike_damage * (1.0 + tuning.web_strike_chain_damage_bonus)):
		_fail("The first bounce does chain-1 damage (got %.2f)" % bounced_damage)
		return
	if world.player.velocity.y < tuning.web_strike_bounce_velocity - 0.01 or world.jumps_remaining != 2:
		_fail("A bounce launches upward and restores both jumps")
		return
	if combat.control_mode != "":
		_fail("The strike ends after the hit")
		return

	# The next strike prefers a different enemy, and the chain keeps growing.
	world.player.global_position = first.global_position - _ahead(5.0) + Vector3(0, 2, 0)
	world.character_heading_yaw = Facing.yaw_for_forward(_ahead(1.0))
	var second = _spawn_thug(_ahead(18.0))
	if combat.pick_strike_target() != second:
		_fail("After a bounce the next strike avoids the enemy just hit")
		return
	var second_health: float = second.health
	_fly(second, [0.1])
	combat.hitstop_end_msec = 0
	combat.slowmo_end_msec = 0
	if combat.strike_chain != 2:
		_fail("A second bounce chains (got %d)" % combat.strike_chain)
		return
	if not is_equal_approx(second_health - second.health, tuning.web_strike_damage * (1.0 + 2.0 * tuning.web_strike_chain_damage_bonus)):
		_fail("The second bounce does chain-2 damage")
		return

	# No press: a normal hit, small recoil, chain resets.
	var third = _spawn_thug(_ahead(16.0))
	var third_health: float = third.health
	_fly(third, [])
	combat.hitstop_end_msec = 0
	combat.slowmo_end_msec = 0
	if combat.strike_chain != 0:
		_fail("A strike without a bounce resets the chain")
		return
	if not is_equal_approx(third_health - third.health, tuning.web_strike_damage):
		_fail("An unbounced strike does base damage")
		return
	if world.player.velocity.y > tuning.web_strike_bounce_velocity - 1.0:
		_fail("An unbounced strike only recoils")
		return

	# Early press: the bounce is spent, even if pressed again inside the window.
	var fourth = _spawn_thug(_ahead(26.0))
	_fly(fourth, [0.6, 0.08])
	combat.hitstop_end_msec = 0
	combat.slowmo_end_msec = 0
	if combat.strike_chain != 0:
		_fail("An early press is spent: no bounce")
		return

	# Pressing just after contact (grace) still bounces.
	var fifth = _spawn_thug(_ahead(15.0))
	_fly(fifth, [-1.0])
	combat.hitstop_end_msec = 0
	combat.slowmo_end_msec = 0
	if combat.strike_chain != 1:
		_fail("A press within the grace period after contact bounces")
		return

	# Taking a hit resets the chain.
	combat.invulnerable = 0.0
	combat.player_take_hit(5.0, world.player.global_position + Vector3(1, 0, 0))
	if combat.strike_chain != 0:
		_fail("Taking a hit resets the strike chain")
		return
	combat._set_mode("")
	combat.invulnerable = 0.0

	# Bruisers guard an unbounced strike but a bounce breaks the guard.
	world.player.velocity = Vector3.ZERO
	var guard_bruiser = _spawn_thug(_ahead(14.0), ThugScript.Kind.BRUISER)
	var bruiser_health: float = guard_bruiser.health
	_fly(guard_bruiser, [])
	combat.hitstop_end_msec = 0
	if guard_bruiser.state == ThugScript.State.THROWN or guard_bruiser.state == ThugScript.State.KNOCKDOWN:
		_fail("A bruiser guards an unbounced strike (no knockdown)")
		return
	var chip: float = bruiser_health - guard_bruiser.health
	if chip <= 0.0 or chip >= tuning.web_strike_damage * 0.9:
		_fail("A guarded strike does reduced damage (got %.2f)" % chip)
		return
	if not guard_bruiser.last_hit_guarded:
		_fail("The bruiser reports the guard")
		return
	if Vector2(world.player.velocity.x, world.player.velocity.z).length() < tuning.web_strike_guard_recoil - 0.1:
		_fail("A guarded strike recoils the player farther")
		return
	world.player.velocity = Vector3.ZERO
	var break_bruiser = _spawn_thug(_ahead(14.0), ThugScript.Kind.BRUISER)
	_fly(break_bruiser, [0.08])
	combat.hitstop_end_msec = 0
	combat.slowmo_end_msec = 0
	if break_bruiser.state != ThugScript.State.THROWN:
		_fail("A bounced strike breaks the bruiser's guard")
		return

	# Web Strike starts from a swing (the web is released) and from a wall (pushed
	# off the wall normal); with nobody to hit it starts nothing.
	combat._set_mode("")
	world.player.velocity = Vector3(0, 3, 0)
	world.web_active = true
	var swing_target = _spawn_thug(_ahead(10.0))
	world.web_active = true
	if not combat.start_web_strike_from_traversal() or world.web_active or combat.control_mode != "web_dive":
		_fail("Web Strike from a swing releases the web and starts")
		return
	if combat.strike_target != swing_target and combat.strike_target == null:
		_fail("The swing strike has a target")
		return
	combat._set_mode("")
	combat.strike_phase = ""
	var wall_normal := Vector3(0.0, 0.0, 1.0)
	world.wall_crawl_controller.mode = world.wall_crawl_controller.Mode.WALL_CRAWL
	world.wall_crawl_controller.wall_normal = wall_normal
	if not world.wall_crawl_controller.active:
		_fail("Test setup: wall crawl is active")
		return
	if not combat.start_web_strike_from_traversal():
		_fail("Web Strike from a wall starts")
		return
	if world.wall_crawl_controller.active or combat.control_mode != "web_dive":
		_fail("Web Strike from a wall exits wall traversal")
		return
	if combat.strike_push.dot(wall_normal) < tuning.web_strike_wall_push - 0.01:
		_fail("Web Strike from a wall pushes off the wall normal")
		return
	combat._set_mode("")
	combat.strike_phase = ""
	for thug in get_nodes_in_group("combat_enemies"):
		thug.queue_free()
	await _frames(2)
	world.web_active = true
	if combat.start_web_strike_from_traversal() or not world.web_active:
		_fail("With no enemy the traversal strike does nothing and keeps the swing")
		return
	world.web_active = false

	Engine.time_scale = 1.0
	print("Web strike tests passed.")
	quit(0)

func _fail(message: String) -> void:
	Engine.time_scale = 1.0
	push_error("Web strike test failed: " + message)
	quit(1)
