class_name SwingKickMath
extends RefCounted

# Pure helpers for the swing kick (boost button while swinging with an enemy
# ahead). No scene access, so tests can call these directly.

# Picks the candidate inside `max_range` and inside `cone_degrees` of the
# direction of travel. Prefers the one most in line, then the nearer one.
# Returns an index into candidate_positions, or -1 when nothing qualifies.
static func pick_target(
	origin: Vector3,
	travel_direction: Vector3,
	candidate_positions: Array,
	max_range: float,
	cone_degrees: float
) -> int:
	if travel_direction.length_squared() < 0.0001 or max_range <= 0.0:
		return -1
	var forward: Vector3 = travel_direction.normalized()
	var min_alignment: float = cos(deg_to_rad(clampf(cone_degrees, 0.0, 180.0)))
	var best := -1
	var best_score := -INF
	for index in range(candidate_positions.size()):
		var to: Vector3 = candidate_positions[index] - origin
		var distance: float = to.length()
		if distance > max_range:
			continue
		var alignment: float = 1.0 if distance < 0.01 else to.dot(forward) / distance
		if alignment < min_alignment:
			continue
		var score: float = alignment - 0.5 * distance / max_range
		if score > best_score:
			best_score = score
			best = index
	return best

# A kick keeps the swing's speed but never starts slower than a normal strike.
static func strike_speed(swing_speed: float, base_strike_speed: float) -> float:
	return maxf(swing_speed, base_strike_speed)
