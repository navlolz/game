shader_type spatial;
// Rain on a window: scattered beads of water that land and slowly dry, and now and then a bigger drop
// that runs down the glass in little jerks, leaving a wet streak. Coordinates are the mesh's own
// metres so the drops move with the sliding doors. Beads fade out where they'd be smaller than a few
// pixels, so distant windows don't shimmer.
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float wet = 0.0;       // 0 dry .. 1 streaming
uniform float rain = 0.0;      // how many drops are running
varying vec2 lp;

void vertex() {
	lp = VERTEX.xy;
}

float h1(vec2 p) { return fract(sin(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1) * 43758.5453); }
vec2 h2(vec2 p) {
	p = vec2(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1, round(dot(p, vec2(269.5, 183.3)) * 10.0) * 0.1);
	return fract(sin(p) * 43758.5453);
}

// one layer of beads: xy = offset from the bead centre / radius, z = mask
vec3 beads(vec2 p, float cell, float t, float amount) {
	vec2 q = p / cell;
	vec2 ci = floor(q);
	vec2 f = fract(q) - 0.5;
	vec2 hh = h2(ci);
	float life = fract(t * (0.02 + hh.y * 0.04) + hh.x);
	float on = step(h1(ci + 3.7), amount) * smoothstep(0.0, 0.03, life) * smoothstep(1.0, 0.7, life);
	if (on < 0.02) {
		return vec3(0.0);
	}
	vec2 c = (hh - 0.5) * 0.5;
	float r = (0.13 + 0.2 * h1(ci + 9.1)) * on;
	vec2 d = f - c;
	d.y *= d.y < 0.0 ? 0.85 : 1.2;      // gravity: a little fuller at the bottom
	float m = smoothstep(r, r * 0.7, length(d));
	return vec3(d / max(r, 0.0001), m);
}

void fragment() {
	if (wet < 0.002) {
		discard;
	}
	vec2 p = lp;
	float pix = length(fwidth(p));                     // metres per pixel here
	float t = TIME;
	vec3 b1 = beads(p, 0.03, t, 0.32 * wet) * vec3(1.0, 1.0, smoothstep(0.004, 0.0015, pix));
	vec3 b2 = beads(p + 5.3, 0.07, t, 0.22 * wet) * vec3(1.0, 1.0, smoothstep(0.009, 0.0035, pix));
	vec3 b = b1.z > b2.z ? b1 : b2;
	float mask = b.z;
	vec2 grad = b.xy * b.z;
	float streak = 0.0;
	// running drops, one per 11 cm lane at most
	float li = floor(p.x / 0.11);
	float lh = h1(vec2(li, 4.0));
	if (lh < rain * 0.45 && pix < 0.006) {
		float lx = fract(p.x / 0.11) - 0.5;
		float speed = 0.08 + 0.12 * h1(vec2(li, 8.0));
		float ft = t * speed + lh * 10.0;
		float yy = 1.4 - mod(ft + 0.03 * sin(ft * 25.0), 3.2);   // height of the drop, sliding in jerks
		float wig = sin(p.y * 7.0 + lh * 20.0) * 0.1 + (lh - 0.5) * 0.4;
		vec2 d = vec2((lx - wig) * 0.11, p.y - yy);
		vec2 dd = vec2(d.x, d.y * (d.y < 0.0 ? 0.75 : 1.3));
		float r = 0.0055;
		float drop = smoothstep(r, r * 0.7, length(dd));
		float above = p.y - yy;
		streak = step(0.0, above) * exp(-above * 4.0) * smoothstep(0.0028, 0.0008, abs(d.x)) * 0.5;
		if (drop > b.z) {
			mask = drop;
			grad = dd / r * drop;
		}
	}
	float a = max(mask, streak);
	if (a < 0.01) {
		discard;
	}
	// a drop is a tiny lens: dark rim, clear middle, a bright glint on the top edge
	vec3 n = normalize(vec3(-grad * 0.8, FRONT_FACING ? 1.0 : -1.0));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	float rim = smoothstep(0.55, 1.0, length(grad));
	ALBEDO = mix(vec3(0.7, 0.74, 0.78), vec3(0.05, 0.06, 0.07), rim);
	ALPHA = (mask * (0.1 + 0.5 * rim) + streak * 0.12) * wet;
	ROUGHNESS = 0.05;
	SPECULAR = 0.7;
}
