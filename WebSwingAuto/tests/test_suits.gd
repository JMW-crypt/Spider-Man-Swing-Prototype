extends SceneTree

# Flow / Surge forms: switching and cooldown, Surge damage, armor,
# regen, whip lash, siphon, ground pound and charged leap, and Flow's
# jump staying exactly as it was.

const WorldScript = preload("res://scripts/world.gd")
const ThugScript = preload("res://scripts/combat/thug.gd")
const Facing = preload("res://scripts/presentation/presentation_facing.gd")
const SuitScript = preload("res://scripts/combat/suit_controller.gd")
const CombatScript = preload("res://scripts/combat/combat_controller.gd")
const SurgeMoves = preload("res://scripts/combat/surge_moves.gd")
const CombatTuningScript = preload("res://scripts/combat/combat_tuning.gd")
const SuitTintScript = preload("res://scripts/presentation/suit_tint.gd")

var world

func _initialize() -> void:
	call_deferred("_run_tests")

func _frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func _spawn_thug(offset: Vector3, kind: int = ThugScript.Kind.BRAWLER):
	var thug = ThugScript.new()
	world.crime_spawner.add_child(thug)
	thug.setup(world.combat, kind, world.crime_spawner.shared, world.player.global_position + offset)
	thug.process_mode = Node.PROCESS_MODE_DISABLED
	return thug

func _ahead(distance: float) -> Vector3:
	return Facing.forward_for_yaw(world.character_heading_yaw) * distance

func _calm() -> void:
	world.combat.hitstop_end_msec = 0
	world.combat.slowmo_end_msec = 0
	Engine.time_scale = 1.0

