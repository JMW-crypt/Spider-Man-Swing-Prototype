class_name CityStreamer
extends Node3D

# Streams the city in square chunks around a focus point (the player).
#   NEAR chunks: full detail + collision (web anchors, wall crawl, camera).
#   FAR chunks:  silhouette boxes only, no collision, hidden by depth fog.
# Each chunk draws all of its buildings with a handful of MultiMeshes, so the
# whole city costs a few hundred draw calls instead of thousands of nodes.

const CityLayoutScript = preload("res://scripts/city/city_layout.gd")
const BUILDING_SHADER = preload("res://shaders/comic_building.gdshader")
const GROUND_SHADER = preload("res://shaders/city_ground.gdshader")
const ComicVisualTuningScript = preload("res://scripts/presentation/comic_visual_tuning.gd")

enum Level { NONE, FAR, NEAR }

@export var near_radius: int = 2
@export var far_radius: int = 4
@export var chunk_builds_per_frame: int = 1
@export var refresh_interval: float = 0.2
@export var ground_size: float = 2400.0

var comic_tuning: ComicVisualTuningScript
var comic_mode := true
var focus_position := Vector3.ZERO
var chunks: Dictionary = {}          # Vector2i -> {"node": Node3D, "level": int}
var build_queue: Array[Dictionary] = []
var refresh_timer := 0.0
var last_focus_chunk := Vector2i(1 << 20, 1 << 20)

var unit_box := BoxMesh.new()
var tower_cylinder := CylinderMesh.new()
var tower_roof := CylinderMesh.new()

var body_standard_material: StandardMaterial3D
var body_comic_material: ShaderMaterial
var cap_standard_material: StandardMaterial3D
var cap_comic_material: ShaderMaterial
var prop_standard_material: StandardMaterial3D
var prop_comic_material: ShaderMaterial
var tower_standard_material: StandardMaterial3D
var tower_comic_material: ShaderMaterial
var outline_material: ShaderMaterial

var ground_body: StaticBody3D
var ground_visual: MeshInstance3D

func setup(tuning: ComicVisualTuningScript, comic_enabled: bool) -> void:
	comic_tuning = tuning
	comic_mode = comic_enabled
	unit_box.size = Vector3.ONE
	tower_cylinder.top_radius = 0.5
	tower_cylinder.bottom_radius = 0.5
	tower_cylinder.height = 1.0
	tower_cylinder.radial_segments = 10
	tower_cylinder.rings = 1
	tower_roof.top_radius = 0.0
	tower_roof.bottom_radius = 0.56
	tower_roof.height = 1.0
	tower_roof.radial_segments = 10
	tower_roof.rings = 1
	_create_materials()
	_create_ground()

func _create_materials() -> void:
	body_standard_material = StandardMaterial3D.new()
	body_standard_material.vertex_color_use_as_albedo = true
	body_standard_material.roughness = 0.8
	body_comic_material = _make_building_material(Color.WHITE, true, true)

	cap_standard_material = StandardMaterial3D.new()
	cap_standard_material.albedo_color = Color(0.09, 0.10, 0.14)
	cap_standard_material.roughness = 0.6
	cap_comic_material = _make_building_material(Color(0.13, 0.13, 0.20), false, false)

	prop_standard_material = StandardMaterial3D.new()
	prop_standard_material.albedo_color = Color(0.20, 0.22, 0.26)
	prop_standard_material.roughness = 0.5
	prop_comic_material = _make_building_material(Color(0.36, 0.38, 0.46), false, false)

	tower_standard_material = StandardMaterial3D.new()
	tower_standard_material.albedo_color = Color(0.46, 0.30, 0.20)
	tower_comic_material = _make_building_material(Color(0.55, 0.34, 0.22), false, false)

	outline_material = comic_tuning.create_outline_material(
		comic_tuning.building_outline_width_px,
		comic_tuning.building_outline_color
	)

func _make_building_material(color: Color, use_instance_color: bool, windows: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = BUILDING_SHADER
	material.set_shader_parameter("base_color", color)
	material.set_shader_parameter("use_instance_color", use_instance_color)
	material.set_shader_parameter("draw_windows", windows)
	material.set_shader_parameter("shadow_tint", comic_tuning.shadow_tint)
	material.set_shader_parameter("ambient_fill_strength", comic_tuning.ambient_fill_strength)
	material.set_shader_parameter("rim_color", comic_tuning.rim_color)
	material.set_shader_parameter("rim_strength", comic_tuning.rim_strength * 0.5)
	material.set_shader_parameter("halftone_strength", comic_tuning.halftone_strength)
	material.set_shader_parameter("ink_color", comic_tuning.building_outline_color)
	return material

func _create_ground() -> void:
	ground_body = StaticBody3D.new()
	ground_body.name = "CityGround"
	var collision := CollisionShape3D.new()
	collision.shape = WorldBoundaryShape3D.new()
	ground_body.add_child(collision)
	add_child(ground_body)

	ground_visual = MeshInstance3D.new()
	ground_visual.name = "CityGroundVisual"
	var plane := PlaneMesh.new()
	plane.size = Vector2(ground_size, ground_size)
	ground_visual.mesh = plane
	var ground_material := ShaderMaterial.new()
	ground_material.shader = GROUND_SHADER
	ground_material.set_shader_parameter("cell_size", CityLayoutScript.CELL_SIZE)
	ground_material.set_shader_parameter("sidewalk_outer", CityLayoutScript.SIDEWALK_OUTER)
	ground_material.set_shader_parameter("plaza_half", CityLayoutScript.PLAZA_HALF_EXTENT - 4.0)
	ground_material.set_shader_parameter("shadow_tint", comic_tuning.shadow_tint)
	ground_material.set_shader_parameter("ink_color", comic_tuning.building_outline_color)
	ground_visual.material_override = ground_material
	ground_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground_visual)

