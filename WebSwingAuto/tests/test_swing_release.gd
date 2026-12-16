extends SceneTree

# Timed swing release and swing kick: pure math (release quality, boost, jump
# hold, kick target selection, strike speed) plus the in-world rules: a release
# in the window gets the bigger boost, a pop and a longer float, any other
# release keeps the flat boost, and the boost button kicks an enemy ahead
# instead of boosting.

const WorldScript = preload("res://scripts/world.gd")
const ThugScript = preload("res://scripts/combat/thug.gd")
const ReleaseMath = preload("res://scripts/traversal/swing_release_math.gd")
const KickMath = preload("res://scripts/combat/swing_kick_math.gd")

var world

func _initialize() -> void:
	call_deferred("_run_tests")

func _frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func _velocity_at(degrees: float, speed: float) -> Vector3:
	return Vector3(cos(deg_to_rad(degrees)), sin(deg_to_rad(degrees)), 0.0) * speed

func _spawn_thug(position: Vector3):
	var thug = ThugScript.new()
	world.crime_spawner.add_child(thug)
	thug.setup(world.combat, ThugScript.Kind.BRAWLER, world.crime_spawner.shared, position)
	thug.process_mode = Node.PROCESS_MODE_DISABLED
	return thug

# Puts the hero on the far side of an anchor 30 m up, line out, mid swing.
func _begin_swing(velocity: Vector3) -> void:
	world.player.global_position = Vector3(10.0, 15.0, 0.0)
	world.web_anchor = Vector3(0.0, 30.0, 0.0)
	world.web_active = true
	world.web_zip_active = false
	world.player.velocity = velocity
	world.jump_hold_timer = 0.0

