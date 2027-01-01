shader_type spatial;
// A flake of fish food: a paper-thin, crinkled sheet pressed from a mash, with ragged edges, dark and light specks and
// thin spots the light shines through. Soaked, it turns darker and shiny.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform vec4 albedo : source_color = vec4(0.8, 0.4, 0.2, 1.0);
uniform float wet = 0.0;
varying vec2 q;       // millimetres on the flake
varying float seed;
varying float rim;    // 0 middle .. 1 edge
float h(vec2 p) { return fract(sin(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1) * 43758.5453); }
float n2(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	q = VERTEX.xz * 1000.0;
	seed = UV.x * 37.0;
	rim = UV.y;
}
void fragment() {
	vec2 p = q + seed;
	float blot = n2(p * 0.55);
	float grain = n2(p * 2.3);
	float fine = n2(p * 6.5);
	if (rim > 0.8 + 0.2 * n2(p * 1.1) + 0.05 * (fine - 0.5)) discard;       // torn, not cut
	float thin = smoothstep(0.5, 0.9, blot) * 0.7 + smoothstep(0.55, 1.0, rim) * 0.4;
	vec3 c = albedo.rgb * (0.8 + 0.28 * grain) * (0.93 + 0.12 * fine);
	c = mix(c, albedo.rgb * 1.25 + vec3(0.06, 0.05, 0.02), thin * 0.45);
	c = mix(c, albedo.rgb * vec3(0.35, 0.3, 0.3), smoothstep(0.76, 0.84, n2(p * 1.7 + 9.0)) * 0.75);     // bits of algae and shell
	c = mix(c, vec3(0.86, 0.72, 0.48), smoothstep(0.86, 0.92, n2(p * 2.9 + 31.0)) * 0.6);
	ALBEDO = c * mix(1.0, 0.56, wet);
	vec2 e = vec2(n2(p * 2.3 + vec2(0.25, 0.0)) - grain, n2(p * 2.3 + vec2(0.0, 0.25)) - grain);
	NORMAL = normalize(NORMAL + vec3(e * 0.4, 0.0) * mix(1.0, 0.4, wet));
	ROUGHNESS = mix(0.85, 0.28, wet);
	SPECULAR = mix(0.2, 0.45, wet);
	BACKLIGHT = albedo.rgb * (0.12 + 0.3 * thin);
}
