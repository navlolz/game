shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never;
// Aquarium glass that grows algae: first a few green spots and a film in the corners, along the
// gravel and at the waterline, then patches that spread and thicken across the pane.
uniform vec4 glass_col : source_color = vec4(0.75, 0.9, 0.95, 0.012);
uniform float algae = 0.0;          // 0..1
uniform mat4 inv_tank;              // world -> tank-local
uniform vec3 half_size = vec3(0.5, 0.25, 0.2);   // W/2, H/2, D/2 of the glass box
uniform float center_y = 0.6;       // tank-local y of the glass centre
uniform float water_top = 0.8;      // tank-local y of the water surface

uniform sampler2D eaten : filter_linear, repeat_disable, hint_default_black;   // where fish and snails have been: front, right, left pane

uniform float gleam = -1.0;          // a streak of light that runs over freshly scrubbed front glass

varying vec3 lp;

void vertex() {
	lp = (inv_tank * (MODEL_MATRIX * vec4(VERTEX, 1.0))).xyz;
}

float hash(vec2 p) { return fract(sin(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 4; k++) { v += a * vnoise(p); p *= 2.07; a *= 0.5; }
	return v;
}

void fragment() {
	vec3 p = lp;
	p.y -= center_y;
	// pane coordinates: front/back panes use x, side panes use z
	bool side = abs(abs(p.x) - half_size.x) < 0.006;
	vec2 uv = side ? vec2(p.z, p.y) : vec2(p.x, p.y);
	float hw = side ? half_size.z : half_size.x;
	float wy = water_top - center_y;
	float edge = min(hw - abs(uv.x), uv.y + half_size.y);            // distance to a corner / the bottom
	float bias = 0.55 * exp(-edge / 0.05) + 0.4 * exp(-abs(uv.y - wy) / 0.025);
	// below ~10% the glass stays clear; after that it starts in corners / along the gravel and waterline
	float a = clamp((algae - 0.1) / 0.9, 0.0, 1.0);
	float n = fbm(uv * 22.0 + (side ? 31.0 : 0.0));
	float thr = 1.05 - a * 1.25 - bias * min(1.0, a * 3.0);
	float film = smoothstep(thr, thr + 0.1, n);
	// little round spots (green spot algae) that show up early and grow
	vec2 g = uv / 0.012;
	vec2 gi = floor(g);
	float h = hash(gi + 7.0);
	float d = length(fract(g) - 0.25 - 0.5 * vec2(hash(gi + 1.0), hash(gi + 2.0)));
	float spots = step(h, a * (0.4 + 1.6 * bias)) * (1.0 - smoothstep(0.12 + 0.25 * a, 0.2 + 0.3 * a, d));
	float above = step(wy + 0.008, uv.y);                              // no algae above the water
	float cov = clamp(max(film, spots * 0.9), 0.0, 1.0) * (1.0 - above) * step(0.001, a);
	// before the thick patches come: a thin green dust over the whole pane, a bit blotchy
	float haze = smoothstep(0.1, 0.55, algae) * (0.65 + 0.5 * fbm(uv * 9.0 + 5.0)) * (1.0 - above);
	// cleaned by algae eaters: a bare track with ragged edges and a few specks left behind
	if ((cov > 0.0 || haze > 0.0) && (p.z > -half_size.z + 0.02)) {
		float row = side ? (p.x > 0.0 ? 1.0 : 2.0) : 0.0;
		vec2 e = vec2(uv.x / hw * 0.5 + 0.5, clamp(uv.y / half_size.y * 0.5 + 0.5, 0.01, 0.99));
		float gone = texture(eaten, vec2(e.x, (row + e.y) / 3.0)).r;
		float bare = smoothstep(0.25, 0.6, gone + (n - 0.5) * 0.35);
		cov *= 1.0 - bare * 0.97;
		haze *= 1.0 - bare;
	}
	vec3 green = mix(vec3(0.42, 0.62, 0.18), vec3(0.16, 0.34, 0.08), fbm(uv * 60.0));
	ALBEDO = mix(mix(glass_col.rgb, vec3(0.42, 0.56, 0.24), min(1.0, haze * 1.5)), green, cov);
	// clean glass is only there where it mirrors: hardly at all straight on, more at a glance
	float slant = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALPHA = mix(glass_col.a + 0.16 * slant + haze * 0.34, 0.55 + 0.35 * film, cov);
	ROUGHNESS = mix(0.2, 0.85, cov);
	SPECULAR = mix(0.35, 0.15, cov);
	if (gleam >= 0.0 && !side && p.z > 0.0 && above < 0.5) {
		float s = uv.x / hw * 0.5 + 0.5 - uv.y / hw * 0.25;
		float g = smoothstep(0.07, 0.0, abs(s - gleam)) + 0.5 * smoothstep(0.02, 0.0, abs(s - gleam + 0.11));
		ALBEDO = mix(ALBEDO, vec3(1.0), g);
		ALPHA = max(ALPHA, min(g, 1.0) * 0.55);
		EMISSION = vec3(0.5) * g;
	}
}
