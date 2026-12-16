class_name SwingTuning
extends Resource

# Speeds use Godot units/second, accelerations and forces use units/second^2,
# distances use Godot units, and the wheel rotation step is in degrees.
@export var ground_speed: float = 24.0
@export var air_speed: float = 28.0
@export var ground_acceleration: float = 60.0
@export var air_acceleration: float = 14.0
@export var jump_force: float = 26.0
@export var gravity: float = 32.0

@export var web_range: float = 300.0
@export var web_assist_radius: float = 60.0
@export var web_min_anchor_height: float = 5.0
@export var web_candidate_limit: int = 24
@export var web_visibility_margin: float = 0.25
@export var web_screen_sample_radius: float = 14.0
@export var web_target_refresh_interval: float = 0.15
@export var score_height_weight: float = 0.20
@export var score_forward_weight: float = 0.25
@export var score_momentum_weight: float = 0.30
@export var score_distance_weight: float = 0.25
@export var direct_aim_score_tolerance: float = 0.18
# Facing cone: anchors within web_facing_cone_degrees of where the hero is
# heading get web_facing_cone_bonus; between the cone and
# web_facing_max_degrees they fade to -web_facing_cone_bonus; beyond that
# (behind him) they're never picked. Stops grabs on buildings behind you or
# ones you've already swung past. (The deliberate rear web shot is separate.)
@export var web_facing_cone_degrees: float = 45.0
@export var web_facing_max_degrees: float = 90.0
@export var web_facing_cone_bonus: float = 0.6
# Below this horizontal speed "facing" is the body's facing, above it the
# direction of travel.
@export var web_facing_velocity_speed: float = 4.0
@export var web_climb_speed: float = 22.0

@export var spring_strength: float = 20.0
@export var spring_damping: float = 5.0
@export var max_spring_force: float = 115.0
@export var rope_safety_stretch: float = 1.5
@export var swing_forward_force: float = 30.0
@export var swing_side_force: float = 42.0
@export var swing_reverse_force: float = 24.0
@export var max_swing_speed: float = 82.0
@export var web_attach_yank_impulse: float = 12.0
@export var min_rope_length: float = 7.0
@export var web_zip_acceleration: float = 90.0
@export var web_zip_max_speed: float = 70.0
@export var web_zip_arrival_distance: float = 2.0

@export var camera_wheel_rotation_step: float = 15.0
@export var camera_yaw_follow_smoothing: float = 7.5
@export var camera_diagonal_yaw_enabled: bool = true
@export var camera_diagonal_yaw_speed_degrees: float = 75.0
@export var camera_diagonal_yaw_acceleration_degrees: float = 180.0
@export var camera_diagonal_yaw_deceleration_degrees: float = 240.0
@export var camera_diagonal_yaw_max_velocity_degrees: float = 75.0
@export_range(0.0, 1.0, 0.01) var camera_diagonal_yaw_min_forward_input: float = 0.5
@export_range(0.0, 1.0, 0.01) var camera_diagonal_yaw_min_lateral_input: float = 0.5
# Left-stick diagonals nudge the camera only while swinging; on foot and in the
# air the left stick moves the character and never turns the camera.
@export var camera_diagonal_yaw_allowed_states: PackedStringArray = PackedStringArray([
	"web_attached"
])
@export var character_turn_speed: float = 1.2
@export var default_camera_distance: float = 14.0
@export var default_camera_height: float = 3.5
@export var default_camera_pitch: float = 0.0
@export var camera_position_smoothing: float = 10.0
@export var camera_collision_margin: float = 0.5
@export var camera_minimum_height: float = 0.75
@export var camera_look_height: float = 1.0
@export var camera_base_fov: float = 82.0
@export var camera_speed_fov_increase: float = 10.0
@export var camera_fov_full_speed: float = 82.0
@export var camera_fov_smoothing: float = 3.5
@export var camera_look_ahead_time: float = 0.16
@export var camera_look_ahead_max_distance: float = 5.0
@export var camera_bank_max_degrees: float = 8.0
@export var camera_bank_turn_rate_scale: float = 0.30
@export var camera_bank_swing_weight: float = 0.22
@export var camera_bank_smoothing: float = 4.0

