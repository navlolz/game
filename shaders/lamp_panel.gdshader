shader_type spatial;
// The light bar under the hood: rows of small LEDs behind a frosted cover. Bright spots on a softly lit panel,
// not one blank white sheet.
render_mode unshaded, shadows_disabled;
global uniform float glare;
uniform vec3 color : source_color = vec3(1.0);
uniform float on = 1.0;
uniform vec2 half_size = vec2(0.5, 0.1);
varying vec3 p;
void vertex() { p = VERTEX; }
void fragment() {
	vec2 cells = vec2(max(floor(half_size.x * 2.0 / 0.055), 1.0), max(floor(half_size.y * 2.0 / 0.06), 1.0));
	vec2 u = (p.xz / half_size * 0.5 + 0.5) * cells;
	vec2 d = (fract(u) - 0.5) * vec2(0.055, 0.06);
	float led = exp(-dot(d, d) / 0.00009);
	float halo = exp(-dot(d, d) / 0.0005);
	// far away the dots melt into an even glow instead of shimmering
	float fine = clamp(1.5 - fwidth(u.x) * 2.5, 0.0, 1.0);
	led = mix(0.10, led, fine);
	halo = mix(0.42, halo, fine);
	vec2 e = 1.0 - abs(p.xz) / half_size;
	float edge = smoothstep(0.0, 0.16, e.x * half_size.x / half_size.y) * smoothstep(0.0, 0.3, e.y);
	vec3 lit = color * (0.2 + 0.22 * edge + 0.22 * halo) + vec3(1.0, 0.97, 0.9) * led * 0.42;
	vec3 off = vec3(0.17, 0.175, 0.19) + 0.05 * halo;
	ALBEDO = mix(off, lit * glare, on);
}
