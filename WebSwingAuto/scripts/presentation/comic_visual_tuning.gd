class_name ComicVisualTuning
extends Resource

const TOON_SHADER = preload("res://shaders/comic_toon.gdshader")
const OUTLINE_SHADER = preload("res://shaders/comic_outline.gdshader")
const SKY_SHADER = preload("res://shaders/comic_sky.gdshader")

@export_range(0.0, 1.0, 0.01) var saturation_multiplier: float = 1.10
@export_range(0.0, 1.0, 0.01) var ambient_fill_strength: float = 0.20
@export var shadow_tint: Color = Color(0.52, 0.56, 0.72, 1.0)
@export var rim_color: Color = Color(0.35, 0.82, 1.0, 1.0)
@export_range(0.0, 1.0, 0.01) var rim_strength: float = 0.16
# Halftone dots inside shadowed areas (0 disables).
@export_range(0.0, 1.0, 0.01) var halftone_strength: float = 0.12
@export_range(0.5, 4.0, 0.1) var character_outline_width_px: float = 2.3
@export_range(0.5, 3.0, 0.1) var building_outline_width_px: float = 1.6
@export var character_outline_color: Color = Color(0.035, 0.025, 0.10, 1.0)
@export var building_outline_color: Color = Color(0.055, 0.055, 0.16, 1.0)
@export var ambient_light_color: Color = Color(0.92, 0.90, 0.86, 1.0)
@export_range(0.0, 2.0, 0.01) var ambient_light_energy: float = 0.62
@export var fog_color: Color = Color(0.70, 0.86, 1.0, 1.0)
@export_range(0.0, 0.01, 0.0001) var fog_density: float = 0.00045
@export var fog_depth_begin: float = 330.0
@export var fog_depth_end: float = 760.0
@export_range(0.0, 1.0, 0.01) var fog_max_opacity: float = 0.85
@export var sky_top_color: Color = Color(0.14, 0.42, 0.92, 1.0)
# Cartoon clouds in the comic sky (0 = clear blue).
@export_range(0.0, 1.0, 0.01) var cloud_coverage: float = 0.46
@export_range(0.0, 2.0, 0.01) var glow_intensity: float = 0.42
@export_range(0.0, 1.0, 0.01) var glow_bloom: float = 0.10
@export_range(0.5, 2.0, 0.01) var contrast: float = 1.07
@export_range(0.5, 2.0, 0.01) var color_saturation: float = 1.06

var toon_material_cache: Dictionary = {}

func create_toon_material(source_material: Material) -> ShaderMaterial:
	var material_key: int = (
		source_material.get_instance_id()
		if source_material != null
		else 0
	)
	if toon_material_cache.has(material_key):
		return toon_material_cache[material_key] as ShaderMaterial
	var toon_material := ShaderMaterial.new()
	toon_material.shader = TOON_SHADER
	var base_color := Color.WHITE
	var albedo_texture: Texture2D
	if source_material is StandardMaterial3D:
		var standard_material := source_material as StandardMaterial3D
		base_color = standard_material.albedo_color
		albedo_texture = standard_material.albedo_texture
		toon_material.set_shader_parameter(
			"use_vertex_color",
			standard_material.vertex_color_use_as_albedo
		)
	base_color = _saturate_color(base_color, saturation_multiplier)
	toon_material.set_shader_parameter("base_color", base_color)
	toon_material.set_shader_parameter("albedo_texture", albedo_texture)
	toon_material.set_shader_parameter("use_albedo_texture", albedo_texture != null)
	toon_material.set_shader_parameter("shadow_tint", shadow_tint)
	toon_material.set_shader_parameter("ambient_fill_strength", ambient_fill_strength)
	toon_material.set_shader_parameter("rim_color", rim_color)
	toon_material.set_shader_parameter("rim_strength", rim_strength)
	toon_material.set_shader_parameter("halftone_strength", halftone_strength * 0.6)
	toon_material_cache[material_key] = toon_material
	return toon_material

func create_outline_material(width_px: float, color: Color) -> ShaderMaterial:
	var outline_material := ShaderMaterial.new()
	outline_material.shader = OUTLINE_SHADER
	outline_material.render_priority = 1
	outline_material.set_shader_parameter("outline_width_px", width_px)
	outline_material.set_shader_parameter("outline_color", color)
	return outline_material

func create_comic_environment(source_environment: Environment) -> Environment:
	var comic_environment := source_environment.duplicate(true) as Environment
	comic_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	comic_environment.ambient_light_color = ambient_light_color
	comic_environment.ambient_light_energy = ambient_light_energy
	comic_environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	comic_environment.adjustment_enabled = true
	comic_environment.adjustment_brightness = 0.97
	comic_environment.adjustment_contrast = contrast
	comic_environment.adjustment_saturation = color_saturation
	comic_environment.fog_enabled = true
	comic_environment.fog_light_color = fog_color
	comic_environment.fog_light_energy = 0.84
	# Depth fog: crisp inked buildings up close, a flat comic haze far away
	# that also hides the edge of the streamed city.
	comic_environment.fog_mode = Environment.FOG_MODE_DEPTH
	comic_environment.fog_depth_begin = fog_depth_begin
	comic_environment.fog_depth_end = fog_depth_end
	comic_environment.fog_depth_curve = 1.1
	comic_environment.fog_density = fog_max_opacity
	# Sunny comic sky: blue gradient, sun glow and flat cartoon clouds.
	var comic_sky := ShaderMaterial.new()
	comic_sky.shader = SKY_SHADER
	comic_sky.set_shader_parameter("zenith_color", Vector3(sky_top_color.r, sky_top_color.g, sky_top_color.b))
	comic_sky.set_shader_parameter("horizon_color", Vector3(fog_color.r, fog_color.g, fog_color.b))
	comic_sky.set_shader_parameter("cloud_coverage", cloud_coverage)
	var sky := Sky.new()
	sky.sky_material = comic_sky
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	comic_environment.sky = sky
	comic_environment.adjustment_brightness = 1.0
	# Haze softens distant buildings but must not wash out the blue sky/clouds.
	comic_environment.fog_sky_affect = 0.12
	comic_environment.fog_height = 12.0
	comic_environment.fog_height_density = 0.014
	comic_environment.fog_sun_scatter = 0.18
	comic_environment.glow_enabled = true
	comic_environment.glow_intensity = glow_intensity
	comic_environment.glow_bloom = glow_bloom
	comic_environment.glow_hdr_threshold = 1.15
	return comic_environment

func _saturate_color(color: Color, multiplier: float) -> Color:
	return Color.from_hsv(
		color.h,
		clampf(color.s * multiplier, 0.0, 1.0),
		color.v,
		color.a
	)