@export_group("Pendulum Rope")
# Rope counts as taut within this distance of its length (units).
@export var pendulum_slack_tolerance: float = 0.05
# Outward speed (units/s) above which the rope "snaps" taut and redirects
# speed along the swing instead of only cancelling it.
@export var pendulum_snap_speed: float = 3.0
# 0 = a snap-taut deletes outward speed, 1 = all of it becomes swing speed.
@export_range(0.0, 1.0, 0.01) var pendulum_snap_tangent_retention: float = 0.8
# Catches closer to straight away from the anchor than this (degrees between the
# velocity and the rope) slip instead of snapping: the line pays out and brakes
# you, so you are neither stopped dead nor flung along a tiny sideways drift.
# 0 turns slipping off.
@export_range(0.0, 60.0, 1.0) var pendulum_payout_angle_degrees: float = 30.0
# How hard a slipping line brakes the speed away from the anchor (units/s^2).
@export var pendulum_payout_deceleration: float = 150.0
# Height of the rope's physics attachment above the body origin. Physics uses
# this fixed point so hand animation can't jitter the rope; the drawn web
# still starts at the animated hand.
@export var rope_attach_height: float = 1.2
# Above max_swing_speed, bleed speed at this rate instead of hard clamping.
# 0 restores the legacy hard clamp.
@export var overspeed_deceleration: float = 40.0

@export_group("Swing Release")
# Small launch on a deliberate left-mouse release, only while moving fast and
# not plummeting. Set both to 0 to disable.
@export var release_boost_min_speed: float = 12.0
@export var release_boost_forward: float = 3.0
@export var release_boost_upward: float = 4.0
# Timed release: letting go past the bottom of the arc while rising between
# these angles above horizontal replaces the flat boost with a bigger one along
# the velocity, plus a slightly longer jump-hold float.
@export var perfect_release_min_degrees: float = 20.0
@export var perfect_release_max_degrees: float = 60.0
@export var perfect_release_boost: float = 9.0
@export var perfect_release_jump_hold_bonus: float = 0.25

@export_group("Swing Extras")
# Tap punch (E) while swinging for a burst of speed.
@export var swing_speed_boost: float = 11.0
@export var swing_speed_boost_cooldown: float = 0.8
# Holding Space after a jump lowers gravity while rising, for a higher jump.
@export var jump_hold_time: float = 0.38
@export_range(0.0, 1.0, 0.01) var jump_hold_gravity_scale: float = 0.45
# The rope shortens so your feet stay this far above the street at the bottom of the arc.
@export var swing_ground_clearance: float = 2.5
@export var rope_auto_shorten_speed: float = 16.0
# Score bonus that keeps the current web target from flickering away.
@export var web_target_stickiness: float = 0.12

@export_group("Line Zip")
# L2+R2 (or double-click): forward burst toward where the camera faces.
@export var web_zip_cooldown: float = 0.35
@export var web_zip_burst_speed: float = 30.0

@export_group("Controller Camera")
@export var camera_stick_yaw_speed: float = 2.6
@export var camera_stick_pitch_speed: float = 1.4
# How far the right stick can tilt the camera up/down from the default angle.
@export var camera_stick_pitch_limit: float = 0.3
# How quickly the camera drifts back behind the hero after you let go of the stick.
@export var camera_recenter_speed: float = 1.2
# While swinging, touching the right stick gives you the on-foot camera (same
# turn rate and smoothing, no follow, no drift back) until the stick has been
# idle this long; then the swing auto-follow takes over again.
@export var camera_swing_manual_hold: float = 2.5

@export_group("Camera Framing")
# The camera sits up high and looks down, about 20 degrees while swinging and
# about 30 in street fights, so you read the street and the crowd.
@export var camera_ground_pitch: float = 0.16
@export var camera_swing_pitch: float = 0.26
@export var camera_combat_pitch: float = 0.40
@export var camera_combat_distance: float = 9.0
@export var camera_swing_distance: float = 8.5
@export var camera_swing_yaw_smoothing: float = 3.0
@export var camera_pitch_smoothing: float = 2.5
# Upper limit for the camera's downward pitch (radians); auto pitch plus the
# right stick can't go past it.
@export var camera_max_pitch: float = 0.75

@export_group("Camera Shake")
# Short trauma-based jolts on hard landings and heavy hits Shake is
# applied on top of the finished camera, so framing and control are untouched.
@export var camera_shake_enabled := true
@export var camera_shake_decay: float = 1.9           # trauma lost per second
@export var camera_shake_frequency: float = 26.0
@export var camera_shake_max_degrees: float = 2.4     # at full trauma
@export var camera_shake_max_offset: float = 0.22     # metres, mostly vertical
# Landing from a fall faster than this shakes (a normal jump lands at ~22 m/s).
@export var landing_shake_min_fall_speed: float = 26.0
@export var landing_shake_full_fall_speed: float = 60.0
@export var landing_shake_trauma: float = 0.9
@export var heavy_hit_shake_trauma: float = 0.42
@export var player_hurt_shake_trauma: float = 0.38
@export var camera_combat_radius: float = 16.0
# Wall crawl: pull in close, look down the wall from above and off to one
# side, so the wall reads in perspective instead of as a flat backdrop.
@export var camera_wall_distance: float = 5.5
@export var camera_wall_pitch: float = 0.48
@export var camera_wall_side_angle: float = 0.4
@export var camera_wall_look_ahead_scale: float = 0.3
@export var camera_wall_position_smoothing: float = 12.0
