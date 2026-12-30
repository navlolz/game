shader_type spatial;
// One stretch of a strand of dye: soft across, and fading into the next one at both ends. Never lit, so it can't glare.
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
uniform vec3 color : source_color = vec3(0.004, 0.07, 0.36);
varying float a;
void vertex() { a = COLOR.a; }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float across = exp(-p.y * p.y * 5.5) * (1.0 - smoothstep(0.8, 1.0, abs(p.y)));
	ALBEDO = color;
	ALPHA = a * across * (1.0 - smoothstep(0.55, 1.0, abs(p.x)));
}
