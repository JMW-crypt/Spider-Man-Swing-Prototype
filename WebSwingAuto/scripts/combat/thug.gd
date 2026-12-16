class_name Thug
extends CharacterBody3D

# Street thug: telegraphs attacks, gets knocked down and stands back up
# unless you bind him with cable while he's down.

enum Kind { BRAWLER, GUNMAN, BRUISER }
enum State {
	IDLE, CHASE, WINDUP, ATTACK, RECOVER, STAGGER, KNOCKDOWN, GETUP,
	LAUNCHED, YANKED, HELD, THROWN, WEBBED, DEFEATED
}

const ENEMY_LAYER := 4          # physics layer 3
const WEB_SPLAT_SHADER = preload("res://shaders/web_splat.gdshader")
const ThugModelVisualScript = preload("res://scripts/combat/thug_model_visual.gd")
# Threat bubbles: green = aware, yellow = winding up, red = hit incoming.
const THREAT_GREEN := Color(0.35, 0.95, 0.35)
const THREAT_YELLOW := Color(1.0, 0.86, 0.15)
const THREAT_RED := Color(1.0, 0.22, 0.2)
const WORLD_MASK := 1

var context                     # CombatController (untyped: duck-typed calls)
var kind: int = Kind.BRAWLER
var state: int = State.IDLE
var state_time := 0.0
var max_health := 100.0
var health := 100.0
var web_amount := 0.0
var move_speed := 7.0
var attack_range := 1.9
var windup_time := 0.55
var attack_damage := 9.0
var attack_cooldown := 0.0
var has_attack_token := false
var knocked_out := false
var juggle_time := 0.0
var yank_target := Vector3.ZERO
var yank_speed := 0.0
var held_position := Vector3.ZERO
var thrown_damage := 0.0
var wander_target := Vector3.ZERO
var home := Vector3.ZERO
var facing_yaw := 0.0
var defeated_time := 0.0
var flash_time := 0.0
# True when the last hit was blocked by a bruiser's guard (unbounced Web Strike).
var last_hit_guarded := false

var visual_root: Node3D
var torso: Node3D
var head: Node3D
var left_arm: Node3D
var right_arm: Node3D
var left_leg: Node3D
var right_leg: Node3D
var cocoon: MeshInstance3D
var threat_bubble: Label3D
var web_splat: MeshInstance3D
var body_meshes: Array[MeshInstance3D] = []
var threat_flash_material: Material
var normal_materials: Dictionary = {}
var model_visual    # ThugModelVisualScript when the rigged model is available (else box body)

func setup(combat_context, enemy_kind: int, shared: Dictionary, spawn_position: Vector3) -> void:
	context = combat_context
	kind = enemy_kind
	home = spawn_position
	wander_target = spawn_position
	collision_layer = ENEMY_LAYER
	collision_mask = WORLD_MASK
	floor_snap_length = 0.4
	add_to_group("combat_enemies")
	match kind:
		Kind.GUNMAN:
			max_health = 70.0
			move_speed = 6.0
			attack_range = 15.0
			windup_time = 0.9
			attack_damage = 6.0
		Kind.BRUISER:
			max_health = 170.0
			move_speed = 5.2
			attack_range = 2.3
			windup_time = 0.8
			attack_damage = 15.0
		_:
			max_health = 100.0
	health = max_health
	attack_cooldown = randf_range(0.4, 1.4)
	_build_visual(shared)
	position = spawn_position + Vector3(0.0, 1.0, 0.0)

func _build_visual(shared: Dictionary) -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.45
	capsule.height = 1.9
	shape.shape = capsule
	add_child(shape)

	var scale_factor: float = 1.3 if kind == Kind.BRUISER else 1.0
	visual_root = Node3D.new()
	visual_root.name = "Visual"
	visual_root.scale = Vector3.ONE * scale_factor
	visual_root.position = Vector3(0.0, -0.95, 0.0)
	add_child(visual_root)
	var shirt: Material = shared["shirt_materials"][randi() % int(shared["shirt_materials"].size())]
	if kind == Kind.GUNMAN:
		shirt = shared["gunman_material"]
	var pants: Material = shared["pants_material"]
	var skin: Material = shared["skin_material"]
	var outline: Material = shared["outline_material"]
	threat_flash_material = shared["threat_material"]

	if ThugModelVisualScript.is_ready():
		model_visual = ThugModelVisualScript.new()
		add_child(model_visual)
		model_visual.build(self, kind, shared.get("gun_material"))
		right_arm = model_visual.muzzle_node()
	else:
		_build_box_body(shared, shirt, pants, skin, outline)
	_build_effects(shared)