func _run_tests() -> void:
	var tuning = CombatTuningScript.new()

	# ---- Pure rules.
	var suit = SuitScript.new()
	if suit.is_surge() or not suit.can_switch():
		_fail("Flow is the default and can switch")
		return
	if not suit.switch(tuning) or not suit.is_surge():
		_fail("Switching toggles to surge")
		return
	if suit.switch(tuning) or not suit.is_surge():
		_fail("The switch cooldown blocks an immediate switch back")
		return
	suit.tick(tuning.suit_switch_cooldown + 0.01)
	if not suit.switch(tuning) or suit.is_surge():
		_fail("After the cooldown the suit switches back to Flow")
		return
	suit.swap_bonus_timer = 0.0
	if not is_equal_approx(suit.hit_multiplier(tuning), 1.0):
		_fail("Flow damage multiplier is 1")
		return
	suit.suit = SuitScript.Suit.SURGE
	if not is_equal_approx(suit.hit_multiplier(tuning), tuning.surge_damage_multiplier):
		_fail("Surge damage multiplier")
		return
	suit.swap_bonus_timer = tuning.suit_swap_bonus_window
	if not is_equal_approx(suit.hit_multiplier(tuning), tuning.surge_damage_multiplier * tuning.suit_swap_damage_multiplier):
		_fail("The next hit after a swap gets the swap bonus")
		return
	if not is_equal_approx(suit.hit_multiplier(tuning), tuning.surge_damage_multiplier):
		_fail("The swap bonus is used up by one hit")
		return
	if not SuitScript.armor_absorbs_stun(true, 9.0, 12.0) or SuitScript.armor_absorbs_stun(true, 15.0, 12.0) or SuitScript.armor_absorbs_stun(false, 5.0, 12.0):
		_fail("Armor absorbs stun only in the surge suit and only below the threshold")
		return
	if SuitScript.regen_allowed(true) or not SuitScript.regen_allowed(false):
		_fail("Regeneration is Flow only")
		return
	if not is_equal_approx(SuitScript.ground_speed_scale(true, 0.9), 0.9) or SuitScript.ground_speed_scale(false, 0.9) != 1.0:
		_fail("Surge ground speed scale; Flow is exactly 1")
		return
	if SuitScript.charged_leap_scale(0.05, 0.7, 1.6, 0.18) != 1.0:
		_fail("A tap is a normal jump")
		return
	if not is_equal_approx(SuitScript.charged_leap_scale(0.7, 0.7, 1.6, 0.18), 1.6) or not is_equal_approx(SuitScript.charged_leap_scale(5.0, 0.7, 1.6, 0.18), 1.6):
		_fail("A full charge launches at the max scale")
		return
	var half: float = SuitScript.charged_leap_scale(0.35, 0.7, 1.6, 0.18)
	if half <= 1.0 or half >= 1.6:
		_fail("A partial charge scales in between")
		return
	if SurgeMoves.STRING.size() != 3 or not SurgeMoves.STRING[2].get("knockdown", false) or not SurgeMoves.STRING[2].get("radial", false):
		_fail("Surge string: three hits, radial knockdown finisher")
		return
	for hit in SurgeMoves.STRING:
		if not hit.get("area", false):
			_fail("Every surge string hit is an area hit")
			return
	if SurgeMoves.ground_pound_scale(0.0, 25.0, 0.6, 1.5) != 0.6 or not is_equal_approx(SurgeMoves.ground_pound_scale(50.0, 25.0, 0.6, 1.5), 1.5):
		_fail("Ground pound scales with fall height")
		return
	# Suit tint works on plain and toon materials and restores exactly.
	var tint = SuitTintScript.new()
	var plain := StandardMaterial3D.new()
	plain.albedo_color = Color(0.8, 0.1, 0.1)
	tint.register(plain)
	tint.apply(1.0)
	if absf(plain.albedo_color.r - HeroIdentity.GOLD.r) > 0.01 or absf(plain.albedo_color.g - HeroIdentity.GOLD.g) > 0.01 or plain.albedo_color.b > 0.2:
		_fail("The Surge tint turns the body electric gold")
		return
	tint.apply(0.0)
	if not plain.albedo_color.is_equal_approx(Color(0.8, 0.1, 0.1)):
		_fail("Tint 0 restores the Flow colours")
		return

	# ---- In the world.
	world = WorldScript.new()
	root.add_child(world)
	world.wall_crawl_tuning.enabled = false
	world.crime_spawner.process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(60)
	var combat = world.combat
	var ctuning = world.combat_tuning

	# Flow jump: instant, exactly jump_force (unchanged by the charged leap).
	world.player.velocity = Vector3.ZERO
	Input.action_press("jump")
	var jumped := false
	for i in range(6):
		await _frames(1)
		if world.jumps_remaining < 2:
			jumped = true
			break
	Input.action_release("jump")
	if not jumped or not is_equal_approx(world.player.velocity.y, world.swing_tuning.jump_force):
		_fail("Flow jumps instantly at jump_force (vy %f)" % world.player.velocity.y)
		return
	await _frames(120)
	if not world.player.is_on_floor():
		_fail("Player lands again")
		return

	# Switching.
	var near = _spawn_thug(_ahead(3.0))
	var far = _spawn_thug(_ahead(14.0))
	if combat.is_surge_form():
		_fail("Starts in Flow")
		return
	combat._set_mode("hurt")
	if combat.switch_suit():
		_fail("No suit switch while hurt")
		return
	combat._set_mode("grab")
	if combat.switch_suit():
		_fail("No suit switch while grabbing")
		return
	combat._set_mode("")
	combat.ground_index = 2
	combat.combo_count = 5
	if not combat.switch_suit() or not combat.is_surge_form():
		_fail("switch_suit goes surge")
		return
	if combat.ground_index != 2 or combat.combo_count != 5:
		_fail("A suit switch keeps the string index and combo count")
		return
	if near.state != ThugScript.State.STAGGER or far.state == ThugScript.State.STAGGER:
		_fail("The switch burst staggers enemies in the radius only")
		return
	if combat.switch_suit():
		_fail("Suit switch respects the cooldown")
		return
	if world.fallback_suit_tint.target != 1.0:
		_fail("The hero visual is told to go to Surge")
		return
	if not combat.fx.strand_color.is_equal_approx(HeroIdentity.LINE_SURGE):
		_fail("The cable turns gold-white in Surge")
		return
	combat.suit.cooldown = 0.0

	# Surge damage multiplier (swap bonus cleared first), and the swap bonus.
	var target = _spawn_thug(_ahead(2.0))
	combat.suit.swap_bonus_timer = ctuning.suit_swap_bonus_window
	combat._apply_hits(CombatScript.GROUND_STRING[0], [target])
	var first_damage: float = 100.0 - target.health
	if not is_equal_approx(first_damage, 9.0 * ctuning.surge_damage_multiplier * ctuning.suit_swap_damage_multiplier):
		_fail("The first hit after a swap gets the swap bonus (got %.2f)" % first_damage)
		return
	var before: float = target.health
	target._set_state(ThugScript.State.IDLE)
	combat._apply_hits(CombatScript.GROUND_STRING[0], [target])
	if not is_equal_approx(before - target.health, 9.0 * ctuning.surge_damage_multiplier):
		_fail("Surge hits do 1.3x damage")
		return
	_calm()

	# Surge L2 tap: whip lash, never a cable wrap.
	var lash_target = _spawn_thug(_ahead(9.0))
	var healths_before := {}
	for enemy in get_nodes_in_group("combat_enemies"):
		healths_before[enemy] = enemy.health
	combat.web_cooldown = 0.0
	combat._web_shot()
	var lashed := false
	for enemy in get_nodes_in_group("combat_enemies"):
		if enemy.web_amount != 0.0:
			_fail("Surge L2 tap adds no web")
			return
		if enemy.health < healths_before[enemy]:
			lashed = true
	if not lashed:
		_fail("The whip lash hurts the target")
		return
	_calm()

	# Surge string comes from the surge table.
	combat.control_mode = ""
	combat.ground_index = 0
	combat.buffered_action = "punch"
	combat.buffer_timer = 1.0
	combat._try_start_buffered()
	if combat.control_mode != "attack" or String(combat.attack.get("name", "")) != "whip_swipe":
		_fail("Square uses the surge string in the surge suit")
		return
	combat._set_mode("")

	# Super armor: light hits do not stun, heavy ones do; Flow is stunned.
	combat.invulnerable = 0.0
	var hp: float = combat.health
	combat.player_take_hit(9.0, world.player.global_position + Vector3(1, 0, 0))
	if combat.control_mode == "hurt" or combat.health >= hp:
		_fail("Super armor: a light hit does damage but no hurt stun")
		return
	combat.invulnerable = 0.0
	combat.player_take_hit(15.0, world.player.global_position + Vector3(1, 0, 0))
	if combat.control_mode != "hurt":
		_fail("A hit above the armor threshold still staggers")
		return
	combat._set_mode("")

	# No passive regeneration in surge, regeneration in Flow.
	combat.health = 50.0
	combat.last_hurt_msec = -100000
	combat._tick_timers(1.0)
	if combat.health != 50.0:
		_fail("No passive regen in the surge suit")
		return
	combat.suit.suit = SuitScript.Suit.FLOW
	combat._tick_timers(1.0)
	if combat.health <= 50.0:
		_fail("Flow still regenerates")
		return
	combat.invulnerable = 0.0
	combat.player_take_hit(9.0, world.player.global_position + Vector3(1, 0, 0))
	if combat.control_mode != "hurt":
		_fail("Flow is stunned by light hits")
		return
	combat._set_mode("")
	combat.suit.suit = SuitScript.Suit.SURGE
	combat.suit.cooldown = 0.0

	# Siphon: defeats a downed thug and restores health.
	var down = _spawn_thug(_ahead(1.5))
	down._set_state(ThugScript.State.KNOCKDOWN)
	combat.health = 40.0
	if combat._find_siphon_target() != down:
		_fail("A downed thug in reach can be fed on")
		return
	if not combat.siphon(down) or not down.is_defeated():
		_fail("Siphoning defeats the downed thug")
		return
	if not is_equal_approx(combat.health, 40.0 + ctuning.siphon_heal):
		_fail("Siphoning restores siphon_heal")
		return
	var standing = _spawn_thug(_ahead(1.5))
	if combat.siphon(standing) or standing.is_defeated():
		_fail("A standing thug cannot be fed on")
		return
	var bound = _spawn_thug(_ahead(1.5))
	bound._set_state(ThugScript.State.WEBBED)
	combat.health = ctuning.player_max_health - 5.0
	if not combat.siphon(bound) or combat.health != ctuning.player_max_health:
		_fail("Siphoning a bound thug works and health is capped")
		return
	_calm()

	# Ground pound: knocks down thugs in the radius (scaled by height), not outside.
	for old in get_nodes_in_group("combat_enemies"):
		old.queue_free()
	await _frames(2)
	var inside = _spawn_thug(Vector3(4.0, 0.0, 0.0))
	var outside = _spawn_thug(Vector3(ctuning.ground_pound_radius * ctuning.ground_pound_max_scale + 6.0, 0.0, 0.0))
	var count: int = combat.ground_pound_shockwave(world.player.global_position, ctuning.ground_pound_full_height)
	if count != 1 or inside.state != ThugScript.State.THROWN:
		_fail("Ground pound knocks down the thug in the radius")
		return
	if outside.state == ThugScript.State.THROWN or outside.health < outside.max_health:
		_fail("Ground pound leaves the thug outside the radius alone")
		return
	var mid = _spawn_thug(Vector3(ctuning.ground_pound_radius * 0.9, 0.0, 0.0))
	if combat.ground_pound_shockwave(world.player.global_position, 0.0) != 1 or mid.state == ThugScript.State.THROWN:
		_fail("A short fall makes a smaller shockwave")
		return
	_calm()
	# Triangle in the air starts the pound; landing runs it.
	combat.buffered_action = "kick"
	combat.buffer_timer = 1.0
	world.player.global_position += Vector3(0.0, 12.0, 0.0)
	world.player.velocity = Vector3.ZERO
	combat.buffered_action = ""
	await _frames(1)
	combat.buffered_action = "kick"
	combat.buffer_timer = 1.0
	combat._try_start_buffered()
	if combat.control_mode != "pound" or world.player.velocity.y > -ctuning.ground_pound_speed + 0.01:
		_fail("Triangle in the air starts the ground pound")
		return
	combat.pound_start_y = world.player.global_position.y
	combat._set_mode("")
	combat.suit.suit = SuitScript.Suit.FLOW
	combat.buffered_action = "kick"
	combat.buffer_timer = 1.0
	combat._try_start_buffered()
	if combat.control_mode == "pound":
		_fail("Flow does not ground pound")
		return
	combat._set_mode("")
	combat.suit.suit = SuitScript.Suit.SURGE
	await _frames(120)
	_calm()

	# Surge hard landing: a small damaging shockwave past the fall speed.
	var landing_thug = _spawn_thug(Vector3(2.0, 0.0, 0.0))
	combat.on_player_landed(world.swing_tuning.landing_shake_full_fall_speed + 1.0)
	if landing_thug.health >= landing_thug.max_health:
		_fail("A hard landing in the surge suit damages nearby enemies")
		return
	var calm_thug = _spawn_thug(Vector3(2.0, 0.0, 1.0))
	combat.on_player_landed(5.0)
	if calm_thug.health < calm_thug.max_health:
		_fail("A soft landing does nothing")
		return
	_calm()

	# Surge suit slows ground movement by 0.9.
	if not is_equal_approx(combat.ground_speed_scale(), ctuning.surge_ground_speed_scale):
		_fail("Surge ground speed scale")
		return

	# Charged leap through the real movement code: tap = normal jump height,
	# a full charge launches at charged_leap_max_scale.
	for old in get_nodes_in_group("combat_enemies"):
		old.queue_free()
	await _frames(2)
	combat.suit.cooldown = 0.0
	combat.suit.swap_bonus_timer = 0.0
	world.player.velocity = Vector3.ZERO
	await _frames(30)
	if not world.player.is_on_floor():
		_fail("Player is on the floor for the leap test")
		return
	Input.action_press("jump")
	await _frames(8)
	if world.player.velocity.y > 0.5 or world.jumps_remaining != 2:
		_fail("Holding jump in the surge suit charges instead of jumping")
		return
	Input.action_release("jump")
	var tap_scale: float = 0.0
	for i in range(4):
		await _frames(1)
		if world.jumps_remaining < 2:
			tap_scale = world.player.velocity.y / world.swing_tuning.jump_force
			break
	if absf(tap_scale - 1.0) > 0.02:
		_fail("A short hold releases as a normal jump (scale %f)" % tap_scale)
		return
	await _frames(150)
	if not world.player.is_on_floor():
		_fail("Player lands after the tap jump")
		return
	Input.action_press("jump")
	await _frames(int((ctuning.charged_leap_time + 0.3) * 60.0))
	if combat.get_leap_charge() < 0.99:
		_fail("The leap charge fills up")
		return
	Input.action_release("jump")
	var full_scale: float = 0.0
	for i in range(4):
		await _frames(1)
		if world.jumps_remaining < 2:
			full_scale = world.player.velocity.y / world.swing_tuning.jump_force
			break
	if absf(full_scale - ctuning.charged_leap_max_scale) > 0.03:
		_fail("A full charge launches at the max scale (scale %f)" % full_scale)
		return

	# Back to Flow: instant jump again.
	await _frames(300)
	combat.suit.cooldown = 0.0
	combat.switch_suit()
	world.player.velocity = Vector3.ZERO
	Input.action_press("jump")
	var flow_jumped := false
	for i in range(6):
		await _frames(1)
		if world.jumps_remaining < 2:
			flow_jumped = true
			break
	Input.action_release("jump")
	if combat.is_surge_form() or not flow_jumped or not is_equal_approx(world.player.velocity.y, world.swing_tuning.jump_force):
		_fail("Switching back to Flow restores the instant jump")
		return
	if world.fallback_suit_tint.target != 0.0:
		_fail("The hero visual is told to go back to Flow")
		return

	# Tint survives toggling comic mode at runtime, with or without the Mixamo hero.
	combat.suit.cooldown = 0.0
	combat.switch_suit()
	world.apply_suit_visual(true, true)
	world.toggle_comic_visual_mode()
	world.toggle_comic_visual_mode()
	if world.fallback_suit_tint.amount != 1.0:
		_fail("The surge tint stays applied across comic mode toggles")
		return
	world.apply_suit_visual(false, true)
	if world.fallback_suit_tint.amount != 0.0:
		_fail("Flow restores the suit")
		return
	if world.mixamo_hero_presentation != null and world.mixamo_hero_presentation.suit_tint.amount != 0.0:
		_fail("Flow restores the hero model")
		return

	Engine.time_scale = 1.0
	print("Suit tests passed.")
	quit(0)

func _fail(message: String) -> void:
	Input.action_release("jump")
	Engine.time_scale = 1.0
	push_error("Suit test failed: " + message)
	quit(1)
