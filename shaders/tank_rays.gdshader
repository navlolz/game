shader_type spatial;
// Ray-traced reflections inside an aquarium. Drawn on the far inside faces of the water: from inside, the glass
// and the underside of the surface act as mirrors at shallow angles (total internal reflection). For every
// pixel a ray bounces off the pane and is traced through the tank against the gravel, the fish, the plants and
// the ornaments, bouncing again off the next pane.
render_mode unshaded, cull_front, depth_draw_never, blend_mix, shadows_disabled;

const int FISH = 14;
const int SOLIDS = 14;
const int PLANTS = 8;
uniform vec3 half_size = vec3(0.5, 0.25, 0.2);
uniform float floor_h = -0.2;                  // top of the gravel (tank-local, from the water's centre)
uniform float strength = 1.0;                  // fades out with distance; 0 = off
uniform float lamp = 1.0;                      // tank light: 0 off .. 1 on
uniform vec3 lamp_color = vec3(1.0);
uniform vec3 gravel = vec3(0.6, 0.5, 0.4);
uniform float grain = 0.008;                     // stone size, as on the real floor
uniform float sandy = 0.0;
uniform float mixed = 0.5;
uniform vec3 back = vec3(0.02, 0.045, 0.075);
uniform vec3 water_col = vec3(0.1, 0.25, 0.32);
uniform float murk = 0.0;
uniform int fish_n = 0;
uniform vec4 fish_p[14];                       // centre, half length
uniform vec4 fish_d[14];                       // heading, height as a share of the length
uniform vec3 fish_a[14];
uniform vec3 fish_b[14];
uniform bool real_fish = false;                // look the fish up in the picture of the real models (fish_mirror.gd)
uniform sampler2D fish_pic : source_color, filter_linear, repeat_disable, hint_default_transparent;
uniform vec4 ball[32];                         // round each of them: centre, radius
uniform mat4 to_clip;                          // tank-local to that picture
uniform int solid_n = 0;
uniform vec4 solid_p[14];                      // capsule start, radius
uniform vec4 solid_q[14];                      // capsule end
uniform vec3 solid_c[14];
uniform int plant_n = 0;
uniform vec4 plant_p[8];                       // foot, half width
uniform vec4 plant_c[8];                       // colour, height

varying vec3 lp;
varying vec3 ln;
varying flat vec3 eye;

#include "res://shaders/caustics.gdshaderinc"
#include "res://shaders/waves.gdshaderinc"

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	eye = (inverse(MODEL_MATRIX) * INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}

float hit_ellipsoid(vec3 o, vec3 d, vec3 r) {           // ray already in the shape's own axes
	vec3 oc = o / r;
	vec3 dc = d / r;
	float a = dot(dc, dc);
	float b = dot(oc, dc);
	float c = dot(oc, oc) - 1.0;
	float h = b * b - a * c;
	if (h < 0.0 || c < 0.0) { return -1.0; }
	return (-b - sqrt(h)) / a;
}

float hit_capsule(vec3 ro, vec3 rd, vec3 pa, vec3 pb, float r) {
	vec3 ba = pb - pa;
	vec3 oa = ro - pa;
	float baba = dot(ba, ba);
	float bard = dot(ba, rd);
	float baoa = dot(ba, oa);
	float rdoa = dot(rd, oa);
	float oaoa = dot(oa, oa);
	float a = baba - bard * bard;
	float b = baba * rdoa - baoa * bard;
	float c = baba * oaoa - baoa * baoa - r * r * baba;
	float h = b * b - a * c;
	float y = -1.0;
	if (a > 1e-7) {
		if (h < 0.0) { return -1.0; }
		float t = (-b - sqrt(h)) / a;
		y = baoa + t * bard;
		if (y > 0.0 && y < baba) { return t; }
	}
	vec3 oc = y <= 0.0 ? oa : ro - pb;
	b = dot(rd, oc);
	c = dot(oc, oc) - r * r;
	h = b * b - c;
	return h > 0.0 ? -b - sqrt(h) : -1.0;
}

