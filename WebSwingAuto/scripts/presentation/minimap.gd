extends Control

# Bottom-right street map that turns with the camera (up = where you're looking).
# Draws blocks, building footprints, the player arrow and the nearest crime.
# Cheap: ~50 polygons a frame from a per-cell footprint cache.

const CityLayoutScript = preload("res://scripts/city/city_layout.gd")

const MAP_SIZE := Vector2(190.0, 190.0)
const MARGIN := 18.0
const PIXELS_PER_METER := 0.85
const CELL_RADIUS := 3

const ROAD_COLOR := Color(0.20, 0.21, 0.24, 0.92)
const BLOCK_COLOR := Color(0.55, 0.56, 0.58, 0.95)
const BUILDING_COLOR := Color(0.16, 0.36, 0.42, 1.0)
const BUILDING_EDGE := Color(0.55, 0.90, 0.95, 1.0)
const PLAZA_COLOR := Color(0.62, 0.58, 0.52, 0.95)
const FRAME_COLOR := Color(0.92, 0.92, 0.95, 1.0)
const PLAYER_COLOR := Color(0.95, 0.18, 0.16, 1.0)
const CRIME_COLOR := Color(1.0, 0.30, 0.18, 1.0)

var world      # world.gd; untyped so its fields resolve at runtime.
var spawner    # crime_spawner.gd
var footprint_cache: Dictionary = {}   # Vector2i -> PackedVector2Array (world xz corners) or []

func _ready() -> void:
	name = "Minimap"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = MAP_SIZE
	clip_contents = true
	_place()
	get_viewport().size_changed.connect(_place)

func _place() -> void:
	var view: Vector2 = get_viewport_rect().size
	position = view - MAP_SIZE - Vector2(MARGIN, MARGIN)

func _process(_delta: float) -> void:
	if visible:
		queue_redraw()

func footprint_for_cell(cell: Vector2i) -> PackedVector2Array:
	if footprint_cache.has(cell):
		return footprint_cache[cell]
	if footprint_cache.size() > 4000:
		footprint_cache.clear()
	var building: Dictionary = CityLayoutScript.building_for_cell(cell.x, cell.y)
	var corners := PackedVector2Array()
	if not building.is_empty():
		var tier: Dictionary = building["tiers"][0]
		var c: Vector3 = tier["center"]
		var s: Vector3 = tier["size"]
		var h := Vector2(s.x, s.z) * 0.5
		corners = PackedVector2Array([
			Vector2(c.x - h.x, c.z - h.y), Vector2(c.x + h.x, c.z - h.y),
			Vector2(c.x + h.x, c.z + h.y), Vector2(c.x - h.x, c.z + h.y)
		])
	footprint_cache[cell] = corners
	return corners

# World xz -> map pixels, rotated so the camera's forward points up.
func to_map(point: Vector2, origin: Vector2, yaw: float) -> Vector2:
	var d: Vector2 = point - origin
	var forward := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(cos(yaw), -sin(yaw))
	return MAP_SIZE * 0.5 + Vector2(d.dot(right), -d.dot(forward)) * PIXELS_PER_METER

func _rect_poly(lo: Vector2, hi: Vector2, origin: Vector2, yaw: float) -> PackedVector2Array:
	return PackedVector2Array([
		to_map(Vector2(lo.x, lo.y), origin, yaw), to_map(Vector2(hi.x, lo.y), origin, yaw),
		to_map(Vector2(hi.x, hi.y), origin, yaw), to_map(Vector2(lo.x, hi.y), origin, yaw)
	])

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, MAP_SIZE), ROAD_COLOR)
	if world == null or world.player == null:
		return
	var p: Vector3 = world.player.global_position
	var origin := Vector2(p.x, p.z)
	var yaw: float = world.camera_yaw
	var center_cell := Vector2i(int(round(p.x / CityLayoutScript.CELL_SIZE)), int(round(p.z / CityLayoutScript.CELL_SIZE)))
	var walk: float = CityLayoutScript.SIDEWALK_OUTER
	var plaza: float = CityLayoutScript.PLAZA_HALF_EXTENT - 4.0
	for dx in range(-CELL_RADIUS, CELL_RADIUS + 1):
		for dz in range(-CELL_RADIUS, CELL_RADIUS + 1):
			var cell := Vector2i(center_cell.x + dx, center_cell.y + dz)
			var c: Vector3 = CityLayoutScript.cell_center(cell.x, cell.y)
			draw_colored_polygon(
				_rect_poly(Vector2(c.x - walk, c.z - walk), Vector2(c.x + walk, c.z + walk), origin, yaw),
				BLOCK_COLOR
			)
	if absf(p.x) < plaza + 140.0 and absf(p.z) < plaza + 140.0:
		draw_colored_polygon(_rect_poly(Vector2(-plaza, -plaza), Vector2(plaza, plaza), origin, yaw), PLAZA_COLOR)
	for dx in range(-CELL_RADIUS, CELL_RADIUS + 1):
		for dz in range(-CELL_RADIUS, CELL_RADIUS + 1):
			var corners: PackedVector2Array = footprint_for_cell(Vector2i(center_cell.x + dx, center_cell.y + dz))
			if corners.is_empty():
				continue
			var poly := PackedVector2Array()
			for corner in corners:
				poly.append(to_map(corner, origin, yaw))
			draw_colored_polygon(poly, BUILDING_COLOR)
			poly.append(poly[0])
			draw_polyline(poly, BUILDING_EDGE, 1.0)

	# Nearest crime: a dot, pinned to the edge when it's off the map.
	if spawner != null and spawner.get_active_enemy_count() > 0:
		var target: Vector3 = spawner.nearest_group_center(p)
		if target != Vector3.INF:
			var spot: Vector2 = to_map(Vector2(target.x, target.z), origin, yaw)
			var half: Vector2 = MAP_SIZE * 0.5
			var offset: Vector2 = spot - half
			var limit: float = half.x - 9.0
			if absf(offset.x) > limit or absf(offset.y) > limit:
				offset *= limit / maxf(absf(offset.x), absf(offset.y))
			draw_circle(half + offset, 6.5, Color(0.05, 0.03, 0.08))
			draw_circle(half + offset, 5.0, CRIME_COLOR)

	# Player arrow (always points up: the map turns, not the arrow).
	var mid: Vector2 = MAP_SIZE * 0.5
	var arrow := PackedVector2Array([mid + Vector2(0.0, -9.0), mid + Vector2(7.0, 7.0), mid + Vector2(0.0, 3.5), mid + Vector2(-7.0, 7.0)])
	draw_colored_polygon(arrow, PLAYER_COLOR)
	arrow.append(arrow[0])
	draw_polyline(arrow, Color(0.03, 0.02, 0.08), 2.0)
	# Frame and a north tick.
	draw_rect(Rect2(Vector2.ZERO, MAP_SIZE), Color(0.03, 0.02, 0.08), false, 6.0)
	draw_rect(Rect2(Vector2(2.0, 2.0), MAP_SIZE - Vector2(4.0, 4.0)), FRAME_COLOR, false, 2.0)
	var north: Vector2 = to_map(origin + Vector2(0.0, -1.0), origin, yaw) - mid
	var n_pos: Vector2 = mid + north.normalized() * (MAP_SIZE.x * 0.5 - 12.0)
	draw_circle(n_pos, 7.0, Color(0.03, 0.02, 0.08))
	draw_string(ThemeDB.fallback_font, n_pos + Vector2(-4.0, 4.5), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, FRAME_COLOR)
