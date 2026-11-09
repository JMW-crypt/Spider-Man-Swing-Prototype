extends SceneTree

const CityLayout = preload("res://scripts/city/city_layout.gd")

func _initialize():
	call_deferred("_run_tests")

func _run_tests():
	# Deterministic: the same cell always produces the same building.
	var first: Dictionary = CityLayout.building_for_cell(5, -3)
	var second: Dictionary = CityLayout.building_for_cell(5, -3)
	if first.is_empty() != second.is_empty():
		_fail("Layout is not deterministic")
		return
	if not first.is_empty() and not is_equal_approx(float(first["top"]), float(second["top"])):
		_fail("Building height is not deterministic")
		return
	# The spawn plaza stays clear.
	if not CityLayout.building_for_cell(0, 0).is_empty():
		_fail("Plaza cell has a building")
		return
	# Every footprint stays inside its sidewalk so streets are never blocked.
	var buildings := 0
	for cx in range(-12, 13):
		for cz in range(-12, 13):
			var building: Dictionary = CityLayout.building_for_cell(cx, cz)
			if building.is_empty():
				continue
			buildings += 1
			var center := CityLayout.cell_center(cx, cz)
			for cap in building["caps"]:
				var cap_center: Vector3 = cap["center"]
				var cap_size: Vector3 = cap["size"]
				if absf(cap_center.x - center.x) + cap_size.x * 0.5 > CityLayout.SIDEWALK_OUTER:
					_fail("Building spills into the street on X at %d,%d" % [cx, cz])
					return
				if absf(cap_center.z - center.z) + cap_size.z * 0.5 > CityLayout.SIDEWALK_OUTER:
					_fail("Building spills into the street on Z at %d,%d" % [cx, cz])
					return
			if float(building["top"]) < 20.0:
				_fail("Building too short to swing from")
				return
	if buildings < 500:
		_fail("City is too sparse: %d buildings" % buildings)
		return
	# Chunk math round-trips.
	var chunk := CityLayout.chunk_of_position(Vector3(500.0, 0.0, -300.0))
	var origin := CityLayout.chunk_origin(chunk)
	if absf(origin.x - 500.0) > CityLayout.CHUNK_SIZE or absf(origin.z + 300.0) > CityLayout.CHUNK_SIZE:
		_fail("Chunk origin is far from the queried position")
		return
	print("City layout tests passed. %d buildings in a 25x25 cell area." % buildings)
	quit(0)

func _fail(test_name: String):
	push_error("City layout test failed: " + test_name)
	quit(1)
