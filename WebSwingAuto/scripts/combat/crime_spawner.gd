class_name CrimeSpawner
extends Node3D

# Ambient street crime: groups of thugs appear at intersections around the
# player, marked by a red "!" beacon you can see across the skyline. Clear a
# group and another one starts somewhere else after a short break.

const ThugScript = preload("res://scripts/combat/thug.gd")
const CityLayoutScript = preload("res://scripts/city/city_layout.gd")
const ThugModelVisualScript = preload("res://scripts/combat/thug_model_visual.gd")

@export var max_groups: int = 2
@export var min_spawn_distance: float = 60.0
@export var max_spawn_distance: float = 150.0
@export var despawn_distance: float = 320.0
@export var respawn_delay: float = 7.0

var context
var shared: Dictionary = {}
var groups: Array[Dictionary] = []    # {"center": Vector3, "thugs": Array, "beacon": Label3D}
var respawn_timer := 2.0
var rng := RandomNumberGenerator.new()

func setup(combat_context, comic_tuning) -> void:
	context = combat_context
	rng.randomize()
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 10
	sphere.rings = 5
	var shirt_colors: Array[Color] = [
		Color(0.85, 0.55, 0.12), Color(0.20, 0.55, 0.30), Color(0.55, 0.20, 0.55),
		Color(0.85, 0.82, 0.70), Color(0.30, 0.30, 0.34)
	]
	var shirt_materials: Array[Material] = []
	for color in shirt_colors:
		shirt_materials.append(_toon(comic_tuning, color))
	shared = {
		"box": box,
		"sphere": sphere,
		"shirt_materials": shirt_materials,
		"gunman_material": _toon(comic_tuning, Color(0.12, 0.13, 0.18)),
		"pants_material": _toon(comic_tuning, Color(0.16, 0.20, 0.32)),
		"skin_material": _toon(comic_tuning, Color(0.86, 0.64, 0.50)),
		"gun_material": _toon(comic_tuning, Color(0.08, 0.08, 0.09)),
		"threat_material": _flat(Color(1.0, 0.97, 0.85)),  # white hit flash
		"web_material": _web_material(),
		"outline_material": comic_tuning.create_outline_material(
			comic_tuning.character_outline_width_px * 0.8,
			comic_tuning.character_outline_color
		)
	}
	# Rigged, animated thug bodies, sharing the hero's Mixamo clip library.
	# Deferred: the world sets up combat (and so our route to the hero) after us.
	model_tuning = comic_tuning
	call_deferred("prepare_models")

var model_tuning

func prepare_models() -> bool:
	if ThugModelVisualScript.is_ready():
		return true
	if model_tuning == null or "--box-thugs" in OS.get_cmdline_user_args():
		return false
	return ThugModelVisualScript.prepare_shared(model_tuning, _hero_animation_library(), shared["threat_material"])

func _hero_animation_library() -> AnimationLibrary:
	if context == null or context.world == null:
		return null
	var hero = context.world.mixamo_hero_presentation
	if hero == null or hero.character_animation_player == null:
		return null
	var player: AnimationPlayer = hero.character_animation_player
	if not player.has_animation_library("mixamo"):
		return null
	return player.get_animation_library("mixamo")

func _toon(comic_tuning, color: Color) -> Material:
	var standard := StandardMaterial3D.new()
	standard.albedo_color = color
	# Fresh StandardMaterial each time, so the tuning cache keys stay unique.
	return comic_tuning.create_toon_material(standard)

func _flat(color: Color) -> Material:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	return material

func _web_material() -> Material:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.95, 0.96, 1.0, 0.82)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material

