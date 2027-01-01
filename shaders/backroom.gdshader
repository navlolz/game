shader_type spatial;
// The stockroom. mode 0: painted concrete block walls with a darker, scuffed lower band.
// mode 1: sealed concrete floor - trowel clouds, control joints, stains, tyre marks, dust, worn paint stripes.
// mode 2: white suspended ceiling tiles.
uniform int mode = 0;
uniform sampler2D stone : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
float h1(vec2 p) { return fract(sin(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0, a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * noise(p); p = p * 2.03 + 17.1; a *= 0.5; }
	return v;
}
// raised-ness of the surface; the bumps come from how it changes between neighbouring pixels
float blocks(vec2 uv, out vec2 id, out float edge) {
	vec2 b = uv / vec2(0.4, 0.2);
	b.x += 0.5 * mod(floor(b.y), 2.0);
	id = floor(b);
	vec2 f = fract(b);
	edge = min(min(f.x, 1.0 - f.x) * 0.4, min(f.y, 1.0 - f.y) * 0.2);
	return smoothstep(0.002, 0.009, edge);
}
void fragment() {
	bool flat_ = abs(wn.y) > 0.5;
	vec2 uv = flat_ ? wp.xz : (abs(wn.x) > 0.5 ? wp.zy : wp.xy);
	float fw = length(fwidth(uv));
	float near = clamp(1.25 - fw * 180.0, 0.0, 1.0);      // fine detail fades before it could shimmer
	float grit = mix(0.5, texture(stone, uv * 1.7).r, clamp(1.3 - fw * 60.0, 0.0, 1.0));
	vec3 col;
	float rough = 0.85, hgt = 0.0, spec = 0.3;
	if (mode == 0) {
		vec2 id; float e;
		float up = blocks(uv, id, e);
		float up_far = mix(0.94, up, clamp(1.4 - fw * 70.0, 0.0, 1.0));
		col = vec3(0.70, 0.67, 0.60) * (0.95 + 0.07 * h1(id));
		float band = 1.0 - smoothstep(1.095, 1.105, wp.y);
		col = mix(col, vec3(0.20, 0.35, 0.36) * (0.93 + 0.1 * h1(id + 3.0)), band);
		col = mix(col, vec3(0.80, 0.77, 0.68), smoothstep(1.095, 1.1, wp.y) * (1.0 - smoothstep(1.13, 1.135, wp.y)));
		col *= mix(0.62, 1.0, up_far) * (0.86 + 0.28 * grit);
		// pits in the block, scuffs at trolley height, dirt along the floor
		float pit = smoothstep(0.80, 0.9, noise(uv * 170.0)) * near;
		col *= 1.0 - 0.35 * pit;
		float scuff = smoothstep(0.62, 0.8, noise(vec2(uv.x * 2.2, uv.y * 42.0))) * smoothstep(0.55, 0.7, noise(uv * 1.6 + 7.0));
		scuff *= smoothstep(0.05, 0.2, wp.y) * (1.0 - smoothstep(0.75, 1.05, wp.y));
		col = mix(col, vec3(0.09, 0.09, 0.09), scuff * 0.45);
		float chip = smoothstep(0.74, 0.76, noise(uv * 21.0)) * smoothstep(0.76, 0.84, noise(uv * 1.3 + 31.0)) * band;
		col = mix(col, vec3(0.55, 0.53, 0.49), chip * 0.85);
		col *= 1.0 - 0.38 * (1.0 - smoothstep(0.0, 0.28, wp.y - 0.12 * fbm(uv * 5.0)));
		col *= 0.93 + 0.12 * fbm(uv * 0.9);
		hgt = up * 0.004 + grit * 0.0016 - pit * 0.0012 - chip * 0.0006;
		rough = mix(0.8, 0.55, band) + 0.2 * scuff;
	} else if (mode == 1) {
		float cloud = fbm(uv * 0.7 + fbm(uv * 1.7) * 0.8);
		col = mix(vec3(0.40, 0.375, 0.32), vec3(0.50, 0.47, 0.405), smoothstep(0.25, 0.7, cloud)) * (0.84 + 0.32 * grit);
		vec2 g = abs(fract(vec2(uv.x / 4.0 + 0.5, (uv.y + 6.2) / 2.45)) - 0.5) * vec2(4.0, 2.45);
		float joint = 1.0 - smoothstep(0.004, 0.008 + fw, min(0.5 * 4.0 - g.x, 0.5 * 2.45 - g.y));
		float stain = smoothstep(0.62, 0.72, fbm(uv * 0.55 + 21.0));
		float ring = smoothstep(0.03, 0.0, abs(fbm(uv * 0.55 + 21.0) - 0.62));
		col *= 1.0 - 0.13 * stain - 0.10 * ring;
		// hairline cracks
		float cr = smoothstep(0.012, 0.0, abs(fbm(uv * 0.8 + 60.0) - 0.5)) * smoothstep(0.5, 0.62, noise(uv * 0.5 + 4.0));
		col *= 1.0 - 0.4 * cr * near;
		// hand-truck tyres: the same path between the loading door, the rack and the shop door
		float arc = sin(uv.x * 0.8) * 0.45 - 8.2;
		float tyre = smoothstep(0.03, 0.012, abs(abs(uv.y - arc) - 0.19)) * smoothstep(0.35, 0.65, noise(uv * vec2(2.5, 14.0)));
		col = mix(col, vec3(0.10, 0.10, 0.10), tyre * 0.3);
		float speck = smoothstep(0.78, 0.86, noise(uv * 120.0)) * near;
		col *= 1.0 - 0.22 * speck;
		// loading bay: yellow stripes, rubbed through where people walk
		float worn = smoothstep(0.36, 0.56, fbm(uv * 3.2) + 0.25 * (grit - 0.5) + 0.06);
		vec2 q = uv - vec2(4.5, -9.6);
		float s = abs(fract((q.x + q.y * 0.65) / 0.7) - 0.5) * 0.7;
		float inside = smoothstep(2.0, 1.99, abs(q.x)) * smoothstep(1.0, 0.99, abs(q.y));
		float line = 1.0 - smoothstep(0.16, 0.163 + fw, s);
		float edge2 = inside * max(smoothstep(1.93, 1.94, abs(q.x)), smoothstep(0.93, 0.94, abs(q.y)));
		float paint = max(line * inside, edge2) * worn;
		col = mix(col, vec3(0.80, 0.55, 0.07) * (0.86 + 0.24 * grit), paint * 0.92);
		col = mix(col, vec3(0.06), joint * 0.75);
		hgt = grit * 0.0008 + paint * 0.0006 - joint * 0.003;
		rough = clamp(0.42 + 0.3 * cloud + 0.18 * stain - 0.12 * paint + 0.2 * (grit - 0.5), 0.2, 1.0);
		spec = 0.45;
	} else {
		vec2 u = uv / vec2(1.2, 0.6);
		vec2 f = fract(u);
		float e = min(min(f.x, 1.0 - f.x) * 1.2, min(f.y, 1.0 - f.y) * 0.6);
		float bar = 1.0 - smoothstep(0.011, 0.013 + fw, e);
		col = vec3(0.70, 0.68, 0.62) * (0.95 + 0.07 * h1(floor(u)));
		float hole = smoothstep(0.72, 0.8, noise(uv * vec2(110.0, 60.0))) * near;
		col *= 1.0 - 0.5 * hole;
		float leak = smoothstep(0.02, 0.0, abs(length(f - 0.5) - 0.25 - 0.1 * noise(u * 5.0))) * step(0.93, h1(floor(u) + 9.0));
		col = mix(col, vec3(0.45, 0.32, 0.16), leak * 0.4);
		col = mix(col, vec3(0.80, 0.79, 0.76), bar);
		hgt = (1.0 - bar) * -0.004 - hole * 0.002;
		rough = 0.95;
		spec = 0.1;
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
	// bumps from the height above
	vec3 px = dFdx(VERTEX), py = dFdy(VERTEX);
	vec3 r1 = cross(py, NORMAL), r2 = cross(NORMAL, px);
	float det = dot(px, r1);
	float k = clamp(1.3 - fw * 90.0, 0.0, 1.0);
	vec3 gr = sign(det) * (dFdx(hgt) * r1 + dFdy(hgt) * r2) * k;
	NORMAL = normalize(max(abs(det), 1e-9) * NORMAL - gr);
}
