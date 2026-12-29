shader_type spatial;
// A puff of medicine spreading in water: soft, wispy, never lit, so it can't glare.
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
uniform vec3 color : source_color = vec3(0.02, 0.42, 0.42);
instance uniform float strength = 1.0;
instance uniform float seed = 0.0;
instance uniform float age = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec2 q = p * 2.2 + seed;
	float w = n(q + vec2(age * 0.25, -age * 0.2)) * 0.6 + n(q * 2.3 - vec2(age * 0.2)) * 0.4;
	float r = length(p) + (w - 0.5) * 0.75;
	ALBEDO = color;
	ALPHA = strength * smoothstep(1.0, 0.1, r) * smoothstep(1.0, 0.75, length(p)) * (0.45 + 0.75 * w);
}
