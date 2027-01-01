shader_type spatial;
render_mode cull_disabled;
// Fish skin. Every species has its own markings (skin number, see FishLook), painted over overlapping scales,
// with a dark back, pale belly, gill cover, lateral line and a shimmer that moves with the viewing angle.
uniform vec4 c1 : source_color = vec4(1.0, 0.5, 0.1, 1.0);
uniform vec4 c2 : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 c3 : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform int skin = 0;
uniform float scales = 34.0;       // scales from nose to tail, 0 = smooth skin
uniform float shine = 0.5;         // how metallic
uniform vec3 irid : source_color = vec3(0.6, 0.8, 1.0);
uniform float sick = 0.0;
uniform float dead = 0.0;
uniform float seed = 0.0;
uniform float pouch = 0.0;         // a mother carrying her eggs in her mouth: the throat sags
uniform vec4 swim = vec4(0.0);     // the swimming wave: how wide (unit-space x), its phase, bend into a turn, waves per length (fish_swim.gd)
uniform float fry = 0.0;           // babies: pale, washed-out colours

// the mouth, in metres
uniform vec3 body_size = vec3(1.0);
uniform float mouth_r = 0.0;       // 0 = none drawn
uniform float mouth_y = 0.0;
uniform float mouth_reach = 0.0;
uniform float mouth_open = 0.1;
uniform float mouth_jut = 0.0;
uniform vec3 lip : source_color = vec3(1.0, 0.7, 0.6);

varying vec3 lp;
varying vec3 tz;                   // towards the tail, in view space

