class_name CombatController
extends Node

# Ultimate Spider-Man style combat for the player.
#
# PS2 buttons in brackets (the Ultimate Spider-Man layout).
#   E [Square]   Punch string (4 hits, last one knocks down). In the air: air
#                combo that keeps you aloft, 4th hit spikes the enemy down.
#                While web-swinging: speed boost (as in USM).
#   C [Triangle] Launcher kick on the ground (press Space right after to leap
#                up and juggle). In the air: dive kick.
#   V [L2]       Web shot. Three shots web a thug up; one shot on a downed
#                thug keeps him down for good.
#   F [Circle]   In a fight (thugs nearby, not on a wall): the same web shot.
#                Otherwise Circle is wall traversal (handled by world.gd).
#   V + E        Web yank and bash.      V + C   Web yank and kick (launches him).
#   V + F        Web dive kick (zip to target).  V + S   Web yank and toss.
#   G [R1]       Grab a nearby thug and hold him; R1 again (or any attack
#                button) throws him toward the left stick, or camera-forward.
#   Shift [L1]   Dodge. Dodge just before a hit (spider-sense warning) for a
#                slow-motion perfect dodge and bonus counter damage.

const PresentationFacingScript = preload("res://scripts/presentation/presentation_facing.gd")
const GRAB_LIFT_TIME := 0.18
const ThugScript = preload("res://scripts/combat/thug.gd")

const GROUND_STRING: Array[Dictionary] = [
	{"name": "jab", "damage": 9.0, "startup": 0.07, "active": 0.06, "recovery": 0.18, "knockback": 2.5},
	{"name": "cross", "damage": 11.0, "startup": 0.08, "active": 0.06, "recovery": 0.20, "knockback": 3.0},
	{"name": "hook", "damage": 13.0, "startup": 0.10, "active": 0.07, "recovery": 0.22, "knockback": 4.0},
	{"name": "finisher", "damage": 22.0, "startup": 0.14, "active": 0.08, "recovery": 0.34, "knockback": 15.0, "knockdown": true, "heavy": true, "area": true},
]
const AIR_STRING: Array[Dictionary] = [
	{"name": "air_jab", "damage": 9.0, "startup": 0.06, "active": 0.06, "recovery": 0.16, "knockback": 1.5, "air": true},
	{"name": "air_cross", "damage": 11.0, "startup": 0.07, "active": 0.06, "recovery": 0.18, "knockback": 1.5, "air": true},
	{"name": "air_kick", "damage": 12.0, "startup": 0.08, "active": 0.06, "recovery": 0.18, "knockback": 2.0, "air": true},
	{"name": "air_spike", "damage": 20.0, "startup": 0.12, "active": 0.08, "recovery": 0.30, "knockback": 3.0, "launch": -26.0, "heavy": true, "air": true},
]
const LAUNCHER := {"name": "launcher", "damage": 14.0, "startup": 0.12, "active": 0.08, "recovery": 0.30, "knockback": 1.0, "launch": 13.0, "heavy": true}
const YANK_BASH := {"name": "yank_bash", "damage": 24.0, "startup": 0.06, "active": 0.06, "recovery": 0.30, "knockback": 13.0, "knockdown": true, "heavy": true}
const YANK_KICK := {"name": "launcher", "damage": 20.0, "startup": 0.08, "active": 0.08, "recovery": 0.30, "knockback": 3.0, "launch": 12.0, "heavy": true}
const DIVE_KICK := {"name": "dive_kick", "damage": 18.0, "knockback": 12.0, "knockdown": true, "heavy": true}
const WEB_DIVE_KICK := {"name": "web_dive", "damage": 22.0, "knockback": 16.0, "knockdown": true, "heavy": true}

var world
var player: CharacterBody3D
var fx
var tuning
var spawner

var health := 100.0
var last_hurt_msec := -100000
var invulnerable := 0.0

# control_mode: "" | attack | dodge | hurt | grab | dive | web_dive | leap
var control_mode := ""
var mode_time := 0.0
var attack: Dictionary = {}
var attack_hit_done := false
var attack_target = null
var attack_dir := Vector3.FORWARD
var lunge_speed := 0.0
var ground_index := 0
var air_index := 0
var string_reset_timer := 0.0

var buffered_action := ""
var buffer_timer := 0.0
var combo_count := 0
var combo_timer := 0.0
var launcher_follow_timer := 0.0
var launcher_target = null

var web_held := false
var web_hold_time := 0.0
var web_combo_used := false
var web_cooldown := 0.0
var pending_yank := ""
var pending_target = null
var pending_timer := 0.0

var dodge_dir := Vector3.ZERO
var dodge_cooldown := 0.0
var counter_timer := 0.0
var grab_target = null
var dive_target = null
var boost_cooldown := 0.0
var attackers: Array = []
var nearest_threat_time := INF
var slowmo_end_msec := 0
var hitstop_end_msec := 0

