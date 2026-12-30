shader_type spatial;
// Medicine in the water, seen through its whole depth: walks along the line of sight and adds up how much dye there is
// (Beer's law: twice the dye or twice the way swallows the light twice). dye_cloud.gd keeps how strong it is where.
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, blend_mix, shadows_disabled;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler3D fine0 : filter_linear, repeat_disable, hint_default_black;
uniform sampler3D fine1 : filter_linear, repeat_disable, hint_default_black;
uniform sampler3D wide0 : filter_linear, repeat_disable, hint_default_black;
uniform sampler3D wide1 : filter_linear, repeat_disable, hint_default_black;
uniform float blend = 1.0;
uniform vec3 half_size = vec3(0.5);
uniform vec3 fine_size = vec3(1.0);
uniform vec3 wide_size = vec3(1.0);
uniform vec3 color : source_color = vec3(0.004, 0.07, 0.36);
uniform float lamp = 1.0;
uniform float strength = 0.3;
uniform vec3 lo = vec3(-10.0);        // where the dye is
uniform vec3 hi = vec3(10.0);
varying vec3 lp;
varying flat vec3 eye;

float h(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vn(vec3 x) {
	vec3 i = floor(x), f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1, 0, 0)), f.x), mix(h(i + vec3(0, 1, 0)), h(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h(i + vec3(0, 0, 1)), h(i + vec3(1, 0, 1)), f.x), mix(h(i + vec3(0, 1, 1)), h(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	lp = VERTEX;
	eye = (inverse(MODEL_MATRIX) * INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}

float dye(vec3 p) {
	vec3 u = p + half_size;
	// nothing anywhere near: no need for the fine detail
	if (textureLod(wide1, u / wide_size, 0.0).r + textureLod(fine1, u / fine_size, 0.0).r + textureLod(fine0, u / fine_size, 0.0).r < 0.004
			&& textureLod(fine1, (u + vec3(0.0, 0.05, 0.0)) / fine_size, 0.0).r + textureLod(fine1, (u - vec3(0.0, 0.05, 0.0)) / fine_size, 0.0).r < 0.004) return 0.0;
	// the eddies too small for the grid: they pull the dye out into sheets and threads
	vec3 w = vec3(vn(p * 12.0 + TIME * 0.12), vn(p * 12.0 + 21.0 - TIME * 0.1), vn(p * 12.0 + 47.0 + TIME * 0.08)) - 0.5;
	vec3 q = u + w * 0.075;
	float a = mix(textureLod(fine0, q / fine_size, 0.0).r, textureLod(fine1, q / fine_size, 0.0).r, blend);
	vec3 ub = u + w * 0.11;
	float b = mix(textureLod(wide0, ub / wide_size, 0.0).r, textureLod(wide1, ub / wide_size, 0.0).r, blend);
	// a sheet is where the folded noise crosses its middle
	vec3 k = p * vec3(17.0, 11.0, 17.0) + w * 6.0;
	float s1 = 1.0 - abs(vn(k) * 2.0 - 1.0);
	float s2 = 1.0 - abs(vn(k * 2.3 + 9.0) * 2.0 - 1.0);
	float sheet = pow(s1, 5.0) * 2.6 + pow(s2, 4.0) * 0.8;
	return a * (0.12 + sheet) + b * (0.5 + 0.7 * s1);
}

void fragment() {
	vec3 d = normalize(lp - eye);
	vec3 inv = 1.0 / (sign(d + 1e-7) * max(abs(d), vec3(1e-5)));
	vec3 t0 = (max(-half_size, lo) - eye) * inv, t1 = (min(half_size, hi) - eye) * inv;
	vec3 near = min(t0, t1), far = max(t0, t1);
	float from = max(max(near.x, max(near.y, near.z)), 0.0);
	float to = min(far.x, min(far.y, far.z));
	// stops at whatever stands in the water
	float z = texture(depth_map, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, OUTPUT_IS_SRGB ? z * 2.0 - 1.0 : z, 1.0);
	to = min(to, length(v.xyz / (abs(v.w) < 1e-6 ? 1e-6 : v.w)));
	if (to <= from) discard;
	const int STEPS = 30;
	float len = (to - from) / float(STEPS);
	float j = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float sum = 0.0;
	for (int i = 0; i < STEPS; i++) sum += dye(eye + d * (from + (float(i) + j) * len));
	float dark = sum * len * strength;
	// thin it is a clear bright blue, thick it is ink
	vec3 c = mix(color * vec3(3.0, 2.6, 1.35) + vec3(0.0, 0.02, 0.03), color, 1.0 - exp(-dark * 0.6));
	ALBEDO = c * lamp;
	ALPHA = (1.0 - exp(-dark)) * 0.9;
}
