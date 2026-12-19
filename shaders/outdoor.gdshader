shader_type spatial;
// Outdoor surfaces, projected in world space so nothing stretches.
// mode 0: asphalt - dark aggregate, tyre wear, cracks and patched repairs
// mode 1: concrete sidewalk - slabs with expansion joints, speckle and stains
// mode 2: grass - patchy greens and straw, clover, dirt spots
// mode 3: brick - running bond with mortar, brick-to-brick colour variation
// mode 4: concrete curb / plain concrete
uniform int mode = 0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float slab = 1.5;          // sidewalk slab size / brick scale

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 h2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = p * 2.03 + 17.1;
		a *= 0.5;
	}
	return v;
}
// distance to the nearest Voronoi edge (for cracks)
float vedge(vec2 p) {
	vec2 ip = floor(p);
	vec2 fp = fract(p);
	float f1 = 8.0;
	float f2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			float d = length(g + h2(ip + g) - fp);
			if (d < f1) { f2 = f1; f1 = d; } else if (d < f2) { f2 = d; }
		}
	}
	return f2 - f1;
}

void fragment() {
	vec2 uv = abs(wn.y) > 0.5 ? wp.xz : (abs(wn.x) > 0.5 ? wp.zy : wp.xy);
	vec3 col;
	float rough = 0.9;
	if (mode == 0) {
		float agg = h1(floor(uv * 260.0));                         // stones in the mix
		float big = fbm(uv * 0.35);
		col = vec3(0.13, 0.13, 0.14) * (0.8 + 0.35 * big) + vec3(0.06) * step(0.82, agg) - vec3(0.02) * step(agg, 0.15);
		// wheel tracks are smoother and darker
		float track = smoothstep(0.6, 0.0, abs(fract(wp.z / 4.5) - 0.5) * 4.5 - 0.6);
		col *= 1.0 - 0.12 * track;
		// cracks: thin dark lines only in some areas
		float cr = 1.0 - smoothstep(0.0, 0.025, vedge(uv * 0.9 + fbm(uv * 1.5) * 0.6));
		col *= 1.0 - 0.55 * cr * smoothstep(0.55, 0.7, fbm(uv * 0.2 + 5.0));
		// rectangular patch repairs
		vec2 pc = floor(uv / vec2(3.1, 1.7));
		vec2 pf = fract(uv / vec2(3.1, 1.7));
		float patch = step(0.86, h1(pc)) * step(0.1, pf.x) * step(pf.x, 0.9) * step(0.15, pf.y) * step(pf.y, 0.85);
		col = mix(col, vec3(0.08, 0.08, 0.085) * (0.9 + 0.2 * agg), patch);
		rough = 0.85 - 0.15 * track;
	} else if (mode == 1 || mode == 4) {
		float sp = h1(floor(uv * 300.0));
		col = vec3(0.62, 0.61, 0.58) * (0.85 + 0.2 * fbm(uv * 2.0)) * (0.95 + 0.08 * sp);
		col *= 1.0 - 0.18 * smoothstep(0.55, 0.8, fbm(uv * 0.6 + 3.0));   // stains / weathering
		if (mode == 1) {
			vec2 f = fract(uv / slab);
			vec2 s = floor(uv / slab);
			col *= 0.93 + 0.1 * h1(s);
			float joint = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)) * slab;
			col *= mix(0.45, 1.0, smoothstep(0.004, 0.012, joint));
		}
		rough = 0.92;
	} else if (mode == 2) {
		float n = fbm(uv * 0.5);
		float n2 = fbm(uv * 3.0 + 9.0);
		vec3 lush = vec3(0.22, 0.4, 0.12);
		vec3 dry = vec3(0.45, 0.47, 0.22);
		vec3 dark = vec3(0.12, 0.26, 0.08);
		col = mix(lush, dry, smoothstep(0.45, 0.75, n));
		col = mix(col, dark, smoothstep(0.55, 0.8, n2) * 0.7);
		float blade = h1(floor(uv * 180.0));
		col *= 0.75 + 0.5 * blade;
		col = mix(col, vec3(0.3, 0.24, 0.15), smoothstep(0.72, 0.85, fbm(uv * 1.3 + 40.0)) * 0.6);   // dirt
		rough = 0.95;
	} else {
		vec2 b = uv / vec2(0.22, 0.075) * (1.5 / slab);
		b.x += 0.5 * mod(floor(b.y), 2.0);
		vec2 bf = fract(b);
		vec2 bi = floor(b);
		float r = h1(bi);
		col = mix(vec3(0.5, 0.2, 0.13), vec3(0.62, 0.3, 0.2), r) * (0.85 + 0.25 * fbm(uv * 12.0));
		col = mix(col, vec3(0.35, 0.16, 0.12), step(0.9, h1(bi + 5.0)) * 0.6);
		float mortar = 1.0 - smoothstep(0.03, 0.07, min(min(bf.x, 1.0 - bf.x) * 2.9, min(bf.y, 1.0 - bf.y)));
		col = mix(col, vec3(0.7, 0.68, 0.64), mortar);
		rough = 0.88;
	}
	ALBEDO = col * tint.rgb;
	ROUGHNESS = rough;
	SPECULAR = 0.3;
}