# Read by the character presentation for procedural poses.
var pose_action := ""
var pose_time := 0.0
var pose_duration := 0.3
var pose_target := Vector3.ZERO

var hud_layer: CanvasLayer
var hud_root: Control
var health_fill: ColorRect
var health_back: ColorRect
var combo_label: Label
var status_label: Label
var combo_pop := 0.0
var objective_arrow: Polygon2D
var objective_label: Label

func setup(owner_world, comic_fx, combat_tuning, crime_spawner) -> void:
	world = owner_world
	player = world.player
	fx = comic_fx
	tuning = combat_tuning
	spawner = crime_spawner
	health = tuning.player_max_health
	_create_hud()

# ---------------------------------------------------------------- per tick

func physics_update(delta: float) -> void:
	_tick_timers(delta)
	# L2+R2 is web zip on a controller, so it must not also fire a web shot.
	if web_held and Input.is_action_pressed("web_swing"):
		web_combo_used = true
	nearest_threat_time = INF
	if world.web_active:
		_cancel_actions()
		if Input.is_action_just_pressed("combat_punch") and boost_cooldown <= 0.0:
			_speed_boost()
		return
	if world.wall_crawl_controller.active:
		_cancel_actions()
		return
	_read_inputs(delta)
	_update_pending_yank(delta)
	_try_start_buffered()

func _tick_timers(delta: float) -> void:
	invulnerable -= delta
	buffer_timer -= delta
	web_cooldown -= delta
	dodge_cooldown -= delta
	counter_timer -= delta
	boost_cooldown -= delta
	launcher_follow_timer -= delta
	pose_time += delta
	string_reset_timer -= delta
	if string_reset_timer <= 0.0 and control_mode != "attack":
		ground_index = 0
		if player.is_on_floor():
			air_index = 0
	combo_timer -= delta
	if combo_timer <= 0.0:
		combo_count = 0
	if buffer_timer <= 0.0:
		buffered_action = ""
	if Time.get_ticks_msec() - last_hurt_msec > int(tuning.health_regen_delay * 1000.0):
		health = minf(health + tuning.health_regen_per_second * delta, tuning.player_max_health)

func _read_inputs(delta: float) -> void:
	if control_mode == "grab":
		_read_grab_inputs()
		return
	if Input.is_action_just_pressed("combat_web"):
		web_held = true
		web_hold_time = 0.0
		web_combo_used = false
	if web_held:
		web_hold_time += delta
	var web_modifier: bool = web_held and Input.is_action_pressed("combat_web")

	if Input.is_action_just_pressed("combat_punch"):
		if web_modifier:
			web_combo_used = true
			_start_yank("bash")
		else:
			buffered_action = "punch"
			buffer_timer = tuning.input_buffer_time
	if Input.is_action_just_pressed("combat_kick"):
		if web_modifier:
			web_combo_used = true
			_start_yank("kick")
		else:
			buffered_action = "kick"
			buffer_timer = tuning.input_buffer_time
	if web_modifier and Input.is_action_just_pressed("move_backward"):
		web_combo_used = true
		_start_yank("toss")
	if web_held and Input.is_action_just_released("combat_web"):
		web_held = false
		if not web_combo_used:
			_web_shot()

	if Input.is_action_just_pressed("combat_dodge") and dodge_cooldown <= 0.0 and control_mode in ["", "attack"]:
		_start_dodge()
	if web_modifier and Input.is_action_just_pressed("wall_traverse"):
		web_combo_used = true
		_start_web_dive()
	elif world.circle_web_shot:
		# Circle in a fight: same web shot as tapping L2.
		_web_shot()
	if Input.is_action_just_pressed("combat_grab") and player.is_on_floor() and control_mode == "":
		var target = _find_target(tuning.grab_range, -1.0)
		if target != null and not target.is_airborne_victim():
			_start_grab(target)
	if (
		Input.is_action_just_pressed("jump")
		and launcher_follow_timer > 0.0
		and is_instance_valid(launcher_target)
		and control_mode in ["", "attack"]
	):
		launcher_follow_timer = 0.0
		_set_mode("leap")

func consumes_jump() -> bool:
	return control_mode == "leap"

func _try_start_buffered() -> void:
	if buffered_action == "":
		return
	if control_mode == "attack":
		var total_active: float = float(attack["startup"]) + float(attack["active"])
		if not attack_hit_done or mode_time < total_active + 0.04:
			return
	elif control_mode != "":
		return
	var action := buffered_action
	buffered_action = ""
	var airborne: bool = not player.is_on_floor()
	# In the air, attacks only fire with a thug nearby so traversal isn't interrupted.
	if airborne and action == "punch" and _find_target(tuning.air_target_range + 2.0, -1.0) == null:
		return
	if action == "punch":
		if airborne:
			_start_attack(AIR_STRING[air_index % AIR_STRING.size()], tuning.air_target_range)
			air_index += 1
		else:
			_start_attack(GROUND_STRING[ground_index % GROUND_STRING.size()], tuning.melee_target_range)
			ground_index += 1
	elif action == "kick":
		if airborne:
			_start_dive_kick()
		else:
			_start_attack(LAUNCHER, tuning.melee_target_range)
			ground_index = 0

