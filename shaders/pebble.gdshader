shader_type spatial;
// Loose stones and sand grains on top of the gravel bed. No two are alike: each one is bent out of a ball by its own
// number, chipped flat in places, and has its own minerals. Same light ripples, dirt and heater glow as the bed
// underneath; they shrink away at a distance, where the bed's own texture takes over.
uniform float grow = 1.0;
uniform float dirt = 0.0;
uniform float caustic = 0.0;
uniform vec4 caustic_color : source_color = vec4(1.0);
uniform vec3 heat_pos = vec3(0.0);
uniform float heat = 0.0;
uniform float sandy = 0.0;
uniform float gloss = 0.0;
uniform int make = 0;                // 0 river gravel, 1 coated gravel, 2 crushed coral, 3 baked soil, 4 sand
uniform float under = 0.0;           // 1 = the packed layer below: follows the height of the bed
uniform sampler2D hmap : filter_linear, repeat_disable, hint_default_black;
#include "res://shaders/caustics.gdshaderinc"
varying vec3 wp;
varying vec3 tone;
varying vec3 op;                     // the spot on the stone
varying flat vec3 id;

vec3 h3(float n) {
	return fract(sin(vec3(n * 12.9898 + 1.3, n * 78.233 + 4.7, n * 37.719 + 9.1)) * 43758.5453);
}

void vertex() {
	id = h3(float(INSTANCE_ID % 4096) * 0.731 + under * 77.0);
	if (sandy < 0.5) {
		vec3 n = normalize(VERTEX);
		float bend = make == 3 ? 0.05 : (make == 2 ? 0.16 : 0.1);
		vec3 k1 = (id - 0.5) * 5.0;
		vec3 k2 = (id.yzx - 0.5) * 9.0;
		float a1 = dot(n, k1) + id.x * 6.28;
		float a2 = dot(n, k2) + id.y * 6.28;
		float r = 1.0 + bend * sin(a1) + bend * 0.55 * sin(a2);
		vec3 g = bend * cos(a1) * k1 + bend * 0.55 * cos(a2) * k2;
		vec3 nn = normalize(n * r - (g - n * dot(g, n)));
		// broken faces: many and sharp on crushed coral, few and worn on river stones, none on baked soil
		int cuts = make == 2 ? 5 : (make == 3 ? 0 : 3);
		for (int i = 0; i < cuts; i++) {
			vec3 c = normalize(h3(id.x * 91.0 + id.z * 37.0 + float(i) * 5.3) - 0.5);
			float reach = dot(n * r, c);
			float cut = make == 2 ? 0.66 : 0.78;
			if (reach > cut) {
				r *= mix(cut / reach, 1.0, make == 2 ? 0.0 : 0.25);
				nn = normalize(mix(nn, c, make == 2 ? 0.9 : 0.6));
			}
		}
		VERTEX = n * r;
		NORMAL = nn;
	}
	op = VERTEX;
	VERTEX *= grow;
	if (under > 0.5) {
		VERTEX.y += textureLod(hmap, INSTANCE_CUSTOM.xy, 0.0).r * INSTANCE_CUSTOM.z;
	}
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tone = COLOR.rgb * mix(mix(0.5, 0.97, sandy), 1.0, smoothstep(-0.8, 0.6, (MODEL_NORMAL_MATRIX * NORMAL).y)) * mix(1.0, 0.55, under);     // darker down between the stones
}

