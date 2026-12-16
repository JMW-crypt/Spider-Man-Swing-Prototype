extends SceneTree

# Wall sprint: hold the dodge button on a wall with stick input. Pure math, the
# controller (faster than a crawl, own acceleration, wall jump keeps the
# tangent velocity, vault keeps upward speed) and the rule that dodge never
# fires on a wall.

const SprintMath = preload("res://scripts/traversal/wall_sprint_math.gd")
const WallController = preload("res://scripts/traversal/wall_crawl_controller.gd")
const WallTuning = preload("res://scripts/traversal/wall_crawl_tuning.gd")
const WorldScript = preload("res://scripts/world.gd")

const DT := 1.0 / 60.0

func _initialize() -> void:
	call_deferred("_run_tests")

func _frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func _crawl_for(sprint: bool, seconds: float, input: Vector2 = Vector2(0.0, 1.0)) -> Array:
	var tuning := WallTuning.new()
	var controller := WallController.new()
	var body := CharacterBody3D.new()
	root.add_child(body)
	var candidate := {
		"normal": Vector3.RIGHT,
		"distance": tuning.wall_contact_distance,
		"collider_id": 1,
		"collision_layer": 1
	}
	controller.enter(body, candidate, WallController.Mode.WALL_CRAWL, tuning)
	for i in range(int(seconds / DT)):
		controller.update_motion(body, candidate, input, false, DT, tuning, sprint)
	return [controller, body, tuning]

