extends SceneTree

# The moment a slack line comes taut (GitHub issue #1). Drives the pre-move and
# post-move steps together, the way world.gd does, with no scene or gravity
# unless stated.

const PendulumSolver = preload("res://scripts/traversal/pendulum_rope_solver.gd")
const TuningScript = preload("res://scripts/traversal/swing_tuning.gd")
const GAME_TUNING = preload("res://resources/default_swing_tuning.tres")

const ROPE := 20.0

func _initialize() -> void:
	call_deferred("_run_tests")

# Runs `seconds` of flight on a line anchored at the origin. Returns the final
# state plus the largest one-tick velocity change and the highest speed seen.
func _fly(tuning, start: Vector3, velocity: Vector3, seconds: float, hz: int, gravity: float = 0.0) -> Dictionary:
	var solver = PendulumSolver.new()
	var body := CharacterBody3D.new()
	root.add_child(body)
	body.global_position = start
	body.velocity = velocity
	var length := ROPE
	var dt := 1.0 / float(hz)
	var top_speed := velocity.length()
	var biggest_step := 0.0
	var longest := length
	for i in range(roundi(seconds * hz)):
		var before: Vector3 = body.velocity
		body.velocity.y -= gravity * dt
		body.velocity += solver.calculate_spring_velocity_delta(body.velocity, body.global_position, length, dt, tuning)
		body.global_position += body.velocity * dt
		solver.apply_post_move_constraint(body, Vector3.ZERO, body.global_position, length, tuning)
		length = solver.resolve_rope_length(length)
		longest = maxf(longest, length)
		top_speed = maxf(top_speed, body.velocity.length())
		biggest_step = maxf(biggest_step, (body.velocity - before).length())
	var result := {
		"velocity": body.velocity, "position": body.global_position, "top_speed": top_speed,
		"biggest_step": biggest_step, "rope": length, "longest": longest, "paying_out": solver.is_paying_out(),
	}
	body.free()
	return result

func _run_tests() -> void:
	for tuning in [TuningScript.new(), GAME_TUNING]:
		# The reported cases: 60 m/s straight out, starting on both sides of the
		# slack tolerance, with no drift and with a tiny drift either way.
		for start_x in [19.94, 19.96]:
			for drift in [0.0, 0.1, -0.1]:
				var name := "start %.2f drift %.1f" % [start_x, drift]
				var first: Dictionary = _fly(tuning, Vector3(start_x, 0, 0), Vector3(60, 0, drift), 1.0 / 60.0, 60)
				if first["velocity"].length() < 55.0:
					return _fail("%s: the catch must not stop the player dead (%s)" % [name, first["velocity"]])
				if absf(first["velocity"].z) > 1.0:
					return _fail("%s: a tiny drift must not become a sideways launch (%s)" % [name, first["velocity"]])
				var settled: Dictionary = _fly(tuning, Vector3(start_x, 0, 0), Vector3(60, 0, drift), 1.0, 60)
				if absf(settled["velocity"].z) > 1.0 or settled["paying_out"]:
					return _fail("%s: the line stops slipping without flinging him (%s)" % [name, settled["velocity"]])
				if settled["biggest_step"] > tuning.pendulum_payout_deceleration / 60.0 + 1.0:
					return _fail("%s: braking is spread over ticks (step %.1f)" % [name, settled["biggest_step"]])
				# v^2 / 2a is 12 m at 60 m/s.
				if settled["longest"] > ROPE + 15.0:
					return _fail("%s: the line slips a bounded distance (%.1f)" % [name, settled["longest"]])

		# Same catch whichever side of the slack tolerance the tick starts on.
		for degrees in range(0, 91, 5):
			var angle: float = deg_to_rad(degrees)
			var velocity := Vector3(cos(angle), 0.0, sin(angle)) * 60.0
			var slack: Dictionary = _fly(tuning, Vector3(19.94, 0, 0), velocity, 1.0 / 60.0, 60)
			var taut: Dictionary = _fly(tuning, Vector3(19.96, 0, 0), velocity, 1.0 / 60.0, 60)
			if absf(slack["velocity"].length() - taut["velocity"].length()) > 3.0:
				return _fail("%d deg: both sides of the tolerance keep the same speed (%.1f vs %.1f)" % [
					degrees, slack["velocity"].length(), taut["velocity"].length()])
			if slack["top_speed"] > 60.01 or taut["top_speed"] > 60.01:
				return _fail("%d deg: a catch never adds speed" % degrees)

		# Continuous: a tenth of a degree never changes the outcome by much.
		var previous := Vector3.INF
		for tenth in range(0, 901):
			var angle: float = deg_to_rad(tenth * 0.1)
			var caught: Vector3 = PendulumSolver.resolve_catch(
				Vector3(cos(angle), 0.0, sin(angle)) * 60.0, Vector3.RIGHT, tuning)
			if caught.length() > 60.001:
				return _fail("resolve_catch never adds speed")
			if previous != Vector3.INF and caught.distance_to(previous) > 1.0:
				return _fail("The catch jumps at %.1f degrees (%s to %s)" % [tenth * 0.1, previous, caught])
			previous = caught

	# In game, ordinary catches (45 degrees and shallower) keep all their speed.
	for degrees in [45, 60, 80]:
		var angle: float = deg_to_rad(degrees)
		var kept: Dictionary = _fly(GAME_TUNING, Vector3(19.94, 0, 0), Vector3(cos(angle), 0.0, sin(angle)) * 60.0, 0.5, 60)
		if absf(kept["velocity"].length() - 60.0) > 0.6:
			return _fail("%d deg: an ordinary catch keeps its speed (%.1f)" % [degrees, kept["velocity"].length()])

	# Physics rate: the same catch at 30, 60 and 120 ticks ends within 5%.
	for degrees in [10, 20, 45, 70]:
		var angle: float = deg_to_rad(degrees)
		var speeds: Array[float] = []
		for hz in [30, 60, 120]:
			var run: Dictionary = _fly(GAME_TUNING, Vector3(15, 0, 0), Vector3(cos(angle), 0.0, sin(angle)) * 60.0, 1.0, hz)
			speeds.append(run["velocity"].length())
		if speeds.max() - speeds.min() > 0.05 * speeds.max():
			return _fail("%d deg: speed differs by tick rate %s" % [degrees, speeds])

	# A slipping line under gravity turns into a swing again.
	var swung: Dictionary = _fly(GAME_TUNING, Vector3(19.94, 0, 0), Vector3(60, 0, 0), 1.2, 60, 32.0)
	if swung["paying_out"] or swung["velocity"].length() < 20.0:
		return _fail("After slipping, gravity carries him into a swing (%s)" % swung["velocity"])
	if swung["position"].length() > swung["rope"] + 0.05:
		return _fail("The line holds once it stops slipping")

	# Letting go mid-slip clears the state, so the next line starts fresh.
	var solver = PendulumSolver.new()
	solver.calculate_spring_velocity_delta(Vector3(60, 0, 0), Vector3(20, 0, 0), 20.0, 1.0 / 60.0, GAME_TUNING)
	if not solver.is_paying_out():
		return _fail("A straight-out catch slips")
	solver.reset_swing()
	if solver.is_paying_out() or solver.resolve_rope_length(20.0) != 20.0:
		return _fail("reset_swing clears the slip")

	print("Rope catch tests passed.")
	quit(0)

func _fail(message: String) -> void:
	push_error("Rope catch test failed: " + message)
	quit(1)
