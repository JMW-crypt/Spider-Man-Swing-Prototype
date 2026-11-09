class_name PendulumRopeSolver
extends "res://scripts/traversal/swing_solver.gd"

# Inextensible-rope pendulum solver.
#
# The legacy solver models the web as a soft spring capped at max_spring_force.
# At speed the spring saturates, the rope over-stretches, and the hard post-move
# correction deletes outward velocity every tick, which bleeds momentum fast.
#
# This solver treats the web as a rigid rope instead:
#   * Before the move, a taut rope cancels outward radial velocity (rope tension).
#     A sudden "snap taut" above pendulum_snap_speed is partly redirected along
#     the swing tangent instead of being deleted, so attaching never kills speed.
#   * After the move, the body is pulled back onto the rope sphere (with
#     move_and_collide, so it never tunnels into buildings) and its velocity is
#     rotated to the new tangent while keeping its speed. That rotation is exact
#     circular motion, so the arc itself does not lose energy.
# Gravity does the rest: height -> fall -> speed -> upswing -> height.

func calculate_spring_velocity_delta(
	velocity: Vector3,
	anchor_to_origin: Vector3,
	rope_length: float,
	_delta: float,
	tuning: SwingTuningScript
) -> Vector3:
	var distance: float = anchor_to_origin.length()
	if distance <= 0.01:
		return Vector3.ZERO
	if distance < rope_length - tuning.pendulum_slack_tolerance:
		return Vector3.ZERO
	var outward_direction: Vector3 = anchor_to_origin / distance
	var outward_speed: float = velocity.dot(outward_direction)
	if outward_speed <= 0.0:
		return Vector3.ZERO
	var retention: float = (
		tuning.pendulum_snap_tangent_retention
		if outward_speed > tuning.pendulum_snap_speed
		else 0.0
	)
	return redirect_outward_velocity(
		velocity,
		outward_direction,
		outward_speed,
		retention
	) - velocity

func apply_post_move_constraint(
	player: CharacterBody3D,
	anchor: Vector3,
	rope_origin: Vector3,
	rope_length: float,
	_tuning: SwingTuningScript
) -> void:
	var result: Dictionary = project_onto_rope(
		rope_origin,
		player.velocity,
		anchor,
		rope_length
	)
	var correction: Vector3 = result["position_correction"]
	if correction.length_squared() > 0.0:
		player.move_and_collide(correction)
	player.velocity = result["velocity"]

# Pure math, kept static so tests can simulate a pendulum without physics.
static func project_onto_rope(
	rope_origin: Vector3,
	velocity: Vector3,
	anchor: Vector3,
	rope_length: float
) -> Dictionary:
	var anchor_to_origin: Vector3 = rope_origin - anchor
	var distance: float = anchor_to_origin.length()
	var result := {
		"position_correction": Vector3.ZERO,
		"velocity": velocity
	}
	if distance <= 0.01:
		return result
	var rope_error: float = distance - rope_length
	if rope_error <= 0.0:
		return result
	var outward_direction: Vector3 = anchor_to_origin / distance
	result["position_correction"] = -outward_direction * rope_error
	var outward_speed: float = velocity.dot(outward_direction)
	if outward_speed > 0.0:
		result["velocity"] = redirect_outward_velocity(
			velocity,
			outward_direction,
			outward_speed,
			1.0
		)
	return result

# Removes the outward component of velocity. retention 0 keeps only the
# tangential speed; retention 1 keeps the full speed, now along the tangent.
static func redirect_outward_velocity(
	velocity: Vector3,
	outward_direction: Vector3,
	outward_speed: float,
	retention: float
) -> Vector3:
	var tangential: Vector3 = velocity - outward_direction * outward_speed
	var tangential_speed: float = tangential.length()
	if tangential_speed <= 0.01:
		return tangential
	var target_speed: float = lerpf(
		tangential_speed,
		velocity.length(),
		clampf(retention, 0.0, 1.0)
	)
	return tangential / tangential_speed * target_speed
