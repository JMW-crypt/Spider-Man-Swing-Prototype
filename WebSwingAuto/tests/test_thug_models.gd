extends SceneTree

# Animated thug bodies (scripts/combat/thug_model_visual.gd).

const WorldScript = preload("res://scripts/world.gd")
const ThugScript = preload("res://scripts/combat/thug.gd")
const Visual = preload("res://scripts/combat/thug_model_visual.gd")

func _initialize() -> void:
	call_deferred("_run_tests")

func _frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func _run_tests() -> void:
	# The visual mirrors thug.gd's State enum with plain constants.
	var mirror := {
		"IDLE": Visual.S_IDLE, "CHASE": Visual.S_CHASE, "WINDUP": Visual.S_WINDUP,
		"ATTACK": Visual.S_ATTACK, "RECOVER": Visual.S_RECOVER, "STAGGER": Visual.S_STAGGER,
		"KNOCKDOWN": Visual.S_KNOCKDOWN, "GETUP": Visual.S_GETUP, "LAUNCHED": Visual.S_LAUNCHED,
		"YANKED": Visual.S_YANKED, "HELD": Visual.S_HELD, "THROWN": Visual.S_THROWN,
		"WEBBED": Visual.S_WEBBED, "DEFEATED": Visual.S_DEFEATED,
	}
	for state_name in mirror:
		if ThugScript.State[state_name] != mirror[state_name]:
			_fail("Visual's S_%s matches thug.gd State.%s" % [state_name, state_name])
			return
	if ThugScript.Kind.GUNMAN != Visual.K_GUNMAN:
		_fail("Visual's K_GUNMAN matches thug.gd Kind.GUNMAN")
		return

	# Clothing regions from T-pose height / reach fractions.
	var regions := [[0.95, 0.0, 0], [0.8, 0.9, 1], [0.8, 0.5, 2], [0.7, 0.05, 3], [0.51, 0.05, 4], [0.3, 0.05, 5], [0.02, 0.05, 6]]
	for r in regions:
		if Visual.region_of(r[0], r[1]) != r[2]:
			_fail("region_of(%.2f, %.2f) is region %d" % [r[0], r[1], r[2]])
			return

	var world = WorldScript.new()
	root.add_child(world)
	await _frames(3)
	world.crime_spawner.process_mode = Node.PROCESS_MODE_DISABLED
	if not ResourceLoader.exists(Visual.MODEL_PATH):
		# The rigged model lives in the git-ignored local_reference folder.
		if Visual.is_ready():
			_fail("Without the model file thugs keep the box bodies")
			return
		print("Thug model tests skipped: %s not present (box thugs in use)." % Visual.MODEL_PATH)
		quit(0)
		return
	if not Visual.is_ready():
		_fail("Spawner prepares the shared thug model assets")
		return
	for variants in Visual._shared["materials"]:
		for material in variants:
			if material.next_pass != Visual._shared["outline"]:
				_fail("Each outfit draws its ink outline as a second pass")
				return

	var thug = ThugScript.new()
	world.crime_spawner.add_child(thug)
	thug.setup(world.combat, ThugScript.Kind.BRAWLER, world.crime_spawner.shared, world.player.global_position + Vector3(0.0, 0.0, -30.0))
	thug.set_physics_process(false)
	var visual = thug.model_visual
	if visual == null or visual.skeleton == null or visual.player == null:
		_fail("A thug gets the animated model body")
		return
	if visual.player.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
		_fail("Thug animation is advanced manually (distance-based rate)")
		return

	var expected := {
		ThugScript.State.IDLE: "idle",
		ThugScript.State.WINDUP: "windup",
		ThugScript.State.ATTACK: "strike",
		ThugScript.State.STAGGER: "recoil",
		ThugScript.State.THROWN: "airborne",
		ThugScript.State.LAUNCHED: "flail",
		ThugScript.State.KNOCKDOWN: "down",
		ThugScript.State.GETUP: "getup",
		ThugScript.State.DEFEATED: "down",
	}
	for state in expected:
		thug.state = state
		thug.velocity = Vector3.ZERO
		visual.update_visual(1.0 / 60.0)
		if visual.current_key != expected[state]:
			_fail("State %d shows clip '%s' (got '%s')" % [state, expected[state], visual.current_key])
			return

	# A knockdown holds the lying pose and doesn't drift on through the clip.
	thug.state = ThugScript.State.IDLE
	visual.update_visual(1.0 / 60.0)
	thug.state = ThugScript.State.KNOCKDOWN
	for i in range(240):
		visual.update_visual(1.0 / 60.0)
	var clip: Animation = visual.player.get_animation(visual.player.assigned_animation)
	var fraction: float = visual.player.current_animation_position / clip.length
	if not visual.holding or absf(fraction - float(Visual.CLIPS["down"][2])) > 0.01:
		_fail("Knockdown holds at the lying frame (at %.3f of the clip)" % fraction)
		return

	# Gunmen carry a pistol on the hand bone and aim through the pose layer.
	var gunman = ThugScript.new()
	world.crime_spawner.add_child(gunman)
	gunman.setup(world.combat, ThugScript.Kind.GUNMAN, world.crime_spawner.shared, world.player.global_position + Vector3(4.0, 0.0, -30.0))
	gunman.set_physics_process(false)
	if gunman.model_visual.gun_hand == null or gunman.right_arm != gunman.model_visual.gun_hand:
		_fail("Gunman shots come from the pistol hand")
		return
	if gunman.model_visual.pose_modifier == null or thug.model_visual.pose_modifier != null:
		_fail("Only gunmen get the procedural aim layer")
		return

	# The hit flash swaps the material and restores the outfit afterwards.
	var outfit: Material = visual.meshes[0].get_surface_override_material(0)
	visual.set_flash(true)
	if visual.meshes[0].get_surface_override_material(0) == outfit:
		_fail("Hit flash shows the flash material")
		return
	visual.set_flash(false)
	if visual.meshes[0].get_surface_override_material(0) != outfit:
		_fail("Hit flash restores the outfit")
		return

	print("Thug model tests passed.")
	quit(0)

func _fail(message: String) -> void:
	push_error("Thug model test failed: " + message)
	quit(1)
