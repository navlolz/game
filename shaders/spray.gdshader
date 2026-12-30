shader_type spatial;
// Drops too fast to see, a bit of mist: soft and see-through, never lit, so it can't glare.
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
varying vec4 c;
void vertex() { c = COLOR; }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = dot(p, p);
	ALBEDO = c.rgb;
	ALPHA = c.a * max(0.0, exp(-d * 2.6) - 0.074);
}