float n3(vec3 p) { return fract(sin(dot(floor(p), vec3(127.1, 311.7, 74.7))) * 43758.5453); }

// the same stones as the real floor: domed cells in mixed tones, dark in the gaps
vec3 stones(vec2 uv) {
	if (sandy > 0.5) {
		return gravel * vec3(1.03, 0.97, 0.87) * (0.8 + 0.26 * n3(vec3(uv / 0.0021, 1.0)));
	}
	vec2 p = uv / grain;
	vec2 ip = floor(p);
	float f1 = 8.0;
	vec2 cell = ip;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = ip + vec2(float(x), float(y));
			vec2 o = 0.1 + 0.8 * vec2(n3(vec3(c, 3.0)), n3(vec3(c, 7.0)));
			float d = length(c + o - p);
			if (d < f1) { f1 = d; cell = c; }
		}
	}
	float r = n3(vec3(cell, 11.0));
	float r2 = n3(vec3(cell, 19.0));
	vec3 col = gravel * (1.0 - mixed * 0.45 + mixed * 0.75 * r);
	col *= mix(vec3(1.0), r2 > 0.6 ? vec3(1.12, 0.96, 0.84) : (r2 < 0.2 ? vec3(0.88, 0.95, 1.08) : vec3(1.0)), mixed);
	return col * mix(1.1, 0.35, smoothstep(0.2, 0.75, f1));
}

