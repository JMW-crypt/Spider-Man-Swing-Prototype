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

# Performance: the streets and buildings are drawn once, north-up, into
# `content` and only redrawn when the player enters a new cell (every 48 m).
# Each frame the layer is just rotated/moved to match the camera, and only the
# small overlay (arrow, frame, crime dot, N) is redrawn. Redrawing ~150
# polygons every frame used to cost ~4 ms a frame on the Iris Plus.
var content: Node2D
var overlay: Node2D
var content_cell := Vector2i(1 << 20, 1 << 20)
var content_origin := Vector2.ZERO   # world xz the content layer is drawn around
var content_has_plaza := false
var last_overlay_key := ""

func _ready() -> void:
	name = "Minimap"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = MAP_SIZE
	clip_contents = true
	content = Node2D.new()
	content.name = "MapContent"
	content.draw.connect(_draw_content)
	add_child(content)
	overlay = Node2D.new()
	overlay.name = "MapOverlay"
	overlay.draw.connect(_draw_overlay)
	add_child(overlay)
	_place()
	get_viewport().size_changed.connect(_place)

func _place() -> void:
	var view: Vector2 = get_viewport_rect().size
	position = view - MAP_SIZE - Vector2(MARGIN, MARGIN)

func _process(_delta: float) -> void:
	if not visible or world == null or world.player == null:
		return
	var p: Vector3 = world.player.global_position
	var origin := Vector2(p.x, p.z)
	var yaw: float = world.camera_yaw
	var cell := Vector2i(int(round(p.x / CityLayoutScript.CELL_SIZE)), int(round(p.z / CityLayoutScript.CELL_SIZE)))
	var plaza_near: bool = _plaza_near(p)
	if cell != content_cell or plaza_near != content_has_plaza:
		content_cell = cell
		content_has_plaza = plaza_near
		var c: Vector3 = CityLayoutScript.cell_center(cell.x, cell.y)
		content_origin = Vector2(c.x, c.z)
		content.queue_redraw()
	# Same mapping as to_map(): rotate world xz by the camera yaw, scale, centre.
	content.transform = Transform2D(yaw, MAP_SIZE * 0.5 + ((content_origin - origin) * PIXELS_PER_METER).rotated(yaw))
	var key := _overlay_key(origin, yaw)
	if key != last_overlay_key:
		last_overlay_key = key
		overlay.queue_redraw()

func _plaza_near(p: Vector3) -> bool:
	var plaza: float = CityLayoutScript.PLAZA_HALF_EXTENT - 4.0
	return absf(p.x) < plaza + 140.0 and absf(p.z) < plaza + 140.0

func _overlay_key(origin: Vector2, yaw: float) -> String:
	var crime := "-"
	if spawner != null and spawner.get_active_enemy_count() > 0:
		var target: Vector3 = spawner.nearest_group_center(Vector3(origin.x, 0.0, origin.y))
		if target != Vector3.INF:
			crime = str(to_map(Vector2(target.x, target.z), origin, yaw).round())
	return "%.3f|%s" % [yaw, crime]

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

# North-up street map around content_origin, in map pixels (x = east, y = south).
# One cell more than before on each side so the rotated map never shows a gap
# before the next redraw.
func _draw_content() -> void:
	var walk: float = CityLayoutScript.SIDEWALK_OUTER
	var plaza: float = CityLayoutScript.PLAZA_HALF_EXTENT - 4.0
	var radius: int = CELL_RADIUS + 1
	for dx in range(-radius, radius + 1):
		for dz in range(-radius, radius + 1):
			var c: Vector3 = CityLayoutScript.cell_center(content_cell.x + dx, content_cell.y + dz)
			content.draw_rect(Rect2(_local(Vector2(c.x - walk, c.z - walk)), Vector2(walk, walk) * 2.0 * PIXELS_PER_METER), BLOCK_COLOR)
	if content_has_plaza:
		content.draw_rect(Rect2(_local(Vector2(-plaza, -plaza)), Vector2(plaza, plaza) * 2.0 * PIXELS_PER_METER), PLAZA_COLOR)
	for dx in range(-radius, radius + 1):
		for dz in range(-radius, radius + 1):
			var corners: PackedVector2Array = footprint_for_cell(Vector2i(content_cell.x + dx, content_cell.y + dz))
			if corners.is_empty():
				continue
			var lo: Vector2 = _local(corners[0])
			var rect := Rect2(lo, _local(corners[2]) - lo)
			content.draw_rect(rect, BUILDING_COLOR)
			content.draw_rect(rect, BUILDING_EDGE, false, 1.0)

func _local(world_xz: Vector2) -> Vector2:
	return (world_xz - content_origin) * PIXELS_PER_METER

func _draw_overlay() -> void:
	if world == null or world.player == null:
		return
	var p: Vector3 = world.player.global_position
	var origin := Vector2(p.x, p.z)
	var yaw: float = world.camera_yaw
	var draw_target: Node2D = overlay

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
			draw_target.draw_circle(half + offset, 6.5, Color(0.05, 0.03, 0.08))
			draw_target.draw_circle(half + offset, 5.0, CRIME_COLOR)

	# Player arrow (always points up: the map turns, not the arrow).
	var mid: Vector2 = MAP_SIZE * 0.5
	var arrow := PackedVector2Array([mid + Vector2(0.0, -9.0), mid + Vector2(7.0, 7.0), mid + Vector2(0.0, 3.5), mid + Vector2(-7.0, 7.0)])
	draw_target.draw_colored_polygon(arrow, PLAYER_COLOR)
	arrow.append(arrow[0])
	draw_target.draw_polyline(arrow, Color(0.03, 0.02, 0.08), 2.0)
	# Frame and a north tick.
	draw_target.draw_rect(Rect2(Vector2.ZERO, MAP_SIZE), Color(0.03, 0.02, 0.08), false, 6.0)
	draw_target.draw_rect(Rect2(Vector2(2.0, 2.0), MAP_SIZE - Vector2(4.0, 4.0)), FRAME_COLOR, false, 2.0)
	var north: Vector2 = to_map(origin + Vector2(0.0, -1.0), origin, yaw) - mid
	var n_pos: Vector2 = mid + north.normalized() * (MAP_SIZE.x * 0.5 - 12.0)
	draw_target.draw_circle(n_pos, 7.0, Color(0.03, 0.02, 0.08))
	draw_target.draw_string(ThemeDB.fallback_font, n_pos + Vector2(-4.0, 4.5), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, FRAME_COLOR)
