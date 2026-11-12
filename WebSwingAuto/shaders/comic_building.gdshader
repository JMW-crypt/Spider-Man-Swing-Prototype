shader_type spatial;
render_mode specular_disabled;

// Daytime comic-book city facade, drawn procedurally so every building stays a
// single unit-box MultiMesh instance (no textures, cheap on integrated GPUs).
//   * facade material from the instance seed: brick, stone panels or stucco
//   * framed windows with a sky-reflection gradient (a few lit at random)
//   * street-level storefronts with display windows, doors and awnings
//   * corner piers and a cornice band at the top of each tier
// MultiMesh instance color tints the facade; its alpha seeds the patterns.
// Fine detail fades out with distance (fwidth) so it never shimmers.

uniform vec4 base_color : source_color = vec4(1.0);
uniform bool use_instance_color = true;
uniform bool draw_windows = true;
uniform vec4 window_dark : source_color = vec4(0.16, 0.22, 0.32, 1.0);
uniform vec4 window_sky : source_color = vec4(0.50, 0.62, 0.76, 1.0);
uniform vec4 window_lit : source_color = vec4(1.0, 0.86, 0.55, 1.0);
uniform float window_lit_ratio : hint_range(0.0, 1.0) = 0.08;
uniform float window_emission = 0.25;
uniform vec4 frame_color : source_color = vec4(0.74, 0.71, 0.65, 1.0);
uniform vec4 mortar_color : source_color = vec4(0.78, 0.74, 0.68, 1.0);
uniform vec4 ink_color : source_color = vec4(0.05, 0.05, 0.16, 1.0);
uniform float ink_strength : hint_range(0.0, 1.0) = 0.35;
uniform vec4 roof_color : source_color = vec4(0.30, 0.30, 0.32, 1.0);
uniform float floor_height = 4.0;
uniform float window_spacing = 3.4;
uniform float storefront_height = 5.2;
uniform float facade_desaturate : hint_range(0.0, 1.0) = 0.32;
uniform vec4 shadow_tint : source_color = vec4(0.52, 0.56, 0.72, 1.0);
uniform float ambient_fill_strength : hint_range(0.0, 1.0) = 0.30;
uniform vec4 rim_color : source_color = vec4(0.35, 0.82, 1.0, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.12;
uniform float halftone_cell_px = 5.0;
uniform float halftone_strength : hint_range(0.0, 1.0) = 0.35;

varying vec3 world_position;
varying vec3 world_normal;
varying vec3 local_position;   // meters from the instance centre
varying vec3 instance_size;    // instance extents in meters

const vec3 AWNINGS[5] = vec3[5](
	vec3(0.70, 0.12, 0.12), vec3(0.10, 0.38, 0.22), vec3(0.12, 0.24, 0.52),
	vec3(0.80, 0.55, 0.12), vec3(0.32, 0.12, 0.30)
);

float hash12(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float box_mask(vec2 f, vec2 lo, vec2 hi) {
	return step(lo.x, f.x) * step(f.x, hi.x) * step(lo.y, f.y) * step(f.y, hi.y);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	instance_size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	local_position = VERTEX * instance_size;
}

void fragment() {
	vec3 color = base_color.rgb;
	float seed = 0.0;
	if (use_instance_color) {
		color *= COLOR.rgb;
		seed = COLOR.a;
		// Weathered city tones rather than paint-pot colours.
		float luma = dot(color, vec3(0.299, 0.587, 0.114));
		color = mix(color, vec3(luma), facade_desaturate) * 0.92;
	}
	vec3 emission = vec3(0.0);
	if (abs(world_normal.y) > 0.5) {
		// Tar roof with faint seams.
		vec2 seam = fract(world_position.xz / 6.0);
		float seam_line = 1.0 - step(0.03, min(seam.x, seam.y));
		color = mix(color * 0.4, roof_color.rgb, 0.75) * (1.0 - seam_line * 0.15);
	} else if (draw_windows) {
		bool faces_x = abs(world_normal.x) > 0.5;
		float width = faces_x ? instance_size.z : instance_size.x;
		float u = (faces_x ? local_position.z : local_position.x) + width * 0.5;  // 0..width
		float y_tier = local_position.y + instance_size.y * 0.5;                  // from tier base
		float y = world_position.y;
		float top_gap = instance_size.y * 0.5 - local_position.y;                 // to tier top
		float detail = 1.0 - smoothstep(0.12, 0.35, fwidth(u) + fwidth(y));      // 0 far away

		// --- facade material -------------------------------------------------
		float family = fract(seed * 7.13);
		if (family < 0.45) {
			// Running-bond brick.
			vec2 brick = vec2(u / 0.9, y / 0.34);
			brick.x += 0.5 * mod(floor(brick.y), 2.0);
			vec2 bf = fract(brick);
			float mortar = 1.0 - step(0.06, bf.y) * step(0.04, bf.x);
			float tone = 0.9 + 0.2 * hash12(floor(brick) + seed * 31.0);
			color *= mix(1.0, tone, detail);
			color = mix(color, mortar_color.rgb * 0.85, mortar * 0.55 * detail);
		} else if (family < 0.8) {
			// Dressed stone: course lines every floor, joints every 1.7m.
			vec2 stone = vec2(u / 1.7, y / (floor_height * 0.5));
			stone.x += 0.5 * mod(floor(stone.y), 2.0);
			vec2 sf = fract(stone);
			float joint = 1.0 - step(0.025, sf.y) * step(0.015, sf.x);
			color = mix(color, color * 0.78, joint * 0.7 * detail);
		} else {
			// Stucco with soft weathering streaks.
			float streak = hash12(vec2(floor(u / 0.7), seed * 17.0));
			color *= 0.92 + 0.12 * streak * detail;
		}

		// --- corner piers and cornice ---------------------------------------
		float pier = 1.0 - step(0.9, u) * step(u, width - 0.9);
		color = mix(color, color * 1.12 + 0.03, pier * 0.8);
		float cornice = 1.0 - step(1.1, top_gap);
		color = mix(color, frame_color.rgb * 0.92, cornice);
		float cornice_ink = (1.0 - step(0.12, abs(top_gap - 1.1)));
		color = mix(color, ink_color.rgb, cornice_ink * ink_strength);

		bool street_level = y < storefront_height && y_tier < storefront_height + 0.5;
		if (street_level) {
			// --- storefronts ---------------------------------------------------
			float bay_w = 6.0;
			float bay = floor(u / bay_w);
			vec2 sf = vec2(fract(u / bay_w), y / storefront_height);
			float in_body = step(0.9, u) * step(u, width - 0.9);
			float glass = box_mask(sf, vec2(0.08, 0.10), vec2(0.92, 0.62)) * in_body;
			float is_door = step(0.72, hash12(vec2(bay, seed * 5.0)));
			float door = box_mask(sf, vec2(0.38, 0.0), vec2(0.62, 0.62)) * is_door * in_body;
			float frame = box_mask(sf, vec2(0.05, 0.07), vec2(0.95, 0.65)) * in_body;
			color = mix(color, vec3(0.10, 0.10, 0.12), frame);
			vec3 shop_glass = mix(window_dark.rgb * 0.9, window_sky.rgb * 0.8, smoothstep(0.1, 0.62, sf.y));
			color = mix(color, shop_glass, glass);
			color = mix(color, vec3(0.20, 0.13, 0.08), door);
			// Awning band with stripes.
			float awning = step(0.66, sf.y) * step(sf.y, 0.8) * in_body;
			vec3 awning_color = AWNINGS[int(mod(bay + floor(seed * 10.0), 5.0))];
			float stripes = step(0.5, fract(u / 0.8)) * step(0.5, hash12(vec2(bay, seed)));
			awning_color = mix(awning_color, vec3(0.95, 0.93, 0.88), stripes * 0.85);
			awning_color *= mix(0.75, 1.0, smoothstep(0.66, 0.8, sf.y));
			color = mix(color, awning_color, awning);
			// Sign band above the awning.
			float sign_band = step(0.84, sf.y) * step(sf.y, 0.97) * in_body;
			color = mix(color, frame_color.rgb * 0.75, sign_band * 0.6);
		} else {
			// --- upper-floor windows ------------------------------------------
			vec2 grid = vec2(u / window_spacing, y / floor_height);
			vec2 cell = floor(grid);
			vec2 f = fract(grid);
			float in_body = step(1.1, u) * step(u, width - 1.1) * step(1.4, top_gap);
			float window_mask = box_mask(f, vec2(0.24, 0.30), vec2(0.76, 0.80)) * in_body;
			float frame_mask = box_mask(f, vec2(0.20, 0.24), vec2(0.80, 0.86)) * in_body;
			float sill = box_mask(f, vec2(0.18, 0.21), vec2(0.82, 0.28)) * in_body;
			float pick = hash12(cell + vec2(seed * 113.0, floor(world_normal.x * 2.0 + world_normal.z * 5.0)));
			float lit = step(pick, window_lit_ratio);
			float shade = step(0.78, fract(pick * 7.0));   // drawn blinds
			float reflect = smoothstep(0.30, 0.80, f.y) * (0.5 + 0.5 * fract(pick * 3.0));
			vec3 glass = mix(window_dark.rgb, window_sky.rgb, reflect * 0.75);
			glass = mix(glass, vec3(0.86, 0.80, 0.66), shade * step(0.56, f.y));
			glass = mix(glass, window_lit.rgb, lit);
			color = mix(color, frame_color.rgb, frame_mask * 0.9);
			color = mix(color, frame_color.rgb * 1.05, sill);
			color = mix(color, glass, window_mask);
			// Mullion splitting each window in two.
			float mullion = (1.0 - step(0.012, abs(f.x - 0.5))) * window_mask * detail;
			color = mix(color, frame_color.rgb * 0.9, mullion);
			emission += window_lit.rgb * window_emission * lit * window_mask;
			// Thin ink line at each floor, the inked-panel look.
			float ink = (1.0 - step(0.04, f.y)) * in_body;
			color = mix(color, ink_color.rgb, ink * ink_strength);
		}
	}
	ALBEDO = color;
	ROUGHNESS = 1.0;
	EMISSION = emission + color * shadow_tint.rgb * ambient_fill_strength;
	float rim = pow(1.0 - max(dot(normalize(NORMAL), normalize(VIEW)), 0.0), 3.0);
	EMISSION += rim_color.rgb * rim * rim_strength;
}

void light() {
	float illuminated = max(dot(normalize(NORMAL), normalize(LIGHT)), 0.0) * ATTENUATION;
	float bands = 0.34
		+ smoothstep(0.16, 0.24, illuminated) * 0.38
		+ smoothstep(0.60, 0.68, illuminated) * 0.30;
	float shadow_blend = smoothstep(0.05, 0.22, illuminated);
	vec2 dot_cell = fract(FRAGCOORD.xy / halftone_cell_px) - vec2(0.5);
	float dot_mask = 1.0 - step(0.32, length(dot_cell));
	float halftone = 1.0 - halftone_strength * dot_mask * (1.0 - shadow_blend);
	vec3 toon_light = mix(shadow_tint.rgb, vec3(bands), shadow_blend) * halftone;
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * toon_light;
}
