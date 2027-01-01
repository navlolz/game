shader_type spatial;
// Real oak floorboards: every board shows its own piece of a photograph of oak, in its own shade, with tight dark joints,
// a satin lacquer, and paths where many feet have dulled it. Lit like the walls, so the two belong together.
#include "res://shaders/shoplight.gdshaderinc"
uniform sampler2D photo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform vec3 stain = vec3(0.86, 0.77, 0.69);
varying vec3 wp;
const float WIDE = 0.142;
const float LONG = 1.75;
float hash(vec2 p) { return fract(sin(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(0.0, 0.0, 1.0);        // the photograph's grain runs along its height, the boards along x
	BINORMAL = vec3(1.0, 0.0, 0.0);
}
void fragment() {
	vec2 p = wp.xz;
	float aa = max(fwidth(p.x), fwidth(p.y));
	float row = floor(p.y / WIDE);
	float along = p.x / LONG + hash(vec2(row, 3.0)) * 0.8 + mod(row, 2.0) * 0.4;
	vec2 id = vec2(floor(along), row);
	vec2 cut = vec2(hash(id + 1.3), hash(id + 5.1));
	vec2 uv = vec2(p.y, -p.x) * 0.9 + cut * 5.0;
	vec3 c = textureGrad(photo, uv, dFdx(p.yx) * 0.9, dFdy(p.yx) * 0.9).rgb;
	vec3 d = textureGrad(detail, uv, dFdx(p.yx) * 0.9, dFdy(p.yx) * 0.9).rgb;
	float shade = hash(id + 9.7);
	c *= stain * (0.80 + 0.36 * shade);
	c = mix(c, c * vec3(1.06, 0.95, 0.84), hash(id + 2.2));
	// joints: a fine dark line with a softly rounded edge
	float a = min(fract(p.y / WIDE), 1.0 - fract(p.y / WIDE)) * WIDE;
	float b = min(fract(along), 1.0 - fract(along)) * LONG;
	float gap = min(a, b);
	float line = 1.0 - smoothstep(0.0007, 0.0016 + aa * 0.7, gap);
	c *= 1.0 - (0.72 * line + 0.12 * (1.0 - smoothstep(0.001, 0.007, gap))) * mix(1.0, 0.35, smoothstep(0.004, 0.02, aa));
	float worn = noise(p * 0.8) * 0.6 + noise(p * 2.3 + 4.0) * 0.4;
	ALBEDO = c;
	EMISSION = c * (shop_light(wp, vec3(0.0, 1.0, 0.0)) + cove_light(wp) * 0.7);
	NORMAL_MAP = vec3(d.rg, 1.0);
	NORMAL_MAP_DEPTH = 0.5;
	ROUGHNESS = clamp(0.30 + 0.3 * (d.b - 0.5) + 0.2 * worn + 0.4 * line, 0.18, 0.9);
	SPECULAR = 0.42;
}