func _build_box_body(shared: Dictionary, shirt: Material, pants: Material, skin: Material, outline: Material) -> void:
	torso = Node3D.new()
	torso.position = Vector3(0.0, 1.0, 0.0)
	visual_root.add_child(torso)
	_add_part(torso, shared["box"], Vector3(0.0, 0.33, 0.0), Vector3(0.66, 0.7, 0.38), shirt, outline)
	head = Node3D.new()
	head.position = Vector3(0.0, 0.86, 0.0)
	torso.add_child(head)
	_add_part(head, shared["sphere"], Vector3.ZERO, Vector3(0.36, 0.38, 0.36), skin, outline)
	_add_part(head, shared["box"], Vector3(0.0, 0.17, 0.02), Vector3(0.38, 0.12, 0.4), pants, null)
	left_arm = _limb(torso, Vector3(-0.42, 0.62, 0.0), shared["box"], Vector3(0.2, 0.68, 0.22), shirt, outline)
	right_arm = _limb(torso, Vector3(0.42, 0.62, 0.0), shared["box"], Vector3(0.2, 0.68, 0.22), shirt, outline)
	left_leg = _limb(visual_root, Vector3(-0.17, 1.0, 0.0), shared["box"], Vector3(0.24, 0.98, 0.26), pants, outline)
	right_leg = _limb(visual_root, Vector3(0.17, 1.0, 0.0), shared["box"], Vector3(0.24, 0.98, 0.26), pants, outline)
	if kind == Kind.GUNMAN:
		_add_part(right_arm, shared["box"], Vector3(0.0, -0.72, -0.18), Vector3(0.1, 0.14, 0.42), shared["gun_material"], null)

func _build_effects(shared: Dictionary) -> void:
	var scale_factor: float = 1.3 if kind == Kind.BRUISER else 1.0
	cocoon = MeshInstance3D.new()
	cocoon.mesh = shared["sphere"]
	cocoon.material_override = shared["web_material"]
	cocoon.scale = Vector3(0.95, 1.9, 0.75)
	cocoon.position = Vector3(0.0, 1.05, 0.0)
	cocoon.visible = false
	visual_root.add_child(cocoon)

	threat_bubble = Label3D.new()
	threat_bubble.text = "!"
	threat_bubble.font_size = 96
	threat_bubble.pixel_size = 0.009
	threat_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	threat_bubble.no_depth_test = true
	threat_bubble.outline_size = 26
	threat_bubble.outline_modulate = Color(0.03, 0.03, 0.06)
	threat_bubble.position = Vector3(0.0, 1.55 * scale_factor, 0.0)
	threat_bubble.visible = false
	add_child(threat_bubble)

	web_splat = MeshInstance3D.new()
	var splat_mesh := PlaneMesh.new()
	splat_mesh.size = Vector2(2.6, 2.6)
	web_splat.mesh = splat_mesh
	var splat_material := ShaderMaterial.new()
	splat_material.shader = WEB_SPLAT_SHADER
	web_splat.material_override = splat_material
	web_splat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	web_splat.visible = false
	add_child(web_splat)

