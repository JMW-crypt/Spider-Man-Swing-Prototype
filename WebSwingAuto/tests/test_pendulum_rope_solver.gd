extends SceneTree

const PendulumSolver = preload("res://scripts/traversal/pendulum_rope_solver.gd")
const SolverInterface = preload("res://scripts/traversal/swing_solver.gd")
const TuningResource = preload("res://scripts/traversal/swing_tuning.gd")

func _initialize():
	call_deferred("_run_tests")

func _run_tests():
	var solver: SolverInterface = PendulumSolver.new()
	var tuning = TuningResource.new()

	# Slack rope: no force.
	var slack_delta: Vector3 = solver.calculate_spring_velocity_delta(
		Vector3(0.0, 5.0, 0.0), Vector3(0.0, 5.0, 0.0), 8.0, 0.1, tuning
	)
	if not slack_delta.is_equal_approx(Vector3.ZERO):
		_fail("Slack rope must not pull")
		return

	# Taut rope, slow outward drift: outward speed cancelled, tangent kept.
	var taut_velocity := Vector3(4.0, 1.0, 0.0)
	var taut_delta: Vector3 = solver.calculate_spring_velocity_delta(
		taut_velocity, Vector3(0.0, 10.0, 0.0), 10.0, 0.1, tuning
	)
	if not (taut_velocity + taut_delta).is_equal_approx(Vector3(4.0, 0.0, 0.0)):
		_fail("Taut rope should cancel small outward speed")
		return

	# Snap taut: most of the outward speed becomes swing speed.
	var snap_velocity := Vector3(6.0, 8.0, 0.0)
	var snapped_velocity: Vector3 = snap_velocity + solver.calculate_spring_velocity_delta(
		snap_velocity, Vector3(0.0, 10.0, 0.0), 10.0, 0.1, tuning
	)
	if absf(snapped_velocity.y) > 0.001 or snapped_velocity.length() < 9.0:
		_fail("Snap taut should redirect speed along the tangent")
		return

	# Free pendulum from horizontal for 10 seconds: energy must hold.
	var gravity := 32.0
	var dt := 1.0 / 60.0
	var rope := 20.0
	var position := Vector3(rope, 0.0, 0.0)
	var velocity := Vector3.ZERO
	for i in range(600):
		velocity.y -= gravity * dt
		velocity += solver.calculate_spring_velocity_delta(
			velocity, position, rope, dt, tuning
		)
		position += velocity * dt
		var result: Dictionary = PendulumSolver.project_onto_rope(
			position, velocity, Vector3.ZERO, rope
		)
		position += result["position_correction"]
		velocity = result["velocity"]
	var energy: float = 0.5 * velocity.length_squared() + gravity * position.y
	if absf(energy) > 0.05 * gravity * rope:
		_fail("Pendulum lost or gained more than 5%% energy: %f" % energy)
		return
	if absf(position.length() - rope) > 0.01:
		_fail("Pendulum rope stretched")
		return

	# Body integration: corrected onto the rope, speed preserved. The snap
	# retention applies after the move as well as before it, so ask for all of it.
	tuning.pendulum_snap_tangent_retention = 1.0
	var player := CharacterBody3D.new()
	root.add_child(player)
	player.position = Vector3(12.0, 0.0, 0.0)
	player.velocity = Vector3(3.0, 0.0, 4.0)
	solver.apply_post_move_constraint(
		player, Vector3.ZERO, player.global_position, 10.0, tuning
	)
	if not player.global_position.is_equal_approx(Vector3(10.0, 0.0, 0.0)):
		_fail("Pendulum positional correction")
		return
	if not player.velocity.is_equal_approx(Vector3(0.0, 0.0, 5.0)):
		_fail("Pendulum should rotate velocity onto the tangent and keep speed")
		return

	# With the default 0.8, the same catch keeps 80% of what it redirects.
	tuning.pendulum_snap_tangent_retention = 0.8
	player.position = Vector3(12.0, 0.0, 0.0)
	player.velocity = Vector3(3.0, 0.0, 4.0)
	solver.reset_swing()
	solver.apply_post_move_constraint(
		player, Vector3.ZERO, player.global_position, 10.0, tuning
	)
	if not player.velocity.is_equal_approx(Vector3(0.0, 0.0, 4.8)):
		_fail("Snap retention also applies after the move (got %s)" % player.velocity)
		return

	print("Pendulum rope solver tests passed.")
	quit(0)

func _fail(test_name: String):
	push_error("Pendulum rope solver test failed: " + test_name)
	quit(1)
