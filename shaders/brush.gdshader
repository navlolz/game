shader_type spatial;
// Bristles of the cleaning brush: they splay when pressed and trail behind the stroke. Tips are at z = 0.
uniform vec2 drag = vec2(0.0);
uniform float press = 0.0;
uniform float gunk = 0.0;          // 0 = clean, 1 = clogged
uniform vec3 gunk_a = vec3(0.1);
uniform vec3 gunk_b = vec3(0.2);
varying vec3 vcol;
varying vec3 lp;
float h31(vec3 p) { return fract(sin(round(dot(p, vec3(127.1, 311.7, 74.7)) * 10.0) * 0.1) * 43758.5453); }
float vn(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() {
	vcol = mix(COLOR.rgb / 12.92, pow((max(COLOR.rgb, vec3(0.0)) + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), COLOR.rgb));
	lp = VERTEX;
	float t = clamp(1.0 - VERTEX.z / 0.0115, 0.0, 1.0);
	float k = t * t;
	// clogged bristles stick together in wet tufts and swell with what they carry
	VERTEX += NORMAL * gunk * t * 0.00022;
	VERTEX.xy += gunk * k * 0.0009 * sin(VERTEX.yx * 900.0 + vec2(0.0, 1.7));
	VERTEX.xy += drag * k * 0.0034 + VERTEX.xy * press * k * 0.16;
	VERTEX.z += press * k * (0.0022 + 0.002 * length(drag));
	vcol *= 0.75 + 0.25 * t;       // dark down between the bristles
}
void fragment() {
	ALBEDO = vcol;
	float m = vn(lp * 420.0);
	float up = 1.0 - clamp(lp.z / 0.0115, 0.0, 1.0);          // it starts at the tips and creeps up
	float g = smoothstep(0.0, 0.3, gunk * (1.15 + 0.5 * up) - (1.0 - up) * 0.5 - m * 0.45) * step(0.001, gunk);
	ALBEDO = mix(ALBEDO, mix(gunk_a, gunk_b, m) * (0.6 + 0.6 * vn(lp * 900.0)), g * 0.95);
	ROUGHNESS = mix(0.5, 0.22, g);
	SPECULAR = 0.4;
}
