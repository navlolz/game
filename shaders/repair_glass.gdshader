shader_type spatial;
render_mode cull_disabled, depth_draw_always;
// A glass part at the repair bench: clear where it's clean. Solid bits (alpha 1 in the vertex colour) stay solid.
#include "res://shaders/repair_dirt.gdshaderinc"
void fragment() {
	vec3 col = vcol;
	float ro = rough;
	vec3 nrm = NORMAL;
	vec3 shine;
	vec3 p = paint(col, ro, nrm, VERTEX, VIEW, VIEW_MATRIX * MODEL_MATRIX, INV_VIEW_MATRIX, shine);
	NORMAL = nrm;
	ALBEDO = col;
	ROUGHNESS = ro;
	EMISSION = lights(p.x) + shine;
	ALPHA = clamp(max((COLOR.a > 0.25 ? 1.0 : COLOR.a) + 0.25 * pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0), max(p.z, p.y * 0.9)) + min(EMISSION.r, 1.0) * 0.6, 0.0, 1.0);
}