void vertex() {
	lp = VERTEX;
	if (mouth_r > 0.0 && VERTEX.z < -0.3) {
		// cheeks and lips push forward round the mouth, and the lower jaw swings down
		vec2 m = vec2(VERTEX.x * body_size.x, VERTEX.y * body_size.y - mouth_y) / mouth_r;
		float d = length(m);
		float front = smoothstep(-0.34, -0.46, VERTEX.z);
		float near = smoothstep(2.6, 0.5, d) * front;
		float lips = smoothstep(1.7, 0.9, d) * front;
		float fwd = mouth_reach * (0.25 + mouth_jut) * near + mouth_r * 0.2 * lips;
		float low = smoothstep(0.1, -0.7, m.y) * near;
		fwd -= low * mouth_open * mouth_r * 0.55;
		VERTEX.y -= low * mouth_open * mouth_r * 0.4 / body_size.y;
		fwd -= smoothstep(0.75, 0.1, d) * mouth_open * mouth_r * 0.9 * front;       // hollow throat
		VERTEX.z -= fwd / body_size.z;
	}
	if (pouch > 0.0) {
		float at = (VERTEX.z + 0.34) / 0.105;
		float sag = pouch * exp(-at * at) * smoothstep(0.06, -0.12, VERTEX.y);
		VERTEX.y -= sag * 0.13;
		VERTEX.x *= 1.0 + sag * 0.45;
	}
	if (skin >= 70) {        // a wave runs back along the wings
		float wx = abs(VERTEX.x) * 2.0;
		VERTEX.y += sin(TIME * 3.2 + seed - VERTEX.z * 7.0) * wx * wx * (skin == 72 ? 1.3 : 0.55) * (1.0 - dead);
	}
	// a wave runs back along the body, wider and wider towards the tail; the head hardly moves
	float k = clamp((VERTEX.z + 0.2) / 0.67, 0.0, 1.0);
	VERTEX.x += (swim.x * sin(swim.y - swim.w * (VERTEX.z - 0.47)) + swim.z) * k * k * (1.0 - dead);
	tz = normalize((MODELVIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
}

float h2(vec2 p) { return fract(sin(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1 + seed) * 43758.5453); }
float h2f(vec2 p) { return fract(sin(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1) * 43758.5453); }
float ns(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}
float bar(float x, float c, float w, float s) { return smoothstep(w + s, w, abs(x - c)); }
float dots(vec2 p, float r, float amount) {
	vec2 i = floor(p);
	vec2 o = vec2(h2f(i), h2f(i + 7.0)) * 0.5 - 0.25;
	return smoothstep(r + 0.08, r, length(fract(p) - 0.5 - o)) * step(1.0 - amount, h2f(i + 3.0));
}
vec3 S(float r, float g, float b) { return pow(vec3(r, g, b), vec3(2.2)); }

void fragment() {
	float z = lp.z;                       // -0.5 nose .. 0.5 tail
	float e = UV.x;                       // -1 belly .. 1 back
	float a = UV.y;                       // 0 back .. 1 belly, along the skin
	float w = ns(vec2(z * 9.0, a * 7.0)) - 0.5;          // a little natural wobble for every edge
	vec2 fl = vec2(z * 10.0, a * 5.0);
	float gill = -0.25 + 0.05 * e * e - 0.04 * (1.0 - e * e);
	float body = smoothstep(gill, gill + 0.03, z);       // 0 on the head
	vec3 col = c1.rgb;
	vec3 glow = vec3(0.0);
	float flat_belly = 1.0;                              // how much the belly pales
	float back = 1.0;                                    // how much the back darkens
	vec3 K = vec3(0.012, 0.012, 0.016);

	if (skin == 1 || skin == 2) {                        // neon / cardinal tetra
		col = mix(S(0.86, 0.87, 0.82), S(0.36, 0.38, 0.28), smoothstep(0.2, 0.6, e));
		float red = skin == 2 ? smoothstep(-0.32, -0.24, z) : smoothstep(-0.1, 0.02, z);
		col = mix(col, S(0.92, 0.08, 0.1), red * smoothstep(0.12, 0.0, e + w * 0.1) * smoothstep(-1.0, -0.72, e));
		float st = smoothstep(0.03, 0.12, e) * smoothstep(0.5, 0.4, e) * smoothstep(-0.44, -0.38, z) * smoothstep(skin == 2 ? 0.44 : 0.33, 0.24, z);
		vec3 blue = mix(S(0.05, 0.62, 0.98), S(0.1, 0.95, 0.9), smoothstep(-0.4, 0.3, z));
		col = mix(col, blue, st);
		glow = blue * st * 0.3;
	} else if (skin == 3) {                              // guppy
		col = mix(S(0.8, 0.8, 0.72), S(0.45, 0.46, 0.36), smoothstep(0.1, 0.7, e));
		float n = ns(fl * 1.3);
		col = mix(col, c3.rgb, smoothstep(0.5, 0.62, n) * smoothstep(-0.2, 0.1, z) * 0.85);
		col = mix(col, c2.rgb, smoothstep(0.52, 0.64, ns(fl * 1.4 + 9.0)) * smoothstep(-0.15, 0.2, z) * 0.9);
		col = mix(col, K, bar(z, 0.12, 0.018, 0.02) * bar(e, 0.1, 0.18, 0.12));
		col = mix(col, c2.rgb, smoothstep(0.25, 0.48, z) * 0.7);
	} else if (skin == 4) {                              // black molly
		col = S(0.1, 0.1, 0.115) * (0.8 + 0.5 * h2f(floor(vec2(z * 30.0, a * 18.0))));
		flat_belly = 0.1;
	} else if (skin == 5) {                              // sunset platy
		col = mix(S(0.98, 0.8, 0.25), S(0.96, 0.4, 0.08), smoothstep(-0.35, 0.55, e + z * 1.1));
		col = mix(col, S(0.9, 0.16, 0.05), smoothstep(0.2, 0.5, z) * 0.85);
	} else if (skin == 6) {                              // red swordtail
		col = mix(S(0.98, 0.45, 0.2), S(0.85, 0.16, 0.08), smoothstep(-0.5, 0.3, e));
		col = mix(col, S(0.55, 0.07, 0.05), bar(e, 0.1, 0.05, 0.07) * smoothstep(-0.35, -0.2, z) * 0.8);
	} else if (skin == 7) {                              // betta
		col = mix(S(0.12, 0.18, 0.75), S(0.08, 0.45, 0.85), ns(fl) * 0.7);
		col = mix(col, S(0.62, 0.05, 0.14), smoothstep(0.55, 0.75, ns(fl * 0.8 + 4.0)) * 0.8);
		col = mix(S(0.1, 0.07, 0.12), col, smoothstep(-0.36, -0.16, z + w * 0.08));
		col = mix(col, S(0.1, 0.75, 0.8), bar(z, -0.27, 0.012, 0.02) * bar(e, -0.1, 0.35, 0.2) * 0.7);
		flat_belly = 0.2;
	} else if (skin == 8) {                              // zebra danio
		col = mix(S(0.93, 0.92, 0.85), S(0.76, 0.72, 0.45), smoothstep(0.35, 0.8, e));
		float s = fract((e + 0.62) * 2.35 + w * 0.12);
		float st = smoothstep(0.0, 0.1, s) * smoothstep(0.62, 0.5, s) * smoothstep(-0.7, -0.55, e) * smoothstep(0.85, 0.7, e);
		col = mix(col, S(0.1, 0.17, 0.45), st * smoothstep(-0.3, -0.2, z) * 0.95);
	} else if (skin == 9) {                              // cherry barb
		col = mix(S(0.95, 0.32, 0.22), S(0.7, 0.1, 0.1), smoothstep(-0.3, 0.5, e));
		float br = 0.09 + 0.05 * sin(z * 55.0);
		col = mix(col, S(0.25, 0.04, 0.05), bar(e, 0.12, br, 0.08) * smoothstep(-0.45, -0.4, z) * 0.85);
		col = mix(col, S(0.98, 0.7, 0.45), bar(e, 0.36, 0.05, 0.06) * 0.6);
	} else if (skin == 10) {                             // tiger barb
		col = mix(S(0.97, 0.86, 0.62), S(0.86, 0.6, 0.2), smoothstep(-0.4, 0.6, e));
		float t = bar(z, -0.33 + 0.03 * e, 0.03, 0.012) + bar(z, -0.1 + w * 0.02, 0.05 + 0.015 * e, 0.012)
			+ bar(z, 0.17 + w * 0.02, 0.04 + 0.012 * e, 0.012) + bar(z, 0.42, 0.026, 0.01);
		col = mix(col, mix(K, S(0.05, 0.16, 0.12), 0.6), clamp(t, 0.0, 1.0) * smoothstep(-0.98, -0.75, e));
		col = mix(col, S(0.9, 0.2, 0.1), smoothstep(-0.44, -0.49, z));
	} else if (skin == 11) {                             // harlequin rasbora
		col = mix(S(0.95, 0.66, 0.5), S(0.75, 0.38, 0.22), smoothstep(-0.2, 0.6, e));
		col = mix(col, S(0.93, 0.45, 0.2), smoothstep(-0.05, 0.3, z) * 0.6);
		float tri = smoothstep(0.03, 0.0, abs(e - 0.02) - (0.47 - z) * 1.75) * smoothstep(-0.03, 0.0, z - 0.02 * e);
		col = mix(col, S(0.07, 0.07, 0.13), tri);
	} else if (skin == 12) {                             // bronze cory: two rows of armour plates
		col = mix(S(0.86, 0.66, 0.55), S(0.42, 0.38, 0.25), smoothstep(-0.45, 0.15, e));
		col = mix(col, S(0.25, 0.42, 0.3), bar(e, 0.15, 0.25, 0.25) * 0.65);
		float pl = fract(z * 26.0 + abs(e) * 0.9);
		col *= 1.0 - 0.35 * smoothstep(0.8, 0.98, pl) * body * smoothstep(-0.7, -0.5, e);
		col *= 1.0 - 0.3 * bar(e, 0.02, 0.015, 0.03) * body;
		col = mix(col, S(0.75, 0.5, 0.25), bar(z, -0.2, 0.03, 0.03) * bar(e, 0.75, 0.2, 0.1) * 0.8);
	} else if (skin == 13) {                             // bristlenose pleco
		col = mix(S(0.36, 0.28, 0.19), S(0.2, 0.15, 0.1), ns(fl * 1.2));
		col = mix(col, S(0.84, 0.76, 0.52), dots(vec2(z * 26.0, a * 12.0), 0.2, 0.75) * 0.85);
		float pl = fract(z * 24.0 + abs(e) * 0.8);
		col *= 1.0 - 0.25 * smoothstep(0.82, 0.98, pl) * body;
		// underneath: soft bare skin, pale and mottled, with the gill slits either side of the chest
		float under = smoothstep(-0.5, -0.72, e + w * 0.12) * smoothstep(0.38, 0.2, z);
		vec3 bare = mix(S(0.86, 0.79, 0.68), S(0.62, 0.52, 0.42), ns(vec2(z * 24.0, lp.x * 16.0)) * 0.75);
		bare = mix(bare, S(0.85, 0.6, 0.55), 0.35 * smoothstep(-0.2, -0.4, z));
		float slit = bar(z + abs(lp.x) * 0.25, -0.19, 0.004, 0.01) * smoothstep(0.1, 0.16, abs(lp.x)) * smoothstep(0.36, 0.3, abs(lp.x));
		bare *= 1.0 - 0.6 * slit;
		bare *= 1.0 - 0.12 * smoothstep(0.02, 0.0, abs(lp.x)) * body;
		col = mix(col, bare, under);
		flat_belly = 0.0;
	} else if (skin == 14) {                             // otocinclus
		col = mix(S(0.93, 0.9, 0.8), S(0.55, 0.47, 0.32), smoothstep(-0.15, 0.4, e));
		col = mix(col, S(0.32, 0.26, 0.17), smoothstep(0.5, 0.62, ns(fl * 2.5)) * smoothstep(0.1, 0.4, e) * 0.7);
		col = mix(col, S(0.12, 0.1, 0.08), bar(e, 0.05, 0.12, 0.08));
	} else if (skin == 15) {                             // angelfish
		col = mix(S(0.93, 0.94, 0.92), S(0.7, 0.68, 0.5), smoothstep(0.35, 0.9, e) * 0.8);
		float t = bar(z, -0.33 + 0.07 * e * e, 0.018, 0.014) + bar(z, -0.08 - 0.05 * e, 0.03, 0.016)
			+ bar(z, 0.19 + 0.03 * e, 0.045, 0.018) + bar(z, 0.45, 0.022, 0.012);
		col = mix(col, S(0.08, 0.08, 0.1), clamp(t, 0.0, 1.0) * 0.96);
		col = mix(col, S(0.85, 0.6, 0.25), bar(z, -0.38, 0.05, 0.06) * smoothstep(0.5, 0.9, e) * 0.6);
	} else if (skin == 16) {                             // dwarf gourami: slanted red and turquoise bars
		float s = fract(z * 11.0 - e * 0.9 + w * 0.5);
		col = mix(S(0.85, 0.22, 0.1), S(0.25, 0.75, 0.92), smoothstep(0.42, 0.52, s) * smoothstep(1.0, 0.9, s));
		col = mix(S(0.8, 0.45, 0.25), col, smoothstep(-0.36, -0.24, z));
		col = mix(col, S(0.2, 0.55, 0.9), smoothstep(-0.2, -0.7, e) * smoothstep(0.0, -0.25, z));
	} else if (skin == 17) {                             // pearl gourami
		col = mix(S(0.72, 0.6, 0.5), S(0.5, 0.4, 0.32), smoothstep(-0.2, 0.7, e));
		col = mix(col, S(0.9, 0.36, 0.12), smoothstep(0.05, -0.75, e) * smoothstep(0.1, -0.3, z) * 0.95);
		col = mix(col, S(0.96, 0.95, 0.9), dots(vec2(z * 34.0, a * 26.0), 0.24, 0.95) * 0.85);
		float zig = 0.12 + 0.05 * sin(z * 60.0);
		col = mix(col, S(0.13, 0.09, 0.08), bar(e, zig, 0.06, 0.05) * smoothstep(0.47, 0.4, z) * 0.85);
	} else if (skin == 18) {                             // Boesemani rainbowfish
		float k = smoothstep(-0.12, 0.16, z + w * 0.12);
		col = mix(S(0.32, 0.38, 0.62), S(0.98, 0.55, 0.12), k);
		col = mix(col, S(0.12, 0.13, 0.28), smoothstep(0.55, 0.85, sin(z * 48.0)) * bar(z, 0.02, 0.14, 0.05) * 0.6);
		col = mix(col, S(0.9, 0.8, 0.4), smoothstep(0.75, 1.0, sin(e * 17.0)) * 0.25 * k);
	} else if (skin == 19) {                             // clown loach
		col = mix(S(0.99, 0.68, 0.25), S(0.93, 0.45, 0.1), smoothstep(-0.4, 0.5, e));
		float t = bar(z, -0.33 + 0.05 * e, 0.035, 0.012) + bar(z, -0.07 + 0.03 * e, 0.045 + 0.04 * smoothstep(-0.8, 0.8, e), 0.014)
			+ bar(z, 0.32 - 0.03 * e, 0.05 + 0.035 * smoothstep(-0.8, 0.8, e), 0.014);
		col = mix(col, K * 1.5, clamp(t, 0.0, 1.0) * 0.97);
	} else if (skin == 20) {                             // kuhli loach
		col = S(0.95, 0.68, 0.45);
		float s = fract((z + 0.5) * 11.5 + 0.2);
		float t = smoothstep(0.02, 0.1, s) * smoothstep(0.72, 0.62, s) * smoothstep(-0.55, -0.25, e + w * 0.3);
		col = mix(col, S(0.2, 0.11, 0.07), t);
	} else if (skin == 21) {                             // fancy goldfish
		vec2 q = vec2(z * 7.0 + seed * 3.1, e * 2.4 + seed * 1.7);
		q += 1.1 * vec2(sin(q.y * 1.3 + seed), sin(q.x * 1.1 + seed * 2.0));
		q += 0.4 * vec2(sin(q.y * 2.9), sin(q.x * 2.6 + 1.0));
		float n = sin(q.x) * 0.6 + sin(q.y * 0.9 + 0.7) * 0.5 + w * 0.3;
		col = mix(S(0.98, 0.48, 0.08), S(0.9, 0.26, 0.04), smoothstep(-0.1, 0.8, e));
		col = mix(col, S(0.96, 0.93, 0.88), smoothstep(0.16, 0.24, n));
		col = mix(col, S(0.98, 0.72, 0.4), smoothstep(-0.4, -0.9, e) * 0.6);
	} else if (skin == 22) {                             // comet
		col = mix(S(0.99, 0.66, 0.3), S(0.93, 0.33, 0.06), smoothstep(-0.7, 0.35, e));
	} else if (skin == 23) {                             // electric blue ram
		col = mix(S(0.1, 0.45, 0.95), S(0.25, 0.75, 1.0), ns(fl * 1.4) * 0.8);
		col = mix(col, S(0.98, 0.72, 0.2), smoothstep(-0.27, -0.36, z + 0.06 * e + w * 0.06));
		col = mix(col, K, bar(z, -0.34 + 0.03 * e, 0.016, 0.014) * 0.85);
		col = mix(col, S(0.05, 0.08, 0.25), bar(z, -0.02, 0.03, 0.03) * bar(e, 0.25, 0.14, 0.14) * 0.8);
		glow = col * 0.08;
	} else if (skin == 24) {                             // kribensis
		col = mix(S(0.88, 0.78, 0.58), S(0.45, 0.33, 0.2), smoothstep(0.3, 0.55, e));
		col = mix(col, S(0.2, 0.14, 0.11), bar(e, 0.12, 0.13, 0.06) * 0.9);
		col = mix(col, S(0.86, 0.16, 0.3), smoothstep(-0.12, -0.45, e) * bar(z, 0.0, 0.16, 0.08));
		col = mix(col, S(0.85, 0.75, 0.25), smoothstep(-0.05, -0.4, e) * smoothstep(-0.2, -0.3, z) * 0.7);
	} else if (skin == 25) {                             // yellow lab
		col = mix(S(1.0, 0.92, 0.35), S(0.96, 0.78, 0.05), smoothstep(-0.4, 0.4, e));
	} else if (skin == 26) {                             // Jack Dempsey
		col = mix(S(0.26, 0.23, 0.2), S(0.13, 0.13, 0.16), smoothstep(-0.3, 0.6, e));
		col = mix(col, K, bar(z, 0.0, 0.035, 0.03) * bar(e, 0.15, 0.2, 0.15));
		vec2 sp = vec2(z * scales, a * scales * 0.62);
		sp.x += 0.5 * mod(floor(sp.y), 2.0);
		float d = length(fract(sp) - vec2(0.5));
		col = mix(col, S(0.2, 0.92, 0.8), smoothstep(0.34, 0.2, d) * step(0.35, h2f(floor(sp))) * mix(0.75, 0.95, body));
	} else if (skin == 27) {                             // tiger oscar
		col = mix(S(0.17, 0.16, 0.16), S(0.1, 0.1, 0.12), smoothstep(-0.2, 0.6, e));
		float n = abs(ns(fl * 1.1) - 0.5) + 0.35 * abs(ns(fl * 2.4 + 5.0) - 0.5);
		col = mix(col, S(0.95, 0.36, 0.07), smoothstep(0.13, 0.05, n) * smoothstep(0.75, 0.35, e) * smoothstep(-0.42, -0.25, z + 0.05 * e));
		float oc = length(vec2((z - 0.43) * 9.0, (e - 0.25) * 0.9));
		col = mix(col, S(0.98, 0.4, 0.08), smoothstep(0.62, 0.5, oc));
		col = mix(col, K, smoothstep(0.34, 0.26, oc));
	} else if (skin == 28) {                             // discus
		col = mix(S(0.95, 0.42, 0.14), S(0.85, 0.24, 0.1), ns(fl * 0.6));
		float wav = sin(e * 24.0 + sin(z * 13.0 + e * 2.0) * 1.7 + ns(fl) * 2.5);
		col = mix(col, S(0.25, 0.85, 0.92), smoothstep(0.15, 0.55, wav));
		float t = 0.0;
		for (int i = 0; i < 8; i++) t += bar(z, -0.36 + float(i) * 0.115 + 0.03 * e * e, 0.014, 0.02);
		col = mix(col, S(0.2, 0.08, 0.07), clamp(t, 0.0, 1.0) * 0.28);
		flat_belly = 0.1;
	} else if (skin == 29) {                             // silver arowana
		col = mix(S(0.9, 0.92, 0.93), S(0.5, 0.56, 0.55), smoothstep(0.4, 1.0, e));
		col = mix(col, S(0.95, 0.75, 0.78), 0.3 * h2f(floor(vec2(z * 24.0, a * 9.0))));
	} else if (skin == 30 || skin == 31) {               // clownfish / black ice
		vec3 base = skin == 30 ? mix(S(1.0, 0.55, 0.12), S(0.95, 0.36, 0.04), smoothstep(-0.4, 0.5, e)) : S(0.08, 0.075, 0.08);
		float d1 = abs(z + 0.235 - 0.03 * e * e) - 0.034;
		float d2 = abs(z - 0.03 + 0.05 * (1.0 - e * e)) - (0.04 + 0.025 * (1.0 - e * e));
		float d3 = abs(z - 0.38) - 0.022;
		float d = min(min(d1, d2), d3) + w * 0.012;
		if (skin == 31) d -= 0.018 * smoothstep(0.45, 0.6, ns(fl * 0.8 + 2.0));
		col = mix(base, K, smoothstep(0.02, 0.012, d));
		col = mix(col, S(0.95, 0.96, 0.97), smoothstep(0.004, -0.004, d));
		if (skin == 31) col = mix(col, S(0.9, 0.45, 0.15), smoothstep(-0.38, -0.46, z) * 0.7);
	} else if (skin == 32) {                             // blue tang
		col = mix(S(0.1, 0.25, 0.93), S(0.06, 0.16, 0.75), smoothstep(-0.2, 0.7, e));
		// black palette: a band along the back curling down behind the gill, with a blue window in it
		float band = bar(e, 0.42 + 0.12 * sin(z * 5.0), 0.26, 0.05) * smoothstep(-0.36, -0.3, z);
		float hook = bar(e, 0.02 + 0.1 * z, 0.14, 0.05) * bar(z, 0.12, 0.2, 0.03);
		float win = smoothstep(1.0, 0.85, length(vec2((z + 0.08) * 7.0, (e - 0.3) * 4.0)));
		col = mix(col, S(0.03, 0.03, 0.08), clamp(band + hook, 0.0, 1.0) * (1.0 - win));
		col = mix(col, S(1.0, 0.85, 0.1), smoothstep(0.02, -0.02, abs(e) * 0.12 - (z - 0.33)));
		flat_belly = 0.15;
	} else if (skin == 33) {                             // yellow tang
		col = mix(S(1.0, 0.92, 0.25), S(0.98, 0.8, 0.04), smoothstep(-0.5, 0.5, e));
		col = mix(col, S(0.98, 0.98, 0.95), bar(z, 0.42, 0.03, 0.01) * bar(e, 0.0, 0.14, 0.06));
		flat_belly = 0.2;
	} else if (skin == 34) {                             // royal gramma
		float k = smoothstep(-0.1, 0.12, z + (h2f(floor(vec2(z * 34.0, a * 20.0))) - 0.5) * 0.2);
		col = mix(S(0.5, 0.12, 0.72), S(1.0, 0.8, 0.12), k);
		col = mix(col, K, bar(e, 0.35 + (z + 0.5) * 0.6, 0.035, 0.03) * smoothstep(-0.26, -0.3, z));
	} else if (skin == 35) {                             // firefish
		col = mix(S(0.97, 0.95, 0.88), S(0.98, 0.72, 0.6), smoothstep(-0.15, 0.08, z));
		col = mix(col, S(0.9, 0.2, 0.1), smoothstep(0.05, 0.3, z + w * 0.05));
		col = mix(col, S(0.4, 0.05, 0.1), smoothstep(0.32, 0.5, z) * 0.7);
		col = mix(col, S(0.95, 0.85, 0.4), smoothstep(-0.36, -0.46, z) * 0.7);
	} else if (skin == 36) {                             // green chromis
		col = mix(S(0.65, 0.95, 0.88), S(0.22, 0.75, 0.62), smoothstep(-0.5, 0.5, e));
		col = mix(col, S(0.3, 0.7, 0.95), ns(fl) * 0.4);
	} else if (skin == 37) {                             // yellowtail damsel
		col = mix(S(0.12, 0.25, 0.92), S(0.08, 0.14, 0.6), smoothstep(-0.3, 0.7, e));
		col = mix(col, S(0.45, 0.75, 1.0), dots(vec2(z * 40.0, a * 24.0), 0.14, 0.4) * 0.8);
		col = mix(col, S(1.0, 0.82, 0.08), smoothstep(0.33, 0.37, z + w * 0.03));
	} else if (skin == 38) {                             // Banggai cardinal
		col = mix(S(0.92, 0.92, 0.88), S(0.72, 0.7, 0.6), smoothstep(0.0, 0.8, e));
		float t = bar(z, -0.33, 0.022, 0.012) + bar(z, -0.1 - 0.02 * e, 0.032, 0.012) + bar(z, 0.16 + 0.02 * e, 0.032, 0.012);
		col = mix(col, K * 1.6, clamp(t, 0.0, 1.0));
		col = mix(col, S(0.96, 0.97, 1.0), dots(vec2(z * 26.0, a * 18.0), 0.16, 0.5) * 0.9);
	} else if (skin == 39) {                             // six line wrasse
		col = mix(S(0.95, 0.5, 0.16), S(0.7, 0.25, 0.4), smoothstep(-0.1, 0.35, z));
		float s = fract((e + 0.75) * 3.7 + 0.1 * w);
		float st = smoothstep(0.08, 0.2, s) * smoothstep(0.62, 0.5, s) * smoothstep(-0.78, -0.72, e) * smoothstep(0.87, 0.8, e);
		col = mix(col, S(0.25, 0.3, 0.95), st);
		col = mix(col, S(0.2, 0.6, 0.35), smoothstep(0.34, 0.48, z) * 0.8);
	} else if (skin == 40) {                             // coral beauty
		vec3 purple = S(0.24, 0.12, 0.72);
		float mid = smoothstep(1.0, 0.55, length(vec2((z - 0.03) * 2.6, e * 1.05)));
		col = mix(purple, S(0.98, 0.5, 0.14), mid);
		col = mix(col, purple, smoothstep(0.35, 0.8, sin(z * 85.0 + w * 5.0)) * body * 0.75);
	} else if (skin == 41) {                             // flame angel
		col = mix(S(0.95, 0.2, 0.06), S(1.0, 0.5, 0.1), smoothstep(1.0, 0.2, length(vec2((z - 0.02) * 3.0, e))));
		float t = 0.0;
		for (int i = 0; i < 5; i++) t += bar(z, -0.17 + float(i) * 0.1, 0.009 + (i == 0 ? 0.012 : 0.0), 0.007) * bar(e, 0.05, 0.62, 0.15);
		col = mix(col, K, clamp(t, 0.0, 1.0));
	} else if (skin == 42) {                             // lawnmower blenny
		col = mix(S(0.72, 0.65, 0.48), S(0.4, 0.34, 0.24), smoothstep(-0.4, 0.4, e + (ns(fl * 2.0) - 0.5)));
		col = mix(col, S(0.26, 0.21, 0.15), smoothstep(0.1, 0.6, sin(z * 42.0 + e)) * 0.55);
		col = mix(col, S(0.95, 0.92, 0.82), dots(vec2(z * 36.0, a * 16.0), 0.17, 0.5) * 0.9);
	} else if (skin == 43) {                             // yellow watchman goby
		col = mix(S(1.0, 0.88, 0.3), S(0.95, 0.72, 0.12), smoothstep(-0.3, 0.5, e));
		col = mix(col, S(0.72, 0.52, 0.1), smoothstep(0.3, 0.9, sin(z * 30.0)) * 0.25);
		col = mix(col, S(0.3, 0.75, 1.0), dots(vec2(z * 44.0, a * 20.0), 0.15, 0.5) * smoothstep(0.2, -0.05, z));
	} else if (skin == 44) {                             // foxface
		col = mix(S(1.0, 0.88, 0.15), S(0.95, 0.72, 0.02), smoothstep(-0.2, 0.6, e));
		col = mix(col, S(0.96, 0.96, 0.93), smoothstep(-0.2, -0.25, z + 0.05 * e));
		col = mix(col, S(0.1, 0.07, 0.06), bar(z, -0.37 + 0.1 * e, 0.045, 0.012) * smoothstep(-0.5, -0.3, e));
		col = mix(col, S(0.1, 0.07, 0.06), smoothstep(0.02, 0.0, abs(z + 0.27) - 0.09 * smoothstep(-0.05, -0.8, e)) * smoothstep(-0.05, -0.2, e));
	} else if (skin == 45) {                             // powder blue tang
		col = mix(S(0.5, 0.78, 0.98), S(0.35, 0.62, 0.92), smoothstep(-0.2, 0.7, e));
		col = mix(col, S(0.05, 0.05, 0.1), smoothstep(-0.27, -0.29, z + 0.04 * e * e));
		col = mix(col, S(0.97, 0.98, 1.0), smoothstep(-0.38, -0.52, e + (z + 0.3) * 0.8) * smoothstep(-0.18, -0.24, z) * smoothstep(-0.5, -0.44, z));
		col = mix(col, S(1.0, 0.85, 0.15), bar(z, 0.43, 0.04, 0.02) * bar(e, 0.2, 0.7, 0.2));
		flat_belly = 0.2;
	} else if (skin == 46) {                             // lionfish
		float s = z * 17.0 + sin(e * 3.0 + z * 6.0) * 0.5 + w * 1.4;
		float f = fract(s);
		float broad = mod(floor(s), 2.0);
		col = mix(S(0.96, 0.92, 0.85), broad > 0.5 ? S(0.5, 0.1, 0.05) : S(0.72, 0.3, 0.18), smoothstep(0.08, 0.18, f) * smoothstep(broad > 0.5 ? 0.92 : 0.6, broad > 0.5 ? 0.82 : 0.5, f));
	} else if (skin == 47) {                             // mandarin dragonet
		vec2 q = vec2(z * 15.0, a * 9.0);
		q += 1.2 * vec2(ns(q * 0.5), ns(q * 0.5 + 8.0));
		float n = sin(q.x + sin(q.y * 1.4) * 1.8) * 0.6 + sin(q.y * 1.7 + sin(q.x * 0.8) * 1.5) * 0.6;
		col = mix(S(0.05, 0.4, 0.85), S(0.98, 0.45, 0.1), smoothstep(0.1, 0.25, n));
		col = mix(col, S(0.03, 0.1, 0.35), bar(n, 0.12, 0.05, 0.08) * 0.8);
		col = mix(col, S(0.1, 0.6, 0.5), smoothstep(-0.25, -0.4, z) * 0.5);
	} else if (skin == 60) {                             // coral catshark: dark saddles, white dots
		col = mix(S(0.88, 0.84, 0.76), S(0.6, 0.52, 0.43), smoothstep(-0.35, 0.2, e));
		float s = fract((z + 0.5) * 6.5);
		col = mix(col, S(0.25, 0.19, 0.15), smoothstep(0.0, 0.2, s + w * 0.12) * smoothstep(0.68, 0.46, s + w * 0.12) * smoothstep(-0.3, 0.15, e + w * 0.7) * 0.72 * (0.7 + 0.6 * ns(fl * 3.0)));
		col = mix(col, S(0.95, 0.93, 0.87), dots(vec2(z * 26.0, a * 9.0), 0.16, 0.45) * smoothstep(-0.4, 0.0, e));
	} else if (skin == 61) {                             // bamboo shark: soft brown bands
		col = mix(S(0.93, 0.87, 0.75), S(0.68, 0.55, 0.4), smoothstep(-0.45, 0.2, e));
		float s = fract((z + 0.5) * 7.0);
		col = mix(col, S(0.34, 0.24, 0.17), smoothstep(0.0, 0.22, s + w * 0.1) * smoothstep(0.75, 0.5, s + w * 0.1) * smoothstep(-0.5, 0.0, e + w * 0.4) * 0.6);
	} else if (skin == 62) {                             // epaulette shark: spots and the big "epaulette"
		col = mix(S(0.95, 0.9, 0.8), S(0.78, 0.65, 0.47), smoothstep(-0.45, 0.2, e));
		col = mix(col, S(0.25, 0.16, 0.1), dots(vec2(z * 24.0, a * 9.0), 0.22, 0.7) * smoothstep(-0.55, -0.2, e));
		float oc = length(vec2((z + 0.1) * 13.0, (e - 0.1) * 1.4));
		col = mix(col, S(0.98, 0.95, 0.88), smoothstep(0.75, 0.65, oc));
		col = mix(col, K, smoothstep(0.55, 0.48, oc));
	} else if (skin == 63) {                             // blacktip reef shark
		col = mix(S(0.93, 0.93, 0.9), S(0.47, 0.48, 0.47), smoothstep(-0.2, 0.05, e - 0.25 * smoothstep(-0.05, 0.25, z) * smoothstep(0.32, 0.2, z)));
	} else if (skin == 70 || skin == 71 || skin == 72) { // rays (seen from above: x across, z along)
		vec2 q = vec2(lp.x, lp.z);
		col = skin == 70 ? S(0.72, 0.6, 0.38) : (skin == 71 ? S(0.8, 0.68, 0.3) : S(0.45, 0.38, 0.3));
		col *= 0.82 + 0.4 * ns(q * 14.0);
		if (skin == 70) {
			float d = dots(q * 11.0 + 3.0, 0.26, 0.85);
			col = mix(col, S(0.12, 0.2, 0.5), dots(q * 11.0 + 3.0, 0.33, 0.85));
			col = mix(col, S(0.15, 0.55, 1.0), d);
		} else if (skin == 71) {
			col = mix(col, S(0.42, 0.32, 0.14), smoothstep(0.55, 0.7, ns(q * 22.0)) * 0.8);
			col = mix(col, S(0.95, 0.88, 0.55), dots(q * 16.0, 0.16, 0.4) * 0.7);
		}
		col = mix(col, S(0.95, 0.92, 0.86), step(e, 0.0));
	}

	// lighter belly, darker back
	if (skin < 70) {
		if (skin >= 60) col *= 0.92 + 0.16 * h2f(floor(vec2(z * 260.0, a * 90.0)));        // sandpaper skin
		col = mix(col, col * 0.55 + vec3(0.38, 0.37, 0.34), smoothstep(-0.55, -1.0, e) * 0.55 * flat_belly);
		col *= mix(1.06, 0.72, smoothstep(0.1, 1.0, e) * back);
	}
	// overlapping scales: each one a little dome with a darker rim, laid like roof tiles
	vec3 nn = NORMAL;
	float spark = 0.0;
	if (scales > 1.0) {
		vec2 p = vec2(z * scales, a * scales * 0.62);
		float row = floor(p.y);
		p.x += 0.5 * mod(row, 2.0);
		float amp = clamp(1.25 - fwidth(p.x) * 1.8, 0.0, 1.0) * body;
		vec2 f = fract(p) - 0.5;
		float r = length(vec2(f.x + 0.28, f.y));
		float rim = smoothstep(0.5, 0.68, r);
		float id = h2f(floor(p));
		col *= 1.0 + amp * (0.12 * (id - 0.5) - 0.24 * rim + 0.07 * (1.0 - r));
		nn = normalize(nn + tz * (f.x * 0.3 * amp));
		spark = amp * (1.0 - rim) * id;
	}
	if (skin < 60) {
		// gill cover, cheek and the fine lateral line
		float gd = z - gill;
		col *= 1.0 - 0.45 * smoothstep(0.012, 0.0, abs(gd)) * smoothstep(0.85, 0.6, abs(e)) * (skin == 47 ? 0.3 : 1.0);
		col *= 1.0 + 0.12 * smoothstep(0.05, 0.0, -gd) * step(gd, 0.0);
		float ll = e - (0.14 + 0.1 * (0.1 - z));
		col *= 1.0 - 0.18 * smoothstep(0.035, 0.0, abs(ll)) * body * step(0.35, fract(z * max(scales, 20.0)));
	}
	if (skin >= 60 && skin < 70) {                         // five gill slits
		float g = fract((z + 0.255) / 0.022);
		float on = step(-0.255, z) * step(z, -0.145) * smoothstep(0.42, 0.3, abs(e + 0.08));
		col *= 1.0 - 0.75 * on * smoothstep(0.3, 0.1, abs(g - 0.5));
	}
	float facing = clamp(dot(nn, VIEW), 0.0, 1.0);
	float fres = pow(clamp(1.0 - facing, 0.0, 1.0), 3.0);
	// guanine shimmer: colour slides from scale to scale as you move
	float shift = 0.5 + 0.5 * sin(facing * 9.0 + spark * 6.0 + z * 5.0);
	col += irid * shift * (0.05 + 0.16 * spark) * shine * (1.0 - dead);
	col = mix(col, vec3(0.75, 0.82, 0.88), fres * 0.22 * (1.0 - dead));
	col = mix(col, vec3(dot(col, vec3(0.3, 0.5, 0.2))) * 0.6 + vec3(0.42, 0.4, 0.34), fry * 0.6);
	if (sick > 0.0) {                                    // pale, with the white salt-grain spots of ich
		col = mix(col, vec3(0.7, 0.7, 0.66), 0.35 * sick);
		col = mix(col, vec3(1.0), dots(vec2(z * 30.0, a * 20.0), 0.16, 0.35) * sick);
	}
	col = mix(col, vec3(0.45, 0.45, 0.4), 0.7 * dead);
	float wet = 0.0;
	if (mouth_r > 0.0 && lp.z < -0.3) {
		vec2 m = vec2(lp.x * body_size.x, lp.y * body_size.y - mouth_y) / mouth_r;
		float front = smoothstep(-0.36, -0.42, lp.z);
		vec2 half_gape = vec2(mix(1.0, 0.78, mouth_open), mix(0.05, 0.74, mouth_open));
		m.y += 0.16 * m.x * m.x * (1.0 - mouth_open);             // corners turn down a little
		float g = length(m / half_gape);
		float away = (g - 1.0) * mix(length(m) / max(g, 0.001), half_gape.y, 0.15);          // distance outside the opening
		float aa = fwidth(away) + 0.015;
		float inside = smoothstep(aa, -aa, away) * front;
		float on_lip = smoothstep(0.42, 0.28, away) * front * (1.0 - inside);
		float crease = (smoothstep(0.1, 0.0, abs(away - 0.44))) * front;
		vec2 out_dir = normalize(m / (half_gape * half_gape) + vec2(0.0001));
		vec3 od = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(out_dir / body_size.xy, 0.0, 0.0)).xyz);
		nn = normalize(nn + od * (away - 0.2) * 3.6 * on_lip);
		col = mix(col, mix(col, lip, 0.7), on_lip);
		col *= 1.0 - 0.3 * crease;
		vec3 throat = mix(vec3(0.16, 0.035, 0.03), vec3(0.012, 0.004, 0.004), smoothstep(0.0, -0.45, away));
		col = mix(col, throat, inside);
		wet = inside;
	}
	ALBEDO = col * mix(1.0, 0.8, smoothstep(0.6, 1.0, max(col.r, max(col.g, col.b))));
	NORMAL = nn;
	EMISSION = glow * (1.0 - dead);
	ROUGHNESS = mix(skin >= 60 ? 0.62 : mix(0.42, 0.24, shine), 1.0, wet);
	METALLIC = 0.12 * shine * (1.0 - wet);
	SPECULAR = mix(skin >= 60 ? 0.3 : 0.55, 0.0, wet);
}
