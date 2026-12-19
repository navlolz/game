shader_type spatial;
// Metal pegboard back panel: powder-coated sheet with a regular grid of punched holes.
uniform vec4 color : source_color = vec4(0.88, 0.9, 0.92, 1.0);
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	vec2 g = fract(lp.xy / 0.025) - 0.5;
	float hole = smoothstep(0.2, 0.15, length(g));
	vec3 c = color.rgb * (0.96 + 0.04 * sin(lp.y * 40.0));
	ALBEDO = mix(c, vec3(0.08, 0.08, 0.09), hole);
	ROUGHNESS = mix(0.45, 1.0, hole);
	METALLIC = 0.3;
}
