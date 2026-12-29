shader_type spatial;
// The painted back of an aquarium: deep blue, a little lighter where the lamp reaches it.
render_mode unshaded, shadows_disabled;
uniform vec3 color : source_color = vec3(0.05, 0.2, 0.3);
uniform float lamp = 1.0;
varying vec2 u;
void vertex() { u = UV; }
void fragment() {
	float up = 1.0 - u.y;
	float grain = (fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0;      // no steps in the gradient
	ALBEDO = max(color * mix(0.12, 0.3 + 0.75 * up * up, lamp) + grain, vec3(0.0));
}
