extends SceneTree

const WorldScript = preload("res://scripts/world.gd")
const ThugScript = preload("res://scripts/combat/thug.gd")
const CityStreamerScript = preload("res://scripts/city/city_streamer.gd")
const CombatScript = preload("res://scripts/combat/combat_controller.gd")

func _initialize() -> void:
	call_deferred("_run_tests")

func _spawn_thug(world, offset: Vector3, kind: int = ThugScript.Kind.BRAWLER):
	var thug = ThugScript.new()
	world.crime_spawner.add_child(thug)
	thug.setup(world.combat, kind, world.crime_spawner.shared, world.player.global_position + offset)
	return thug

func _run_tests() -> void:
	var world = WorldScript.new()
	root.add_child(world)
	var combat = world.combat
	if combat == null or world.city_streamer == null or world.comic_fx == null:
		_fail("World creates combat, city and comic FX systems")
		return
	if world.city_streamer.get_loaded_chunk_count(CityStreamerScript.Level.NEAR) == 0:
		_fail("City primes collidable chunks around the player at startup")
		return

	# Finisher knocks a thug down; one web shot on a downed thug defeats him.
	var thug = _spawn_thug(world, Vector3(0.0, 0.0, -1.6))
	var health_before: float = thug.health
	combat._apply_hits(CombatScript.GROUND_STRING[3], [thug])
	if thug.health >= health_before:
		_fail("Punch finisher deals damage")
		return
	if thug.state != ThugScript.State.THROWN:
		_fail("Finisher knocks the thug off his feet")
		return
	thug._set_state(ThugScript.State.KNOCKDOWN)
	thug.add_web(0.1)
	if not thug.is_defeated():
		_fail("Webbing a downed thug keeps him down (USM rule)")
		return

	# Three web shots immobilise a standing thug.
	var second = _spawn_thug(world, Vector3(2.0, 0.0, -3.0))
	for i in range(3):
		second.add_web(world.combat_tuning.web_shot_amount)
	if second.state != ThugScript.State.WEBBED:
		_fail("Three web shots web up a standing thug")
		return

	# Launcher sends a thug into the air.
	var third = _spawn_thug(world, Vector3(-2.0, 0.0, -2.0))
	combat._apply_hits(CombatScript.LAUNCHER, [third])
	if third.state != ThugScript.State.LAUNCHED or third.velocity.y <= 0.0:
		_fail("Launcher kick pops the thug upward")
		return

	# Attack tokens cap how many thugs swing at once.
	var a = _spawn_thug(world, Vector3(3.0, 0.0, 3.0))
	var b = _spawn_thug(world, Vector3(-3.0, 0.0, 3.0))
	var c = _spawn_thug(world, Vector3(0.0, 0.0, 4.0))
	a.has_attack_token = combat.request_attack_token(a)
	b.has_attack_token = combat.request_attack_token(b)
	if combat.request_attack_token(c):
		_fail("Only two thugs may attack at the same time")
		return

	# Player damage, invulnerability and dodge.
	var hp: float = combat.health
	if not combat.player_take_hit(10.0, world.player.global_position + Vector3(1.0, 0.0, 0.0)):
		_fail("Player can be hit")
		return
	if combat.health >= hp:
		_fail("Player hit reduces health")
		return
	if combat.player_take_hit(10.0, world.player.global_position):
		_fail("Player is briefly invulnerable after a hit")
		return

	# Comic FX accept words and strands without errors.
	world.comic_fx.pop_word(world.player.global_position, true)
	world.comic_fx.add_strand(world.player.global_position, world.player.global_position + Vector3(0, 10, 0), 0.5)
	world.comic_fx._process(0.016)

	print("Combat tests passed.")
	quit(0)

func _fail(test_name: String) -> void:
	push_error("Combat test failed: " + test_name)
	quit(1)
