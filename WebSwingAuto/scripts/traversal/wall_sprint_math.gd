class_name WallSprintMath
extends RefCounted

# Pure helpers for the wall sprint (hold the dodge button on a wall with stick
# input). No scene access, so tests can call these directly.

# A sprint needs the button held and enough stick input.
static func is_sprinting(button_held: bool, input: Vector2, min_input: float) -> bool:
	return button_held and input.length() >= min_input

# Target tangent velocity for a sprint: the stick mapped onto the wall plane at
# a flat sprint speed (unlike a crawl, which has separate lateral and vertical
# limits).
static func target_velocity(wall_right: Vector3, wall_up: Vector3, input: Vector2, speed: float) -> Vector3:
	var direction: Vector3 = wall_right * input.x + wall_up * input.y
	if direction.length_squared() < 0.0001:
		return Vector3.ZERO
	return direction.normalized() * speed

# Velocity when running off the top of a wall. A plain crest hop uses a fixed
# lift; a sprint keeps the upward speed it already had (never less than
# `min_up`) and carries more speed over the edge.
static func vault_velocity(
	upward_speed: float,
	over_direction: Vector3,
	sprinting: bool,
	normal_forward: float,
	normal_up: float,
	sprint_forward: float,
	sprint_min_up: float
) -> Vector3:
	if sprinting:
		return over_direction * sprint_forward + Vector3.UP * maxf(upward_speed, sprint_min_up)
	return over_direction * normal_forward + Vector3.UP * maxf(upward_speed, normal_up)
