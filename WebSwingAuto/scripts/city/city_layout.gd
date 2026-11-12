class_name CityLayout
extends RefCounted

# Deterministic city generator. Every building is a pure function of its cell
# coordinates and CITY_SEED, so any chunk can be rebuilt identically at any time
# and the skyline is the same every launch (important for tuning swing feel).

const CITY_SEED := 12027
const CELL_SIZE := 48.0
const CHUNK_CELLS := 4
const CHUNK_SIZE := CELL_SIZE * CHUNK_CELLS
const PLAZA_HALF_EXTENT := 70.0
# Distance from a cell centre where the sidewalk ends and the road begins.
# Building footprints (half size + jitter) always stay inside this.
const SIDEWALK_OUTER := 18.5
const MIN_FOOTPRINT := 14.0
const MAX_FOOTPRINT := 24.0
const FOOTPRINT_JITTER := 3.0

const FACADE_PALETTE: Array[Color] = [
	Color(0.62, 0.26, 0.20),  # brick red
	Color(0.48, 0.24, 0.18),  # dark brick
	Color(0.80, 0.72, 0.58),  # limestone
	Color(0.66, 0.62, 0.56),  # grey stone
	Color(0.56, 0.36, 0.26),  # brownstone
	Color(0.86, 0.80, 0.68),  # cream
	Color(0.55, 0.57, 0.58),  # concrete
	Color(0.70, 0.45, 0.32),  # tan brick
	Color(0.45, 0.50, 0.54),  # slate
]

static func _mix(value: int) -> int:
	value = value & 0xffffffff
	value = ((value ^ (value >> 15)) & 0xffffffff) * 0x2c1b3c6d
	value = value & 0xffffffff
	value = ((value ^ (value >> 12)) & 0xffffffff) * 0x297a2d39
	value = value & 0xffffffff
	return (value ^ (value >> 15)) & 0x7fffffff

static func hash_cell(x: int, z: int, salt: int) -> int:
	var h: int = (x & 0xffff) * 73856093
	h = h ^ ((z & 0xffff) * 19349663)
	h = h ^ ((salt + CITY_SEED) * 83492791)
	return _mix(h)

static func rand01(x: int, z: int, salt: int) -> float:
	return float(hash_cell(x, z, salt) % 1000000) / 1000000.0

static func rand_range(x: int, z: int, salt: int, low: float, high: float) -> float:
	return lerpf(low, high, rand01(x, z, salt))

# Smooth low-frequency noise that makes some districts taller than others.
static func district_height_factor(world_x: float, world_z: float) -> float:
	var scale := 520.0
	var gx: float = world_x / scale
	var gz: float = world_z / scale
	var ix: int = int(floor(gx))
	var iz: int = int(floor(gz))
	var fx: float = gx - float(ix)
	var fz: float = gz - float(iz)
	fx = fx * fx * (3.0 - 2.0 * fx)
	fz = fz * fz * (3.0 - 2.0 * fz)
	var a: float = rand01(ix, iz, 901)
	var b: float = rand01(ix + 1, iz, 901)
	var c: float = rand01(ix, iz + 1, 901)
	var d: float = rand01(ix + 1, iz + 1, 901)
	var n: float = lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fz)
	return lerpf(0.5, 1.4, n)

static func cell_center(cx: int, cz: int) -> Vector3:
	return Vector3(float(cx) * CELL_SIZE, 0.0, float(cz) * CELL_SIZE)

static func is_plaza_cell(cx: int, cz: int) -> bool:
	var center := cell_center(cx, cz)
	return absf(center.x) < PLAZA_HALF_EXTENT and absf(center.z) < PLAZA_HALF_EXTENT

static func chunk_of_position(position: Vector3) -> Vector2i:
	# Chunk (0,0) covers cells 0..3 on each axis.
	var cx: int = int(round(position.x / CELL_SIZE))
	var cz: int = int(round(position.z / CELL_SIZE))
	return Vector2i(
		int(floor(float(cx) / float(CHUNK_CELLS))),
		int(floor(float(cz) / float(CHUNK_CELLS)))
	)

static func chunk_origin(chunk: Vector2i) -> Vector3:
	return cell_center(chunk.x * CHUNK_CELLS, chunk.y * CHUNK_CELLS)

