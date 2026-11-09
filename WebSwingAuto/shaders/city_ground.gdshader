shader_type spatial;
render_mode specular_disabled;

// Streets, sidewalks, curbs, lane dashes, crosswalks and the start plaza,
// all drawn from world position on one plane that follows the player.

uniform float cell_size = 48.0;
uniform float sidewalk_outer = 18.5;
uniform float plaza_half = 66.0;
uniform vec4 asphalt : source_color = vec4(0.13, 0.14, 0.19, 1.0);
uniform vec4 sidewalk : source_color = vec4(0.47, 0.47, 0.52, 1.0);
uniform vec4 plaza_color : source_color = vec4(0.40, 0.38, 0.42, 1.0);
uniform vec4 lane_color : source_color = vec4(1.0, 0.80, 0.18, 1.0);
uniform vec4 crosswalk_color : source_color = vec4(0.90, 0.90, 0.88, 1.0);
uniform vec4 ink_color : source_color = vec4(0.05, 0.05, 0.16, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.40, 0.32, 0.66, 1.0);

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_position.xz;
	vec2 local = p - round(p / cell_size) * cell_size;
	vec2 d = abs(local);
	float block = max(d.x, d.y);
	vec3 color = asphalt.rgb;
	if (block < sidewalk_outer) {
		color = sidewalk.rgb;
		// sidewalk slab joints
		vec2 slab = fract(p / 3.0);
		float joint = 1.0 - step(0.04, min(slab.x, slab.y));
		color = mix(color, color * 0.82, joint);
	}
	float curb = 1.0 - smoothstep(0.0, 0.35, abs(block - sidewalk_outer));
	color = mix(color, ink_color.rgb, curb);

	float half_cell = cell_size * 0.5;
	// Street running along Z sits where d.x is near half_cell.
	bool beside_block_x = d.y < sidewalk_outer;
	bool beside_block_z = d.x < sidewalk_outer;
	float dash = step(fract(p.y / 7.0), 0.55);
	float lane_z = (1.0 - step(0.2, abs(d.x - half_cell))) * dash * (beside_block_x ? 1.0 : 0.0);
	float dash_x = step(fract(p.x / 7.0), 0.55);
	float lane_x = (1.0 - step(0.2, abs(d.y - half_cell))) * dash_x * (beside_block_z ? 1.0 : 0.0);
	color = mix(color, lane_color.rgb, max(lane_z, lane_x));

	// Crosswalk stripes just outside each intersection.
	float in_cross_z = step(sidewalk_outer + 0.5, d.x) * step(abs(d.y - sidewalk_outer + 2.0), 1.6);
	float in_cross_x = step(sidewalk_outer + 0.5, d.y) * step(abs(d.x - sidewalk_outer + 2.0), 1.6);
	float stripes_z = step(fract(p.x / 1.6), 0.5);
	float stripes_x = step(fract(p.y / 1.6), 0.5);
	color = mix(color, crosswalk_color.rgb, max(in_cross_z * stripes_z, in_cross_x * stripes_x) * 0.85);

	if (abs(p.x) < plaza_half && abs(p.y) < plaza_half) {
		color = plaza_color.rgb;
		vec2 tile = fract(p / 6.0);
		float grout = 1.0 - step(0.03, min(tile.x, tile.y));
		color = mix(color, ink_color.rgb, grout * 0.6);
		float ring = abs(length(p) - 18.0);
		color = mix(color, sidewalk.rgb * 1.1, 1.0 - step(1.2, ring));
	}
	ALBEDO = color;
	ROUGHNESS = 1.0;
	EMISSION = color * shadow_tint.rgb * 0.22;
}

void light() {
	float illuminated = max(dot(normalize(NORMAL), normalize(LIGHT)), 0.0) * ATTENUATION;
	float shadow_blend = smoothstep(0.05, 0.22, illuminated);
	vec3 toon_light = mix(shadow_tint.rgb, vec3(0.30 + smoothstep(0.18, 0.26, illuminated) * 0.62), shadow_blend);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * toon_light;
}
