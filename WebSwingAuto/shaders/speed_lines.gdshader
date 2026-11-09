shader_type canvas_item;

// Comic speed lines radiating from the screen centre. intensity 0 = invisible.

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 line_color : source_color = vec4(1.0, 1.0, 1.0, 0.6);
uniform float ray_count = 72.0;
uniform vec2 aspect = vec2(1.7778, 1.0);

float hash11(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}

void fragment() {
	vec2 uv = (UV - vec2(0.5)) * aspect;
	float radius = length(uv);
	float angle = atan(uv.y, uv.x) / 6.2831853 + 0.5;
	float ray = floor(angle * ray_count);
	float frame = floor(TIME * 12.0);
	float pick = hash11(ray + frame * 17.0);
	float thin = 1.0 - step(0.22, abs(fract(angle * ray_count) - 0.5) * 2.0);
	float line = step(0.62, pick) * thin;
	float start = mix(0.62, 0.34, hash11(ray * 3.1 + frame));
	float edge = smoothstep(start, start + 0.18, radius);
	COLOR = vec4(line_color.rgb, line_color.a * line * edge * intensity);
}
