shader_type spatial;
render_mode specular_disabled;

// Comic toon shading for thugs (same lighting as comic_toon.gdshader). The mesh
// carries a clothing-region id in COLOR.r ((id + 0.5) / 8): 0 head, 1 hands,
// 2 sleeves, 3 torso, 4 belt, 5 legs, 6 shoes. Each region takes its colour
// from the palette below, so one mesh serves every thug outfit. The suit
// texture only adds faint shading lines (detail_strength).

uniform vec4 head_color : source_color = vec4(0.12, 0.12, 0.14, 1.0);
uniform vec4 hands_color : source_color = vec4(0.85, 0.62, 0.48, 1.0);
uniform vec4 sleeves_color : source_color = vec4(0.6, 0.15, 0.12, 1.0);
uniform vec4 torso_color : source_color = vec4(0.6, 0.15, 0.12, 1.0);
uniform vec4 belt_color : source_color = vec4(0.1, 0.08, 0.07, 1.0);
uniform vec4 legs_color : source_color = vec4(0.2, 0.27, 0.42, 1.0);
uniform vec4 shoes_color : source_color = vec4(0.08, 0.07, 0.07, 1.0);
uniform sampler2D detail_texture : source_color, filter_linear_mipmap;
uniform float detail_strength : hint_range(0.0, 1.0) = 0.35;
uniform vec4 shadow_tint : source_color = vec4(0.30, 0.24, 0.52, 1.0);
uniform float ambient_fill_strength : hint_range(0.0, 1.0) = 0.20;
uniform vec4 rim_color : source_color = vec4(0.35, 0.82, 1.0, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.16;
uniform float halftone_cell_px = 4.0;
uniform float halftone_strength : hint_range(0.0, 1.0) = 0.0;

vec3 region_color(float id) {
	if (id < 0.5) return head_color.rgb;
	if (id < 1.5) return hands_color.rgb;
	if (id < 2.5) return sleeves_color.rgb;
	if (id < 3.5) return torso_color.rgb;
	if (id < 4.5) return belt_color.rgb;
	if (id < 5.5) return legs_color.rgb;
	return shoes_color.rgb;
}

void fragment() {
	float id = floor(COLOR.r * 8.0);
	vec3 base = region_color(id);
	// Normalise the dark suit texture around mid-grey so it shades, not darkens.
	float detail = dot(texture(detail_texture, UV).rgb, vec3(0.299, 0.587, 0.114));
	float shade = clamp(0.55 + (detail - 0.18) * 2.2, 0.55, 1.25);
	ALBEDO = base * mix(1.0, shade, detail_strength);
	ROUGHNESS = 1.0;
	EMISSION = ALBEDO * shadow_tint.rgb * ambient_fill_strength;
	float rim = pow(1.0 - max(dot(normalize(NORMAL), normalize(VIEW)), 0.0), 3.0);
	EMISSION += rim_color.rgb * rim * rim_strength;
}

void light() {
	float illuminated = max(dot(normalize(NORMAL), normalize(LIGHT)), 0.0)
		* ATTENUATION;
	float bands = 0.28
		+ smoothstep(0.20, 0.29, illuminated) * 0.42
		+ smoothstep(0.63, 0.72, illuminated) * 0.34;
	float shadow_blend = smoothstep(0.05, 0.24, illuminated);
	vec2 dot_cell = fract(FRAGCOORD.xy / halftone_cell_px) - vec2(0.5);
	float dot_mask = 1.0 - step(0.32, length(dot_cell));
	float halftone = 1.0 - halftone_strength * dot_mask * (1.0 - shadow_blend);
	vec3 toon_light = mix(shadow_tint.rgb, vec3(bands), shadow_blend) * halftone;
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * toon_light * ATTENUATION;
}
