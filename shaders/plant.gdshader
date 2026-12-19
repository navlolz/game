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
	// UV.x across the leaf (0.5 = midrib), UV.y along it (0 = stalk, 1 = tip)
	float x = abs(UV.x - 0.5) * 2.0;
	vec3 c = color.rgb * COLOR.rgb;
	c *= mix(0.55, 1.08, smoothstep(0.0, 0.7, UV.y));                 // darker towards the stalk
	c = mix(c, c * 1.3 + vec3(0.03, 0.05, 0.0), (1.0 - smoothstep(0.0, 0.07, x)) * 0.7);   // pale midrib
	float v = abs(fract(UV.y * 9.0 - x * 2.2) - 0.5);                 // side veins angled to the tip
	c *= 1.0 - 0.13 * (1.0 - smoothstep(0.0, 0.07, v)) * step(0.12, x) * step(x, 0.9);
	c *= 1.0 - 0.18 * smoothstep(0.75, 1.0, x);                      // darker edges
	ALBEDO = c;
	ROUGHNESS = 0.5;
	SPECULAR = 0.4;
	BACKLIGHT = c * 0.35;                                              // light glows through the leaves
}
