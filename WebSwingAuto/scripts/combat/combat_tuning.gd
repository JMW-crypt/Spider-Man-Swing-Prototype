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

@export_group("Lock On")
@export var lock_acquire_range: float = 28.0
@export var lock_break_range: float = 40.0
@export var lock_switch_threshold: float = 0.6
@export var lock_switch_rearm: float = 0.3
@export var lock_camera_yaw_rate: float = 2.2
@export var lock_camera_smoothing: float = 6.0
@export var lock_soft_refresh_time: float = 0.12

@export_group("Web Strike")
@export var web_strike_speed: float = 40.0
@export var web_strike_damage: float = 22.0
@export var web_strike_max_time: float = 1.2
@export var web_strike_contact_distance: float = 1.9
@export var web_strike_bounce_window: float = 0.18
@export var web_strike_bounce_grace: float = 0.08
@export var web_strike_bounce_velocity: float = 20.0
@export var web_strike_bounce_back_speed: float = 8.0
@export var web_strike_bounce_slowmo_time: float = 0.16
@export var web_strike_recoil_speed: float = 6.0
@export var web_strike_recoil_up: float = 9.0
@export var web_strike_chain_damage_bonus: float = 0.25
@export var web_strike_chain_max: int = 4
@export var web_strike_chain_reset_time: float = 1.5
@export var web_strike_guard_damage_scale: float = 0.35
@export var web_strike_guard_recoil: float = 14.0
@export var web_strike_wall_push: float = 12.0
# Swing kick: boost button while swinging with an enemy ahead.
@export var swing_kick_range: float = 26.0
@export var swing_kick_cone_degrees: float = 50.0

@export_group("Forms")
@export var suit_switch_cooldown: float = 0.4
@export var suit_switch_burst_radius: float = 5.0
@export var suit_swap_bonus_window: float = 1.5
@export var suit_swap_damage_multiplier: float = 1.25
@export var suit_tint_time: float = 0.15

@export_group("Surge Form")
@export var surge_damage_multiplier: float = 1.3
@export var surge_armor_threshold: float = 12.0
@export var surge_ground_speed_scale: float = 0.9
@export var whip_lash_cooldown: float = 0.45
@export var multi_yank_count: int = 3
@export var siphon_heal: float = 25.0
@export var siphon_range: float = 3.0
@export var charged_leap_time: float = 0.7
@export var charged_leap_max_scale: float = 1.6
@export var charged_leap_tap_time: float = 0.18
@export var ground_pound_speed: float = 42.0
@export var ground_pound_radius: float = 7.0
@export var ground_pound_damage: float = 26.0
@export var ground_pound_full_height: float = 25.0
@export var ground_pound_min_scale: float = 0.6
@export var ground_pound_max_scale: float = 1.5
@export var surge_web_strike_damage_scale: float = 1.25
@export var surge_strike_shockwave_radius: float = 4.5
@export var surge_landing_shockwave_radius: float = 4.0
@export var surge_landing_shockwave_damage: float = 12.0
