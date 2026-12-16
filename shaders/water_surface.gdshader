shader_type spatial;
// Water surface: ripples spreading from the filter outflow plus waves travelling with the current.
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform vec2 src = vec2(0.8, 0.1);      // outflow position in UV space
uniform vec2 size = vec2(1.0, 0.5);     // surface size in metres (for round ripples)
uniform vec2 flow = vec2(0.0, 1.0);     // current direction (UV space)
uniform float strength = 1.0;           // 0 = still water

void fragment() {
	vec2 p = UV * size;
	vec2 s = src * size;
	float d = distance(p, s);
	float rings = sin(d * 90.0 - TIME * 9.0) * exp(-d * 5.0);
	float waves = sin(dot(p, normalize(flow)) * 55.0 - TIME * 5.0 + sin(p.x * 13.0 + p.y * 7.0) * 1.5);
	float calm = sin(p.x * 23.0 + TIME * 0.9) * sin(p.y * 29.0 - TIME * 0.7);
	float a = max(rings, 0.0) * 0.45 * strength
		+ max(waves, 0.0) * 0.10 * strength * exp(-d * 1.2)
		+ max(calm, 0.0) * 0.05;
	// foamy churn right where the water lands
	a += smoothstep(0.06, 0.0, d) * 0.35 * strength;
	ALBEDO = vec3(0.92, 0.97, 1.0);
	ALPHA = clamp(a, 0.0, 0.6);
}
