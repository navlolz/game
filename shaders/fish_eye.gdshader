shader_type spatial;
render_mode cull_disabled;
// A fish's eye: UV holds the position on the eye (-1..1). Black pupil, thin bright ring, streaky iris, wet shine.
uniform vec3 iris : source_color = vec3(0.7, 0.6, 0.3);
uniform vec3 ring : source_color = vec3(0.95, 0.85, 0.5);
uniform float slit = 0.0;           // 1 = narrow pupil (sharks, rays)
void fragment() {
	vec2 p = UV;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float pr = length(p * vec2(mix(1.0, 2.6, slit), 1.0));
	vec3 col = iris * (0.75 + 0.35 * sin(ang * 23.0) * sin(ang * 9.0 + 1.0)) * mix(1.15, 0.6, smoothstep(-0.6, 0.8, p.y));
	col = mix(col, ring, smoothstep(0.66, 0.58, pr));
	col = mix(col, vec3(0.004), smoothstep(0.56, 0.52, pr));
	col = mix(col, vec3(0.02), smoothstep(0.86, 0.98, r));
	ALBEDO = col;
	ROUGHNESS = 0.06;
	SPECULAR = 0.7;
	METALLIC = 0.15 * smoothstep(0.55, 0.6, pr);
	EMISSION = vec3(0.55) * smoothstep(0.16, 0.08, length(p - vec2(-0.22, 0.3)));       // the glint
}
