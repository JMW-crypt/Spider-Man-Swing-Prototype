shader_type spatial;
render_mode specular_disabled;

// Comic-book building facade. Windows, floor ink lines and roofs are drawn
// procedurally from world position, so a building is a single box mesh.
// MultiMesh instance color tints the facade; its alpha seeds the window pattern.

uniform vec4 base_color : source_color = vec4(1.0);
uniform bool use_instance_color = true;
uniform bool draw_windows = true;
uniform vec4 window_dark : source_color = vec4(0.07, 0.11, 0.20, 1.0);
uniform vec4 window_lit : source_color = vec4(1.0, 0.80, 0.42, 1.0);
uniform float window_lit_ratio : hint_range(0.0, 1.0) = 0.26;
uniform float window_emission = 0.9;
uniform vec4 ink_color : source_color = vec4(0.05, 0.05, 0.16, 1.0);
uniform vec4 roof_color : source_color = vec4(0.20, 0.21, 0.27, 1.0);
uniform float floor_height = 4.0;
uniform float window_spacing = 3.4;
uniform vec4 shadow_tint : source_color = vec4(0.40, 0.32, 0.66, 1.0);
uniform float ambient_fill_strength : hint_range(0.0, 1.0) = 0.30;
uniform vec4 rim_color : source_color = vec4(0.35, 0.82, 1.0, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.12;
uniform float halftone_cell_px = 5.0;
uniform float halftone_strength : hint_range(0.0, 1.0) = 0.35;

varying vec3 world_position;
varying vec3 world_normal;

float hash12(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 color = base_color.rgb;
	float seed = 0.0;
	if (use_instance_color) {
		color *= COLOR.rgb;
		seed = COLOR.a;
	}
	vec3 emission = vec3(0.0);
	if (abs(world_normal.y) > 0.5) {
		color = mix(color * 0.5, roof_color.rgb, 0.65);
	} else if (draw_windows) {
		float along = abs(world_normal.x) > 0.5 ? world_position.z : world_position.x;
		vec2 grid = vec2(along / window_spacing, world_position.y / floor_height);
		vec2 cell = floor(grid);
		vec2 f = fract(grid);
		float window_mask = step(0.2, f.x) * step(f.x, 0.8) * step(0.28, f.y) * step(f.y, 0.8);
		window_mask *= step(1.0, cell.y); // street-level floor stays solid
		float pick = hash12(cell + vec2(seed * 113.0, floor(world_normal.x * 2.0 + world_normal.z * 5.0)));
		float lit = step(pick, window_lit_ratio);
		vec3 window_color = mix(window_dark.rgb, window_lit.rgb, lit);
		color = mix(color, window_color, window_mask);
		emission += window_lit.rgb * window_emission * lit * window_mask;
		// Ink line along the base of each floor, the classic inked-panel look.
		float ink = 1.0 - step(0.07, f.y);
		color = mix(color, ink_color.rgb, ink * 0.8);
	}
	ALBEDO = color;
	ROUGHNESS = 1.0;
	EMISSION = emission + color * shadow_tint.rgb * ambient_fill_strength;
	float rim = pow(1.0 - max(dot(normalize(NORMAL), normalize(VIEW)), 0.0), 3.0);
	EMISSION += rim_color.rgb * rim * rim_strength;
}

void light() {
	float illuminated = max(dot(normalize(NORMAL), normalize(LIGHT)), 0.0) * ATTENUATION;
	float bands = 0.30
		+ smoothstep(0.18, 0.26, illuminated) * 0.40
		+ smoothstep(0.62, 0.70, illuminated) * 0.32;
	float shadow_blend = smoothstep(0.05, 0.22, illuminated);
	vec2 dot_cell = fract(FRAGCOORD.xy / halftone_cell_px) - vec2(0.5);
	float dot_mask = 1.0 - step(0.32, length(dot_cell));
	float halftone = 1.0 - halftone_strength * dot_mask * (1.0 - shadow_blend);
	vec3 toon_light = mix(shadow_tint.rgb, vec3(bands), shadow_blend) * halftone;
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * toon_light;
}
