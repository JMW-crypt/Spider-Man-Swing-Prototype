class_name SwingReleaseMath
extends RefCounted

# Pure helpers for the timed swing release. No scene access, so tests can call
# these directly.

# Quality of letting go of a swing, 0..1. Zero means "not a timed release".
# Needs the body to be past the bottom of the arc (moving away from the point
# directly under the anchor) and rising, with the velocity between
# `min_degrees` and `max_degrees` above horizontal. Inside the window quality
# runs from 0.5 at the edges to 1.0 in the middle.
static func release_quality(
	velocity: Vector3,
	anchor_to_player: Vector3,
	min_degrees: float = 20.0,
	max_degrees: float = 60.0
) -> float:
	var speed: float = velocity.length()
	if speed < 0.0001 or max_degrees <= min_degrees:
		return 0.0
	if velocity.y <= 0.0:
		return 0.0
	var side := Vector2(anchor_to_player.x, anchor_to_player.z)
	var travel := Vector2(velocity.x, velocity.z)
	if side.length_squared() < 0.0001 or travel.length_squared() < 0.0001:
		return 0.0
	# Past the bottom: still travelling outward on the same side as the player.
	if side.dot(travel) <= 0.0:
		return 0.0
	var elevation: float = rad_to_deg(asin(clampf(velocity.y / speed, -1.0, 1.0)))
	if elevation < min_degrees or elevation > max_degrees:
		return 0.0
	var middle: float = (min_degrees + max_degrees) * 0.5
	var half_width: float = (max_degrees - min_degrees) * 0.5
	var closeness: float = 1.0 - absf(elevation - middle) / half_width
	return 0.5 + 0.5 * clampf(closeness, 0.0, 1.0)

# Velocity after a timed release: the speed grows by `boost * quality` along
# the velocity direction.
static func boosted_velocity(velocity: Vector3, quality: float, boost: float) -> Vector3:
	var speed: float = velocity.length()
	if speed < 0.0001 or quality <= 0.0:
		return velocity
	return velocity + velocity / speed * boost * clampf(quality, 0.0, 1.0)

# Length of the held-jump float after the release.
static func jump_hold_duration(base: float, bonus: float, quality: float) -> float:
	return base + bonus * clampf(quality, 0.0, 1.0)