# Returns {} for an empty cell, otherwise:
# {
#   "tiers": [{"center": Vector3, "size": Vector3}],   # solid, collidable
#   "caps": [{"center", "size"}],                        # ledge slabs
#   "props": [{"type": "ac"|"water_tower"|"antenna", "center", "size"}],
#   "color": Color (alpha carries a window-pattern seed),
#   "top": float
# }
static func building_for_cell(cx: int, cz: int) -> Dictionary:
	if is_plaza_cell(cx, cz):
		return {}
	if rand01(cx, cz, 1) < 0.04:
		return {}
	var center := cell_center(cx, cz)
	center.x += rand_range(cx, cz, 2, -FOOTPRINT_JITTER, FOOTPRINT_JITTER)
	center.z += rand_range(cx, cz, 3, -FOOTPRINT_JITTER, FOOTPRINT_JITTER)
	var width: float = rand_range(cx, cz, 4, MIN_FOOTPRINT, MAX_FOOTPRINT)
	var depth: float = rand_range(cx, cz, 5, MIN_FOOTPRINT, MAX_FOOTPRINT)
	var district: float = district_height_factor(center.x, center.z)

	var height: float = rand_range(cx, cz, 6, 28.0, 92.0) * district
	var kind_roll: float = rand01(cx, cz, 7)
	var supertall: bool = district > 1.05 and kind_roll < 0.05
	if supertall:
		height = rand_range(cx, cz, 8, 210.0, 270.0)
	elif kind_roll < 0.18:
		height = rand_range(cx, cz, 8, 115.0, 185.0) * clampf(district, 0.8, 1.2)
	height = maxf(height, 22.0)

	var tiers: Array[Dictionary] = []
	if supertall:
		var base_h: float = height * 0.38
		var mid_h: float = height * 0.34
		var top_h: float = height - base_h - mid_h
		tiers.append(_tier(center, 0.0, Vector3(width, base_h, depth)))
		tiers.append(_tier(center, base_h, Vector3(width * 0.78, mid_h, depth * 0.78)))
		tiers.append(_tier(center, base_h + mid_h, Vector3(width * 0.52, top_h, depth * 0.52)))
	elif height > 70.0 and rand01(cx, cz, 9) < 0.55:
		var lower_h: float = height * rand_range(cx, cz, 10, 0.5, 0.72)
		var upper_scale: float = rand_range(cx, cz, 11, 0.6, 0.82)
		tiers.append(_tier(center, 0.0, Vector3(width, lower_h, depth)))
		tiers.append(_tier(
			center,
			lower_h,
			Vector3(width * upper_scale, height - lower_h, depth * upper_scale)
		))
	else:
		tiers.append(_tier(center, 0.0, Vector3(width, height, depth)))

	var caps: Array[Dictionary] = []
	for tier in tiers:
		var tier_size: Vector3 = tier["size"]
		var tier_center: Vector3 = tier["center"]
		var top_y: float = tier_center.y + tier_size.y * 0.5
		caps.append({
			"center": Vector3(tier_center.x, top_y + 0.35, tier_center.z),
			"size": Vector3(tier_size.x + 1.2, 0.7, tier_size.z + 1.2)
		})

	var top_tier: Dictionary = tiers[tiers.size() - 1]
	var top_size: Vector3 = top_tier["size"]
	var top_center: Vector3 = top_tier["center"]
	var roof_y: float = top_center.y + top_size.y * 0.5 + 0.7
	var props: Array[Dictionary] = []
	if supertall:
		props.append({
			"type": "antenna",
			"center": Vector3(top_center.x, roof_y + 14.0, top_center.z),
			"size": Vector3(1.1, 28.0, 1.1)
		})
	else:
		var ac_count: int = int(rand01(cx, cz, 12) * 3.0)
		for i in range(ac_count):
			var ox: float = rand_range(cx, cz, 20 + i, -0.3, 0.3) * top_size.x
			var oz: float = rand_range(cx, cz, 30 + i, -0.3, 0.3) * top_size.z
			props.append({
				"type": "ac",
				"center": Vector3(top_center.x + ox, roof_y + 1.0, top_center.z + oz),
				"size": Vector3(3.4, 2.0, 3.4)
			})
		if roof_y < 115.0 and rand01(cx, cz, 13) < 0.32:
			var wx: float = top_center.x + top_size.x * 0.22
			var wz: float = top_center.z - top_size.z * 0.2
			props.append({
				"type": "water_tower",
				"center": Vector3(wx, roof_y + 4.6, wz),
				"size": Vector3(4.6, 4.6, 4.6)
			})

	var palette_index: int = hash_cell(cx, cz, 14) % FACADE_PALETTE.size()
	var color: Color = FACADE_PALETTE[palette_index]
	color.a = rand01(cx, cz, 15)
	return {
		"tiers": tiers,
		"caps": caps,
		"props": props,
		"color": color,
		"top": roof_y
	}

static func _tier(center: Vector3, base_y: float, size: Vector3) -> Dictionary:
	return {
		"center": Vector3(center.x, base_y + size.y * 0.5, center.z),
		"size": size
	}

static func buildings_for_chunk(chunk: Vector2i) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for lx in range(CHUNK_CELLS):
		for lz in range(CHUNK_CELLS):
			var building := building_for_cell(
				chunk.x * CHUNK_CELLS + lx,
				chunk.y * CHUNK_CELLS + lz
			)
			if not building.is_empty():
				result.append(building)
	return result

# Nearest street intersection to a position (used for spawning street crime).
static func nearest_intersection(position: Vector3) -> Vector3:
	var half := CELL_SIZE * 0.5
	return Vector3(
		round((position.x - half) / CELL_SIZE) * CELL_SIZE + half,
		0.0,
		round((position.z - half) / CELL_SIZE) * CELL_SIZE + half
	)