# ---------------------------------------------------------------- movement

func is_controlling_movement() -> bool:
	return control_mode != ""

func apply_controlled_movement(delta: float) -> void:
	mode_time += delta
	var gravity: float = world.swing_tuning.gravity
	match control_mode:
		"attack":
			_update_attack(delta, gravity)
		"dodge":
			player.velocity.x = dodge_dir.x * tuning.dodge_speed
			player.velocity.z = dodge_dir.z * tuning.dodge_speed
			player.velocity.y -= gravity * delta
			if mode_time >= tuning.dodge_time:
				_set_mode("")
		"hurt":
			player.velocity.x = move_toward(player.velocity.x, 0.0, 20.0 * delta)
			player.velocity.z = move_toward(player.velocity.z, 0.0, 20.0 * delta)
			player.velocity.y -= gravity * delta
			if mode_time >= tuning.hurt_stun_time:
				_set_mode("")
		"grab":
			_update_grab(delta, gravity)
		"dive":
			_update_dive(delta)
		"web_dive":
			_update_web_dive(delta)
		"leap":
			_update_leap(delta)
		_:
			_set_mode("")

func _set_mode(mode: String) -> void:
	control_mode = mode
	mode_time = 0.0

func _cancel_actions() -> void:
	if control_mode != "" and control_mode != "hurt":
		_set_mode("")
	if is_instance_valid(grab_target) and grab_target.state == ThugScript.State.HELD:
		grab_target.throw_with(Vector3(0.0, 2.0, 0.0), 0.0)
	grab_target = null
	pending_yank = ""
	buffered_action = ""

func _facing_dir() -> Vector3:
	var input: Vector2 = world.movement_input_snapshot
	if input.length_squared() > 0.01:
		var yaw: float = world.camera_yaw
		var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
		var right := Vector3(cos(yaw), 0.0, -sin(yaw))
		var dir: Vector3 = right * input.x + forward * input.y
		if dir.length_squared() > 0.0001:
			return dir.normalized()
	return PresentationFacingScript.forward_for_yaw(world.character_heading_yaw)

func _face(direction: Vector3) -> void:
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.length_squared() > 0.0001:
		world.character_heading_yaw = PresentationFacingScript.yaw_for_forward(flat)

# ---------------------------------------------------------------- targeting

# min_alignment -1 accepts any direction; otherwise targets must sit inside
# a cone around the input/facing direction (close enemies are always fine).
func _find_target(max_distance: float, min_alignment: float = -0.2):
	var facing := _facing_dir()
	var best = null
	var best_score := -INF
	for enemy in get_tree().get_nodes_in_group("combat_enemies"):
		if not is_instance_valid(enemy) or not enemy.is_targetable():
			continue
		var to: Vector3 = enemy.global_position - player.global_position
		var distance: float = to.length()
		if distance > max_distance:
			continue
		var flat := Vector3(to.x, 0.0, to.z)
		var alignment: float = flat.normalized().dot(facing) if flat.length_squared() > 0.0001 else 1.0
		if alignment < min_alignment and distance > 2.5:
			continue
		var score: float = alignment * 0.7 - distance / max_distance
		if enemy.is_downed():
			score -= 0.4
		if score > best_score:
			best_score = score
			best = enemy
	return best

# ---------------------------------------------------------------- attacks

func _start_attack(definition: Dictionary, target_range: float, forced_target = null) -> void:
	attack = definition
	attack_hit_done = false
	_set_mode("attack")
	attack_target = forced_target if forced_target != null else _find_target(target_range)
	var startup: float = float(attack["startup"])
	var active: float = float(attack["active"])
	if attack_target != null:
		var to: Vector3 = attack_target.global_position - player.global_position
		var flat := Vector3(to.x, 0.0, to.z)
		attack_dir = flat.normalized() if flat.length_squared() > 0.0001 else _facing_dir()
		lunge_speed = clampf((flat.length() - 1.3) / (startup + active), 0.0, tuning.max_lunge_speed)
	else:
		attack_dir = _facing_dir()
		lunge_speed = 3.0
	_face(attack_dir)
	_set_pose(String(attack["name"]), startup + active + float(attack["recovery"]))
	string_reset_timer = startup + active + float(attack["recovery"]) + 0.45

