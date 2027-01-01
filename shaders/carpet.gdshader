shader_type spatial;
// 90s carpet: confetti of fish, bubbles, starfish, shells and squiggles on a dark ground, with a wooden walkway round it.
#include "res://shaders/shoplight.gdshaderinc"
uniform vec4 ground : source_color = vec4(0.115, 0.105, 0.22, 1.0);
varying vec3 wp;
float hash(vec2 p) { return fract(sin(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec3 pick(float h) {
	if (h < 0.22) { return vec3(0.95, 0.42, 0.10); }
	if (h < 0.42) { return vec3(0.06, 0.62, 0.60); }
	if (h < 0.60) { return vec3(0.95, 0.70, 0.16); }
	if (h < 0.78) { return vec3(0.86, 0.20, 0.42); }
	return vec3(0.46, 0.28, 0.78);
}
float shape(vec2 q, float k) {
	if (k < 0.34) {                              // little fish
		float b = length(vec2(q.x, q.y * (1.9 + 0.6 * q.x))) - 0.8;
		float t = max(abs(q.y) - (-q.x - 0.55) * 1.05, -q.x - 1.25);
		return max(min(b, max(t, q.x + 0.5)), 0.13 - length(q - vec2(0.42, 0.12)));
	}
	if (k < 0.55) { return min(abs(length(q) - 0.55) - 0.13, length(q - vec2(0.85, 0.7)) - 0.2); }   // bubbles
	if (k < 0.72) { return length(q) - (0.5 + 0.32 * cos(atan(q.y, q.x) * 5.0)); }                    // starfish
	if (k < 0.86) { return max(abs(q.y - 0.32 * sin(q.x * 5.0)) - 0.13, abs(q.x) - 1.0); }           // squiggle
	float r = length(q + vec2(0.0, 0.6));                                                            // shell
	float a = atan(q.x, q.y + 0.6);
	return max(max(r - 1.25 - 0.08 * cos(a * 14.0), abs(a) - 0.72), 0.06 - abs(sin(a * 7.0)) * r * 0.25);
}
void fragment() {
	vec2 p = wp.xz;
	float aa = max(fwidth(p.x), fwidth(p.y));
	vec3 col = ground.rgb * (0.8 + 0.45 * noise(p * 1.3));
	// each figure stays inside its own square, so one look-up per pixel is enough
	const float cell = 0.44;
	vec2 id = floor(p / cell);
	vec2 c = (id + 0.5 + (vec2(hash(id), hash(id + 7.3)) - 0.5) * 0.5) * cell;
	float an = hash(id + 3.1) * 6.283;
	float s = 0.052 + 0.028 * hash(id + 9.0);
	vec2 q = mat2(vec2(cos(an), sin(an)), vec2(-sin(an), cos(an))) * (p - c) / s;
	float in_fig = clamp(0.5 - shape(q, hash(id + 5.7)) * s * 0.7 / (aa * 1.3 + 0.001), 0.0, 1.0);
	in_fig = mix(in_fig, 0.07, smoothstep(0.03, 0.09, aa));      // far off it melts into an even speckle
	col = mix(col, pick(hash(id + 1.9)) * 0.8, in_fig);
	col *= mix(0.72 + 0.5 * hash(floor(p * 170.0)), 0.97, smoothstep(0.002, 0.012, aa));      // pile
	float rough = 0.96;
	// a rounded carpet inside a border of boards
	vec2 mid = vec2((shop_l + shop_r) * 0.5, 0.35);
	vec2 e = abs(p - mid) - vec2((shop_r - shop_l) * 0.5 - 1.05, 4.75) + 0.9;
	float d = length(max(e, 0.0)) + min(max(e.x, e.y), 0.0) - 0.9;
	if (d > -0.05) {
		vec2 u = vec2(p.x / 1.5, p.y / 0.13);
		float row = floor(u.y);
		u.x += hash(vec2(row, 3.0));
		float hh = hash(vec2(floor(u.x), row));
		vec3 w = mix(vec3(0.46, 0.25, 0.10), vec3(0.60, 0.35, 0.16), hh);
		w *= 0.86 + 0.28 * noise(vec2(p.x * 3.0 + hh * 9.0, p.y * 90.0));
		w *= mix(1.0, 0.5, clamp(step(0.95, fract(u.y)) + step(0.994, fract(u.x)), 0.0, 1.0) * smoothstep(0.02, 0.004, aa));
		float k = clamp(0.5 + d / aa, 0.0, 1.0);
		col = mix(col, w, k);
		rough = mix(rough, 0.42, k);
		float lip = clamp(0.5 - (abs(d) - 0.018) / aa, 0.0, 1.0);
		col = mix(col, vec3(0.75, 0.55, 0.25), lip);
	}
	col *= 1.25;
	ALBEDO = col;
	EMISSION = col * (shop_light(wp, vec3(0.0, 1.0, 0.0)) + cove_light(wp) * 0.7);
	ROUGHNESS = rough;
	SPECULAR = rough < 0.7 ? 0.4 : 0.12;
}