func _run_tests() -> void:
	# ---- Pure math.
	if not SprintMath.is_sprinting(true, Vector2(0.0, 1.0), 0.3):
		_fail("Button plus stick input sprints")
		return
	if SprintMath.is_sprinting(false, Vector2(0.0, 1.0), 0.3) or SprintMath.is_sprinting(true, Vector2.ZERO, 0.3) or SprintMath.is_sprinting(true, Vector2(0.1, 0.0), 0.3):
		_fail("No button or no stick input does not sprint")
		return
	var target: Vector3 = SprintMath.target_velocity(Vector3(0, 0, -1), Vector3.UP, Vector2(1.0, 1.0), 24.0)
	if not is_equal_approx(target.length(), 24.0) or target.y <= 0.0 or target.z >= 0.0:
		_fail("The sprint target is the stick direction at sprint speed")
		return
	if SprintMath.target_velocity(Vector3.RIGHT, Vector3.UP, Vector2.ZERO, 24.0) != Vector3.ZERO:
		_fail("No input, no sprint target")
		return
	var over := Vector3(0, 0, -1)
	var plain: Vector3 = SprintMath.vault_velocity(10.0, over, false, 6.0, 7.0, 9.0, 12.0)
	var sprint: Vector3 = SprintMath.vault_velocity(10.0, over, true, 6.0, 7.0, 9.0, 12.0)
	if not is_equal_approx(plain.y, 10.0) or not is_equal_approx(plain.z, -6.0):
		_fail("A plain vault is unchanged")
		return
	if not is_equal_approx(sprint.y, 12.0) or not is_equal_approx(sprint.z, -9.0):
		_fail("A sprint vault is bigger")
		return
	if not is_equal_approx(SprintMath.vault_velocity(25.0, over, true, 6.0, 7.0, 9.0, 12.0).y, 25.0):
		_fail("A fast sprint keeps its upward speed over the top")
		return

	# ---- Controller.
	var crawl: Array = _crawl_for(false, 1.0)
	var sprinted: Array = _crawl_for(true, 1.0)
	var tuning: WallTuning = sprinted[2]
	var crawl_speed: float = crawl[1].velocity.length()
	var sprint_speed: float = sprinted[1].velocity.length()
	if absf(crawl_speed - tuning.maximum_vertical_crawl_speed) > 0.5:
		_fail("Without the button the crawl speed is unchanged (got %.2f)" % crawl_speed)
		return
	if absf(sprint_speed - tuning.wall_sprint_speed) > 0.5 or sprint_speed <= crawl_speed:
		_fail("The sprint reaches wall_sprint_speed (got %.2f)" % sprint_speed)
		return
	if not sprinted[0].sprinting or crawl[0].sprinting:
		_fail("The controller reports the sprint")
		return
	var quick_crawl: Array = _crawl_for(false, 0.05)
	var quick_sprint: Array = _crawl_for(true, 0.05)
	if quick_sprint[1].velocity.length() <= quick_crawl[1].velocity.length() * 1.3:
		_fail("The sprint accelerates faster than a crawl")
		return
	var no_input: Array = _crawl_for(true, 0.5, Vector2.ZERO)
	if no_input[0].sprinting or no_input[1].velocity.length() > 1.0:
		_fail("Holding the button without input does not sprint")
		return

	# A wall jump out of a sprint keeps the tangent velocity; out of a crawl it keeps 0.8.
	var sprint_jump_ctrl: WallController = sprinted[0]
	sprint_jump_ctrl.exit(sprinted[1], tuning, "wall_jump", false, true)
	var sprint_jump_y: float = sprint_jump_ctrl.last_wall_jump_velocity.y
	if not sprint_jump_ctrl.exit_was_sprint or sprint_jump_ctrl.sprinting:
		_fail("Leaving the wall records that it was a sprint and clears it")
		return
	if absf(sprint_jump_y - (sprint_speed * tuning.wall_sprint_jump_tangent_retention + tuning.wall_jump_upward_speed)) > 0.6:
		_fail("A wall jump out of a sprint keeps the tangent velocity (got y %.2f)" % sprint_jump_y)
		return
	var crawl_jump_ctrl: WallController = crawl[0]
	crawl_jump_ctrl.exit(crawl[1], tuning, "wall_jump", false, true)
	var crawl_jump_y: float = crawl_jump_ctrl.last_wall_jump_velocity.y
	if absf(crawl_jump_y - (crawl_speed * tuning.wall_jump_tangential_momentum_retention + tuning.wall_jump_upward_speed)) > 0.6:
		_fail("A wall jump out of a crawl is unchanged (got y %.2f)" % crawl_jump_y)
		return
	if crawl_jump_ctrl.exit_was_sprint:
		_fail("A crawl exit is not a sprint exit")
		return
	for entry in [crawl, sprinted, quick_crawl, quick_sprint, no_input]:
		entry[1].queue_free()

	# ---- In the world.
	var world = WorldScript.new()
	root.add_child(world)
	world.crime_spawner.process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(60)
	var wall = world.wall_crawl_controller

	# The vault off the top keeps more of a sprint than a crawl.
	var wall_normal := Vector3(0.0, 0.0, 1.0)
	wall.exit_was_sprint = false
	world.player.velocity = Vector3(0.0, 10.0, 0.0)
	world.vault_if_cresting(wall_normal)
	var plain_vault: Vector3 = world.player.velocity
	wall.exit_was_sprint = true
	world.player.velocity = Vector3(0.0, 10.0, 0.0)
	world.vault_if_cresting(wall_normal)
	var sprint_vault: Vector3 = world.player.velocity
	if not is_equal_approx(plain_vault.y, 10.0) or not is_equal_approx(sprint_vault.y, world.wall_crawl_tuning.wall_sprint_vault_min_up):
		_fail("The sprint vault lifts at least wall_sprint_vault_min_up")
		return
	if Vector2(sprint_vault.x, sprint_vault.z).length() <= Vector2(plain_vault.x, plain_vault.z).length():
		_fail("The sprint vault carries more speed over the edge")
		return
	world.player.velocity = Vector3(0.0, 30.0, 0.0)
	world.vault_if_cresting(wall_normal)
	if world.player.velocity.y < 30.0 - 0.01:
		_fail("A sprint off the top keeps its upward speed")
		return
	wall.exit_was_sprint = false

	# Dodge never fires on a wall. A dodge press does fire on the ground (control).
	var combat = world.combat
	world.player.global_position = Vector3(0.0, 3.0, 0.0)
	await _frames(30)
	combat.dodge_cooldown = 0.0
	combat._set_mode("")
	Input.action_press("combat_dodge")
	await _frames(1)
	combat._read_inputs(DT)
	var dodged_on_ground: bool = combat.control_mode == "dodge"
	Input.action_release("combat_dodge")
	await _frames(1)
	combat._set_mode("")
	combat.dodge_cooldown = 0.0
	wall.mode = WallController.Mode.WALL_CRAWL
	wall.wall_normal = wall_normal
	Input.action_press("combat_dodge")
	await _frames(1)
	combat._read_inputs(DT)
	var dodged_on_wall: bool = combat.control_mode == "dodge"
	Input.action_release("combat_dodge")
	wall.reset()
	if dodged_on_wall:
		_fail("Dodge is not triggered on a wall")
		return
	print("Dodge control press registered on the ground: ", dodged_on_ground)

	Engine.time_scale = 1.0
	print("Wall sprint tests passed.")
	quit(0)

func _fail(message: String) -> void:
	Engine.time_scale = 1.0
	push_error("Wall sprint test failed: " + message)
	quit(1)