func _update_attack(delta: float, gravity: float) -> void:
	var startup: float = float(attack["startup"])
	var active: float = float(attack["active"])
	var recovery: float = float(attack["recovery"])
	var moving: bool = mode_time < startup + active
	var horizontal: Vector3 = attack_dir * (lunge_speed if moving else 0.0)
	player.velocity.x = horizontal.x
	player.velocity.z = horizontal.z
	if attack.get("air", false):
		# Air combos hang Spidey in the air like the USM juggles.
		player.velocity.y = maxf(lerpf(player.velocity.y, tuning.air_hover_velocity, 0.35), -4.0)
	else:
		player.velocity.y -= gravity * delta
	if not attack_hit_done and mode_time >= startup:
		attack_hit_done = true
		var targets: Array = _collect_targets(attack_target, attack.get("area", false))
		var landed := _apply_hits(attack, targets)
		if landed and attack["name"] == "launcher":
			launcher_follow_timer = tuning.launcher_follow_window
			launcher_target = targets[0]
		if landed and attack["name"] == "air_spike":
			player.velocity.y = 7.0
	if mode_time >= startup + active + recovery:
		_set_mode("")

func _collect_targets(primary, area: bool) -> Array:
	var reach: float = tuning.melee_reach + (0.8 if not player.is_on_floor() else 0.0)
	var result: Array = []
	if area:
		for enemy in get_tree().get_nodes_in_group("combat_enemies"):
			if not is_instance_valid(enemy) or not enemy.is_targetable():
				continue
			var to: Vector3 = enemy.global_position - player.global_position
			if to.length() <= reach + 0.8 and Vector3(to.x, 0.0, to.z).normalized().dot(attack_dir) > 0.1:
				result.append(enemy)
		return result
	if is_instance_valid(primary) and primary.is_targetable():
		if primary.global_position.distance_to(player.global_position) <= reach + 0.6:
			result.append(primary)
			return result
	var fallback = _find_target(reach, 0.2)
	if fallback != null:
		result.append(fallback)
	return result

func _apply_hits(definition: Dictionary, targets: Array) -> bool:
	if targets.is_empty():
		return false
	var heavy: bool = definition.get("heavy", false)
	var multiplier: float = tuning.counter_damage_multiplier if counter_timer > 0.0 else 1.0
	for enemy in targets:
		var to: Vector3 = enemy.global_position - player.global_position
		var push := Vector3(to.x, 0.0, to.z)
		push = push.normalized() if push.length_squared() > 0.0001 else attack_dir
		enemy.receive_hit({
			"damage": float(definition["damage"]) * multiplier,
			"knockback": push * float(definition.get("knockback", 3.0)),
			"launch": float(definition.get("launch", 0.0)),
			"knockdown": definition.get("knockdown", false),
			"heavy": heavy
		})
		var spot: Vector3 = enemy.chest_position()
		fx.hit_flash(spot, 1.4 if heavy else 0.8)
		if heavy or randf() < 0.45 or multiplier > 1.0:
			fx.pop_word(spot, heavy or multiplier > 1.0)
		combo_count += 1
		combo_pop = 1.0
	combo_timer = tuning.combo_reset_time
	_hitstop(tuning.hitstop_heavy if heavy else tuning.hitstop_light)
	if heavy:
		world.add_camera_shake(world.swing_tuning.heavy_hit_shake_trauma)
	return true

func _start_dive_kick() -> void:
	dive_target = null
	var best_score := -INF
	var facing := _facing_dir()
	for enemy in get_tree().get_nodes_in_group("combat_enemies"):
		if not is_instance_valid(enemy) or not enemy.is_targetable():
			continue
		var to: Vector3 = enemy.global_position - player.global_position
		if to.y > -0.5 or to.length() > 18.0:
			continue
		var score: float = Vector3(to.x, 0.0, to.z).normalized().dot(facing) - to.length() / 18.0
		if score > best_score:
			best_score = score
			dive_target = enemy
	if dive_target == null:
		return
	attack_dir = facing
	_set_mode("dive")
	_set_pose("dive_kick", 0.6)

func _update_dive(_delta: float) -> void:
	var target_point: Vector3 = player.global_position + attack_dir * 10.0 + Vector3(0.0, -14.0, 0.0)
	if is_instance_valid(dive_target):
		target_point = dive_target.chest_position()
	var to: Vector3 = target_point - player.global_position
	player.velocity = to.normalized() * 30.0
	_face(to)
	if is_instance_valid(dive_target) and to.length() < 1.9:
		_apply_hits(DIVE_KICK, [dive_target])
		player.velocity = -Vector3(to.x, 0.0, to.z).normalized() * 5.0 + Vector3(0.0, 8.0, 0.0)
		_set_mode("")
	elif player.is_on_floor() or mode_time > 1.0:
		_hitstop(tuning.hitstop_light)
		for enemy in get_tree().get_nodes_in_group("combat_enemies"):
			if is_instance_valid(enemy) and enemy.is_targetable() and enemy.global_position.distance_to(player.global_position) < 3.5:
				_apply_hits(DIVE_KICK, [enemy])
		_set_mode("")

