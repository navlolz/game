shader_type spatial;
// Wood. mode 0: driftwood branch (UV.x around, UV.y along in metres) - weathered streaks,
// cracks running along the grain, paler bleached patches. mode 1: furniture planks (stands),
// world-projected grain running along x with plank seams and a satin finish.
uniform vec4 color : source_color = vec4(0.45, 0.32, 0.2, 1.0);
uniform int mode = 0;
uniform float contrast = 1.0;
uniform float seed = 0.0;

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(vec2 p) { return fract(sin(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1 + seed) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 4; k++) { v += a * vnoise(p); p *= 2.03; a *= 0.5; }
	return v;
}

void fragment() {
	vec3 col;
	float rough = 0.85;
	if (mode == 0) {
		vec2 g = vec2(UV.x * 18.0, UV.y * 9.0);            // stretched along the branch
		float streak = fbm(g + vec2(fbm(g * 0.5) * 2.0, 0.0));
		col = mix(color.rgb * 0.55, color.rgb * 1.25, streak);
		// deep cracks following the grain
		float cr = abs(fract(UV.x * 11.0 + fbm(vec2(UV.x * 3.0, UV.y * 2.5)) * 1.6) - 0.5);
		col *= 1.0 - 0.55 * (1.0 - smoothstep(0.0, 0.035, cr)) * step(0.45, vnoise(vec2(UV.x * 11.0, UV.y * 1.5)));
		// sun-bleached, worn patches
		float bleach = smoothstep(0.55, 0.8, fbm(vec2(UV.x * 4.0, UV.y * 1.2) + 7.0));
		col = mix(col, col * 1.35 + vec3(0.06, 0.05, 0.03), bleach * 0.6);
	} else {
		vec2 uv = abs(wn.y) > 0.5 ? wp.xz : (abs(wn.x) > 0.5 ? wp.zy : wp.xy);
		float along = abs(wn.x) > 0.5 ? uv.x : (abs(wn.y) > 0.5 ? wp.x : wp.x);
		float across = abs(wn.y) > 0.5 ? wp.z : wp.y;
		float plank = floor(across / 0.11);
		vec2 g = vec2(along * 2.5 + plank * 3.7, across * 90.0 + fbm(vec2(along * 1.5, across * 9.0)) * 6.0);
		float grain = fbm(vec2(g.x, g.y * 0.08));
		float lines = 0.5 + 0.5 * sin(g.y * 1.2 + fbm(vec2(along * 4.0, plank)) * 8.0);
		col = color.rgb * (0.82 + 0.3 * grain * contrast) * (0.9 + 0.12 * lines * contrast);
		col *= 0.92 + 0.16 * hash(vec2(plank, 3.0)) * contrast;        // each plank a slightly different tone
		float seam = abs(fract(across / 0.11) - 0.5);
		col *= 1.0 - 0.45 * (1.0 - smoothstep(0.47, 0.5, 0.5 - seam + 0.47)) * 0.0;
		col *= mix(0.55, 1.0, smoothstep(0.0, 0.03, 0.5 - seam));     // dark gap between planks
		rough = 0.38;
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mode == 0 ? 0.25 : 0.55;
}
