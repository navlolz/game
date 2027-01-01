shader_type sky;
// Day/dusk/night sky: atmospheric gradient, sun disc and halo, drifting lit clouds, twinkling stars,
// a faint Milky Way and a shaded moon with craters and maria.
uniform vec3 sun_dir = vec3(0.0, 0.7, 0.7);   // direction towards the sun (can be below the horizon)
uniform vec3 moon_dir = vec3(0.3, 0.45, -0.84);
uniform float day = 1.0;                       // 0 night .. 1 full day
uniform float dusk = 0.0;                      // 0 .. 1 sunrise/sunset colours
uniform float cover = 0.45;                    // cloud cover
uniform float storm = 0.0;                     // 0..1: rain clouds turn heavy and grey
uniform float flash = 0.0;                     // lightning: lights up the clouds
uniform float bolt = 0.0;                      // 0..1: a visible lightning bolt
uniform vec2 bolt_at = vec2(0.5, 1.0);         // bolt azimuth (radians), random seed

// Whole-number hashes: the same corner gives exactly the same value from every cell next to it, on any graphics
// card. (With the usual sin() trick the cards round differently per cell, and the clouds fell apart into squares.)
uint mixup(uint n) {
	n = (n ^ (n >> 15u)) * 2246822519u;
	n = (n ^ (n >> 13u)) * 3266489917u;
	return n ^ (n >> 16u);
}
float h1(vec2 p) {
	ivec2 q = ivec2(round(p));
	return float(mixup(uint(q.x) * 1597334677u + uint(q.y) * 3812015801u) >> 8u) / 16777216.0;
}
float h3(vec3 p) {
	ivec3 q = ivec3(round(p));
	return float(mixup(uint(q.x) * 1597334677u + uint(q.y) * 3812015801u + uint(q.z) * 2798796415u) >> 8u) / 16777216.0;
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y);
}
// every octave turned against the last, so the grid never shows
float fbm_n(vec2 p, int oct) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < oct; i++) {
		v += a * noise(p);
		p = mat2(vec2(1.62, 1.21), vec2(-1.21, 1.62)) * p + vec2(13.1, 7.7);
		a *= 0.5;
	}
	return v;
}
float fbm(vec2 p) { return fbm_n(p, 5); }
// puffy tops: the same noise folded, so it bulges outwards like cauliflower
float puffs(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * (1.0 - abs(noise(p) * 2.0 - 1.0));
		p = mat2(vec2(1.7, 1.15), vec2(-1.15, 1.7)) * p + vec2(5.3, 9.1);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float y = dir.y;
	float up = max(y, 0.0);
	vec3 sd = normalize(sun_dir);
	float sun_d = dot(dir, sd);
	// --- atmosphere
	vec3 top_day = vec3(0.16, 0.36, 0.75);
	vec3 hor_day = vec3(0.62, 0.76, 0.92);
	vec3 top_dusk = vec3(0.2, 0.18, 0.4);
	vec3 hor_dusk = mix(vec3(0.95, 0.45, 0.25), vec3(1.0, 0.7, 0.4), max(sun_d, 0.0));
	vec3 top_night = vec3(0.004, 0.008, 0.025);
	vec3 hor_night = vec3(0.025, 0.035, 0.07);
	float hz = pow(clamp(1.0 - up, 0.0, 1.0), 4.0);
	vec3 dcol = mix(mix(top_day, hor_day, hz), mix(top_dusk, hor_dusk, pow(clamp(1.0 - up, 0.0, 1.0), 2.5)), dusk);
	vec3 ncol = mix(top_night, hor_night, hz);
	vec3 col = mix(ncol, dcol, day);
	// warm glow around the sun near the horizon
	col += vec3(1.0, 0.55, 0.25) * pow(max(sun_d, 0.0), 6.0) * 0.5 * dusk * day;
	// --- stars and Milky Way (night only)
	float night = 1.0 - day;
	if (night > 0.01 && y > 0.0) {
		// round points of light, few bright and many faint ones
		vec3 at = dir * 170.0;
		vec3 sc = floor(at);
		float r = h3(sc);
		vec3 mid = sc + 0.5 + 0.35 * (vec3(h3(sc + 11.0), h3(sc + 23.0), h3(sc + 37.0)) - 0.5);
		float mag = h3(sc + 5.0);
		mag = 0.25 + 1.6 * mag * mag * mag;
		float star = step(0.975, r) * step(abs(length(mid) - 170.0), 0.28);
		star *= smoothstep(0.24, 0.02, length(normalize(mid) * 170.0 - at)) * mag;
		star *= 0.75 + 0.25 * sin(TIME * (2.0 + r * 6.0) + r * 800.0);
		star *= smoothstep(0.0, 0.25, y);
		vec3 star_c = mix(vec3(0.75, 0.82, 1.0), vec3(1.0, 0.9, 0.75), h3(sc + 3.0));
		col += star_c * star * 1.6 * night * (1.0 - storm * 0.97);
		float band = exp(-pow(abs(dot(dir, normalize(vec3(0.6, 0.3, 0.75)))) * 3.2, 2.0));
		col += vec3(0.12, 0.13, 0.2) * band * fbm(dir.xz * 9.0 + dir.y * 4.0) * night * smoothstep(0.0, 0.3, y);
	}
	// --- sun disc and halo
	float disc = smoothstep(0.99965, 0.99985, sun_d);
	vec3 sun_c = mix(vec3(1.0, 0.98, 0.92), vec3(1.0, 0.6, 0.3), dusk);
	col += sun_c * (disc * 18.0 + pow(max(sun_d, 0.0), 900.0) * 1.5 + pow(max(sun_d, 0.0), 60.0) * 0.25) * day * step(-0.02, sd.y) * (1.0 - storm * 0.92);
	// --- moon: a lit sphere with maria and craters, plus a soft halo
	vec3 md = normalize(moon_dir);
	float m = dot(dir, md);
	float mr = 0.02;                              // angular radius (radians-ish)
	vec3 mx = normalize(cross(md, vec3(0.0, 1.0, 0.0)));
	vec3 my = cross(mx, md);
	vec2 mp = vec2(dot(dir, mx), dot(dir, my)) / mr;
	float rr = dot(mp, mp);
	float moon_vis = mix(0.35, 1.0, night) * (1.0 - storm * 0.9);
	if (m > 0.0 && rr < 1.0) {
		vec3 n = vec3(mp, sqrt(1.0 - rr));
		vec3 l = normalize(vec3(-0.75, 0.25, 0.6));   // waxing gibbous
		float lit = smoothstep(-0.05, 0.15, dot(n, l));
		float maria = smoothstep(0.45, 0.7, fbm(mp * 2.2 + 4.0));
		float crater = smoothstep(0.75, 0.9, fbm(mp * 9.0)) * 0.35;
		vec3 surf = vec3(0.92, 0.9, 0.85) * (1.0 - 0.35 * maria) * (1.0 - crater);
		vec3 mc = surf * (lit * 2.2 + 0.04);
		float edge = smoothstep(1.0, 0.96, rr);
		col = mix(col, mc, edge * moon_vis);
	}
	col += vec3(0.6, 0.65, 0.8) * pow(max(m, 0.0), 1500.0) * 0.6 * night * (1.0 - storm * 0.9);
	// --- clouds on a dome above
	if (y > 0.0) {
		vec2 uv = dir.xz / (y + 0.12) * 0.9 + vec2(TIME * 0.004, TIME * 0.0015);
		// slow swirls bend the shapes, so no straight edge is left; small puffs eat into the rims
		vec2 bend = vec2(fbm_n(uv * 1.1 + 3.7, 2), fbm_n(uv * 1.1 + 19.2, 2)) - 0.375;
		vec2 cp = uv + bend * 1.1;
		float d = fbm(cp);
		float puff = puffs(cp * 3.1 + TIME * 0.002);
		float edge = 1.0 - cover - 0.03;
		float body = d + (puff - 0.6) * 0.16;
		float dens = smoothstep(edge, edge + 0.26, body);
		dens = mix(dens, smoothstep(edge - 0.1, edge + 0.2, d), storm * 0.7);
		// self-shadowing: look a little toward the sun; denser there = darker underside
		vec2 toward = normalize(sd.xz + vec2(0.0001)) * 0.09;
		float d2 = fbm_n(cp + toward, 4);
		float shade = clamp(1.02 - (d2 - d) * 2.6 + (puff - 0.6) * 0.35 - 0.22 * dens * dens, 0.5, 1.15);
		float lining = pow(max(sun_d, 0.0), 8.0) * (1.0 - dens) * 1.5;
		vec3 cday = vec3(1.0, 1.0, 1.0) * shade + vec3(1.0, 0.95, 0.85) * lining;
		cday = mix(cday, vec3(0.42, 0.45, 0.5) * shade, storm);
		vec3 cdusk = mix(vec3(0.55, 0.35, 0.45), vec3(1.0, 0.6, 0.4), shade - 0.45) * (0.8 + lining);
		vec3 cnight = vec3(0.05, 0.055, 0.075) * shade;
		vec3 cc = mix(cnight, mix(cday, cdusk, dusk), day);
		cc = mix(cc, col, 0.15);                    // a touch of sky colour
		float a = dens * smoothstep(0.0, 0.18, y) * 0.95;
		col = mix(col, cc, a);
	}
	// rainy days: a dull, grey sky behind the clouds too
	col = mix(col, vec3(0.5, 0.53, 0.57) * (0.25 + 0.75 * day), storm * 0.6 * step(0.0, y));
	// --- lightning: the clouds light up from inside, brightest around the strike
	if (flash > 0.001 && y > -0.02) {
		float az = atan(dir.x, dir.z);
		float da = abs(mod(az - bolt_at.x + 3.14159, 6.28318) - 3.14159);
		col += vec3(0.72, 0.78, 1.0) * flash * (0.25 + 1.3 * exp(-da * 2.5) * smoothstep(0.0, 0.25, y));
		if (bolt > 0.001 && y < 0.42) {
			// a jagged channel from the cloud base to the horizon, with one branch
			float t = y / 0.42;
			float path = 0.0;
			float amp = 0.05;
			for (int i = 0; i < 4; i++) {
				path += (noise(vec2(t * (6.0 + float(i) * 7.0), bolt_at.y * 13.0 + float(i) * 3.1)) - 0.5) * amp;
				amp *= 0.5;
			}
			float x = mod(az - bolt_at.x + 3.14159, 6.28318) - 3.14159;
			float w = 0.0018 + 0.002 * t;
			float core = exp(-abs(x - path) / w);
			float bp = path + (t - 0.55) * 0.18 * step(0.0, 0.55 - t) * -1.0 + (noise(vec2(t * 20.0, bolt_at.y * 7.0)) - 0.5) * 0.02;
			float branch = exp(-abs(x - bp) / (w * 0.7)) * step(t, 0.55) * smoothstep(0.1, 0.4, t) * 0.6;
			col += vec3(0.85, 0.88, 1.0) * (core + branch) * bolt * 6.0;
		}
	}
	// --- below the horizon
	if (y < 0.0) {
		col = mix(col, mix(vec3(0.02, 0.025, 0.03), vec3(0.28, 0.3, 0.3), day), smoothstep(0.0, -0.05, y));
	}
	COLOR = col;
}
