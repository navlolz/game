shader_type spatial;
render_mode cull_disabled, depth_draw_always;
// Flowing fancy tail (guppy / betta / fancy goldfish). Clear and pale where it joins the body,
// deepening into the main colour, with mottling, dark spots, fine fin rays, an iridescent sheen
// and see-through tips. A wave runs through it like cloth, stronger toward the edge.
// UV.x = across the tail (0..1), UV.y = from the body (0) to the edge (1).
uniform vec4 c0 : source_color = vec4(0.85, 0.85, 0.85, 1.0);   // near the body
uniform vec4 c1 : source_color = vec4(0.2, 0.4, 1.0, 1.0);      // main colour
uniform vec4 c2 : source_color = vec4(0.9, 0.9, 1.0, 1.0);      // accent / spots
uniform float ripple = 0.06;
uniform float spots = 1.0;
uniform float seed = 0.0;
uniform float trail = 0.0;  // how far the water holds the edge back (metres)
uniform float fold = 0.0;   // 0 = spread, 1 = folded shut like a closed fan (squeezing through a gap)

float hash(vec2 p) { return fract(sin(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1 + seed) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	float v = UV.y;
	float u = UV.x * 2.0 - 1.0;
	// folding: the rays draw together towards the middle and the fin trails a little shorter and flatter
	VERTEX.y *= 1.0 - 0.78 * fold;
	VERTEX.z *= 1.0 - 0.18 * fold;
	VERTEX.x *= 1.0 - 0.6 * fold;
	// main undulation travelling back, plus a smaller flutter across the width
	float rp = ripple * (1.0 - 0.6 * fold);
	VERTEX.x += sin(TIME * 2.6 + seed - v * 4.5 + u * 1.2) * rp * 0.7 * v * v;
	VERTEX.x += trail * v * v * (1.0 - 0.6 * fold);
	VERTEX.x += sin(TIME * 4.1 + seed * 2.0 + u * 5.0 - v * 2.0) * rp * 0.2 * v * v * v;
	VERTEX.y += sin(TIME * 2.0 + seed + v * 3.0) * rp * 0.15 * v * v * u;
}

void fragment() {
	float u = UV.x * 2.0 - 1.0;
	float v = UV.y;
	vec3 col = mix(c0.rgb, c1.rgb, smoothstep(0.05, 0.45, v));
	col = mix(col, c1.rgb * 0.7 + c2.rgb * 0.15, smoothstep(0.7, 1.0, v) * 0.6);     // deeper toward the edge
	// soft mottled pattern
	float n = noise(vec2(u * 5.0, v * 4.0) + seed) * 0.6 + noise(vec2(u * 11.0, v * 9.0) - seed) * 0.4;
	col = mix(col, c2.rgb, smoothstep(0.55, 0.8, n) * smoothstep(0.25, 0.55, v) * 0.55 * spots);
	// fine fin rays fanning out from the base
	float ray = abs(fract(UV.x * 30.0) - 0.5);
	col *= 1.0 - 0.34 * (1.0 - smoothstep(0.0, 0.14, ray)) * smoothstep(0.08, 0.35, v);
	// small dark spots
	vec2 sp = vec2(u * 10.0, v * 8.0);
	float d = length(fract(sp) - 0.5);
	float dark = step(0.7, hash(floor(sp) + 3.0)) * (1.0 - smoothstep(0.12, 0.2, d)) * smoothstep(0.3, 0.6, v) * spots;
	col = mix(col, vec3(0.04, 0.04, 0.06), dark * 0.75);
	// iridescent sheen depending on the viewing angle
	float fres = pow(clamp(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.0);
	col += vec3(0.25, 0.45, 0.6) * fres * 0.18;
	ALBEDO = col * 0.7;
	ALPHA = clamp(mix(0.35, 0.88, smoothstep(0.02, 0.35, v)) * mix(1.0, 0.45, smoothstep(0.82, 1.0, v)), 0.0, 1.0);
	ROUGHNESS = 0.3;
	SPECULAR = 0.6;
	BACKLIGHT = col * 0.22;
}
