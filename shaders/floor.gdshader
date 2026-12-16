shader_type spatial;
uniform vec4 a : source_color = vec4(0.78, 0.78, 0.76, 1.0);
uniform vec4 b : source_color = vec4(0.55, 0.62, 0.66, 1.0);
uniform float tile = 1.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 c = floor(wp.xz / tile);
	float k = mod(c.x + c.y, 2.0);
	vec2 f = fract(wp.xz / tile);
	float grout = step(0.97, max(f.x, f.y));
	ALBEDO = mix(mix(a.rgb, b.rgb, k), vec3(0.5), grout * 0.5);
	ROUGHNESS = 0.35;
}
