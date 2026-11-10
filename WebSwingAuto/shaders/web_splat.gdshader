shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Flat web splat on the ground under webbed thugs (as in Ultimate Spider-Man).
uniform vec4 web_color : source_color = vec4(0.97, 0.98, 1.0, 0.9);
uniform float spokes = 9.0;
uniform float rings = 4.0;

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float spoke = 1.0 - smoothstep(0.0, 0.06, abs(fract(a / 6.2831853 * spokes) - 0.5) * 2.0 * r * 3.0);
	float wobble = r + 0.04 * sin(a * spokes);
	float ring = 1.0 - smoothstep(0.0, 0.05, abs(fract(wobble * rings) - 0.5) * 2.0 / rings);
	float mask = max(spoke, ring) * (1.0 - smoothstep(0.85, 1.0, r));
	ALBEDO = web_color.rgb;
	ALPHA = web_color.a * mask;
}