# Builds everything around the start position immediately, so the first frame
# already has a city to stand in and swing from.
func prime(start: Vector3) -> void:
	focus_position = start
	_refresh_desired_levels(true)
	# NEAR jobs sort first; build those now and stream the FAR ring later.
	while not build_queue.is_empty() and int(build_queue[0]["level"]) == Level.NEAR:
		_apply_job(build_queue.pop_front())

func set_focus(target: Vector3) -> void:
	focus_position = target

func _process(delta: float) -> void:
	if comic_tuning == null:
		return
	refresh_timer -= delta
	if refresh_timer <= 0.0:
		refresh_timer = refresh_interval
		_refresh_desired_levels(false)
	var budget: int = chunk_builds_per_frame
	while budget > 0 and not build_queue.is_empty():
		_apply_job(build_queue.pop_front())
		budget -= 1
	if ground_visual != null:
		var snap: float = CityLayoutScript.CELL_SIZE
		ground_visual.global_position = Vector3(
			round(focus_position.x / snap) * snap,
			0.0,
			round(focus_position.z / snap) * snap
		)

func _refresh_desired_levels(force: bool) -> void:
	var center: Vector2i = CityLayoutScript.chunk_of_position(focus_position)
	if center == last_focus_chunk and not force:
		return
	last_focus_chunk = center
	var desired: Dictionary = {}
	for dx in range(-far_radius, far_radius + 1):
		for dz in range(-far_radius, far_radius + 1):
			var ring: int = maxi(absi(dx), absi(dz))
			var chunk := Vector2i(center.x + dx, center.y + dz)
			desired[chunk] = Level.NEAR if ring <= near_radius else Level.FAR
	build_queue.clear()
	var jobs: Array[Dictionary] = []
	for chunk in desired:
		var target_level: int = desired[chunk]
		var current_level: int = Level.NONE
		if chunks.has(chunk):
			current_level = int(chunks[chunk]["level"])
		if current_level != target_level:
			var offset: Vector2i = chunk - center
			jobs.append({
				"chunk": chunk,
				"level": target_level,
				"priority": float(offset.length_squared()) - (100.0 if target_level == Level.NEAR else 0.0)
			})
	for chunk in chunks.keys():
		if not desired.has(chunk):
			jobs.append({"chunk": chunk, "level": Level.NONE, "priority": -1000.0})
	jobs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["priority"]) < float(b["priority"])
	)
	build_queue = jobs

func _apply_job(job: Dictionary) -> void:
	var chunk: Vector2i = job["chunk"]
	var level: int = int(job["level"])
	if chunks.has(chunk):
		var existing: Dictionary = chunks[chunk]
		if int(existing["level"]) == level:
			return
		var old_node: Node3D = existing["node"]
		old_node.queue_free()
		chunks.erase(chunk)
	if level == Level.NONE:
		return
	var node := _build_chunk(chunk, level)
	add_child(node)
	chunks[chunk] = {"node": node, "level": level}

