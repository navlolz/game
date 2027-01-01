shader_type spatial;
// Grass blades: darker at the root, lighter and yellower at the tip, swaying in a gentle wind.
render_mode cull_disabled;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = UV.y;
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float sway = sin(TIME * 1.7 + w.x * 0.6 + w.z * 0.4) * 0.5 + sin(TIME * 3.1 + w.x * 2.0) * 0.2;
	VERTEX.x += sway * 0.035 * h * h;
	VERTEX.z += sway * 0.02 * h * h;
}
float h1(vec2 p) { return fract(sin(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1) * 43758.5453); }
void fragment() {
	float r = h1(floor(wp.xz * 3.0));
	vec3 root = vec3(0.08, 0.18, 0.05);
	vec3 tip = mix(vec3(0.35, 0.55, 0.18), vec3(0.55, 0.55, 0.25), r * 0.6);
	// far blades blend toward one even green so the lawn doesn't look grainy in the distance
	float far = smoothstep(8.0, 25.0, length(wp - CAMERA_POSITION_WORLD));
	ALBEDO = mix(mix(root, tip, UV.y), vec3(0.2, 0.36, 0.11), far * 0.7);
	ROUGHNESS = 0.8;
	BACKLIGHT = vec3(0.15, 0.25, 0.05) * UV.y;
}