func _limb(parent: Node3D, pivot_position: Vector3, mesh: Mesh, size: Vector3, material: Material, outline: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pivot_position
	parent.add_child(pivot)
	_add_part(pivot, mesh, Vector3(0.0, -size.y * 0.5, 0.0), size, material, outline)
	return pivot

func _add_part(parent: Node3D, mesh: Mesh, part_position: Vector3, size: Vector3, material: Material, outline: Material) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = part_position
	part.scale = size
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	body_meshes.append(part)
	normal_materials[part.get_instance_id()] = material
	if outline != null:
		var outline_part := MeshInstance3D.new()
		outline_part.mesh = mesh
		outline_part.position = part_position
		outline_part.scale = size
		outline_part.material_override = outline
		outline_part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(outline_part)

# ---------------------------------------------------------------- queries

func is_targetable() -> bool:
	return state != State.DEFEATED and state != State.HELD

func is_downed() -> bool:
	return state == State.KNOCKDOWN or state == State.GETUP

func is_airborne_victim() -> bool:
	return state == State.LAUNCHED or state == State.THROWN

func is_defeated() -> bool:
	return state == State.DEFEATED

# Surge siphon: a thug who is down, bound up or held can be finished off.
func is_siphonable() -> bool:
	return state in [State.KNOCKDOWN, State.GETUP, State.WEBBED, State.HELD]

func is_threatening() -> bool:
	return state == State.WINDUP

func time_until_attack() -> float:
	return maxf(windup_time - state_time, 0.0) if state == State.WINDUP else INF

func chest_position() -> Vector3:
	return global_position + Vector3(0.0, 0.35, 0.0)

# ---------------------------------------------------------------- reactions

# hit keys: damage, knockback (Vector3), launch (float), knockdown (bool), heavy (bool)
func receive_hit(hit: Dictionary) -> void:
	if state == State.DEFEATED:
		return
	var damage: float = float(hit.get("damage", 10.0))
	last_hit_guarded = false
	if (
		kind == Kind.BRUISER
		and hit.get("web_strike", false)
		and not hit.get("breaks_guard", false)
		and state != State.WEBBED
		and not is_downed()
		and not is_airborne_victim()
	):
		# Heavies guard an unbounced Web Strike: chip damage, no knockdown.
		var guarded_damage: float = damage * float(hit.get("guard_damage_scale", 0.35))
		if health - guarded_damage > 0.0:
			health -= guarded_damage
			flash_time = 0.08
			last_hit_guarded = true
			velocity.x = 0.0
			velocity.z = 0.0
			return
	if state == State.WEBBED:
		damage *= 1.25
	health -= damage
	flash_time = 0.08
	_release_token()
	var knockback: Vector3 = hit.get("knockback", Vector3.ZERO)
	var launch: float = float(hit.get("launch", 0.0))
	var knockdown: bool = bool(hit.get("knockdown", false))
	if health <= 0.0:
		knocked_out = true
		knockdown = true
	if state == State.WEBBED and not knockdown:
		velocity = Vector3.ZERO
		return
	if state == State.LAUNCHED or (not is_on_floor() and launch == 0.0 and not knockdown):
		# Juggle: keep him aloft while the air combo continues.
		velocity = knockback * 0.4 + Vector3(0.0, 3.2, 0.0)
		juggle_time = 0.55
		_set_state(State.LAUNCHED)
		return
	if launch > 0.0:
		velocity = knockback + Vector3(0.0, launch, 0.0)
		juggle_time = 0.0
		_set_state(State.LAUNCHED)
	elif launch < 0.0:
		velocity = knockback + Vector3(0.0, launch, 0.0)
		_set_state(State.THROWN)
		thrown_damage = 0.0
	elif knockdown:
		velocity = knockback + Vector3(0.0, 4.5, 0.0)
		_set_state(State.THROWN)
		thrown_damage = 0.0
	else:
		velocity = knockback
		_set_state(State.STAGGER)

func add_web(amount: float) -> void:
	if state == State.DEFEATED:
		return
	if is_downed():
		# Bind a downed thug and he stays down.
		_defeat()
		return
	web_amount = minf(web_amount + amount, 1.0)
	if web_amount >= 1.0 and state != State.WEBBED:
		_release_token()
		velocity = Vector3.ZERO
		_set_state(State.WEBBED)

# Surge siphon: finishes the thug off (no cable needed).
func siphon() -> void:
	if state == State.DEFEATED:
		return
	flash_time = 0.12
	_defeat()

# Form-swap burst: shoves a standing thug back with a short stagger.
func push_back(push_velocity: Vector3) -> void:
	if state in [State.IDLE, State.CHASE, State.WINDUP, State.ATTACK, State.RECOVER, State.STAGGER]:
		_release_token()
		velocity = push_velocity
		_set_state(State.STAGGER)

func yank_toward(target: Vector3, speed: float) -> void:
	if state == State.DEFEATED:
		return
	_release_token()
	yank_target = target
	yank_speed = speed
	_set_state(State.YANKED)

func grab() -> void:
	_release_token()
	_set_state(State.HELD)

func set_held_position(target: Vector3) -> void:
	held_position = target

func throw_with(throw_velocity: Vector3, damage: float) -> void:
	velocity = throw_velocity
	thrown_damage = damage
	_set_state(State.THROWN)

func _defeat() -> void:
	_release_token()
	web_amount = 1.0
	velocity = Vector3.ZERO
	_set_state(State.DEFEATED)
	if context != null and context.has_method("on_enemy_defeated"):
		context.on_enemy_defeated(self)

func _set_state(next_state: int) -> void:
	state = next_state
	state_time = 0.0

func _release_token() -> void:
	if has_attack_token and context != null:
		context.release_attack_token(self)
	has_attack_token = false

# ---------------------------------------------------------------- update

func _physics_process(delta: float) -> void:
	if context == null:
		return
	state_time += delta
	attack_cooldown -= delta
	flash_time -= delta
	var tuning = context.tuning
	var player: CharacterBody3D = context.player
	var to_player: Vector3 = player.global_position - global_position
	var flat_to_player := Vector3(to_player.x, 0.0, to_player.z)
	var distance: float = flat_to_player.length()
	var gravity: float = tuning.enemy_gravity

	if web_amount > 0.0 and web_amount < 1.0 and state != State.DEFEATED:
		web_amount = maxf(web_amount - tuning.web_decay_per_second * delta, 0.0)

	match state:
		State.IDLE:
			_steer_toward(wander_target, move_speed * 0.3, delta)
			if global_position.distance_to(wander_target) < 1.5 or state_time > 4.0:
				wander_target = home + Vector3(randf_range(-6.0, 6.0), 0.0, randf_range(-6.0, 6.0))
				state_time = 0.0
			if distance < tuning.enemy_aggro_range and context.is_player_reachable(self):
				_set_state(State.CHASE)
		State.CHASE:
			if distance > tuning.enemy_aggro_range * 1.5 or not context.is_player_reachable(self):
				_set_state(State.IDLE)
			elif kind == Kind.GUNMAN:
				var desired := global_position
				if distance < 8.0:
					desired = global_position - flat_to_player.normalized() * 4.0
				elif distance > 14.0:
					desired = player.global_position
				_steer_toward(desired, move_speed, delta)
				_face(flat_to_player, delta, 10.0)
				if attack_cooldown <= 0.0 and distance <= attack_range and context.request_attack_token(self):
					has_attack_token = true
					_set_state(State.WINDUP)
			else:
				if distance > attack_range:
					_steer_toward(player.global_position, move_speed, delta)
				else:
					_brake(delta)
				_face(flat_to_player, delta, 10.0)
				if distance <= attack_range + 0.3 and attack_cooldown <= 0.0 and context.request_attack_token(self):
					has_attack_token = true
					_set_state(State.WINDUP)
		State.WINDUP:
			_brake(delta)
			_face(flat_to_player, delta, 14.0)
			context.notify_threat(self, windup_time - state_time)
			if state_time >= windup_time:
				_resolve_attack(distance, to_player)
				_set_state(State.ATTACK)
		State.ATTACK:
			_brake(delta)
			if state_time >= 0.15:
				_set_state(State.RECOVER)
		State.RECOVER:
			_brake(delta)
			if state_time >= 0.55:
				_release_token()
				attack_cooldown = randf_range(1.0, 2.2) if kind != Kind.GUNMAN else randf_range(1.6, 2.8)
				_set_state(State.CHASE)
		State.STAGGER:
			_friction(delta, 10.0)
			if state_time >= 0.4:
				_set_state(State.CHASE)
		State.KNOCKDOWN:
			_friction(delta, 14.0)
			if knocked_out and state_time >= 0.9:
				_defeat()
			elif state_time >= tuning.knockdown_time:
				_set_state(State.GETUP)
		State.GETUP:
			_brake(delta)
			if state_time >= 0.6:
				_set_state(State.CHASE)
		State.LAUNCHED:
			juggle_time -= delta
			gravity *= 0.2 if juggle_time > 0.0 else 1.0
			if is_on_floor() and state_time > 0.15 and velocity.y <= 0.0:
				velocity = Vector3.ZERO
				_set_state(State.KNOCKDOWN)
		State.YANKED:
			var to_target: Vector3 = yank_target - global_position
			if to_target.length() < 1.4 or state_time > 0.5:
				velocity = Vector3.ZERO
				_set_state(State.STAGGER)
			else:
				velocity = to_target.normalized() * yank_speed
				gravity = 0.0
		State.HELD:
			global_position = held_position
			velocity = Vector3.ZERO
			gravity = 0.0
		State.THROWN:
			context.thrown_enemy_update(self)
			if state_time > 0.12 and (is_on_floor() or is_on_wall()):
				if thrown_damage > 0.0:
					health -= thrown_damage
					context.fx.pop_word(global_position, true)
					context.fx.hit_flash(global_position, 1.6)
					if health <= 0.0:
						knocked_out = true
				velocity = Vector3.ZERO
				_set_state(State.KNOCKDOWN)
		State.WEBBED:
			velocity = Vector3(0.0, velocity.y, 0.0)
			if state_time >= tuning.webbed_time:
				web_amount = 0.0
				_set_state(State.CHASE)
		State.DEFEATED:
			_friction(delta, 14.0)
			defeated_time += delta
			if defeated_time > 14.0:
				queue_free()
				return

	if state != State.HELD:
		if not is_on_floor():
			velocity.y -= gravity * delta
		elif velocity.y < 0.0:
			velocity.y = 0.0
		if state in [State.IDLE, State.CHASE]:
			velocity += context.separation_push(self) * delta
		move_and_slide()
	_update_pose(delta)

func _resolve_attack(distance: float, to_player: Vector3) -> void:
	if kind == Kind.GUNMAN:
		var muzzle: Vector3 = right_arm.global_position + Vector3(0.0, -0.4, 0.0)
		var target: Vector3 = context.player.global_position + Vector3(0.0, 0.4, 0.0)
		var landed: bool = distance <= attack_range + 2.0 and context.player_take_hit(attack_damage, global_position)
		var miss_offset := Vector3.ZERO if landed else Vector3(randf_range(-2.0, 2.0), randf_range(0.5, 2.0), randf_range(-2.0, 2.0))
		context.fx.add_strand(muzzle, target + miss_offset, 0.12, 0.0, null, 0.05)
		if landed:
			context.fx.pop_word(target, false, "BLAM!", Color(1.0, 0.55, 0.1))
		return
	if distance <= attack_range + 0.7 and absf(to_player.y) < 2.6:
		if context.player_take_hit(attack_damage, global_position):
			context.fx.pop_word(context.player.global_position, kind == Kind.BRUISER, "OOF!" if kind != Kind.BRUISER else "KRUNCH!", Color(1.0, 0.3, 0.3))

func _steer_toward(target: Vector3, speed: float, delta: float) -> void:
	var offset := target - global_position
	offset.y = 0.0
	var desired := Vector3.ZERO
	if offset.length() > 0.5:
		desired = offset.normalized() * speed
		_face(offset, delta, 8.0)
	velocity.x = move_toward(velocity.x, desired.x, 30.0 * delta)
	velocity.z = move_toward(velocity.z, desired.z, 30.0 * delta)

func _brake(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)

func _friction(delta: float, amount: float) -> void:
	if is_on_floor():
		velocity.x = move_toward(velocity.x, 0.0, amount * delta)
		velocity.z = move_toward(velocity.z, 0.0, amount * delta)

func _face(direction: Vector3, delta: float, rate: float) -> void:
	if direction.length_squared() < 0.0001:
		return
	var target_yaw: float = atan2(-direction.x, -direction.z)
	facing_yaw = lerp_angle(facing_yaw, target_yaw, 1.0 - exp(-rate * delta))

# ---------------------------------------------------------------- pose

func _update_threat_bubble() -> void:
	if threat_bubble == null:
		return
	var bubble_on := false
	var color := THREAT_GREEN
	var pulse := 1.0
	match state:
		State.CHASE, State.RECOVER:
			bubble_on = true
		State.WINDUP:
			bubble_on = true
			var t: float = state_time / maxf(windup_time, 0.01)
			color = THREAT_YELLOW if t < 0.55 else THREAT_RED
			pulse = 1.0 + 0.25 * absf(sin(state_time * 18.0))
		State.ATTACK:
			bubble_on = true
			color = THREAT_RED
			pulse = 1.3
	threat_bubble.visible = bubble_on
	if bubble_on:
		threat_bubble.modulate = color
		threat_bubble.scale = Vector3.ONE * pulse

func _update_pose(delta: float) -> void:
	if visual_root == null:
		return
	var blend: float = 1.0 - exp(-14.0 * delta)
	var lie := 0.0
	var arm_l := 0.0
	var arm_r := 0.0
	var leg_l := 0.0
	var leg_r := 0.0
	var torso_pitch := 0.0
	var speed: float = Vector2(velocity.x, velocity.z).length()
	var stride: float = sin(Time.get_ticks_msec() * 0.012 * maxf(speed, 1.0) / 4.0) * clampf(speed / 6.0, 0.0, 1.0)
	match state:
		State.IDLE, State.CHASE:
			leg_l = stride * 0.7
			leg_r = -stride * 0.7
			arm_l = -stride * 0.5 - 0.3
			arm_r = stride * 0.5 - 0.3
			if kind == Kind.GUNMAN:
				arm_r = 1.5
		State.WINDUP:
			var t: float = clampf(state_time / windup_time, 0.0, 1.0)
			torso_pitch = 0.25 * t
			arm_r = lerpf(-0.3, -2.6, t) if kind != Kind.GUNMAN else 1.55
			arm_l = -0.4
		State.ATTACK:
			torso_pitch = -0.35
			arm_r = 1.45
			arm_l = 0.2
		State.STAGGER, State.YANKED:
			torso_pitch = 0.5
			arm_l = 0.6
			arm_r = 0.6
		State.KNOCKDOWN, State.DEFEATED, State.THROWN:
			lie = 1.0
			arm_l = -2.6
			arm_r = -2.6
		State.GETUP:
			lie = 1.0 - clampf(state_time / 0.6, 0.0, 1.0)
		State.LAUNCHED:
			lie = 0.6
			arm_l = -2.0
			arm_r = -2.4
			leg_l = 0.5
		State.HELD:
			lie = 1.0
			leg_l = 0.4
			leg_r = -0.4
		State.WEBBED:
			arm_l = 0.1
			arm_r = 0.1
	visual_root.rotation.y = facing_yaw
	visual_root.rotation.x = lerp_angle(visual_root.rotation.x, PI * 0.5 * lie, blend)
	if model_visual != null:
		model_visual.update_visual(delta)
		model_visual.set_flash(flash_time > 0.0)
		_update_effects()
		return
	torso.rotation.x = lerp_angle(torso.rotation.x, torso_pitch, blend)
	left_arm.rotation.x = lerp_angle(left_arm.rotation.x, arm_l, blend)
	right_arm.rotation.x = lerp_angle(right_arm.rotation.x, arm_r, blend)
	left_leg.rotation.x = lerp_angle(left_leg.rotation.x, leg_l, blend)
	right_leg.rotation.x = lerp_angle(right_leg.rotation.x, leg_r, blend)
	_update_effects()
	for mesh in body_meshes:
		if flash_time > 0.0:
			mesh.material_override = threat_flash_material
		else:
			mesh.material_override = normal_materials[mesh.get_instance_id()]

func _update_effects() -> void:
	cocoon.visible = web_amount > 0.05 or state == State.DEFEATED
	if cocoon.visible:
		var amount: float = 1.0 if state == State.DEFEATED or state == State.WEBBED else web_amount
		cocoon.scale = Vector3(0.6 + 0.4 * amount, 0.5 + 1.4 * amount, 0.5 + 0.3 * amount)
	_update_threat_bubble()
	if web_splat != null:
		web_splat.visible = state == State.DEFEATED or state == State.WEBBED
		if web_splat.visible:
			web_splat.global_position = Vector3(global_position.x, 0.04, global_position.z)
			web_splat.global_rotation = Vector3.ZERO