func _update_leap(delta: float) -> void:
	if not is_instance_valid(launcher_target) or mode_time > 0.45:
		_set_mode("")
		return
	var goal: Vector3 = launcher_target.global_position + Vector3(0.0, 0.4, 0.0)
	var to: Vector3 = goal - player.global_position
	if to.length() < 1.6:
		player.velocity = Vector3(0.0, 2.0, 0.0)
		_set_mode("")
		buffered_action = "punch"
		buffer_timer = tuning.input_buffer_time
		return
	player.velocity = to.normalized() * maxf(to.length() / maxf(0.25 - mode_time, 0.05), 14.0)
	player.velocity = player.velocity.limit_length(34.0)
	_face(to)
	_set_pose("leap", 0.3)

# ---------------------------------------------------------------- web attacks

func _web_shot() -> void:
	if web_cooldown > 0.0:
		return
	var target = _find_target(tuning.web_target_range, 0.5)
	if target == null:
		return
	web_cooldown = tuning.web_shot_cooldown
	var was_downed: bool = target.is_downed()
	fx.add_strand(world.get_web_origin(), target.chest_position(), 0.3, 0.15, target, 0.05)
	target.add_web(tuning.web_shot_amount)
	if was_downed:
		fx.pop_word(target.chest_position(), true, "WEBBED!", Color(0.85, 0.95, 1.0))
	elif randf() < 0.5:
		fx.pop_word(target.chest_position(), false, "THWIP!", Color(0.9, 0.97, 1.0))
	_face(target.global_position - player.global_position)
	_set_pose("web_shot", 0.25, target.chest_position())

func _start_yank(kind: String) -> void:
	if control_mode not in ["", "attack"]:
		return
	var target = _find_target(tuning.web_target_range, 0.4)
	if target == null:
		return
	var facing: Vector3 = (target.global_position - player.global_position)
	facing.y = 0.0
	facing = facing.normalized() if facing.length_squared() > 0.0001 else _facing_dir()
	_face(facing)
	target.yank_toward(player.global_position + facing * 1.5, tuning.yank_speed)
	fx.add_strand(world.get_web_origin(), target.chest_position(), 0.45, 0.0, target, 0.06)
	pending_yank = kind
	pending_target = target
	pending_timer = 0.6
	_set_mode("")
	_set_pose("yank", 0.45, target.chest_position())

func _update_pending_yank(delta: float) -> void:
	if pending_yank == "":
		return
	pending_timer -= delta
	if not is_instance_valid(pending_target) or pending_target.is_defeated():
		pending_yank = ""
		return
	var distance: float = pending_target.global_position.distance_to(player.global_position)
	if distance > 2.6 and pending_timer > 0.0:
		return
	if pending_yank == "bash":
		_start_attack(YANK_BASH, tuning.melee_target_range, pending_target)
	elif pending_yank == "kick":
		_start_attack(YANK_KICK, tuning.melee_target_range, pending_target)
	else:
		var behind: Vector3 = -_facing_toward(pending_target)
		pending_target.throw_with(behind * tuning.throw_speed * 0.8 + Vector3(0.0, 9.0, 0.0), 20.0)
		combo_count += 1
		combo_timer = tuning.combo_reset_time
		combo_pop = 1.0
		_set_pose("throw", 0.35)
	pending_yank = ""

func _facing_toward(target) -> Vector3:
	var to: Vector3 = target.global_position - player.global_position
	to.y = 0.0
	return to.normalized() if to.length_squared() > 0.0001 else _facing_dir()

func _start_web_dive() -> void:
	if control_mode not in ["", "attack"]:
		return
	var target = _find_target(tuning.web_dive_range, 0.4)
	if target == null:
		return
	dive_target = target
	fx.add_strand(world.get_web_origin(), target.chest_position(), 0.6, 0.0, target, 0.06)
	_set_mode("web_dive")
	_set_pose("dive_kick", 0.6)

func _update_web_dive(_delta: float) -> void:
	if not is_instance_valid(dive_target) or not dive_target.is_targetable() or mode_time > 0.9:
		_set_mode("")
		return
	var to: Vector3 = dive_target.chest_position() - player.global_position
	_face(to)
	if to.length() < 1.9:
		_apply_hits(WEB_DIVE_KICK, [dive_target])
		player.velocity = -Vector3(to.x, 0.0, to.z).normalized() * 6.0 + Vector3(0.0, 9.0, 0.0)
		_set_mode("")
		return
	player.velocity = to.normalized() * tuning.web_dive_speed

# ---------------------------------------------------------------- grab, dodge

func _start_grab(target) -> void:
	grab_target = target
	target.grab()
	_face(target.global_position - player.global_position)
	_set_mode("grab")
	_set_pose("grab", 0.5)

func _update_grab(delta: float, gravity: float) -> void:
	player.velocity.x = 0.0
	player.velocity.z = 0.0
	player.velocity.y -= gravity * delta
	if not is_instance_valid(grab_target):
		_set_mode("")
		return
	var lift: float = clampf(mode_time / GRAB_LIFT_TIME, 0.0, 1.0)
	grab_target.set_held_position(player.global_position + Vector3(0.0, lerpf(0.4, 2.3, lift), 0.0))
	if pose_action == "grab":
		pose_time = minf(pose_time, pose_duration * 0.5)  # Keep him held overhead.

