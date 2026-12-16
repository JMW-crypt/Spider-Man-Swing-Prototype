class_name ComicFx
extends Node3D

# Cheap comic-book effects: onomatopoeia pop-ups, hit flashes, web strands
# (the live swing web, lingering webs after release, combat web shots) and the
# reflex warning. Everything is pooled; nothing allocates per hit.

const WORDS_LIGHT: Array[String] = ["POW!", "BAM!", "WHAP!", "SMAK!", "BIFF!"]
const WORDS_HEAVY: Array[String] = ["WHAM!", "KRAK!", "THWACK!", "BOOM!", "SMASH!", "KA-POW!"]
const WORD_COLORS: Array[Color] = [
	Color(1.0, 0.90, 0.15),
	Color(1.0, 0.52, 0.10),
	Color(1.0, 0.24, 0.26),
	Color(0.35, 0.88, 1.0),
]
const WORD_POOL_SIZE := 10
const FLASH_POOL_SIZE := 8
const STRAND_SEGMENTS := 7

var camera: Camera3D
# Onomatopoeia text ("POW!", "THWIP!", ...) is turned off by request.
var words_enabled := false
var words: Array[Dictionary] = []
var flashes: Array[Dictionary] = []
var strands: Array[Dictionary] = []
var active_web_enabled := false
var active_web_from := Vector3.ZERO
var active_web_to := Vector3.ZERO
var web_mesh := ImmediateMesh.new()
var web_instance: MeshInstance3D
var web_material: StandardMaterial3D
var reflex: Label3D
var reflex_time := 0.0
var reflex_target: Node3D
var rng := RandomNumberGenerator.new()
# Cable colour: amber in Flow, bright gold-white in Surge.
var strand_color := HeroIdentity.LINE_FLOW

func setup(view_camera: Camera3D) -> void:
	camera = view_camera
	rng.randomize()
	web_material = StandardMaterial3D.new()
	web_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	web_material.vertex_color_use_as_albedo = true
	web_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	web_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	web_instance = MeshInstance3D.new()
	web_instance.name = "WebStrands"
	web_instance.mesh = web_mesh
	web_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	web_instance.extra_cull_margin = 16384.0
	add_child(web_instance)

	for i in range(WORD_POOL_SIZE):
		var label := Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.fixed_size = false
		label.pixel_size = 0.012
		label.font_size = 96
		label.outline_size = 22
		label.outline_modulate = Color(0.03, 0.02, 0.08, 1.0)
		label.render_priority = 10
		label.outline_render_priority = 9
		label.visible = false
		add_child(label)
		words.append({"label": label, "age": 0.0, "life": 0.0, "rise": Vector3.ZERO, "scale": 1.0})

	for i in range(FLASH_POOL_SIZE):
		var flash := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.5
		sphere.height = 1.0
		sphere.radial_segments = 8
		sphere.rings = 4
		flash.mesh = sphere
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.no_depth_test = true
		material.albedo_color = Color(1.0, 0.82, 0.28, 0.0)
		flash.material_override = material
		flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flash.visible = false
		add_child(flash)
		flashes.append({"mesh": flash, "material": material, "age": 0.0, "life": 0.0, "size": 1.0})

	reflex = Label3D.new()
	reflex.text = "\\  |  /"
	reflex.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	reflex.no_depth_test = true
	reflex.pixel_size = 0.01
	reflex.font_size = 72
	reflex.outline_size = 16
	reflex.modulate = Color(1.0, 0.95, 0.4, 1.0)
	reflex.outline_modulate = Color(0.05, 0.02, 0.1, 1.0)
	reflex.visible = false
	add_child(reflex)

func pop_word(at: Vector3, heavy: bool = false, word: String = "", color: Color = Color(0, 0, 0, 0)) -> void:
	if not words_enabled:
		return
	var entry: Dictionary = _oldest(words)
	var label: Label3D = entry["label"]
	if word == "":
		var list: Array[String] = WORDS_HEAVY if heavy else WORDS_LIGHT
		word = list[rng.randi_range(0, list.size() - 1)]
	if color.a <= 0.0:
		color = WORD_COLORS[rng.randi_range(0, WORD_COLORS.size() - 1)]
	label.text = word
	label.modulate = color
	label.global_position = at + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0.6, 1.2), 0.0)
	label.visible = true
	entry["age"] = 0.0
	entry["life"] = 0.75 if heavy else 0.55
	entry["scale"] = 1.45 if heavy else 1.0
	entry["rise"] = Vector3(0.0, rng.randf_range(1.2, 2.2), 0.0)

func hit_flash(at: Vector3, size: float = 1.0) -> void:
	var entry: Dictionary = _oldest(flashes)
	var mesh: MeshInstance3D = entry["mesh"]
	mesh.global_position = at
	mesh.visible = true
	entry["age"] = 0.0
	entry["life"] = 0.13
	entry["size"] = size

# A web strand that fades out. If follow is set, the far end tracks that node.
func add_strand(from: Vector3, to: Vector3, life: float, sag: float = 1.5, follow: Node3D = null, width: float = 0.07) -> void:
	strands.append({
		"from": from,
		"to": to,
		"age": 0.0,
		"life": maxf(life, 0.01),
		"sag": sag,
		"follow": follow,
		"width": width
	})
	if strands.size() > 12:
		strands.pop_front()

func set_active_web(enabled: bool, from: Vector3, to: Vector3) -> void:
	active_web_enabled = enabled
	active_web_from = from
	active_web_to = to

