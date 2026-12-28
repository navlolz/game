shader_type canvas_item;
// The computer's wallpaper: teal with a slow pixel wave, in big dots.
void fragment() {
	vec2 n = vec2(320.0, 180.0);
	vec2 p = floor(UV * n) / n;
	float t = floor(TIME * 6.0) / 6.0;
	float w = sin(p.x * 14.0 + t * 0.5) * 0.02 + sin(p.x * 31.0 - t * 0.7) * 0.01;
	float d = mod(floor(UV.x * n.x) + floor(UV.y * n.y), 2.0);
	float k = p.y + w + (d - 0.5) * 0.03;
	vec3 c = vec3(0.05, 0.36, 0.42);
	c = mix(c, vec3(0.05, 0.27, 0.38), step(0.45, k));
	c = mix(c, vec3(0.07, 0.19, 0.34), step(0.68, k));
	c = mix(c, vec3(0.1, 0.12, 0.28), step(0.86, k));
	COLOR = vec4(c, 1.0);
}
