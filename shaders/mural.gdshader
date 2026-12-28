shader_type spatial;
// Painted wall graphics. UV = metres along the walls (left wall, back wall, right wall in one go) and height.
uniform vec4 wall : source_color = vec4(0.86, 0.9, 0.92, 1.0);
uniform vec4 trim : source_color = vec4(0.1, 0.42, 0.62, 1.0);
#include "res://shaders/shoplight.gdshaderinc"
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
uniform int mode = 1;          // 1 retro stripes, 2 waves, 3 reef, 4 wood panelling, 5 panelling with a wave border, 6 neon arcade

float hash(float n) { return fract(sin(n * 91.345) * 47453.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	float n = i.x + i.y * 57.0;
	return mix(mix(hash(n), hash(n + 1.0), f.x), mix(hash(n + 57.0), hash(n + 58.0), f.x), f.y);
}
float cover(float d, float aa) { return clamp(0.5 - d / aa, 0.0, 1.0); }

// walnut boards up to a moulded chair rail, like a shop from 1985; returns how much is wood
float panelling(float x, float y, float top, float aa, inout vec3 col) {
	float b = x / 0.2;
	float id = floor(b);
	float fb = fract(b);
	float g = noise(vec2(x * 60.0, y * 1.6 + id * 7.0)) * 0.6 + noise(vec2(x * 160.0, y * 4.0 + id)) * 0.4;
	vec3 wood = mix(vec3(0.3, 0.16, 0.075), vec3(0.47, 0.28, 0.14), g) * (0.85 + 0.3 * hash(id));
	wood *= mix(0.35, 1.0, smoothstep(0.0, 0.05, min(fb, 1.0 - fb)));
	float in_rail = cover(abs(y - top) - 0.04, aa);
	wood = mix(wood, vec3(0.34, 0.19, 0.09) * (0.8 + 0.6 * clamp((y - top + 0.04) / 0.08, 0.0, 1.0)), in_rail);
	float m = cover(y - top - 0.04, aa);
	col = mix(col, wood, m);
	return m;
}

// a slim painted border right above the chair rail: rolling waves with small fish swimming over them.
// It stays under 1.3 m, so posters and signs hang on plain wall.
void tide_line(float x, float y, float aa, vec3 paint, vec3 teal, inout vec3 col) {
	const float cell = 0.92;
	float id = floor(x / cell);
	float r = hash(id + 3.0);
	float size = 0.062;
	vec2 q = vec2(x - (id + 0.5 + (r - 0.5) * 0.4) * cell, y - 1.2 - (hash(id + 8.0) - 0.5) * 0.05) / size;
	float body = (length(vec2(q.x, q.y * (1.8 + 0.5 * q.x))) - 0.86) * size * 0.6;
	float tail = max(abs(q.y) - (-q.x - 0.62) * 0.95, max(-q.x - 1.3, q.x + 0.6)) * size * 0.7;
	vec3 fish = r < 0.3 ? vec3(0.86, 0.4, 0.14) : mix(paint, teal, 0.62);
	if (r > 0.12) { col = mix(col, fish, cover(min(body, tail), aa)); }
	for (int i = 0; i < 3; i++) {
		float f = float(i);
		float top = 1.085 - f * 0.055 + sin(x * 7.0 + f * 2.2) * 0.02 + sin(x * 3.1 + f) * 0.008;
		col = mix(col, mix(mix(paint, teal, 0.3), teal, f / 2.0), cover(y - top, aa));
	}
}

void fragment() {
	float x = UV.x;
	float y = UV.y;
	float aa = max(fwidth(x), fwidth(y)) * 1.3 + 0.0015;
	vec3 col = wall.rgb;
	float rough = 0.85;
	if (mode == 1) {
		// four bands that run along the wall and swoop up and down now and then
		float per = 11.0;
		float k = x / per + 0.27;
		float t = fract(k);
		float a = smoothstep(0.0, 0.17, t) - smoothstep(0.5, 0.67, t);
		float e = 0.01;
		float t2 = fract(k + e / per);
		float b = smoothstep(0.0, 0.17, t2) - smoothstep(0.5, 0.67, t2);
		float yc = 1.34 + a * 0.78;
		float slope = clamp((b - a) * 0.78 / e, -3.0, 3.0);
		float d = (y - yc) / sqrt(1.0 + slope * slope);
		vec3 c1 = vec3(0.93, 0.62, 0.16);
		vec3 c2 = vec3(0.88, 0.36, 0.13);
		vec3 c3 = vec3(0.7, 0.17, 0.16);
		float w = 0.135;
		col = mix(col, c1, cover(abs(d - w * 1.5) - w * 0.44, aa));
		col = mix(col, c2, cover(abs(d - w * 0.5) - w * 0.44, aa));
		col = mix(col, c3, cover(abs(d + w * 0.5) - w * 0.44, aa));
		col = mix(col, trim.rgb, cover(abs(d + w * 1.5) - w * 0.44, aa));
		rough = mix(rough, 0.45, panelling(x, y, 0.88, aa, col));
	} else if (mode == 2) {
		for (int i = 0; i < 4; i++) {
			float f = float(i);
			float top = 1.62 - f * 0.36 + sin(x * (0.9 + f * 0.23) + f * 2.1) * 0.17 + sin(x * (2.1 - f * 0.2) + f) * 0.05;
			vec3 c = mix(mix(wall.rgb, trim.rgb, 0.45), trim.rgb * 0.55, f / 3.0);
			col = mix(col, vec3(0.95, 0.98, 1.0), cover(y - top - 0.028, aa));
			col = mix(col, c, cover(y - top, aa));
		}
	} else if (mode == 3) {
		vec3 deep = trim.rgb * 0.32;
		vec3 lit = mix(trim.rgb, vec3(0.55, 0.9, 0.95), 0.45);
		col = mix(deep, lit, smoothstep(0.0, 3.1, y));
		float ray = noise(vec2((x - y * 0.45) * 1.3, 3.0)) * noise(vec2((x - y * 0.4) * 3.1, 9.0));
		col += lit * ray * 0.35 * smoothstep(0.6, 3.2, y);
		for (int l = 0; l < 2; l++) {              // far kelp, then near kelp and coral
			float f = float(l);
			vec3 c = mix(trim.rgb * 0.5, trim.rgb * 0.18, f);
			float cell = 1.15 - f * 0.25;
			for (int o = -1; o <= 1; o++) {
				float id = floor(x / cell) + float(o);
				float r = hash(id + f * 31.0);
				float cx = (id + 0.2 + 0.6 * hash(id * 1.7 + f)) * cell;
				float hgt = 0.7 + r * 1.75;
				if (r > 0.42) {
					float sway = sin(y * 2.4 + id) * 0.09 * y;
					float blade = 0.05 * (1.0 - y / hgt) + 0.05 * abs(sin(y * 15.0 + id)) * step(y, hgt * 0.96);
					col = mix(col, c, cover(abs(x - cx - sway) - blade, aa) * step(y, hgt));
				} else {
					vec2 q = vec2(x - cx, y);         // branching fan coral
					float ang = atan(q.x, q.y);
					float len = length(q);
					float br = abs(sin(ang * (6.0 + floor(len * 5.0) * 3.0) + id));
					float in_fan = step(len, 0.55 + r * 0.7) * step(abs(ang), 1.15);
					col = mix(col, c, smoothstep(0.45, 0.6, br) * in_fan);
				}
			}
		}
		float floor_y = 0.16 + noise(vec2(x * 0.8, 1.0)) * 0.22;
		col = mix(col, trim.rgb * 0.13, cover(y - floor_y, aa));
	} else if (mode == 5) {
		tide_line(x, y, aa, wall.rgb, trim.rgb, col);
		rough = mix(rough, 0.45, panelling(x, y, 0.88, aa, col));
	} else if (mode == 6) {
		// wood behind the till up to the neon, then midnight blue, then deep teal on the far wall
		bool boards = x < 12.0;
		if (!boards && x < 20.0 + shop_r) { col = vec3(0.03, 0.05, 0.25); }
		else if (!boards && x < 33.0 + shop_r) { col = vec3(0.015, 0.2, 0.215); }
		col *= 0.9 + 0.35 * noise(vec2(x, y) * 30.0) * noise(vec2(x, y) * 3.0);      // rolled paint
		rough = mix(rough, 0.5, panelling(x, y, boards ? 3.04 : 1.02, aa, col));
		if (boards && y < 3.04) { col *= 0.8; }
		col = mix(col, vec3(0.03, 0.03, 0.04), cover(y - 0.13, aa));              // black skirting
	} else {
		rough = mix(rough, 0.45, panelling(x, y, 1.12, aa, col));
	}
	ALBEDO = col;
	if (mode == 6) { EMISSION = col * (shop_light(wp, wn) * 1.5 + cove_light(wp) * 2.1) + cove_light(wp) * 0.02; }
	ROUGHNESS = rough;
	SPECULAR = 0.3;
}
