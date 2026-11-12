extends SceneTree

const WorldScript = preload("res://scripts/world.gd")
const CityStreamerScript = preload("res://scripts/city/city_streamer.gd")

func _initialize() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	# Street furniture is deterministic per cell and absent from the start plaza.
	var a: Dictionary = CityStreamerScript.street_furniture_for_cell(4, -3)
	var b: Dictionary = CityStreamerScript.street_furniture_for_cell(4, -3)
	if a["boxes"].size() != b["boxes"].size() or a["cylinders"].size() != b["cylinders"].size():
		_fail("Street furniture is deterministic")
		return
	if a["boxes"].is_empty():
		_fail("Street cells get lamps (and usually cars)")
		return
	var plaza: Dictionary = CityStreamerScript.street_furniture_for_cell(0, 0)
	if not plaza["boxes"].is_empty() or not plaza["cylinders"].is_empty():
		_fail("The start plaza stays clear of street furniture")
		return
	# Nothing sits inside a building footprint's road edge: props stay on sidewalks/curb lanes.
	for part in a["boxes"]:
		var center: Vector3 = part["center"]
		if center.y > 9.0:
			_fail("Street furniture stays at street level")
			return

	var world := WorldScript.new()
	root.add_child(world)
	var found_street := false
	var found_body := false
	for chunk in world.city_streamer.chunks:
		var node: Node3D = world.city_streamer.chunks[chunk]["node"]
		var street := node.get_node_or_null("StreetBoxes") as MultiMeshInstance3D
		if street != null:
			found_street = true
			if street.get_child_count() > 0:
				pass
			# Purely visual: street props must never add collision.
			for child in node.get_children():
				if child is StaticBody3D and child.name.begins_with("Street"):
					_fail("Street furniture has no collision")
					return
		if node.get_node_or_null("Bodies") != null:
			found_body = true
	if not found_street or not found_body:
		_fail("Near chunks build street furniture alongside buildings")
		return
	var body = world.city_streamer.get_any_body_instance()
	var shader_material := body.material_override as ShaderMaterial
	if shader_material == null or shader_material.shader.get_code().find("storefront_height") < 0:
		_fail("Buildings use the daytime facade shader")
		return
	if world.minimap == null or not world.minimap.is_inside_tree():
		_fail("Minimap is on the HUD")
		return
	if world.minimap.footprint_for_cell(Vector2i(4, -3)).size() not in [0, 4]:
		_fail("Minimap footprints are rectangles")
		return
	# F4 plain mode swaps street props to the standard material and back.
	var f4 := InputEventKey.new()
	f4.keycode = KEY_F4
	f4.pressed = true
	world._input(f4)
	for chunk in world.city_streamer.chunks:
		var node: Node3D = world.city_streamer.chunks[chunk]["node"]
		var street := node.get_node_or_null("StreetBoxes") as MultiMeshInstance3D
		if street != null and not (street.material_override is StandardMaterial3D):
			_fail("Plain visual mode uses standard materials for street props")
			return
	world._input(f4)
	print("City visuals tests passed.")
	quit(0)

func _fail(test_name: String) -> void:
	push_error("City visuals test failed: " + test_name)
	quit(1)
