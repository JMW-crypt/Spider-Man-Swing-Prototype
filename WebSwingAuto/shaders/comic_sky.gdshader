shader_type sky;

// Sunny comic-book sky: deep blue zenith, bright hazy horizon, a soft sun glow
// and flat-shaded cartoon clouds (light tops, cool undersides, faint ink rim).
// No TIME, so the sky's radiance never needs re-rendering every frame.

uniform vec3 zenith_color : source_color = vec3(0.14, 0.42, 0.92);
uniform vec3 horizon_color : source_color = vec3(0.70, 0.86, 1.0);
uniform vec3 ground_color : source_color = vec3(0.62, 0.68, 0.74);
uniform float horizon_softness = 0.32;
uniform vec3 sun_glow_color : source_color = vec3(1.0, 0.94, 0.72);
uniform float sun_glow_strength = 0.55;
uniform vec3 cloud_light : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 cloud_shade : source_color = vec3(0.72, 0.80, 0.95);
uniform vec3 cloud_ink : source_color = vec3(0.30, 0.40, 0.62);
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.46;
uniform float cloud_scale = 1.6;
uniform vec2 cloud_offset = vec2(3.7, 1.3);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float total = 0.0;
	float amplitude = 0.55;
	for (int octave = 0; octave < 4; octave++) {
		total += value_noise(p) * amplitude;
		p = p * 2.03 + vec2(1.7, 9.2);
		amplitude *= 0.5;
	}
	return total;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = dir.y;
	vec3 color;
	if (up >= 0.0) {
		float t = pow(clamp(up, 0.0, 1.0), horizon_softness);
		color = mix(horizon_color, zenith_color, t);
	} else {
		color = mix(horizon_color, ground_color, clamp(-up * 6.0, 0.0, 1.0));
	}

	// Sun glow (the comic look keeps the disc itself soft).
	float sun_dot = max(dot(dir, LIGHT0_DIRECTION), 0.0);
	color += sun_glow_color * (pow(sun_dot, 64.0) * 0.9 + pow(sun_dot, 6.0) * 0.18) * sun_glow_strength;

	// Clouds on a flat plane overhead, faded out toward the horizon.
	if (up > 0.02) {
		vec2 plane = dir.xz / (up + 0.18) * cloud_scale + cloud_offset;
		float density = fbm(plane);
		float edge = 1.0 - cloud_coverage;
		float body = smoothstep(edge, edge + 0.035, density);
		float rim = body - smoothstep(edge + 0.035, edge + 0.07, density);
		// Light tops, cooler undersides (sample a little toward the sun).
		float lit = smoothstep(edge, edge + 0.22, fbm(plane + LIGHT0_DIRECTION.xz * 0.12));
		vec3 cloud = mix(cloud_shade, cloud_light, lit);
		cloud = mix(cloud, cloud_ink, rim * 0.55);
		float fade = smoothstep(0.02, 0.22, up);
		color = mix(color, cloud, body * fade);
	}
	COLOR = color;
}
