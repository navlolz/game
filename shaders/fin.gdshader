shader_type spatial;
render_mode cull_disabled, depth_draw_always;
// Flowing fancy tail (guppy / betta / fancy goldfish): fine fin rays fanning out, colour that
// deepens toward the edge with spots, see-through tips, and a ripple running through it.
// UV.x = across the tail (-1..1 mapped to 0..1), UV.y = from the body (0) to the edge (1).
uniform vec4 c1 : source_color = vec4(0.2, 0.4, 1.0, 1.0);
uniform vec4 c2 : source_color = vec4(0.9, 0.9, 1.0, 1.0);
uniform float ripple = 0.06;
uniform float spots = 1.0;
uniform float seed = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed) * 43758.5453); }

void vertex() {
	float v = UV.y;
	float u = UV.x * 2.0 - 1.0;
	VERTEX.x += sin(TIME * 6.5 + seed - v * 5.0 + u * 1.5) * ripple * v * v;
}

void fragment() {
	float u = UV.x * 2.0 - 1.0;
	float v = UV.y;
	vec3 col = mix(c1.rgb * 0.75, c1.rgb * 1.15, smoothstep(0.0, 0.6, v));
	// fin rays fanning out from the base
	float ray = abs(fract((u * 0.5 + 0.5) * 22.0) - 0.5);
	col *= 1.0 - 0.18 * (1.0 - smoothstep(0.0, 0.12, ray)) * smoothstep(0.05, 0.3, v);
	// spots / mottling toward the outer half
	vec2 sp = vec2(u * 9.0, v * 7.0);
	float d = length(fract(sp) - 0.5);
	float on = step(0.55, hash(floor(sp))) * (1.0 - smoothstep(0.18, 0.3, d)) * smoothstep(0.3, 0.6, v) * spots;
	col = mix(col, c2.rgb, on * 0.8);
	// a thin bright margin
	col = mix(col, c2.rgb, smoothstep(0.93, 1.0, v) * 0.5);
	ALBEDO = col;
	ALPHA = mix(0.92, 0.35, smoothstep(0.65, 1.0, v));
	ROUGHNESS = 0.4;
	BACKLIGHT = col * 0.5;
}
