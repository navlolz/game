shader_type spatial;
render_mode cull_disabled;

uniform vec4 color : source_color = vec4(0.2, 0.6, 0.2, 1.0);
uniform float sway = 1.0;
uniform float wiggle = 0.0;
uniform float height = 0.3;

void vertex() {
	float h = clamp(VERTEX.y / max(height, 0.01), 0.0, 1.0);
	vec3 wp = NODE_POSITION_WORLD;
	float t = TIME * 1.2 + wp.x * 5.0 + wp.z * 3.0 + VERTEX.x * 9.0;
	float s = sin(t) * 0.025 * sway + sin(TIME * 22.0 + VERTEX.y * 30.0) * wiggle * 0.012;
	VERTEX.x += s * h * h;
	VERTEX.z += cos(t * 0.8) * 0.015 * sway * h * h;
}

void fragment() {
	ALBEDO = color.rgb * (0.65 + 0.35 * UV.y);
	ROUGHNESS = 0.7;
}
