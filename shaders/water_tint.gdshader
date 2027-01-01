shader_type spatial;
// What the water takes away from the light on its way through the tank: red first, then green, hardly any blue.
// (The water's own faint glow is laid on top by water_body.)
render_mode unshaded, cull_back, depth_draw_never, blend_mul, shadows_disabled;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 half_size = vec3(0.5, 0.2, 0.2);
varying vec3 lp;
varying flat vec3 eye;
#include "res://shaders/caustics.gdshaderinc"

void vertex() {
	lp = VERTEX;
	eye = (inverse(MODEL_MATRIX) * INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}

void fragment() {
	vec3 d = normalize(lp - eye);
	vec3 s = vec3(d.x < 0.0 ? -1.0 : 1.0, d.y < 0.0 ? -1.0 : 1.0, d.z < 0.0 ? -1.0 : 1.0);
	vec3 t = (half_size * s - lp) / (s * max(abs(d), vec3(1e-4)));
	float way = max(min(t.x, min(t.y, t.z)), 0.0);
	float z = texture(depth_map, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, OUTPUT_IS_SRGB ? z * 2.0 - 1.0 : z);
	vec4 v = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float there = length(v.xyz / (abs(v.w) < 1e-6 ? 1e-6 : v.w)) - length(VERTEX);
	way = clamp(there, 0.0, way);
	// the light also came down from the lamp first
	float down = clamp(half_size.y - lp.y - d.y * way, 0.0, half_size.y * 2.0);
	ALBEDO = through_water(way + down);
}