// what a ray meets on its way through the water
vec3 trace(vec3 ro, vec3 rd, vec3 first) {
	float gone = 0.0;
	float light = mix(0.05, 1.25, lamp);
	vec3 fog = water_col * mix(0.05, 1.0, lamp);
	vec3 seen = vec3(0.0);                               // fish already met on the way, and what their fins let through
	float through = 1.0;
	vec3 fold = first;                                   // which panes the ray has bounced off, to unfold its path
	bool known = true;
	for (int bounce = 0; bounce < 2; bounce++) {
		vec3 inv = 1.0 / (rd + vec3(1e-6) * (step(0.0, rd) * 2.0 - 1.0));
		vec3 lo = vec3(-half_size.x, floor_h, -half_size.z);
		vec3 far = max((lo - ro) * inv, (half_size - ro) * inv);
		float best = min(far.x, min(far.y, far.z));
		vec3 col = vec3(-1.0);
		for (int i = 0; i < (real_fish ? 0 : min(fish_n, FISH)); i++) {
			vec3 oc = ro - fish_p[i].xyz;
			float L = fish_p[i].w;
			float b = dot(oc, rd);
			if (b * b - dot(oc, oc) + L * L < 0.0) { continue; }
			vec3 f = fish_d[i].xyz;
			vec3 s = normalize(cross(f, vec3(0.0, 1.0, 0.0)));
			vec3 u = cross(s, f);
			vec3 o2 = vec3(dot(oc, f), dot(oc, u), dot(oc, s));
			vec3 d2 = vec3(dot(rd, f), dot(rd, u), dot(rd, s));
			float hy = L * fish_d[i].w;
			float t = hit_ellipsoid(o2, d2, vec3(L * 0.72, hy, hy * 0.55));
			// the tail: a flat fan behind the body
			float tt = -o2.z / (abs(d2.z) < 1e-4 ? 1e-4 : d2.z);
			vec3 tp = o2 + d2 * tt;
			float tx = (-L * 0.62 - tp.x) / (L * 0.42);
			if (tt > 0.0 && tx > 0.0 && tx < 1.0 && abs(tp.y) < hy * (0.25 + tx * 0.75) && (t < 0.0 || tt < t) && tt < best) {
				best = tt;
				col = mix(fish_a[i] * 0.5, fish_b[i], smoothstep(0.28, 0.4, fish_d[i].w)) * light * 0.8;
			} else if (t > 0.0 && t < best) {
				best = t;
				vec3 q = o2 + d2 * t;
				float up = q.y / hy;
				float slim = 1.0 - smoothstep(0.28, 0.4, fish_d[i].w);
				float band = smoothstep(0.05, 0.2, up) * (1.0 - smoothstep(0.45, 0.65, up)) * 0.85;       // a stripe along the side
				vec3 c = mix(fish_a[i], fish_b[i], mix(smoothstep(0.1, 0.5, up) * 0.6 + smoothstep(-0.2, -0.7, q.x / L) * 0.4, band, slim));
				float eyed = length(vec2(q.x - L * 0.5, q.y - hy * 0.2));
				c *= smoothstep(L * 0.05, L * 0.09, eyed);
				col = c * light * (0.55 + 0.5 * up);
			}
		}
		for (int i = 0; i < solid_n; i++) {
			float t = hit_capsule(ro, rd, solid_p[i].xyz, solid_q[i].xyz, solid_p[i].w);
			if (t > 0.0 && t < best) {
				best = t;
				vec3 q = ro + rd * t;
				vec3 ax = solid_q[i].xyz - solid_p[i].xyz;
				float k = clamp(dot(q - solid_p[i].xyz, ax) / max(dot(ax, ax), 1e-6), 0.0, 1.0);
				float up = (q.y - (solid_p[i].y + ax.y * k)) / solid_p[i].w;
				col = solid_c[i] * light * (0.42 + 0.45 * up) * (0.85 + 0.3 * n3(q * 90.0));
			}
		}
		for (int i = 0; i < plant_n; i++) {
			// leaf blades drawn on three upright planes crossing at the stem
			vec3 oc = ro - plant_p[i].xyz;
			float ph = plant_c[i].w;
			float reach = plant_p[i].w * 1.5;
			vec3 mid = oc - vec3(0.0, ph * 0.5, 0.0);
			float mb = dot(mid, rd);
			if (mb * mb - dot(mid, mid) + ph * ph * 0.3 + reach * reach < 0.0) { continue; }
			for (int k = 0; k < 3; k++) {
				float an = float(k) * 1.047 + float(i);
				vec3 pn = vec3(cos(an), 0.0, sin(an));
				float den = dot(rd, pn);
				float t = -dot(oc, pn) / (abs(den) < 1e-4 ? 1e-4 : den);
				if (t <= 0.0 || t >= best) { continue; }
				vec3 q = oc + rd * t;
				float v = q.y / ph;
				if (v < 0.0 || v > 1.0) { continue; }
				float u = (-q.x * pn.z + q.z * pn.x) / reach - sin(TIME * 0.9 + float(i) + v * 2.0) * 0.06 * v;
				for (int j = -2; j <= 2; j++) {
					float lean = float(j) * 0.36 + float(k) * 0.09;
					float top = 1.0 - abs(float(j)) * 0.17;
					float w = v / top;
					float off = abs(u - lean * w * w - lean * 0.15);
					float wide = 0.11 * sqrt(max(w, 0.0)) * (1.0 - w) * 2.2 + 0.015;
					if (w < 1.0 && off < wide) {
						best = t;
						col = plant_c[i].rgb * light * (0.45 + 0.75 * w) * (0.8 + 0.3 * smoothstep(0.0, wide, off));
					}
				}
			}
		}
		if (real_fish && known) {
			float ft = best;
			vec4 pic = vec4(0.0);
			for (int i = 0; i < fish_n; i++) {
				vec3 oc = ball[i].xyz - ro;
				float t = dot(oc, rd);
				if (t < 0.0 || t > ft || dot(oc, oc) - t * t > ball[i].w * ball[i].w) { continue; }
				vec3 q = ro + rd * t;
				q = mix(q, 2.0 * fold * half_size - q, abs(fold));
				vec4 c = to_clip * vec4(q, 1.0);
				if (c.w <= 0.0) { continue; }
				vec2 uv = vec2(0.5 + 0.5 * c.x / c.w, 0.5 - 0.5 * c.y / c.w);
				if (uv != clamp(uv, 0.0, 1.0)) { continue; }
				vec4 s = textureLod(fish_pic, uv, 0.0);
				if (s.a > 0.02) { pic = s; ft = t; }
			}
			float near = exp(-(gone + ft) * (0.55 + murk * 5.0));
			seen += through * mix(fog * pic.a, pic.rgb * lamp_color, near);
			through *= 1.0 - pic.a;
			if (through < 0.03) { return seen; }
		}
		gone += best;
		float keep = exp(-gone * (0.55 + murk * 5.0));
		if (col.r >= 0.0) { return seen + through * mix(fog, col * lamp_color, keep); }
		vec3 hit = ro + rd * best;
		if (best == far.y && rd.y < 0.0) {                   // gravel
			vec3 g = stones(hit.xz) * 1.15;
			g *= light * 0.8 + 0.55 * lamp * caustics(hit.xz * 9.0, TIME * 0.9) * (1.0 - murk);
			return seen + through * mix(fog, g * lamp_color, keep);
		}
		if (best == far.z && rd.z < 0.0) { return seen + through * mix(fog, back, keep); }   // painted back pane
		vec3 n = best == far.y ? vec3(0.0, -1.0, 0.0) : (best == far.x ? vec3(-sign(rd.x), 0.0, 0.0) : vec3(0.0, 0.0, -1.0));
		float cosi = abs(dot(rd, n));
		if (1.777 * (1.0 - cosi * cosi) < 1.0) {              // steep enough to leave the tank
			vec3 outside = best == far.y ? lamp_color * lamp * 0.9 : vec3(0.2, 0.21, 0.22);
			return seen + through * mix(fog, outside, keep);
		}
		known = dot(abs(n), abs(fold)) < 0.5;                // back and forth between two panes: not in the picture
		fold -= n;
		ro = hit + n * 0.0005;
		rd = reflect(rd, n);
	}
	return seen + through * fog;
}

