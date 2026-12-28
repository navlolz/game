shader_type spatial;
render_mode specular_disabled;
// Flat cartoon paint: one lit tone, one shadow tone. The colour is in the vertices.
void fragment() {
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * 0.13;       // never quite black, like a drawing
	ROUGHNESS = 1.0;
}
void light() {
	float l = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * mix(0.45, 1.0, smoothstep(0.02, 0.1, l)) * 0.34;
}
