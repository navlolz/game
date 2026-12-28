shader_type spatial;
render_mode unshaded, shadows_disabled;
// An old phosphor tube: dark glass, a faint glow from the middle, scan lines and one slow rolling band.
uniform vec3 glow : source_color = vec3(0.025, 0.17, 0.085);
uniform float power = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = 1.0 - smoothstep(0.55, 1.45, length(p));
	float near = 1.0 - smoothstep(0.0, 1.6, max(fwidth(UV.y) * 60.0, 0.0));      // lines fade before they can shimmer
	float line = 1.0 - 0.22 * near * (0.5 + 0.5 * sin(UV.y * 60.0 * 6.2832));
	float roll = 0.12 * exp(-pow(abs(fract(UV.y - TIME * 0.09) - 0.5) * 9.0, 2.0));
	vec3 c = glow * (0.42 + 0.58 * edge + roll) * line * power;
	// a soft window reflection on the glass
	c += vec3(0.05, 0.06, 0.065) * smoothstep(0.5, 1.0, 1.0 - UV.y + UV.x * 0.35) * 0.6;
	ALBEDO = c;
}
