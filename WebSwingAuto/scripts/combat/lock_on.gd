class_name LockOn
extends Node3D

# Soft and hard lock-on for the player. The soft target is whatever a Web Strike
# would pick right now and gets a faint reticle. Holding L2 (V) makes the lock
# hard: the target is frozen, all targeted moves use it, and a right-stick flick
# (mouse wheel on keyboard) moves it to the next enemy in that direction.
# The lock drops when the target is defeated, leaves lock_break_range, or L2 is
# released. One reticle node is reused for everything.

const WebStrikeMathScript = preload("res://scripts/combat/web_strike_math.gd")
const RING_SEGMENTS := 24

var combat                      # CombatController (duck-typed)
var tuning
var target = null               # hard-locked enemy
var hard := false
var soft_target = null
var dropped_until_release := false
var switch_armed := true
var soft_timer := 0.0
var reticle: MeshInstance3D
var reticle_material: StandardMaterial3D
var spin := 0.0

func setup(owner_combat, combat_tuning) -> void:
	combat = owner_combat
	tuning = combat_tuning
	_build_reticle()

# ---------------------------------------------------------------- pure helpers

static func is_valid_target(enemy, player_position: Vector3, break_range: float) -> bool:
	if not is_instance_valid(enemy) or not enemy.is_targetable():
		return false
	return enemy.global_position.distance_to(player_position) <= break_range

# World yaw that makes a camera look from `from` toward `to` on the ground plane.
static func yaw_to_target(from: Vector3, to: Vector3) -> float:
	return atan2(-(to.x - from.x), -(to.z - from.z))

# One camera-yaw easing step, limited to `max_rate` radians per second.
static func yaw_step(current: float, desired: float, max_rate: float, smoothing: float, delta: float) -> float:
	var difference: float = wrapf(desired - current, -PI, PI)
	var eased: float = difference * (1.0 - exp(-smoothing * delta))
	var limit: float = max_rate * delta
	return clampf(eased, -limit, limit)

static func flick_fires(length: float, armed: bool, threshold: float) -> bool:
	return armed and length >= threshold

static func flick_rearmed(length: float, armed: bool, rearm: float) -> bool:
	return armed or length < rearm

# ---------------------------------------------------------------- state

func is_hard() -> bool:
	return hard and is_valid_target(target, combat.player.global_position, tuning.lock_break_range)

# The enemy that targeted moves should use, or null when there is no hard lock.
func current_target():
	return target if is_hard() else null

# hard_requested: L2 / V held (and not part of a web zip).
# flick: right-stick vector (x right, y down), used to switch targets.
func update(delta: float, hard_requested: bool, flick: Vector2) -> void:
	var player_position: Vector3 = combat.player.global_position
	if not hard_requested:
		hard = false
		target = null
		dropped_until_release = false
		switch_armed = true
	else:
		if hard and not is_valid_target(target, player_position, tuning.lock_break_range):
			# Defeated or out of range: stay dropped until L2 is pressed again.
			hard = false
			target = null
			dropped_until_release = true
		if not hard and not dropped_until_release:
			_acquire()
		if hard:
			var length: float = flick.length()
			if flick_fires(length, switch_armed, tuning.lock_switch_threshold):
				switch_armed = false
				switch_target(Vector2(flick.x, -flick.y))
			else:
				switch_armed = flick_rearmed(length, switch_armed, tuning.lock_switch_rearm)
	soft_timer -= delta
	if soft_timer <= 0.0:
		soft_timer = tuning.lock_soft_refresh_time
		soft_target = combat.find_strike_candidate()
	_update_reticle(delta)

func _acquire() -> void:
	var pick = soft_target
	if not is_valid_target(pick, combat.player.global_position, tuning.lock_acquire_range):
		pick = combat._find_target(tuning.lock_acquire_range, -1.0)
	if pick != null:
		target = pick
		hard = true

# Moves the hard lock to the next enemy in `direction` (x right, y up on screen).
# Returns true when the lock changed.
func switch_target(direction: Vector2) -> bool:
	if not hard or not is_instance_valid(target):
		return false
	var candidates: Array = []
	var positions: Array = []
	var player_position: Vector3 = combat.player.global_position
	for enemy in combat.get_tree().get_nodes_in_group("combat_enemies"):
		if enemy == target or not is_valid_target(enemy, player_position, tuning.lock_break_range):
			continue
		candidates.append(enemy)
		positions.append(enemy.global_position)
	var index: int = WebStrikeMathScript.pick_switch_target(
		target.global_position, positions, direction, combat.world.camera_yaw
	)
	if index < 0:
		return false
	target = candidates[index]
	return true

# ---------------------------------------------------------------- reticle

func _build_reticle() -> void:
	var inner := 0.42
	var outer := 0.5
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in range(RING_SEGMENTS):
		var angle: float = TAU * float(i) / float(RING_SEGMENTS)
		vertices.append(Vector3(cos(angle) * inner, sin(angle) * inner, 0.0))
		vertices.append(Vector3(cos(angle) * outer, sin(angle) * outer, 0.0))
	for i in range(RING_SEGMENTS):
		var a: int = i * 2
		var b: int = ((i + 1) % RING_SEGMENTS) * 2
		indices.append_array([a, a + 1, b + 1, a, b + 1, b])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	reticle_material = StandardMaterial3D.new()
	reticle_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	reticle_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	reticle_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	reticle_material.no_depth_test = true
	reticle_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	reticle_material.albedo_color = Color(1.0, 1.0, 1.0, 0.5)
	reticle = MeshInstance3D.new()
	reticle.name = "LockReticle"
	reticle.mesh = mesh
	reticle.material_override = reticle_material
	reticle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	reticle.visible = false
	add_child(reticle)

func _update_reticle(delta: float) -> void:
	if reticle == null:
		return
	var shown = target if is_hard() else soft_target
	if shown == null or not is_instance_valid(shown) or not shown.is_targetable():
		reticle.visible = false
		return
	reticle.visible = true
	var is_hard_lock: bool = is_hard()
	spin += delta
	var distance: float = combat.player.global_position.distance_to(shown.global_position)
	var size: float = clampf(distance * 0.07, 0.9, 3.2)
	if is_hard_lock:
		size *= 1.0 + 0.08 * sin(spin * 10.0)
		reticle_material.albedo_color = Color(1.0, 0.25, 0.2, 0.95)
	else:
		reticle_material.albedo_color = Color(1.0, 1.0, 1.0, 0.45)
	reticle.scale = Vector3.ONE * size
	reticle.global_position = shown.global_position + Vector3(0.0, 1.5, 0.0)
