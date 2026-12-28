shader_type canvas_item;
// The glass of the monitor: faint lines, darker corners and one soft reflection. Drawn over the picture.
uniform vec2 size = vec2(1290.0, 742.0);
void fragment() {
	vec2 p = UV * size;
	float line = 0.075 * step(2.0, mod(p.y, 4.0));
	vec2 q = abs(p - size * 0.5) - size * 0.5 + 18.0;
	float r = length(max(q, 0.0)) - 18.0;                    // rounded corners
	vec2 e = UV * (1.0 - UV);
	float dark = max(line, 0.3 * (1.0 - smoothstep(0.0, 0.028, e.x * e.y)));
	float shine = 0.035 * smoothstep(0.0, 0.5, 1.0 - UV.y * 1.6 - UV.x * 0.5);
	COLOR = mix(vec4(0.0, 0.0, 0.02, dark), vec4(1.0, 1.0, 1.0, shine), step(0.001, shine) * step(dark, shine));
	if (r > 0.0) COLOR = vec4(0.05, 0.045, 0.05, 1.0);
}