# While holding a thug: R1 again (or any attack button) throws him toward the
# left stick, or straight ahead of the camera if the stick is neutral.
func _read_grab_inputs() -> void:
	if mode_time < GRAB_LIFT_TIME:
		return
	for action in ["combat_grab", "combat_punch", "combat_kick", "combat_web", "wall_traverse"]:
		if Input.is_action_just_pressed(action):
			throw_held(get_throw_direction())
			return

func get_throw_direction() -> Vector3:
	var dir: Vector3 = world.camera_relative_direction(world.movement_input_snapshot)
	if dir.length_squared() <= 0.01:
		dir = world.camera_relative_direction(Vector2(0.0, 1.0))
	dir.y = 0.0
	return dir.normalized()

func throw_held(dir: Vector3) -> void:
	if not is_instance_valid(grab_target):
		_set_mode("")
		return
	grab_target.throw_with(dir * tuning.throw_speed + Vector3(0.0, 6.0, 0.0), 20.0)
	_face(dir)
	_set_pose("throw", 0.3)
	combo_count += 1
	combo_timer = tuning.combo_reset_time
	combo_pop = 1.0
	grab_target = null
	_set_mode("")

func _start_dodge() -> void:
	var dir: Vector3 = _facing_dir()
	if world.movement_input_snapshot.length_squared() <= 0.01:
		dir = -dir
	dodge_dir = dir
	dodge_cooldown = tuning.dodge_cooldown + tuning.dodge_time
	invulnerable = tuning.dodge_invulnerability
	if player.is_on_floor():
		player.velocity.y = 4.0
	if _threat_time() <= tuning.perfect_dodge_window:
		slowmo_end_msec = Time.get_ticks_msec() + int(tuning.perfect_dodge_slow_time * 1000.0)
		counter_timer = tuning.counter_window
		fx.pop_word(player.global_position + Vector3(0.0, 1.0, 0.0), false, "DODGE!", Color(0.4, 0.9, 1.0))
	_set_mode("dodge")
	_set_pose("dodge", tuning.dodge_time + 0.1)

func _threat_time() -> float:
	var best := INF
	for enemy in get_tree().get_nodes_in_group("combat_enemies"):
		if is_instance_valid(enemy) and enemy.is_threatening():
			if enemy.global_position.distance_to(player.global_position) < enemy.attack_range + 3.0:
				best = minf(best, enemy.time_until_attack())
	return best

# ---------------------------------------------------------------- swing boost

func _speed_boost() -> void:
	var speed: float = player.velocity.length()
	var dir: Vector3 = player.velocity / speed if speed > 1.0 else _facing_dir()
	player.velocity += dir * world.swing_tuning.swing_speed_boost
	boost_cooldown = world.swing_tuning.swing_speed_boost_cooldown
	fx.hit_flash(player.global_position - dir * 1.5, 0.9)

# ---------------------------------------------------------------- enemy API

func request_attack_token(thug) -> bool:
	attackers = attackers.filter(func(a): return is_instance_valid(a) and a.has_attack_token)
	if attackers.has(thug):
		return true
	if attackers.size() >= tuning.max_simultaneous_attackers:
		return false
	attackers.append(thug)
	return true

func release_attack_token(thug) -> void:
	attackers.erase(thug)

func notify_threat(thug, time_left: float) -> void:
	if thug.global_position.distance_to(player.global_position) < thug.attack_range + 3.0:
		nearest_threat_time = minf(nearest_threat_time, time_left)
		fx.trigger_spider_sense(player, time_left + 0.12)

func is_player_reachable(thug) -> bool:
	var height: float = player.global_position.y - thug.global_position.y
	var limit: float = 16.0 if thug.kind == ThugScript.Kind.GUNMAN else 5.0
	return height < limit and not world.wall_crawl_controller.active

func player_take_hit(damage: float, from: Vector3) -> bool:
	if invulnerable > 0.0 or control_mode == "dodge":
		return false
	health -= damage
	world.add_camera_shake(world.swing_tuning.player_hurt_shake_trauma)
	last_hurt_msec = Time.get_ticks_msec()
	invulnerable = tuning.hurt_invulnerability
	combo_count = 0
	pending_yank = ""
	if is_instance_valid(grab_target):
		grab_target.throw_with(Vector3(0.0, 2.0, 0.0), 0.0)
		grab_target = null
	var away: Vector3 = player.global_position - from
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 0.0001 else Vector3.BACK
	if not world.web_active:
		player.velocity = away * 7.0 + Vector3(0.0, 3.5, 0.0)
		_set_mode("hurt")
		_set_pose("hurt", tuning.hurt_stun_time)
	fx.hit_flash(player.global_position + Vector3(0.0, 0.5, 0.0), 1.0)
	if health <= 0.0:
		health = tuning.player_max_health
		fx.pop_word(player.global_position + Vector3(0.0, 2.0, 0.0), true, "K.O.!", Color(1.0, 0.25, 0.25))
		_set_mode("")
		world.reset_player()
	return true

