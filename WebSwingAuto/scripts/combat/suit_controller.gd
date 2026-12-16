class_name SuitController
extends RefCounted

# State and rules for the Flow / Surge form swap. Everything that needs the
# scene (burst, visuals, HUD) lives in CombatController; this class only holds
# the state and the numbers, so tests can drive it directly.

enum Suit { FLOW, SURGE }

var suit: int = Suit.FLOW
var cooldown := 0.0
var swap_bonus_timer := 0.0

func is_surge() -> bool:
	return suit == Suit.SURGE

func can_switch() -> bool:
	return cooldown <= 0.0

# Toggles the suit and starts the cooldown and the swap-bonus window.
# Returns false (and changes nothing) while the cooldown runs.
func switch(tuning) -> bool:
	if not can_switch():
		return false
	suit = Suit.FLOW if is_surge() else Suit.SURGE
	cooldown = tuning.suit_switch_cooldown
	swap_bonus_timer = tuning.suit_swap_bonus_window
	return true

func tick(delta: float) -> void:
	cooldown -= delta
	swap_bonus_timer -= delta

# Damage multiplier for one landed attack. The swap bonus applies to the next
# hit inside its window and is used up when `consume` is true.
func hit_multiplier(tuning, consume: bool = true) -> float:
	var multiplier := 1.0
	if is_surge():
		multiplier *= tuning.surge_damage_multiplier
	if swap_bonus_timer > 0.0:
		multiplier *= tuning.suit_swap_damage_multiplier
		if consume:
			swap_bonus_timer = 0.0
	return multiplier

# Surge armor: hits below the threshold still hurt but do not stun.
static func armor_absorbs_stun(surge: bool, damage: float, threshold: float) -> bool:
	return surge and damage < threshold

# Passive health regeneration belongs to Flow only.
static func regen_allowed(surge: bool) -> bool:
	return not surge

static func ground_speed_scale(surge: bool, surge_scale: float) -> float:
	return surge_scale if surge else 1.0

# Jump force scale for a released charged leap. Taps shorter than `tap_time`
# are a normal jump (1.0); longer holds ramp up to `max_scale` at `full_time`.
static func charged_leap_scale(charge_time: float, full_time: float, max_scale: float, tap_time: float = 0.0) -> float:
	if charge_time < tap_time:
		return 1.0
	var charge: float = clampf(charge_time / maxf(full_time, 0.001), 0.0, 1.0)
	return lerpf(1.0, max_scale, charge)