func _run_tests() -> void:
	# ---- Release quality.
	var behind := Vector3(10.0, -14.0, 0.0)  # anchor to player: out past the bottom
	if not is_equal_approx(ReleaseMath.release_quality(_velocity_at(40.0, 20.0), behind), 1.0):
		_fail("The middle of the window is a perfect release")
		return
	var edge: float = ReleaseMath.release_quality(_velocity_at(21.0, 20.0), behind)
	if edge < 0.5 or edge > 0.6:
		_fail("The edge of the window is a weak but valid release (got %.2f)" % edge)
		return
	if ReleaseMath.release_quality(_velocity_at(10.0, 20.0), behind) != 0.0:
		_fail("Too flat is outside the window")
		return
	if ReleaseMath.release_quality(_velocity_at(75.0, 20.0), behind) != 0.0:
		_fail("Too steep is outside the window")
		return
	if ReleaseMath.release_quality(Vector3(17.0, -10.0, 0.0), behind) != 0.0:
		_fail("Falling is never a timed release")
		return
	if ReleaseMath.release_quality(_velocity_at(40.0, 20.0), Vector3(-10.0, -14.0, 0.0)) != 0.0:
		_fail("Rising before the bottom of the arc is not a timed release")
		return
	if ReleaseMath.release_quality(Vector3.ZERO, behind) != 0.0 or ReleaseMath.release_quality(_velocity_at(40.0, 20.0), Vector3.ZERO) != 0.0:
		_fail("Degenerate input is not a timed release")
		return
	if ReleaseMath.release_quality(_velocity_at(40.0, 20.0), behind, 45.0, 60.0) != 0.0:
		_fail("The window is configurable")
		return
	var boosted: Vector3 = ReleaseMath.boosted_velocity(_velocity_at(40.0, 20.0), 1.0, 9.0)
	if not is_equal_approx(boosted.length(), 29.0) or boosted.normalized().dot(_velocity_at(40.0, 1.0)) < 0.9999:
		_fail("The boost adds speed along the velocity")
		return
	if ReleaseMath.boosted_velocity(Vector3(5, 5, 0), 0.0, 9.0) != Vector3(5, 5, 0):
		_fail("No quality, no boost")
		return
	if not is_equal_approx(ReleaseMath.jump_hold_duration(0.4, 0.2, 0.5), 0.5):
		_fail("The float grows with quality")
		return

	# ---- Swing kick target selection.
	var origin := Vector3.ZERO
	var travel := Vector3(0.0, 0.0, -1.0)
	var candidates: Array = [Vector3(0, 0, -10), Vector3(0, 0, 10), Vector3(0, 0, -40), Vector3(9, 0, -10)]
	if KickMath.pick_target(origin, travel, candidates, 26.0, 50.0) != 0:
		_fail("The kick picks the enemy straight ahead")
		return
	if KickMath.pick_target(origin, travel, [Vector3(0, 0, 10)], 26.0, 50.0) != -1:
		_fail("An enemy behind is not kicked")
		return
	if KickMath.pick_target(origin, travel, [Vector3(0, 0, -40)], 26.0, 50.0) != -1:
		_fail("An enemy out of range is not kicked")
		return
	if KickMath.pick_target(origin, travel, [Vector3(20, 0, -10)], 26.0, 50.0) != -1:
		_fail("An enemy outside the cone is not kicked")
		return
	if KickMath.pick_target(origin, travel, [Vector3(20, 0, -10)], 26.0, 80.0) != 0:
		_fail("A wider cone accepts that enemy")
		return
	if KickMath.pick_target(origin, travel, [Vector3(0, 0, -5), Vector3(1, 0, -12)], 26.0, 50.0) != 0:
		_fail("The nearer enemy in line wins ties")
		return
	if KickMath.pick_target(origin, Vector3.ZERO, candidates, 26.0, 50.0) != -1 or KickMath.pick_target(origin, travel, [], 26.0, 50.0) != -1:
		_fail("No direction or no enemies picks nothing")
		return
	if not is_equal_approx(KickMath.strike_speed(60.0, 40.0), 60.0) or not is_equal_approx(KickMath.strike_speed(12.0, 40.0), 40.0):
		_fail("The kick keeps swing speed but never starts below the strike speed")
		return

	# ---- In the world.
	world = WorldScript.new()
	root.add_child(world)
	world.wall_crawl_tuning.enabled = false
	world.crime_spawner.process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(60)
	var tuning = world.swing_tuning
	var combat = world.combat

	# A timed release: bigger boost along the velocity, longer float.
	var before: Vector3 = _velocity_at(40.0, 20.0)
	_begin_swing(before)
	world.apply_release_boost()
	if not is_equal_approx(world.player.velocity.length(), 20.0 + tuning.perfect_release_boost):
		_fail("A timed release adds perfect_release_boost (got %.2f)" % world.player.velocity.length())
		return
	if world.player.velocity.normalized().dot(before.normalized()) < 0.9999:
		_fail("A timed release boosts along the velocity")
		return
	if not is_equal_approx(world.jump_hold_timer, tuning.jump_hold_time + tuning.perfect_release_jump_hold_bonus):
		_fail("A timed release lengthens the jump-hold float")
		return
	# The flat boost does not stack on top.
	if absf(world.player.velocity.x - (before.x + before.normalized().x * tuning.perfect_release_boost)) > 0.01:
		_fail("A timed release replaces the flat boost")
		return

	# Outside the window the flat boost applies unchanged.
	var flat: Vector3 = _velocity_at(5.0, 20.0)
	_begin_swing(flat)
	world.apply_release_boost()
	if absf(world.player.velocity.x - (flat.x + tuning.release_boost_forward)) > 0.01 or absf(world.player.velocity.y - (flat.y + tuning.release_boost_upward)) > 0.01:
		_fail("Outside the window the flat release boost is unchanged")
		return
	if world.jump_hold_timer != 0.0:
		_fail("Outside the window the float is unchanged")
		return

	# A slow release is not boosted at all, timed or not.
	var slow: Vector3 = _velocity_at(40.0, 6.0)
	_begin_swing(slow)
	world.apply_release_boost()
	if not world.player.velocity.is_equal_approx(slow):
		_fail("A slow release is never boosted")
		return

	# Swing kick: an enemy ahead gets kicked, keeping the swing speed.
	for thug in get_nodes_in_group("combat_enemies"):
		thug.queue_free()
	await _frames(2)
	var swing_velocity := Vector3(0.0, 0.0, -60.0)
	_begin_swing(swing_velocity)
	var ahead = _spawn_thug(world.player.global_position + Vector3(0.0, 0.0, -18.0))
	if not combat._try_swing_kick():
		_fail("The kick starts with an enemy ahead in range")
		return
	if world.web_active or combat.control_mode != "web_dive" or combat.strike_target != ahead:
		_fail("The kick releases the line and starts a strike on that enemy")
		return
	if combat._current_strike_speed() < 60.0 - 0.01:
		_fail("The kick inherits the swing speed (got %.1f)" % combat._current_strike_speed())
		return
	combat._set_mode("")
	combat.strike_phase = ""

	# A slow swing still strikes at the normal strike speed.
	_begin_swing(Vector3(0.0, 0.0, -10.0))
	if not combat._try_swing_kick():
		_fail("The kick also works from a slow swing")
		return
	if not is_equal_approx(combat._current_strike_speed(), combat.tuning.web_strike_speed):
		_fail("A slow kick uses at least the normal strike speed")
		return
	combat._set_mode("")
	combat.strike_phase = ""

	# Enemy behind or out of range: no kick, the swing keeps going.
	ahead.global_position = world.player.global_position + Vector3(0.0, 0.0, 18.0)
	_begin_swing(swing_velocity)
	if combat._try_swing_kick() or not world.web_active or combat.control_mode != "":
		_fail("An enemy behind is not kicked and the line stays")
		return
	ahead.global_position = world.player.global_position + Vector3(0.0, 0.0, -80.0)
	if combat._try_swing_kick() or not world.web_active:
		_fail("An enemy out of range is not kicked")
		return
	for thug in get_nodes_in_group("combat_enemies"):
		thug.queue_free()
	await _frames(2)
	if combat._try_swing_kick() or not world.web_active:
		_fail("With no enemy there is no kick (the speed boost applies)")
		return
	world.web_active = false

	Engine.time_scale = 1.0
	print("Swing release tests passed.")
	quit(0)

func _fail(message: String) -> void:
	Engine.time_scale = 1.0
	push_error("Swing release test failed: " + message)
	quit(1)
