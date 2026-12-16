class_name SurgeMoves
extends RefCounted

# Surge-form (heavy cable-whip) move tables, in the same dictionary format as
# CombatController.GROUND_STRING. Extra keys understood by the controller:
#   area         hits everything in reach in front (cone)
#   radial       with area: hits everything around the player
#   reach_bonus  extra metres of reach for area moves
#   pose         pose/clip name for the presentation (the move name is unique)
#   follow_leap  allows the launcher follow-up leap after this move

const STRING: Array[Dictionary] = [
	{"name": "whip_swipe", "pose": "jab", "damage": 12.0, "startup": 0.16, "active": 0.08, "recovery": 0.26, "knockback": 3.5, "area": true, "reach_bonus": 1.0},
	{"name": "whip_sweep", "pose": "cross", "damage": 14.0, "startup": 0.18, "active": 0.08, "recovery": 0.28, "knockback": 4.5, "area": true, "reach_bonus": 1.0},
	{"name": "whip_slam", "pose": "finisher", "damage": 26.0, "startup": 0.28, "active": 0.10, "recovery": 0.45, "knockback": 16.0, "knockdown": true, "heavy": true, "area": true, "radial": true, "reach_bonus": 1.0},
]
const UPPERCUT := {
	"name": "whip_uppercut", "pose": "launcher", "damage": 18.0, "startup": 0.16, "active": 0.10,
	"recovery": 0.36, "knockback": 1.5, "launch": 13.0, "heavy": true, "area": true, "radial": true,
	"reach_bonus": 1.0, "follow_leap": true,
}
const LASH := {"name": "whip_lash", "damage": 14.0, "knockback": 6.0}
const YANK_SLAM := {
	"name": "yank_slam", "pose": "yank_bash", "damage": 26.0, "startup": 0.10, "active": 0.08,
	"recovery": 0.34, "knockback": 9.0, "knockdown": true, "heavy": true, "area": true, "radial": true,
	"reach_bonus": 0.4,
}
const MULTI_YANK := {"name": "multi_yank", "damage": 16.0, "knockback": 7.0, "launch": 13.0, "heavy": true}

# Shockwave size scales with fall height between min_scale and max_scale.
static func ground_pound_scale(fall_height: float, full_height: float, min_scale: float, max_scale: float) -> float:
	var t: float = clampf(fall_height / maxf(full_height, 0.001), 0.0, 1.0)
	return lerpf(min_scale, max_scale, t)
