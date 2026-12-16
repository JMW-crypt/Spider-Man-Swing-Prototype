class_name WebStrikeMath
extends RefCounted

# Pure helpers for the Web Strike (line strike) and lock-on target
# switching. No scene access, so tests can call these directly.

# Seconds until a body closing at `speed` covers `distance`. A distance already
# inside contact range counts as 0; no speed means it never arrives.
static func time_to_contact(distance: float, speed: float) -> float:
	if speed <= 0.0001:
		return INF
	return maxf(distance, 0.0) / speed

# `seconds_to_contact` is positive before the strike lands and negative after.
# A press counts as a bounce from `window` seconds before contact up to `grace`
# seconds after it. Earlier than that the press is spent.
static func is_in_bounce_window(seconds_to_contact: float, window: float, grace: float) -> bool:
	return seconds_to_contact <= window and seconds_to_contact >= -grace

# Damage multiplier for a strike that is the `chain`th bounce in a row.
static func chain_damage_multiplier(chain: int, bonus_per_bounce: float, max_chain: int) -> float:
	return 1.0 + bonus_per_bounce * float(clampi(chain, 0, maxi(max_chain, 0)))

# Launch velocity after a bounce: up, and away from the target on the ground plane.
static func bounce_velocity(player_position: Vector3, target_position: Vector3, up_speed: float, back_speed: float) -> Vector3:
	var away: Vector3 = player_position - target_position
	away.y = 0.0
	if away.length_squared() < 0.0001:
		away = Vector3.BACK
	return away.normalized() * back_speed + Vector3(0.0, up_speed, 0.0)

# Picks the candidate that lies furthest in `direction` (x right, y up on the
# screen) from the current target, as seen by a camera facing `camera_yaw`.
# Returns an index into candidate_positions, or -1 when nothing lies that way.
static func pick_switch_target(
	current_position: Vector3,
	candidate_positions: Array,
	direction: Vector2,
	camera_yaw: float,
	min_alignment: float = 0.3
) -> int:
	if direction.length_squared() < 0.0001:
		return -1
	var wanted: Vector2 = direction.normalized()
	var camera_right := Vector3(cos(camera_yaw), 0.0, -sin(camera_yaw))
	var camera_forward := Vector3(-sin(camera_yaw), 0.0, -cos(camera_yaw))
	var best := -1
	var best_score := -INF
	for i in range(candidate_positions.size()):
		var offset: Vector3 = Vector3(candidate_positions[i]) - current_position
		offset.y = 0.0
		var screen := Vector2(offset.dot(camera_right), offset.dot(camera_forward))
		var distance: float = screen.length()
		if distance < 0.05:
			continue
		var alignment: float = (screen / distance).dot(wanted)
		if alignment < min_alignment:
			continue
		var score: float = alignment - distance * 0.01
		if score > best_score:
			best_score = score
			best = i
	return best
