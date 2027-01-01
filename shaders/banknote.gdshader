shader_type spatial;
render_mode cull_disabled;
// Engraved banknote: cotton paper with fibres, a guilloche border, a portrait oval with a
// line-engraved fish, a seal, a security strip and serial numbers. UV.x runs along the length.
uniform vec4 tint : source_color = vec4(0.6, 0.72, 0.58, 1.0);
uniform float seed = 0.0;

float hash(vec2 p) { return fract(sin(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1 + seed) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 uv = UV;
	vec2 p = (uv - 0.5) * vec2(2.08, 1.0);          // aspect-correct, centred
	vec3 paper = mix(vec3(0.86, 0.88, 0.82), tint.rgb, 0.6);
	paper *= 0.95 + 0.05 * vnoise(uv * vec2(160.0, 80.0));
	// tinted background wash, stronger in the middle
	vec3 col = mix(paper, tint.rgb * 0.95, 0.35 * smoothstep(0.9, 0.1, length(p * vec2(0.6, 1.0))));
	vec3 ink = mix(vec3(0.08, 0.16, 0.12), tint.rgb * 0.25, 0.5);
	float inkA = 0.0;
	// fine guilloche rosette pattern across the field
	float g = sin(length(p - vec2(0.55, 0.0)) * 140.0 + sin(atan(p.y, p.x - 0.55) * 12.0) * 2.0);
	inkA = max(inkA, smoothstep(0.92, 1.0, g) * 0.25);
	// border: two frame lines with a woven band between them
	vec2 e = min(uv, 1.0 - uv) * vec2(2.08, 1.0);
	float d = min(e.x, e.y);
	float band = step(0.035, d) * step(d, 0.095);
	float weave = smoothstep(0.6, 1.0, sin(uv.x * 420.0 + sin(uv.y * 60.0) * 3.0) * sin(uv.y * 210.0 + sin(uv.x * 90.0) * 3.0));
	inkA = max(inkA, band * (0.35 + 0.55 * weave));
	inkA = max(inkA, smoothstep(0.004, 0.0, abs(d - 0.03)) * 0.9);
	inkA = max(inkA, smoothstep(0.003, 0.0, abs(d - 0.1)) * 0.8);
	// portrait oval left of centre with a line-engraved fish
	vec2 o = (p - vec2(-0.32, 0.0)) / vec2(0.34, 0.36);
	float od = length(o);
	if (od < 1.0) {
		col = mix(col, paper * 1.04, 0.7);
		float lines = smoothstep(0.35, 0.0, abs(fract(uv.y * 95.0) - 0.5) - 0.18);
		// fish body (ellipse) + tail + fin, shaded with denser lines toward the belly
		vec2 f = o * vec2(1.0, 1.6);
		float body = length(f - vec2(0.05, 0.0)) - 0.55;
		float tail = max(abs(f.y) - (-f.x - 0.45) * 0.9, -f.x - 0.95);
		tail = max(tail, f.x + 0.45);
		float fish = min(body, tail);
		float shade = 0.5 + 0.5 * f.y;
		inkA = max(inkA, step(fish, 0.0) * lines * (0.45 + 0.5 * shade));
		inkA = max(inkA, smoothstep(0.03, 0.0, abs(fish)) * 0.9);
		if (length(f - vec2(0.38, -0.12)) < 0.07) inkA = 1.0;   // eye
		inkA = max(inkA, smoothstep(0.03, 0.0, abs(od - 0.97)) * 0.9);
		inkA = max(inkA, smoothstep(0.02, 0.0, abs(od - 0.9)) * 0.6);
	}
	// round seal on the right
	vec2 sp = p - vec2(0.5, -0.18);
	float sd = length(sp);
	if (sd < 0.16) {
		float teeth = sin(atan(sp.y, sp.x) * 36.0);
		vec3 seal = mix(tint.rgb * 0.5, vec3(0.1, 0.35, 0.2), 0.5);
		float a = smoothstep(0.16, 0.15, sd + teeth * 0.006) * (0.55 + 0.35 * step(0.11, sd));
		col = mix(col, seal, a * 0.8);
	}
	// vertical security thread
	if (abs(uv.x - 0.14) < 0.004) col = mix(col, vec3(0.3, 0.32, 0.3), 0.5 * step(0.5, fract(uv.y * 14.0)));
	col = mix(col, ink, clamp(inkA, 0.0, 1.0));
	// serial numbers
	vec2 sn = vec2(uv.x - 0.7, uv.y - 0.78);
	if (sn.x > 0.0 && sn.x < 0.2 && abs(sn.y) < 0.025) {
		float digit = step(0.35, fract(sn.x * 60.0)) * step(0.3, hash(vec2(floor(sn.x * 60.0), seed)));
		col = mix(col, vec3(0.1, 0.35, 0.2), digit * 0.85);
	}
	// wear: soft creases and handling grime
	float crease = smoothstep(0.006, 0.0, abs(uv.x - 0.5 - 0.02 * sin(seed))) * 0.08;
	col *= 1.0 - crease - 0.07 * vnoise(uv * 6.0 + seed);
	ALBEDO = col;
	ROUGHNESS = 0.85;
}
