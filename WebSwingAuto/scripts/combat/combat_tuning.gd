class_name CombatTuning
extends Resource

@export_group("Player")
@export var player_max_health: float = 100.0
@export var health_regen_delay: float = 4.0
@export var health_regen_per_second: float = 7.0
@export var hurt_stun_time: float = 0.28
@export var hurt_invulnerability: float = 0.6

@export_group("Targeting")
@export var melee_target_range: float = 7.0
@export var air_target_range: float = 6.0
@export var web_target_range: float = 22.0
@export var web_dive_range: float = 28.0
@export var grab_range: float = 2.6
@export var melee_reach: float = 2.5
@export var max_lunge_speed: float = 32.0

@export_group("Combos")
@export var input_buffer_time: float = 0.28
@export var combo_reset_time: float = 2.2
@export var air_hover_velocity: float = 1.2
@export var launcher_follow_window: float = 0.7
@export var hitstop_light: float = 0.045
@export var hitstop_heavy: float = 0.09

@export_group("Web Attacks")
@export var web_shot_amount: float = 0.36
@export var web_shot_cooldown: float = 0.22
@export var web_combo_hold_window: float = 0.22
@export var yank_speed: float = 28.0
@export var web_dive_speed: float = 36.0
@export var throw_speed: float = 22.0

@export_group("Dodge")
@export var dodge_speed: float = 15.0
@export var dodge_time: float = 0.22
@export var dodge_invulnerability: float = 0.38
@export var dodge_cooldown: float = 0.35
@export var perfect_dodge_window: float = 0.38
@export var perfect_dodge_time_scale: float = 0.4
@export var perfect_dodge_slow_time: float = 0.45
@export var counter_damage_multiplier: float = 1.5
@export var counter_window: float = 1.6

@export_group("Enemies")
@export var max_simultaneous_attackers: int = 2
@export var enemy_aggro_range: float = 30.0
@export var enemy_gravity: float = 32.0
@export var knockdown_time: float = 3.2
@export var webbed_time: float = 4.5
@export var web_decay_per_second: float = 0.07