func set_whip_mode(enabled: bool) -> void:
	strand_color = HeroIdentity.line_color(enabled)

func trigger_reflex(target: Node3D, duration: float) -> void:
	reflex_target = target
	reflex_time = maxf(reflex_time, duration)

func _oldest(pool: Array[Dictionary]) -> Dictionary:
	var best: Dictionary = pool[0]
	var best_progress := -1.0
	for entry in pool:
		var life: float = entry["life"]
		if life <= 0.0:
			return entry
		var progress: float = float(entry["age"]) / life
		if progress > best_progress:
			best_progress = progress
			best = entry
	return best

func _process(delta: float) -> void:
	for entry in words:
		var life: float = entry["life"]
		if life <= 0.0:
			continue
		var label: Label3D = entry["label"]
		entry["age"] = float(entry["age"]) + delta
		var t: float = float(entry["age"]) / life
		if t >= 1.0:
			entry["life"] = 0.0
			label.visible = false
			continue
		var pop: float = 1.0
		if t < 0.18:
			pop = lerpf(0.35, 1.25, t / 0.18)
		elif t < 0.3:
			pop = lerpf(1.25, 1.0, (t - 0.18) / 0.12)
		label.scale = Vector3.ONE * pop * float(entry["scale"])
		label.global_position += Vector3(entry["rise"]) * delta
		var alpha: float = 1.0 - smoothstep(0.7, 1.0, t)
		label.modulate.a = alpha
		label.outline_modulate.a = alpha

	for entry in flashes:
		var life: float = entry["life"]
		if life <= 0.0:
			continue
		var mesh: MeshInstance3D = entry["mesh"]
		var material: StandardMaterial3D = entry["material"]
		entry["age"] = float(entry["age"]) + delta
		var t: float = float(entry["age"]) / life
		if t >= 1.0:
			entry["life"] = 0.0
			mesh.visible = false
			continue
		mesh.scale = Vector3.ONE * lerpf(0.3, 1.5, t) * float(entry["size"])
		material.albedo_color.a = 0.9 * (1.0 - t)

	if reflex != null:
		reflex_time -= delta
		var sensing: bool = reflex_time > 0.0 and is_instance_valid(reflex_target)
		reflex.visible = sensing
		if sensing:
			reflex.global_position = reflex_target.global_position + Vector3(0.0, 2.3, 0.0)
			var pulse: float = 1.0 + 0.18 * sin(Time.get_ticks_msec() * 0.03)
			reflex.scale = Vector3.ONE * pulse

	_draw_strands(delta)

func _draw_strands(delta: float) -> void:
	web_mesh.clear_surfaces()
	var survivors: Array[Dictionary] = []
	for strand in strands:
		strand["age"] = float(strand["age"]) + delta
		if float(strand["age"]) < float(strand["life"]):
			survivors.append(strand)
	strands = survivors
	if camera == null or (strands.is_empty() and not active_web_enabled):
		return
	var eye: Vector3 = camera.global_position
	web_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, web_material)
	# Zero-area triangle so the surface is never empty (ImmediateMesh errors on that).
	for i in range(3):
		web_mesh.surface_set_color(Color(1.0, 1.0, 1.0, 0.0))
		web_mesh.surface_add_vertex(eye + Vector3(0.0, -1000.0, 0.0))
	if active_web_enabled:
		_add_ribbon(active_web_from, active_web_to, 0.0, 0.075, Color(strand_color, 1.0), eye)
	for strand in strands:
		var t: float = float(strand["age"]) / float(strand["life"])
		var to: Vector3 = strand["to"]
		# Untyped: the followed thug may already be freed, and assigning a freed
		# object to a typed variable is a script error.
		var follow = strand["follow"]
		if is_instance_valid(follow):
			to = follow.global_position + Vector3(0.0, 1.0, 0.0)
		else:
			strand["follow"] = null
		var from: Vector3 = strand["from"]
		# Lingering webs droop and fall away from the anchor as they fade.
		from += Vector3(0.0, -6.0 * t * t, 0.0)
		_add_ribbon(
			from,
			to,
			float(strand["sag"]) * (0.4 + t),
			float(strand["width"]),
			Color(strand_color, 0.95 * (1.0 - t)),
			eye
		)
	web_mesh.surface_end()

func _add_ribbon(from: Vector3, to: Vector3, sag: float, width: float, color: Color, eye: Vector3) -> void:
	var previous := from
	for i in range(1, STRAND_SEGMENTS + 1):
		var t: float = float(i) / float(STRAND_SEGMENTS)
		var point: Vector3 = from.lerp(to, t) + Vector3(0.0, -sag * 4.0 * t * (1.0 - t), 0.0)
		var segment: Vector3 = point - previous
		var to_eye: Vector3 = eye - previous
		var side: Vector3 = segment.cross(to_eye)
		if side.length_squared() < 0.000001:
			previous = point
			continue
		side = side.normalized() * width * 0.5
		web_mesh.surface_set_color(color)
		web_mesh.surface_add_vertex(previous - side)
		web_mesh.surface_set_color(color)
		web_mesh.surface_add_vertex(previous + side)
		web_mesh.surface_set_color(color)
		web_mesh.surface_add_vertex(point + side)
		web_mesh.surface_set_color(color)
		web_mesh.surface_add_vertex(previous - side)
		web_mesh.surface_set_color(color)
		web_mesh.surface_add_vertex(point + side)
		web_mesh.surface_set_color(color)
		web_mesh.surface_add_vertex(point - side)
		previous = point
