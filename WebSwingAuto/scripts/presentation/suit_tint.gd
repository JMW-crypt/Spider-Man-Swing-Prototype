class_name SuitTint
extends RefCounted

# Tweens a set of hero materials between the Flow look (teal body, amber
# accents) and the Surge look (bright electric gold with a cyan rim). Works on
# both kinds of hero material:
#   - comic toon ShaderMaterials: base_color moves to gold, the vertex colours
#     (teal / amber / charcoal panels) fade out and the rim colour and strength
#     move toward cyan,
#   - plain StandardMaterial3D (comic mode off, procedural fallback hero):
#     albedo_color moves to gold and a faint cyan emission is added; a material
#     that paints vertex colours drops them once the tint is past halfway.
# Materials are registered once (their original colours are remembered), so the
# tint survives comic mode being switched on and off: callers restore to 0
# before swapping materials and re-apply afterwards.

const SURGE_COLOR := HeroIdentity.GOLD
const RIM_COLOR_SURGE := HeroIdentity.CYAN_RIM
const RIM_STRENGTH_SURGE := 0.75
const EMISSION_STRENGTH_SURGE := 0.30

var entries: Dictionary = {}     # instance id -> {material, toon, base, rim_color, rim_strength}
var amount := 0.0
var target := 0.0
var duration := 0.15

static func surge_color(base: Color) -> Color:
	return Color(SURGE_COLOR.r, SURGE_COLOR.g, SURGE_COLOR.b, base.a)

static func is_toon_material(material) -> bool:
	return material is ShaderMaterial and material.get_shader_parameter("base_color") is Color

func register(material) -> void:
	if material == null or not (material is StandardMaterial3D or is_toon_material(material)):
		return
	var id: int = material.get_instance_id()
	if entries.has(id):
		return
	var entry := {"material": material, "toon": is_toon_material(material)}
	if entry["toon"]:
		entry["base"] = material.get_shader_parameter("base_color")
		var rim_color = material.get_shader_parameter("rim_color")
		var rim_strength = material.get_shader_parameter("rim_strength")
		entry["rim_color"] = rim_color if rim_color is Color else Color.WHITE
		entry["rim_strength"] = float(rim_strength) if rim_strength != null else 0.0
	else:
		entry["base"] = material.albedo_color
		entry["vertex_colors"] = material.vertex_color_use_as_albedo
		entry["emission_enabled"] = material.emission_enabled
		entry["emission"] = material.emission
	entries[id] = entry
	_apply_entry(entry, amount)

# Registers every material a mesh can show: its override, surface overrides and
# the active surface material. Meshes named in `skip_names` are left alone.
func register_mesh(mesh_instance: MeshInstance3D) -> void:
	register(mesh_instance.material_override)
	if mesh_instance.mesh == null:
		return
	for surface_index in range(mesh_instance.mesh.get_surface_count()):
		register(mesh_instance.get_surface_override_material(surface_index))
		register(mesh_instance.get_active_material(surface_index))

func register_tree(root: Node, skip_names: Array = []) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance == null or mesh_instance.name.ends_with("ComicOutline"):
			continue
		if skip_names.has(String(mesh_instance.name)):
			continue
		register_mesh(mesh_instance)

func set_target(surge: bool, tween_seconds: float = 0.15, immediate: bool = false) -> void:
	target = 1.0 if surge else 0.0
	duration = maxf(tween_seconds, 0.001)
	if immediate:
		apply(target)

# Moves toward the target; returns true while a tween is running.
func step(delta: float) -> bool:
	if is_equal_approx(amount, target):
		return false
	apply(move_toward(amount, target, delta / duration))
	return true

func apply(new_amount: float) -> void:
	amount = clampf(new_amount, 0.0, 1.0)
	for id in entries:
		_apply_entry(entries[id], amount)

func _apply_entry(entry: Dictionary, a: float) -> void:
	var material = entry["material"]
	if not is_instance_valid(material):
		return
	var base: Color = entry["base"]
	var tinted: Color = base.lerp(surge_color(base), a)
	if entry["toon"]:
		material.set_shader_parameter("base_color", tinted)
		material.set_shader_parameter("vertex_color_amount", 1.0 - a)
		material.set_shader_parameter("rim_color", Color(entry["rim_color"]).lerp(RIM_COLOR_SURGE, a))
		material.set_shader_parameter("rim_strength", lerpf(float(entry["rim_strength"]), RIM_STRENGTH_SURGE, a))
	else:
		material.albedo_color = tinted
		material.vertex_color_use_as_albedo = bool(entry["vertex_colors"]) and a < 0.5
		if a > 0.0:
			material.emission_enabled = true
			material.emission = Color(entry["emission"]).lerp(RIM_COLOR_SURGE * EMISSION_STRENGTH_SURGE, a)
		else:
			material.emission_enabled = bool(entry["emission_enabled"])
			material.emission = entry["emission"]
