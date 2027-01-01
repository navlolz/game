shader_type spatial;
// dark drop ceiling: speckled tiles in a thin metal grid
#include "res://shaders/shoplight.gdshaderinc"
varying vec3 wp;
float hash(vec2 p) { return fract(sin(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1) * 43758.5453); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 u = wp.xz / 0.8;
	vec2 f = fract(u);
	float aa = max(fwidth(u.x), fwidth(u.y));
	vec3 c = vec3(0.115, 0.108, 0.125) * (0.85 + 0.3 * hash(floor(u)));
	c *= mix(0.8 + 0.4 * step(0.8, hash(floor(wp.xz * 90.0))), 0.92, smoothstep(0.004, 0.03, aa));
	float g = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	c = mix(c, vec3(0.22, 0.21, 0.23), clamp(0.5 - (g - 0.016) / aa, 0.0, 1.0) * (1.0 - 0.6 * smoothstep(0.05, 0.3, aa)));
	ALBEDO = c;
	// a little light comes back up from the floor
	EMISSION = c * (vec3(1.0, 0.8, 0.6) * 0.22 * lamps + cove_light(wp) * 2.2);
	ROUGHNESS = 0.95;
	SPECULAR = 0.05;
}
