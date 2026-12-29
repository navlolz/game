shader_type spatial;
// Clear plastic: next to nothing where you look straight through, whiter towards the edges. No lamp can burn it out.
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
void fragment() {
	float side = 1.0 - abs(dot(normalize(NORMAL), VIEW));
	float shine = smoothstep(0.9, 1.0, dot(normalize(NORMAL), normalize(vec3(0.6, 0.1, 0.78))));
	ALBEDO = vec3(0.86, 0.92, 0.94);
	ALPHA = clamp(0.05 + 0.55 * pow(side, 2.2) + 0.28 * shine, 0.0, 0.8);
}
