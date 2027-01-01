shader_type spatial;
// Side of a delivery truck's cargo box: white painted panels with riveted seams, a blue wave
// livery with bubbles, and road grime building up towards the bottom. UV2-free: uses local position.
uniform vec3 size = vec3(2.2, 2.05, 4.4);
uniform bool livery = true;
varying vec3 lp;
varying vec3 ln;

float h21(vec2 p) { return fract(sin(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void vertex() { lp = VERTEX; ln = NORMAL; }

void fragment() {
	vec2 p = abs(ln.x) > 0.5 ? vec2(lp.z, lp.y) : (abs(ln.z) > 0.5 ? vec2(lp.x, lp.y) : vec2(lp.z, lp.x));
	float px = max(length(fwidth(p)), 0.0005);
	float v = lp.y / size.y + 0.5;
	vec3 col = vec3(0.86, 0.87, 0.87);
	float rough = 0.32;
	bool side = abs(ln.x) > 0.5;
	if (livery && side) {
		float z = lp.z;
		float w1 = -0.42 + sin(z * 1.5 + 0.4) * 0.17 + z * 0.07;
		float w2 = w1 - 0.13 + sin(z * 2.1 + 1.0) * 0.05;
		float w3 = w2 - 0.2 + sin(z * 1.2 + 2.2) * 0.08;
		col = mix(col, vec3(0.32, 0.68, 0.82), smoothstep(px, -px, lp.y - w1));
		col = mix(col, vec3(0.05, 0.36, 0.6), smoothstep(px, -px, lp.y - w2));
		col = mix(col, vec3(0.02, 0.17, 0.36), smoothstep(px, -px, lp.y - w3));
	}
	// riveted seams between the panels
	float seam_d = abs(fract(p.x / 0.733 + 0.5) - 0.5) * 0.733;
	float fade = clamp(0.012 / px, 0.0, 1.0);
	if (abs(ln.y) < 0.5) {
		col *= 1.0 - 0.38 * smoothstep(0.004 + px, 0.0, seam_d) * fade;
		vec2 rv = vec2(seam_d - 0.028, (fract(p.y / 0.12) - 0.5) * 0.12);
		float rd = length(rv);
		col *= 1.0 - 0.3 * smoothstep(0.0075 + px, 0.004, rd) * smoothstep(0.008, 0.003, px);
	}
	// grime: thrown up from the road, streaked by rain
	float streak = noise(vec2(p.x * 14.0, p.y * 1.3)) * 0.6 + noise(p * 5.0) * 0.4;
	float grime = smoothstep(0.42, 0.0, v) * (0.25 + 0.55 * streak) + 0.09 * streak;
	col = mix(col, vec3(0.3, 0.27, 0.23), clamp(grime, 0.0, 0.7));
	ALBEDO = col;
	ROUGHNESS = mix(rough, 0.85, clamp(grime * 1.3, 0.0, 1.0));
	SPECULAR = 0.5;
}