func thrown_enemy_update(thug) -> void:
	var now := Time.get_ticks_msec()
	for enemy in get_tree().get_nodes_in_group("combat_enemies"):
		if enemy == thug or not is_instance_valid(enemy) or not enemy.is_targetable():
			continue
		if enemy.is_downed() or enemy.is_airborne_victim():
			continue
		if enemy.global_position.distance_to(thug.global_position) > 1.8:
			continue
		var last: int = int(enemy.get_meta("collateral_msec", -10000))
		if now - last < 600:
			continue
		enemy.set_meta("collateral_msec", now)
		var push: Vector3 = Vector3(thug.velocity.x, 0.0, thug.velocity.z)
		push = push.normalized() if push.length_squared() > 0.0001 else Vector3.FORWARD
		enemy.receive_hit({"damage": 14.0, "knockback": push * 8.0, "knockdown": true, "heavy": true})
		fx.pop_word(enemy.chest_position(), true)
		fx.hit_flash(enemy.chest_position(), 1.3)
		combo_count += 1
		combo_timer = tuning.combo_reset_time
		combo_pop = 1.0

func separation_push(thug) -> Vector3:
	var push := Vector3.ZERO
	for enemy in get_tree().get_nodes_in_group("combat_enemies"):
		if enemy == thug or not is_instance_valid(enemy):
			continue
		var away: Vector3 = thug.global_position - enemy.global_position
		away.y = 0.0
		var distance: float = away.length()
		if distance < 1.6 and distance > 0.001:
			push += away / distance * (1.6 - distance) * 18.0
	var from_player: Vector3 = thug.global_position - player.global_position
	from_player.y = 0.0
	var player_distance: float = from_player.length()
	if player_distance < 1.3 and player_distance > 0.001:
		push += from_player / player_distance * (1.3 - player_distance) * 24.0
	return push

func on_enemy_defeated(_thug) -> void:
	pass

func on_group_cleared(_center: Vector3) -> void:
	fx.pop_word(player.global_position + Vector3(0.0, 3.0, 0.0), true, "CRIME STOPPED!", Color(1.0, 0.9, 0.2))

# ---------------------------------------------------------------- time + HUD

func _hitstop(duration: float) -> void:
	hitstop_end_msec = maxi(hitstop_end_msec, Time.get_ticks_msec() + int(duration * 1000.0))

func _set_pose(action: String, duration: float, target: Vector3 = Vector3.ZERO) -> void:
	pose_action = action
	pose_time = 0.0
	pose_duration = maxf(duration, 0.05)
	pose_target = target

func get_pose_progress() -> float:
	if pose_action == "" or pose_time >= pose_duration:
		return -1.0
	return pose_time / pose_duration

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	var scale := 1.0
	if now < slowmo_end_msec:
		scale = tuning.perfect_dodge_time_scale
	if now < hitstop_end_msec:
		scale = 0.05
	Engine.time_scale = scale
	_update_hud()

