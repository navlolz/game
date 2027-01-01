shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Warm light from the aquarium heater spreading over a pane of glass or through the water. Drawn on a
// quad (a real light would be one too many: the renderer only allows a few on each object).
global uniform float glare;
uniform vec4 color : source_color = vec4(1.0, 0.36, 0.1, 1.0);
uniform float strength = 0.5;
uniform float tube = 0.4;      // how much of the quad's height the glowing tube takes up
varying vec2 q;
void vertex() { q = UV * 2.0 - 1.0; }
void fragment() {
	float y = max(abs(q.y) - tube, 0.0) / (1.0 - tube);      // distance to the tube, not to a point
	float d = clamp(1.0 - length(vec2(q.x, y)), 0.0, 1.0);
	ALBEDO = color.rgb * d * d * d * strength * mix(1.0, glare, 0.4);
}
