// Light under a rippling surface, worked out the way it really goes. Every little ripple is a lens: the lamp's light
// bends by a quarter of the slope where it enters (refractive index of water 1.33), so under the crests it gathers and
// under the troughs it thins out. How bright a spot is, is how much the ripples squeezed the light that arrives there
// (1 / determinant of the ray map). A millimetre high ripple of 4-12 cm focuses 20-60 cm down: soft patches
// near the surface, a sharp bright web at the bottom. The same sum gives the shafts, so each shaft ends in its own patch.
const int RIPPLES = 8;
const float R_LEN[8] = float[8](0.19, 0.139, 0.112, 0.093, 0.077, 0.064, 0.053, 0.044);       // metres
const float R_DIR[8] = float[8](0.37, 4.56, 2.71, 3.75, 1.9, 6.27, 1.04, 5.39);
const float R_SLOPE[8] = float[8](0.045, 0.04, 0.037, 0.035, 0.031, 0.027, 0.022, 0.017);

// p: place (metres), depth below the surface, soft: size of the lamp (a small LED casts a sharp web, a broad panel a
// blurred one). 1 = as bright as under still water.
// many: how many of the ripples count, the longest first (the short ones only blur in a shaft seen from the side)
// choppy: how much the surface moves here, 1 = right under a strong filter, 0 = a mirror (then no pattern at all).
float water_light(vec2 p, float depth, float t, float soft, float choppy, int many) {
	float bend = 0.25 * max(depth, 0.0) * choppy;
	vec2 s = p;                // where on the surface did the light that arrives here come in?
	float hxx = 0.0;
	float hyy = 0.0;
	float hxy = 0.0;
	for (int go = 0; go < 3; go++) {
		vec2 g = vec2(0.0);
		hxx = 0.0; hyy = 0.0; hxy = 0.0;
		for (int i = 0; i < many; i++) {
			float k = 6.2832 / R_LEN[i];
			vec2 d = vec2(cos(R_DIR[i]), sin(R_DIR[i]));
			// ripples run at the speed gravity and surface tension give them (slowed down, it is easier on the eyes)
			float w = sqrt(9.81 * k + 0.000072 * k * k * k) * 0.16;
			float a = dot(s, d) * k - w * t + float(i) * 1.9;
			g += d * cos(a) * R_SLOPE[i];
			float c = -sin(a) * R_SLOPE[i] * k;
			hxx += c * d.x * d.x;
			hyy += c * d.y * d.y;
			hxy += c * d.x * d.y;
		}
		s = p + bend * g;
	}
	float det = (1.0 - bend * hxx) * (1.0 - bend * hyy) - bend * bend * hxy * hxy;
	return min((1.0 + soft * 0.75) / (abs(det) + soft), 3.0);
}
// How the surface moves at p. drive: xy = where the water comes in or the bubbles burst (world x, z), z = how hard,
// w = how much of a point the lamp is. Ripples die away on their way across the tank.
float choppy_at(vec2 p, vec4 drive) {
	return drive.z * mix(0.3, 1.0, exp(-length(p - drive.xy) / 0.4));
}
// The pattern on the bottom, only as far as this lamp and this surface can make one: every LED of a wide panel throws
// its own web, all beside each other, and together they are plain even light. Returns what is brighter than under still
// water (0..1.6); `dim` = what the darker spots between lose.
float caustics(vec2 p, float depth, float t, float soft, vec4 drive, out float dim) {
	dim = 0.0;
	if (drive.w * drive.z < 0.01) return 0.0;
	float l = mix(1.0, water_light(p, depth, t, soft, choppy_at(p, drive), RIPPLES), drive.w);
	dim = clamp((1.0 - l) * 0.5, 0.0, 0.3);
	return max(l - 1.0, 0.0) * 0.8;
}
// What is left of the light after so many metres of water (measured: Pope & Fry 1997). Red goes first.
vec3 through_water(float metres) { return exp(-vec3(0.31, 0.057, 0.0105) * metres); }
