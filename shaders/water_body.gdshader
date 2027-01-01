shader_type spatial;
// The water itself. Clear water adds nothing: it only swallows a little light on the way, more the longer the way is,
// red first. So what is close looks crisp and the far end turns blue-green. Waste makes it dull and
// a little brown; only a bloom of drifting algae makes it green.
// No lamp ever shines on it (unshaded), so it can't get white spots.
render_mode unshaded, cull_back, depth_draw_never, blend_mix, shadows_disabled;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 half_size = vec3(0.5, 0.2, 0.2);
uniform vec3 deep : source_color = vec3(0.025, 0.09, 0.11);       // what long stretches of clear water turn into
uniform vec3 cloudy : source_color = vec3(0.33, 0.31, 0.21);         // waste
uniform vec3 algal : source_color = vec3(0.24, 0.42, 0.11);          // algae drifting in it
uniform float murk = 0.0;
uniform float green = 0.0;
uniform float lamp = 1.0;
uniform float med = 0.0;       // medicine in the water: what is left of its blue
varying vec3 lp;
varying flat vec3 eye;

void vertex() {
	lp = VERTEX;
	eye = (inverse(MODEL_MATRIX) * INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}

void fragment() {
	vec3 d = normalize(lp - eye);
	vec3 s = vec3(d.x < 0.0 ? -1.0 : 1.0, d.y < 0.0 ? -1.0 : 1.0, d.z < 0.0 ? -1.0 : 1.0);
	vec3 t = (half_size * s - lp) / (s * max(abs(d), vec3(1e-4)));
	float way = max(min(t.x, min(t.y, t.z)), 0.0);
	// something in the way? then the light only had to come from there
	float z = texture(depth_map, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, OUTPUT_IS_SRGB ? z * 2.0 - 1.0 : z);      // the simple renderer counts depth from -1
	vec4 v = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float there = length(v.xyz / (abs(v.w) < 1e-6 ? 1e-6 : v.w)) - length(VERTEX);
	way = clamp(there, 0.0, way);
	float m = clamp(murk, 0.0, 1.0);
	vec3 c = mix(deep, mix(cloudy, algal, smoothstep(0.0, 0.45, green)), smoothstep(0.05, 0.45, m));
	c = mix(c, vec3(0.012, 0.16, 0.42), 0.8 * smoothstep(0.0, 0.5, med));
	c *= mix(0.16, 1.0, lamp);
	// light comes from above: the water glows a little more near the surface
	c *= 0.72 + 0.4 * clamp((lp.y + d.y * way * 0.5) / half_size.y * 0.5 + 0.5, 0.0, 1.0);
	ALBEDO = c;
	ALPHA = clamp(1.0 - exp(-way * (0.27 + 7.0 * m * m + 1.2 * m + 0.62 * med)), 0.0, 0.93);
}
