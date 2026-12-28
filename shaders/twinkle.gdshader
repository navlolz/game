shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
// A four-pointed glint that always faces you.
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float star = max(0.0, 1.0 - (p.x + p.y)) * 0.6 + max(0.0, 1.0 - p.x * 9.0) * max(0.0, 1.0 - p.y) + max(0.0, 1.0 - p.y * 9.0) * max(0.0, 1.0 - p.x);
	ALBEDO = vec3(0.75, 0.97, 1.0);
	ALPHA = clamp(star, 0.0, 1.0);
}
