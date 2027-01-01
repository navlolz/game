shader_type spatial;
// Woven rug lying on the floor. UV = metres from its middle, UV2 = half its size.
uniform int mode = 1;       // 1 retro bands, 2 waves, 3 checker shag, 4 coral reef round motif
uniform vec4 a : source_color = vec4(0.93, 0.62, 0.16, 1.0);
uniform vec4 b : source_color = vec4(0.88, 0.36, 0.13, 1.0);
uniform vec4 c : source_color = vec4(0.36, 0.12, 0.1, 1.0);
uniform vec4 d : source_color = vec4(0.93, 0.86, 0.7, 1.0);
float hash(vec2 p) { return fract(sin(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1) * 43758.5453); }
float cover(float s, float aa) { return clamp(0.5 - s / aa, 0.0, 1.0); }
void fragment() {
	vec2 p = UV;
	vec2 hs = UV2;
	float aa = fwidth(p.x) + fwidth(p.y) + 0.002;
	vec2 q = abs(p) - (hs - 0.3);
	float e = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.3;      // distance inside a rounded outline
	if (e > 0.0) discard;
	vec3 col = c.rgb;
	if (mode == 1) {
		float k = -e / 0.13;
		float i = floor(k);
		vec3 pal[4] = {c.rgb, b.rgb, a.rgb, d.rgb};
		vec3 now = pal[int(min(i, 7.0)) % 4];
		vec3 bef = pal[int(max(min(i, 7.0) - 1.0, 0.0)) % 4];
		col = mix(bef, now, i > 7.0 ? 1.0 : clamp((k - i) * 0.13 / aa, 0.0, 1.0));
	} else if (mode == 2) {
		float w = p.y + sin(p.x * 5.0) * 0.07;
		float s = fract(w / 0.36);
		col = mix(a.rgb, b.rgb, cover(abs(s - 0.5) - 0.25, aa / 0.36));
		col = mix(col, d.rgb, cover(abs(abs(s - 0.5) - 0.25) - 0.035, aa / 0.36));
		col = mix(col, c.rgb, cover(-0.1 - e, aa));
	} else if (mode == 3) {
		vec2 g = p / 0.3;
		vec2 s = sin(g * PI);
		col = mix(a.rgb, d.rgb, clamp(s.x * s.y / (aa * 6.0) + 0.5, 0.0, 1.0));
		col = mix(col, c.rgb, cover(-0.1 - e, aa));
	} else {
		float r = length(p / vec2(hs.x / hs.y, 1.0));
		float ang = atan(p.y, p.x * hs.y / hs.x);
		float petals = 0.55 + 0.1 * cos(ang * 12.0);
		col = mix(c.rgb, a.rgb, cover(r / hs.y - petals - 0.12, aa));
		col = mix(col, d.rgb, cover(r / hs.y - petals, aa));
		col = mix(col, b.rgb, cover(r / hs.y - 0.42 - 0.05 * cos(ang * 12.0), aa));
		col = mix(col, d.rgb, cover(r / hs.y - 0.18, aa));
		col = mix(col, a.rgb, cover(abs(e + 0.1) - 0.02, aa));
	}
	float far = clamp(aa * 60.0, 0.0, 1.0);
	float yarn = hash(floor(p * 260.0)) * 0.24 + 0.12 * sin(p.y * 900.0);
	col *= mix(0.84 + yarn, 0.95, far);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
}