void fragment() {
	vec3 pane = normalize(ln);
	vec3 n = -pane;                                // points into the water
	if (n.y > 0.5 || strength <= 0.0) { discard; }          // the floor is gravel
	vec3 d = normalize(lp - eye);
	if (n.y < -0.5) {                                       // the surface ripples, so its mirror shimmers
		vec2 p = lp.xz;
		if (wave_on > 0.0) {
			n.xz += (texture(wave_map, p / half_size.xz * 0.5 + 0.5).rg * 2.0 - 1.0) * 0.6 * wave_on;
		}
		float idle = 1.0 - 0.7 * wave_on;
		n.x += idle * (0.035 * sin(p.x * 41.0 + TIME * 2.1) + 0.03 * sin(p.y * 57.0 - TIME * 1.7 + p.x * 20.0));
		n.z += idle * (0.035 * sin(p.y * 47.0 - TIME * 1.9) + 0.03 * sin(p.x * 61.0 + TIME * 1.5));
		n = normalize(n);
	}
	float cosi = clamp(dot(d, -n), 0.0, 1.0);
	float s2 = 1.777 * (1.0 - cosi * cosi);                 // Snell, water (1.33) to air
	float f = 1.0;
	if (s2 < 1.0) {
		float cost = sqrt(1.0 - s2);
		float rs = (1.333 * cosi - cost) / (1.333 * cosi + cost);
		float rp = (cosi - 1.333 * cost) / (cosi + 1.333 * cost);
		f = 0.5 * (rs * rs + rp * rp);
	}
	f *= strength * 0.94 * (1.0 - murk * 0.5);
	if (f < 0.01) { discard; }
	ALBEDO = trace(lp + n * 0.0005, reflect(d, n), pane);
	ALPHA = f;
}
