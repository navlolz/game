shader_type spatial;
// Soft shafts of light coming down through the water from the tank light. Additive, unlit, fading
// towards the bottom and at the sides, slowly swaying as the surface ripples.
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 color : source_color = vec4(1.0);
uniform float strength = 0.0;
uniform float seed = 0.0;

float n1(float x) {
	float i = floor(x);
	float f = fract(x);
	float a = fract(sin(i * 12.9898 + seed) * 43758.5453);
	float b = fract(sin((i + 1.0) * 12.9898 + seed) * 43758.5453);
	return mix(a, b, f * f * (3.0 - 2.0 * f));
}

void fragment() {
	float t = TIME * 0.12;
	// slanted bands: x shifts a little with depth so the rays lean, and drift with time
	float x = UV.x * 7.0 + (1.0 - UV.y) * 0.6 + sin(TIME * 0.3 + seed) * 0.25;
	float bands = n1(x + t * 3.0) * n1(x * 2.3 - t * 2.0 + 5.0);
	bands = smoothstep(0.12, 0.75, bands);
	float fall = pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.6);                   // QuadMesh UV.y is 0 at the top (surface)
	float side = smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.88, UV.x);
	ALBEDO = color.rgb * bands * fall * side * strength;
}
