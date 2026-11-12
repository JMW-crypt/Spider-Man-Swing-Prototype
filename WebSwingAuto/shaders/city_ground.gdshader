shader_type spatial;
render_mode specular_disabled;

// Daytime streets, sidewalks, curbs, road markings, crosswalks, manholes and the
// start plaza, all drawn from world position on one plane that follows the player.

uniform float cell_size = 48.0;
uniform float sidewalk_outer = 18.5;
uniform float plaza_half = 66.0;
uniform vec4 asphalt : source_color = vec4(0.24, 0.24, 0.27, 1.0);
uniform vec4 sidewalk : source_color = vec4(0.56, 0.55, 0.53, 1.0);
uniform vec4 curb_color : source_color = vec4(0.72, 0.71, 0.68, 1.0);
uniform vec4 plaza_color : source_color = vec4(0.50, 0.47, 0.44, 1.0);
uniform vec4 lane_color : source_color = vec4(1.0, 0.80, 0.18, 1.0);
uniform vec4 edge_line_color : source_color = vec4(0.92, 0.92, 0.90, 1.0);
uniform vec4 crosswalk_color : source_color = vec4(0.93, 0.93, 0.91, 1.0);
uniform vec4 ink_color : source_color = vec4(0.05, 0.05, 0.16, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.52, 0.56, 0.72, 1.0);

varying vec3 world_position;

float hash12(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_position.xz;
	vec2 local = p - round(p / cell_size) * cell_size;
	vec2 d = abs(local);
	float block = max(d.x, d.y);
	float half_cell = cell_size * 0.5;
	float detail = 1.0 - smoothstep(0.08, 0.30, fwidth(p.x) + fwidth(p.y));

	// Asphalt with patchy wear.
	float patch = hash12(floor(p / 5.0));
	vec3 color = asphalt.rgb * (0.94 + 0.10 * patch * detail);

	if (block < sidewalk_outer) {
		color = sidewalk.rgb * (0.96 + 0.06 * hash12(floor(p / 1.5)) * detail);
		vec2 slab = fract(p / 1.5);
		float joint = 1.0 - step(0.035, min(slab.x, slab.y));
		color = mix(color, color * 0.80, joint * detail);
	}
	// Curb: a light top edge with a dark gutter on the road side.
	float curb = 1.0 - step(0.35, abs(block - sidewalk_outer + 0.2));
	color = mix(color, curb_color.rgb, curb);
	float gutter = (1.0 - step(0.18, abs(block - sidewalk_outer - 0.3)));
	color = mix(color, ink_color.rgb, gutter * 0.75);

	// Streets run along the cell borders. "along_z" = a street running along Z.
	bool along_z = d.y < sidewalk_outer;   // beside the block on X
	bool along_x = d.x < sidewalk_outer;
	float to_center_z = abs(d.x - half_cell);
	float to_center_x = abs(d.y - half_cell);

	// Double yellow centre lines.
	float dbl_z = step(0.10, to_center_z) * step(to_center_z, 0.28) * (along_z ? 1.0 : 0.0);
	float dbl_x = step(0.10, to_center_x) * step(to_center_x, 0.28) * (along_x ? 1.0 : 0.0);
	color = mix(color, lane_color.rgb, max(dbl_z, dbl_x));
	// White dashed lane dividers between the centre line and the curb.
	float lane_off = (half_cell - sidewalk_outer) * 0.5;
	float dash_z = step(fract(p.y / 6.0), 0.5) * (1.0 - step(0.10, abs(to_center_z - lane_off))) * (along_z ? 1.0 : 0.0);
	float dash_x = step(fract(p.x / 6.0), 0.5) * (1.0 - step(0.10, abs(to_center_x - lane_off))) * (along_x ? 1.0 : 0.0);
	color = mix(color, edge_line_color.rgb, max(dash_z, dash_x) * 0.9);

	// Crosswalks: wide bars just outside each intersection.
	float in_cross_z = step(sidewalk_outer + 0.5, d.x) * step(abs(d.y - sidewalk_outer + 2.2), 1.8);
	float in_cross_x = step(sidewalk_outer + 0.5, d.y) * step(abs(d.x - sidewalk_outer + 2.2), 1.8);
	float stripes_z = step(fract(p.x / 1.2), 0.55);
	float stripes_x = step(fract(p.y / 1.2), 0.55);
	float cross_paint = max(in_cross_z * stripes_z, in_cross_x * stripes_x);
	color = mix(color, crosswalk_color.rgb, cross_paint * 0.9);
	// Stop lines.
	float stop_z = step(sidewalk_outer + 0.5, d.x) * (1.0 - step(0.25, abs(d.y - sidewalk_outer + 4.6))) * step(to_center_z, half_cell - sidewalk_outer);
	float stop_x = step(sidewalk_outer + 0.5, d.y) * (1.0 - step(0.25, abs(d.x - sidewalk_outer + 4.6))) * step(to_center_x, half_cell - sidewalk_outer);
	color = mix(color, crosswalk_color.rgb, max(stop_z, stop_x) * 0.9);

	// Manhole covers mid-block in each lane.
	vec2 hole_z = vec2(to_center_z - lane_off * 0.5, abs(local.y) - 8.0);
	vec2 hole_x = vec2(to_center_x - lane_off * 0.5, abs(local.x) - 8.0);
	float manhole = max(
		(along_z ? 1.0 : 0.0) * (1.0 - step(0.7, length(hole_z))),
		(along_x ? 1.0 : 0.0) * (1.0 - step(0.7, length(hole_x)))
	);
	color = mix(color, vec3(0.20, 0.20, 0.22), manhole);

	if (abs(p.x) < plaza_half && abs(p.y) < plaza_half) {
		color = plaza_color.rgb;
		vec2 tile = fract(p / 3.0);
		float grout = 1.0 - step(0.03, min(tile.x, tile.y));
		color = mix(color, color * 0.75, grout * detail);
		float checker = mod(floor(p.x / 3.0) + floor(p.y / 3.0), 2.0);
		color *= 0.95 + 0.07 * checker;
		float ring = abs(length(p) - 18.0);
		color = mix(color, curb_color.rgb, 1.0 - step(1.2, ring));
	}
	ALBEDO = color;
	ROUGHNESS = 1.0;
	EMISSION = color * shadow_tint.rgb * 0.22;
}

void light() {
	float illuminated = max(dot(normalize(NORMAL), normalize(LIGHT)), 0.0) * ATTENUATION;
	float shadow_blend = smoothstep(0.05, 0.22, illuminated);
	vec3 toon_light = mix(shadow_tint.rgb, vec3(0.36 + smoothstep(0.16, 0.24, illuminated) * 0.60), shadow_blend);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * toon_light;
}