func _physics_process(delta: float) -> void:
	if context == null:
		return
	var player_position: Vector3 = context.player.global_position
	for i in range(groups.size() - 1, -1, -1):
		var group: Dictionary = groups[i]
		var alive: Array = []
		for thug in group["thugs"]:
			if is_instance_valid(thug) and not thug.is_defeated():
				alive.append(thug)
		var beacon: Label3D = group["beacon"]
		var center: Vector3 = group["center"]
		if alive.is_empty():
			beacon.queue_free()
			groups.remove_at(i)
			context.on_group_cleared(center)
			respawn_timer = respawn_delay
			continue
		var sum := Vector3.ZERO
		for thug in alive:
			sum += thug.global_position
		var focus: Vector3 = sum / float(alive.size())
		beacon.global_position = focus + Vector3(0.0, 9.0, 0.0)
		var far: float = Vector2(focus.x - player_position.x, focus.z - player_position.z).length()
		beacon.visible = far > 12.0
		if far > despawn_distance:
			for thug in group["thugs"]:
				if is_instance_valid(thug):
					thug.queue_free()
			beacon.queue_free()
			groups.remove_at(i)
	respawn_timer -= delta
	if groups.size() < max_groups and respawn_timer <= 0.0:
		respawn_timer = respawn_delay * 0.5
		_spawn_group(player_position)

func _spawn_group(player_position: Vector3) -> void:
	for attempt in range(8):
		var angle: float = rng.randf_range(0.0, TAU)
		var distance: float = rng.randf_range(min_spawn_distance, max_spawn_distance)
		var guess: Vector3 = player_position + Vector3(cos(angle), 0.0, sin(angle)) * distance
		var center: Vector3 = CityLayoutScript.nearest_intersection(guess)
		var flat_distance: float = Vector2(center.x - player_position.x, center.z - player_position.z).length()
		if flat_distance < min_spawn_distance * 0.7:
			continue
		var too_close := false
		for group in groups:
			if Vector3(group["center"]).distance_to(center) < 60.0:
				too_close = true
		if too_close:
			continue
		var thugs: Array = []
		var count: int = rng.randi_range(3, 5)
		for n in range(count):
			var kind: int = ThugScript.Kind.BRAWLER
			var roll: float = rng.randf()
			if roll < 0.25:
				kind = ThugScript.Kind.GUNMAN
			elif roll < 0.38:
				kind = ThugScript.Kind.BRUISER
			var thug = ThugScript.new()
			thug.name = "Thug"
			var offset := Vector3(rng.randf_range(-5.0, 5.0), 0.0, rng.randf_range(-5.0, 5.0))
			add_child(thug)
			thug.setup(context, kind, shared, center + offset)
			thugs.append(thug)
		var beacon := make_beacon()
		add_child(beacon)
		beacon.global_position = center + Vector3(0.0, 9.0, 0.0)
		groups.append({"center": center, "thugs": thugs, "beacon": beacon})
		return

# The red "!" over a crime scene (also drawn once by the startup shader warm-up).
static func make_beacon() -> Label3D:
	var beacon := Label3D.new()
	beacon.text = "!"
	beacon.font_size = 160
	beacon.pixel_size = 0.03
	beacon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	beacon.no_depth_test = true
	beacon.fixed_size = false
	beacon.modulate = Color(1.0, 0.18, 0.15)
	beacon.outline_size = 28
	beacon.outline_modulate = Color(0.04, 0.02, 0.08)
	return beacon

func get_active_enemy_count() -> int:
	var count := 0
	for group in groups:
		for thug in group["thugs"]:
			if is_instance_valid(thug) and not thug.is_defeated():
				count += 1
	return count

func nearest_group_distance(from: Vector3) -> float:
	var best := INF
	for group in groups:
		best = minf(best, Vector3(group["center"]).distance_to(from))
	return best

func nearest_group_center(from: Vector3) -> Vector3:
	var best := Vector3.INF
	var best_distance := INF
	for group in groups:
		var thugs: Array = group["thugs"]
		for thug in thugs:
			if is_instance_valid(thug) and not thug.is_defeated():
				var distance: float = thug.global_position.distance_to(from)
				if distance < best_distance:
					best_distance = distance
					best = thug.global_position
	return best