float hv(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hv(i), hv(i + vec3(1, 0, 0)), f.x), mix(hv(i + vec3(0, 1, 0)), hv(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hv(i + vec3(0, 0, 1)), hv(i + vec3(1, 0, 1)), f.x), mix(hv(i + vec3(0, 1, 1)), hv(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void fragment() {
	vec3 col = tone;
	float rough = mix(mix(0.5, 0.2, gloss), 0.9, sandy);
	float see = sandy > 0.5 ? 0.0 : 1.0 - smoothstep(0.12, 0.4, length(fwidth(op)));      // too small to see: no shimmer
	if (see > 0.01) {
		vec3 q = op + id * 20.0 + 20.0;
		float big = noise(q * 2.3);
		float fine = noise(q * 9.0);
		float grit = noise(q * 23.0);
		vec3 c = col;
		float bump = 0.0;
		if (make == 0) {
			if (id.x < 0.3) {                         // granite: light and dark crystals
				float flake = noise(q * vec3(13.0, 7.0, 10.0));
				c *= 0.84 + 0.32 * smoothstep(0.38, 0.55, fine);
				c = mix(c, c * 0.35, smoothstep(0.68, 0.8, flake) * (0.4 + 0.5 * id.y));
				c = mix(c, vec3(0.8, 0.76, 0.7), smoothstep(0.28, 0.18, fine) * 0.35);
			} else if (id.x < 0.6) {                  // layered stone, some with a white vein
				float lay = dot(op, normalize(id - 0.5)) * (4.0 + id.y * 8.0) + big * 2.0;
				c *= 0.84 + 0.3 * smoothstep(0.2, 0.8, sin(lay) * 0.5 + 0.5);
				float vein = abs(dot(op, normalize(id.zxy - 0.5)) + (big - 0.5) * 0.5 - 0.15);
				c = mix(c, vec3(0.88, 0.84, 0.78), smoothstep(0.07, 0.03, vein) * step(0.5, id.z) * 0.8);
			} else {                                  // quartz and flint: cloudy, smooth
				c *= 0.82 + 0.36 * big;
				rough = 0.36;
			}
			c *= 0.9 + 0.2 * grit;
			bump = fine * 0.3 + grit * 0.2;
		} else if (make == 1) {                      // a coat of paint: even, pooled in the dents, worn at a few edges
			c *= 0.9 + 0.2 * big;
			c = mix(c, vec3(0.55, 0.5, 0.44), smoothstep(0.8, 0.86, fine) * 0.35 * step(0.55, id.y));
			bump = big * 0.3 + fine * 0.1;
		} else if (make == 2) {                      // coral skeleton: chalky and full of little pores
			float pore = smoothstep(0.36, 0.2, noise(q * 11.0)) + smoothstep(0.3, 0.18, grit) * 0.5;
			c *= 0.9 + 0.2 * big;
			c = mix(c, c * vec3(0.76, 0.7, 0.62), clamp(pore, 0.0, 1.0));
			c = mix(c, c * vec3(1.05, 0.82, 0.74), step(0.86, id.z) * 0.6);     // a pink piece now and then
			bump = -pore * 0.7 + fine * 0.2;
			rough = 0.95;
		} else if (make == 3) {                      // baked mud: crumbly and dead matt
			c *= vec3(0.8, 0.8, 0.86) * (0.5 + 0.4 * fine + 0.2 * grit);
			c = mix(c, vec3(0.42, 0.3, 0.2), step(0.8, grit) * 0.35);
			bump = fine * 0.6 + grit * 0.7;
			rough = 1.0;
		}
		col = mix(col, c, see);
		// the little dents catch the light
		vec3 dx = dFdx(VERTEX);
		vec3 dy = dFdy(VERTEX);
		vec3 r1 = cross(dy, NORMAL);
		vec3 r2 = cross(NORMAL, dx);
		float det = dot(dx, r1);
		float size = length(fwidth(VERTEX)) / max(length(fwidth(op)), 0.0001);
		vec3 grad = sign(det) * (dFdx(bump) * r1 + dFdy(bump) * r2) * size;
		NORMAL = normalize(abs(det) * NORMAL - grad * 0.3 * see);
	}
	col = mix(col, vec3(0.25, 0.3, 0.1), dirt * 0.5);
	col *= mix(0.68, 0.62, sandy);          // looked at from above under the lamp: keep the colour, no glare
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = make == 3 ? 0.1 : 0.35;
	if (heat > 0.0) {
		float hd = length((wp - heat_pos) * vec3(1.0, 0.35, 1.0));
		EMISSION += (col + 0.06) * vec3(1.0, 0.33, 0.09) * heat * pow(clamp(1.0 - hd / 0.42, 0.0, 1.0), 1.7);
	}
	if (caustic > 0.0) {
		float c = caustics(wp.xz * 9.0, TIME * 0.9);
		EMISSION += min(col * caustic_color.rgb * c * caustic * (1.0 - dirt * 0.7), vec3(0.35));
	}
}
