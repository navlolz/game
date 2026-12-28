shader_type spatial;
render_mode unshaded, cull_front;
// Ink line round everything, about the same width near and far.
void vertex() {
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += NORMAL * clamp(-v.z * 0.0014, 0.002, 0.009) * COLOR.a;
	if (COLOR.a < 0.01) { VERTEX = vec3(0.0); }
}
void fragment() { ALBEDO = vec3(0.025, 0.015, 0.03); }
