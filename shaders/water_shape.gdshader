shader_type canvas_item;
// Turns the simulated water into what the other shaders need: slope, height and curvature, smooth to look up.
render_mode blend_disabled, unshaded;
uniform sampler2D prev : filter_nearest, repeat_disable;
uniform vec2 cells = vec2(128.0, 48.0);
uniform vec2 size = vec2(1.0, 0.5);
const float H_MAX = 0.012;
float at(vec2 c) {
	vec2 b = texture(prev, (clamp(c, vec2(0.0), cells - 1.0) + 0.5) / cells).rg;
	return (floor(b.x * 255.0 + 0.5) * 256.0 + floor(b.y * 255.0 + 0.5) - 32768.0) / 32767.0 * H_MAX;
}
void fragment() {
	vec2 c = floor(UV * cells);
	vec2 dx = size / cells;
	float m = at(c);
	float l = at(c - vec2(1, 0)); float r = at(c + vec2(1, 0));
	float u = at(c - vec2(0, 1)); float d = at(c + vec2(0, 1));
	vec2 slope = vec2(r - l, d - u) / (2.0 * dx);
	float bend = (l + r - 2.0 * m) / (dx.x * dx.x) + (u + d - 2.0 * m) / (dx.y * dx.y);
	COLOR = vec4(slope / 0.6 * 0.5 + 0.5, m / H_MAX * 0.5 + 0.5, clamp(bend / 60.0 * 0.5 + 0.5, 0.004, 1.0));
}
