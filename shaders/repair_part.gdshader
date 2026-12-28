shader_type spatial;
render_mode ambient_light_disabled;      // the shop's ambient light mirrors the blue sky; the bench has its own
// A solid part at the repair bench, with its gunk (see repair_dirt.gdshaderinc).
#include "res://shaders/repair_dirt.gdshaderinc"
void fragment() {
	vec3 col = vcol;
	float ro = rough;
	vec3 nrm = NORMAL;
	vec3 shine;
	vec2 p = paint(col, ro, nrm, VERTEX, VIEW, VIEW_MATRIX * MODEL_MATRIX, INV_VIEW_MATRIX, shine);
	NORMAL = nrm;
	ALBEDO = col;
	ROUGHNESS = ro;
	METALLIC = metal * (1.0 - max(p.x, p.y));
	EMISSION = lights(p.x) + shine + col * mix(vec3(0.24, 0.21, 0.18), vec3(0.47, 0.44, 0.40), (INV_VIEW_MATRIX * vec4(nrm, 0.0)).y * 0.5 + 0.5);
}
