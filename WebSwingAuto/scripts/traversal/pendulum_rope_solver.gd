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
#   * A catch that is almost straight away from the anchor has no meaningful
#     tangent. Instead of stopping dead or turning all its speed onto a tiny
#     sideways drift, the line slips: it pays out and brakes the outward speed
#     while gravity and steering bend the path into a swing.
# Both steps resolve a catch through resolve_catch(), so it does not matter
# which side of the slack tolerance the tick happened to start on.
# Gravity does the rest: height -> fall -> speed -> upswing -> height.

# Outward share of the speed that ordinary circular motion picks up in one tick
# (speed * delta / rope_length). Up to the first value speed is fully kept; from
# the second on, the snap retention applies in full.
const STEADY_OUTWARD_SHARE := 0.2
const CATCH_OUTWARD_SHARE := 0.5

var _paying_out := false
var _payout_length := 0.0

func reset_swing() -> void:
	_paying_out = false
	_payout_length = 0.0

func is_paying_out() -> bool:
	return _paying_out

func resolve_rope_length(rope_length: float) -> float:
	return maxf(rope_length, _payout_length) if _paying_out else rope_length

func calculate_spring_velocity_delta(
	velocity: Vector3,
	anchor_to_origin: Vector3,
	rope_length: float,
	delta: float,
	tuning: SwingTuningScript
) -> Vector3:
	var distance: float = anchor_to_origin.length()
	if distance <= 0.01:
		return Vector3.ZERO
	if distance < rope_length - tuning.pendulum_slack_tolerance:
		_paying_out = false
		return Vector3.ZERO
	var outward_direction: Vector3 = anchor_to_origin / distance
	var outward_speed: float = velocity.dot(outward_direction)
	if outward_speed <= 0.0:
		_paying_out = false
		return Vector3.ZERO
	if _paying_out:
		# The slipping line brakes only the speed away from the anchor.
		var braked_speed: float = maxf(
			outward_speed - tuning.pendulum_payout_deceleration * delta, 0.0
		)
		_paying_out = braked_speed > 0.0
		return -outward_direction * (outward_speed - braked_speed)
	if outward_speed <= tuning.pendulum_snap_speed:
		return -outward_direction * outward_speed
	var caught: Vector3 = resolve_catch(velocity, outward_direction, tuning)
	_start_payout_if_slipping(caught, outward_direction, distance)
	return caught - velocity

func apply_post_move_constraint(
	player: CharacterBody3D,
	anchor: Vector3,
	rope_origin: Vector3,
	rope_length: float,
	tuning: SwingTuningScript
) -> void:
	var anchor_to_origin: Vector3 = rope_origin - anchor
	var distance: float = anchor_to_origin.length()
	if _paying_out:
		_payout_length = distance
		return
	if distance > 0.01 and distance > rope_length:
		var outward_direction: Vector3 = anchor_to_origin / distance
		if player.velocity.dot(outward_direction) > 0.0:
			var caught: Vector3 = resolve_catch(player.velocity, outward_direction, tuning)
			_start_payout_if_slipping(caught, outward_direction, distance)
			player.velocity = caught
			if _paying_out:
				return
	# Back onto the rope sphere. Velocity is already along the tangent here.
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

func _start_payout_if_slipping(
	caught: Vector3, outward_direction: Vector3, distance: float
) -> void:
	_paying_out = caught.dot(outward_direction) > 0.01
	_payout_length = distance if _paying_out else 0.0

# Velocity after the rope comes taut. Continuous in every input: the direction
# eases from "unchanged" (straight away from the anchor) to "along the tangent"
# (at the payout angle and beyond), so a tiny drift can only cause a tiny turn.
# Never returns more speed than it was given.
static func resolve_catch(
	velocity: Vector3,
	outward_direction: Vector3,
	tuning: SwingTuningScript
) -> Vector3:
	var speed: float = velocity.length()
	var outward_speed: float = velocity.dot(outward_direction)
	if speed <= 0.01 or outward_speed <= 0.0:
		return velocity
	var retention: float = lerpf(
		1.0,
		clampf(tuning.pendulum_snap_tangent_retention, 0.0, 1.0),
		smoothstep(STEADY_OUTWARD_SHARE, CATCH_OUTWARD_SHARE, outward_speed / speed)
	)
	var tangential: Vector3 = velocity - outward_direction * outward_speed
	var tangential_speed: float = tangential.length()
	var payout_angle: float = deg_to_rad(tuning.pendulum_payout_angle_degrees)
	var rope_angle: float = atan2(tangential_speed, outward_speed)
	if payout_angle <= 0.0 or rope_angle >= payout_angle:
		return redirect_outward_velocity(
			velocity, outward_direction, outward_speed, retention
		)
	if tangential_speed <= 0.0001:
		return velocity
	var turn: float = smoothstep(0.0, payout_angle, rope_angle)
	var caught_angle: float = lerpf(rope_angle, PI * 0.5, turn)
	var caught_speed: float = lerpf(
		speed, lerpf(tangential_speed, speed, retention), turn
	)
	return (
		outward_direction * cos(caught_angle)
		+ tangential / tangential_speed * sin(caught_angle)
	) * caught_speed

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
