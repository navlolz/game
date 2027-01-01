shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never;
// Water inside the siphon. `hist` holds how dirty the water is along the whole path
// (x = 0 at the gravel, 1 at the bucket), so a cloud of murky water travels up the tube, over the
// rim and down to the bucket. Clean water is nearly invisible; dirty water is a cloudy tea-brown.
// The bits of gunk, gravel and air bubbles are separate 3D pieces (see siphon_game.gd).
uniform sampler2D hist : filter_linear, repeat_disable;
uniform float flowing = 0.0;
uniform float tube_frac = 0.2;   // share of the path that is the wide gravel tube
uniform float tube_part = 0.0;   // 1 = this is the gravel tube (UV.y runs top->bottom)

float hash(vec2 p) { return fract(sin(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

void fragment() {
	float u = tube_part > 0.5 ? (1.0 - UV.y) * tube_frac : tube_frac + UV.y * (1.0 - tube_frac);
	float d = texture(hist, vec2(u, 0.5)).r;
	// soft swirling cloudiness that drifts along with the flow
	float run = u * 30.0 - TIME * 4.0 * flowing;
	float swirl = vnoise(vec2(UV.x * 5.0, run)) * 0.6 + vnoise(vec2(UV.x * 11.0 + 3.0, run * 2.1)) * 0.4;
	float murk = clamp(d * (0.75 + 0.5 * swirl), 0.0, 1.0);
	vec3 clear = vec3(0.7, 0.86, 0.9);
	vec3 tea = mix(vec3(0.42, 0.33, 0.16), vec3(0.3, 0.25, 0.12), swirl);
	ALBEDO = mix(clear, tea, murk);
	ALPHA = mix(0.06, 0.6, murk);
	ROUGHNESS = 0.1;
	SPECULAR = 0.6;
}