func _create_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 5
	add_child(hud_layer)
	# Top-left, like USM: Spidey head icon with the health bar beside it.
	hud_root = Control.new()
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.position = Vector2(16.0, 12.0)
	hud_layer.add_child(hud_root)
	# Rounded frame behind the health bar so it reads as one gauge.
	var health_frame := Panel.new()
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color(0.06, 0.07, 0.16, 0.85)
	frame_style.set_corner_radius_all(14)
	frame_style.set_border_width_all(3)
	frame_style.border_color = Color(0.86, 0.88, 0.95)
	frame_style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	frame_style.shadow_size = 3
	health_frame.add_theme_stylebox_override("panel", frame_style)
	health_frame.position = Vector2(30.0, 7.0)
	health_frame.size = Vector2(262.0, 30.0)
	health_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(health_frame)
	var head := Panel.new()
	var head_style := StyleBoxFlat.new()
	head_style.bg_color = Color(0.82, 0.08, 0.12)
	head_style.set_corner_radius_all(22)
	head_style.set_border_width_all(3)
	head_style.border_color = Color(0.03, 0.02, 0.08)
	head.add_theme_stylebox_override("panel", head_style)
	head.size = Vector2(44.0, 44.0)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(head)
	for side in [-1.0, 1.0]:
		var eye := Polygon2D.new()
		eye.color = Color(0.97, 0.97, 1.0)
		eye.polygon = PackedVector2Array([
			Vector2(0.0, 0.0), Vector2(9.0 * side, -3.0), Vector2(11.0 * side, 6.0), Vector2(2.0 * side, 8.0)
		])
		eye.position = Vector2(22.0 + 3.0 * side, 18.0)
		head.add_child(eye)
	health_back = ColorRect.new()
	health_back.color = Color(0.04, 0.03, 0.10)
	health_back.position = Vector2(50.0, 12.0)
	health_back.size = Vector2(232.0, 20.0)
	health_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(health_back)
	health_fill = ColorRect.new()
	health_fill.color = Color(0.25, 0.85, 0.3)
	health_fill.position = Vector2(54.0, 16.0)
	health_fill.size = Vector2(224.0, 12.0)
	health_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(health_fill)
	# Glossy highlight along the top of the fill.
	var sheen := ColorRect.new()
	sheen.color = Color(1.0, 1.0, 1.0, 0.28)
	sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheen.set_anchors_preset(Control.PRESET_TOP_WIDE)
	sheen.offset_bottom = 4.0
	health_fill.add_child(sheen)
	# Head icon on top of the frame.
	hud_root.move_child(head, -1)

	combo_label = Label.new()
	_style_label(combo_label, 40, Color(1.0, 0.86, 0.15))
	combo_label.visible = false
	hud_layer.add_child(combo_label)
	status_label = Label.new()
	_style_label(status_label, 20, Color(1.0, 0.45, 0.35))
	hud_layer.add_child(status_label)

	# Objective arrow (top centre) pointing at the nearest street crime.
	objective_arrow = Polygon2D.new()
	objective_arrow.polygon = PackedVector2Array([
		Vector2(0.0, -22.0), Vector2(16.0, 6.0), Vector2(6.0, 4.0), Vector2(6.0, 18.0),
		Vector2(-6.0, 18.0), Vector2(-6.0, 4.0), Vector2(-16.0, 6.0)
	])
	objective_arrow.color = Color(1.0, 0.28, 0.18)
	var arrow_outline := Line2D.new()
	arrow_outline.points = objective_arrow.polygon
	arrow_outline.add_point(objective_arrow.polygon[0])
	arrow_outline.width = 3.0
	arrow_outline.default_color = Color(0.03, 0.02, 0.08)
	objective_arrow.add_child(arrow_outline)
	objective_arrow.visible = false
	hud_layer.add_child(objective_arrow)
	objective_label = Label.new()
	_style_label(objective_label, 18, Color(1.0, 0.95, 0.85))
	hud_layer.add_child(objective_label)

func _style_label(label: Label, size: int, color: Color) -> void:
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.08))
	label.add_theme_constant_override("outline_size", maxi(4, size / 5))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _update_hud() -> void:
	if hud_root == null:
		return
	var view: Vector2 = get_viewport().get_visible_rect().size
	var ratio: float = clampf(health / tuning.player_max_health, 0.0, 1.0)
	health_fill.size.x = 224.0 * ratio
	health_fill.color = Color(0.25, 0.85, 0.3) if ratio > 0.35 else Color(0.9, 0.2, 0.15)
	var frame_delta: float = get_process_delta_time()
	combo_pop = maxf(combo_pop - frame_delta * 4.0, 0.0)
	combo_label.visible = combo_count >= 2
	if combo_label.visible:
		combo_label.text = "%d HITS!" % combo_count
		combo_label.position = Vector2(view.x - 270.0, view.y * 0.3)
		combo_label.pivot_offset = Vector2(100.0, 26.0)
		combo_label.scale = Vector2.ONE * (1.0 + combo_pop * 0.35)


	var enemies: int = spawner.get_active_enemy_count() if spawner != null else 0
	var target: Vector3 = spawner.nearest_group_center(player.global_position) if spawner != null else Vector3.INF
	var has_target: bool = enemies > 0 and target != Vector3.INF
	var distance: float = Vector2(target.x - player.global_position.x, target.z - player.global_position.z).length() if has_target else INF
	status_label.text = "THUGS: %d" % enemies if has_target and distance < 40.0 else ""
	status_label.position = Vector2(view.x - 30.0 - status_label.size.x, 16.0)
	objective_arrow.visible = has_target and distance >= 40.0
	objective_label.visible = objective_arrow.visible
	if objective_arrow.visible:
		var yaw: float = world.camera_yaw
		var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
		var right := Vector3(cos(yaw), 0.0, -sin(yaw))
		var to_target: Vector3 = target - player.global_position
		objective_arrow.rotation = atan2(to_target.dot(right), to_target.dot(forward))
		objective_arrow.position = Vector2(view.x * 0.5, 40.0)
		objective_label.text = "CRIME  %dm" % int(distance)
		objective_label.position = Vector2(view.x * 0.5 - objective_label.size.x * 0.5, 64.0)

func has_enemies_near(radius: float) -> bool:
	for enemy in get_tree().get_nodes_in_group("combat_enemies"):
		if is_instance_valid(enemy) and enemy.is_targetable() and not enemy.is_downed():
			if enemy.global_position.distance_to(player.global_position) <= radius:
				return true
	return false