func _build_chunk(chunk: Vector2i, level: int) -> Node3D:
	var origin: Vector3 = CityLayoutScript.chunk_origin(chunk)
	var root := Node3D.new()
	root.name = "Chunk_%d_%d" % [chunk.x, chunk.y]
	root.position = origin
	var buildings: Array[Dictionary] = CityLayoutScript.buildings_for_chunk(chunk)

	var body_parts: Array[Dictionary] = []
	var cap_parts: Array[Dictionary] = []
	var ac_parts: Array[Dictionary] = []
	var tower_parts: Array[Dictionary] = []
	for building in buildings:
		var color: Color = building["color"]
		for tier in building["tiers"]:
			body_parts.append({"center": tier["center"], "size": tier["size"], "color": color})
		if level == Level.NEAR:
			for cap in building["caps"]:
				cap_parts.append(cap)
			for prop in building["props"]:
				var prop_type: String = prop["type"]
				if prop_type == "water_tower":
					tower_parts.append(prop)
				else:
					ac_parts.append(prop)

	var bodies := _make_multimesh_instance(
		"Bodies", unit_box, body_parts, origin, true,
		body_comic_material if comic_mode else body_standard_material
	)
	bodies.set_meta("city_role", "body")
	root.add_child(bodies)

	if level == Level.NEAR:
		var body_outline := _make_outline_instance("BodiesOutline", bodies)
		root.add_child(body_outline)
		if not cap_parts.is_empty():
			var caps := _make_multimesh_instance(
				"Caps", unit_box, cap_parts, origin, false,
				cap_comic_material if comic_mode else cap_standard_material
			)
			caps.set_meta("city_role", "cap")
			root.add_child(caps)
			root.add_child(_make_outline_instance("CapsOutline", caps))
		if not ac_parts.is_empty():
			var props := _make_multimesh_instance(
				"RoofProps", unit_box, ac_parts, origin, false,
				prop_comic_material if comic_mode else prop_standard_material
			)
			props.set_meta("city_role", "prop")
			props.visibility_range_end = 220.0
			root.add_child(props)
		if not tower_parts.is_empty():
			var towers := _make_multimesh_instance(
				"WaterTowers", tower_cylinder, tower_parts, origin, false,
				tower_comic_material if comic_mode else tower_standard_material
			)
			towers.set_meta("city_role", "tower")
			towers.visibility_range_end = 260.0
			root.add_child(towers)
			var roof_parts: Array[Dictionary] = []
			for tower in tower_parts:
				var tower_center: Vector3 = tower["center"]
				var tower_size: Vector3 = tower["size"]
				roof_parts.append({
					"center": tower_center + Vector3(0.0, tower_size.y * 0.5 + 1.0, 0.0),
					"size": Vector3(tower_size.x, 2.0, tower_size.z)
				})
			var roofs := _make_multimesh_instance(
				"WaterTowerRoofs", tower_roof, roof_parts, origin, false,
				cap_comic_material if comic_mode else cap_standard_material
			)
			roofs.set_meta("city_role", "cap")
			roofs.visibility_range_end = 260.0
			root.add_child(roofs)
			root.add_child(_make_outline_instance("WaterTowersOutline", towers))
		for building in buildings:
			root.add_child(_make_building_body(building, origin))
	return root

func _make_multimesh_instance(
	instance_name: String,
	mesh: Mesh,
	parts: Array[Dictionary],
	origin: Vector3,
	use_colors: bool,
	material: Material
) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = use_colors
	multimesh.mesh = mesh
	multimesh.instance_count = parts.size()
	for i in range(parts.size()):
		var part: Dictionary = parts[i]
		var size: Vector3 = part["size"]
		var center: Vector3 = part["center"]
		multimesh.set_instance_transform(
			i,
			Transform3D(Basis.from_scale(size), center - origin)
		)
		if use_colors:
			multimesh.set_instance_color(i, part["color"])
	var instance := MultiMeshInstance3D.new()
	instance.name = instance_name
	instance.multimesh = multimesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return instance

func _make_outline_instance(instance_name: String, source: MultiMeshInstance3D) -> MultiMeshInstance3D:
	var outline := MultiMeshInstance3D.new()
	outline.name = instance_name
	outline.multimesh = source.multimesh
	outline.material_override = outline_material
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outline.visibility_range_end = source.visibility_range_end
	outline.visible = comic_mode
	outline.set_meta("city_role", "outline")
	return outline

# One StaticBody3D per building with a BoxShape3D per tier. Web targeting reads
# these boxes to find ledge/edge anchors, and wall crawl needs the group.
func _make_building_body(building: Dictionary, origin: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Building"
	body.add_to_group("traversal_walls")
	for tier in building["tiers"]:
		var tier_center: Vector3 = tier["center"]
		var tier_size: Vector3 = tier["size"]
		var shape := BoxShape3D.new()
		shape.size = tier_size + Vector3(0.0, 0.7, 0.0)
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position = tier_center - origin + Vector3(0.0, 0.35, 0.0)
		body.add_child(collision)
	return body

func set_comic_mode(enabled: bool) -> void:
	comic_mode = enabled
	for chunk in chunks:
		var node: Node3D = chunks[chunk]["node"]
		for child in node.get_children():
			var instance := child as MultiMeshInstance3D
			if instance == null or not instance.has_meta("city_role"):
				continue
			match String(instance.get_meta("city_role")):
				"body":
					instance.material_override = body_comic_material if enabled else body_standard_material
				"cap":
					instance.material_override = cap_comic_material if enabled else cap_standard_material
				"prop":
					instance.material_override = prop_comic_material if enabled else prop_standard_material
				"tower":
					instance.material_override = tower_comic_material if enabled else tower_standard_material
				"outline":
					instance.visible = enabled

func get_outline_instance_count() -> int:
	var count := 0
	for chunk in chunks:
		var node: Node3D = chunks[chunk]["node"]
		for child in node.get_children():
			if child is MultiMeshInstance3D and child.has_meta("city_role") and String(child.get_meta("city_role")) == "outline":
				count += 1
	return count

func get_any_body_instance() -> MultiMeshInstance3D:
	for chunk in chunks:
		var node: Node3D = chunks[chunk]["node"]
		var bodies := node.get_node_or_null("Bodies") as MultiMeshInstance3D
		if bodies != null:
			return bodies
	return null

func get_loaded_chunk_count(level: int = -1) -> int:
	if level < 0:
		return chunks.size()
	var count := 0
	for chunk in chunks:
		if int(chunks[chunk]["level"]) == level:
			count += 1
	return count
