shader_type canvas_item;
// The computer's wallpaper: a little aquarium by lamplight in big pixels, behind the swimming fish (desk_tank.gd).
uniform float night = 0.0;
const vec2 N = vec2(258.0, 148.0);
float h1(float n) { return fract(sin(n * 91.7) * 4375.5); }
float dots(vec2 p) {          // ordered dither
	return mod(p.x + 2.0 * mod(p.y, 2.0) * 1.0 + p.y, 4.0) / 4.0;
}
void fragment() {
	vec2 p = floor(UV * N);
	float t = floor(TIME * 8.0) / 8.0;
	float d = (dots(p) - 0.4) * 0.16;
	// water: warm at the top right where the lamp hangs, deep teal below
	float lamp = 1.0 - length((p - vec2(196.0, -14.0)) / vec2(190.0, 150.0));
	float k = floor((clamp(lamp, 0.0, 1.0) + d) * 6.0) / 6.0;
	vec3 c = mix(vec3(0.05, 0.13, 0.2), vec3(0.09, 0.32, 0.35), smoothstep(0.0, 0.45, k));
	c = mix(c, vec3(0.62, 0.46, 0.28), smoothstep(0.45, 1.05, k));
	// soft shafts of light
	float sh = sin((p.x + p.y * 0.55) * 0.09 + t * 0.12) * sin((p.x + p.y * 0.55) * 0.037 - t * 0.08);
	c += vec3(0.07, 0.06, 0.03) * step(0.35, sh + d) * (1.0 - UV.y);
	// plants swaying, two rows
	for (int r = 0; r < 2; r++) {
		float w = r == 0 ? 11.0 : 15.0;
		float i = floor(p.x / w);
		for (float o = -1.0; o <= 1.0; o += 1.0) {
			float s = h1(i + o + float(r) * 40.0);
			float mid = abs((i + o + 0.5) * w - N.x * 0.5) / (N.x * 0.5);
			float tall = (r == 0 ? 20.0 : 14.0) + s * 34.0 * mid * mid;
			float up = N.y - 13.0 - p.y;
			if (up > 0.0 && up < tall && s > 0.25) {
				float x = (i + o + 0.5) * w + floor(sin(up * 0.12 + t * 0.9 + s * 6.0) * up * 0.09 + 0.5);
				float leaf = 1.0 + 2.0 * step(mod(up + floor(s * 5.0), 5.0), 2.0) * (1.0 - up / tall);
				if (abs(p.x - floor(x)) < leaf)
					c = r == 0 ? vec3(0.07, 0.25, 0.25) : mix(vec3(0.12, 0.38, 0.24), vec3(0.62, 0.3, 0.24), step(0.8, s));
			}
		}
	}
	// gravel
	float bed = N.y - 13.0 + floor(sin(p.x * 0.05) * 2.0);
	if (p.y > bed) {
		float g = h1(floor(p.x / 2.0) + floor(p.y / 2.0) * 57.0);
		c = mix(vec3(0.3, 0.17, 0.13), vec3(0.55, 0.35, 0.22), g) * (p.y < bed + 2.0 ? 1.25 : 1.0);
	}
	// after closing time only the moon shines in
	c = mix(c, c * vec3(0.4, 0.5, 0.85) + vec3(0.0, 0.01, 0.05), night);
	COLOR = vec4(c, 1.0);
}
