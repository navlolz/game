shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;
// Soft glow sleeve around a neon tube: brightest where you look straight through the middle,
// fading to nothing at the silhouette, so it reads as light bleeding off the tube.
global uniform float glare;
uniform vec4 color : source_color = vec4(0.2, 0.7, 1.0, 1.0);
uniform float strength = 0.4;
void fragment() {
	float f = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float g = pow(f, 3.0) * strength;
	ALBEDO = color.rgb * g * mix(1.0, glare, 0.4);
}
