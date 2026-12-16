@abstract
class_name SwingSolver
extends Resource

const SwingTuningScript = preload("res://scripts/traversal/swing_tuning.gd")

# The CharacterBody3D remains the sole owner of authoritative velocity.
@abstract
func calculate_spring_velocity_delta(
	velocity: Vector3,
	anchor_to_origin: Vector3,
	rope_length: float,
	delta: float,
	tuning: SwingTuningScript
) -> Vector3

@abstract
func apply_post_move_constraint(
	player: CharacterBody3D,
	anchor: Vector3,
	rope_origin: Vector3,
	rope_length: float,
	tuning: SwingTuningScript
) -> void

# Clears per-swing state. Called whenever a line attaches or lets go.
func reset_swing() -> void:
	pass

# The rope length after this step. Solvers whose line can slip return a longer one.
func resolve_rope_length(rope_length: float) -> float:
	return rope_length

# True while the line is slipping, so nothing else should shorten it.
func is_paying_out() -> bool:
	return false
