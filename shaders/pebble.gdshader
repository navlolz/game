shader_type spatial;
// Loose stones and sand grains on top of the gravel bed. No two are alike: each one is bent out of a ball by its own
// number, chipped flat in places, and has its own minerals. Same light ripples, dirt and heater glow as the bed
// underneath; they shrink away at a distance, where the bed's own texture takes over.
global uniform float glare;
uniform float grow = 1.0;
uniform float dirt = 0.0;
uniform float surface_y = 1.0;      // height of the water above it (world)
uniform float lamp_soft = 0.4;
uniform vec4 chop = vec4(0.0);       // see caustics.gdshaderinc
uniform float caustic = 0.0;
uniform vec4 caustic_color : source_color = vec4(1.0);
uniform vec3 heat_pos = vec3(0.0);
uniform vec3 heat_twin = vec3(1e4); // its reflection in the glass beside it, for the mirrored bed (fish_mirror.gd)
uniform float heat = 0.0;
uniform float sandy = 0.0;
uniform float gloss = 0.0;
uniform sampler2D rock : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;     // scans of real stone: granite, smooth, rough
uniform int make = 0;                // 0 river gravel, 1 coated gravel, 2 crushed coral, 3 baked soil, 4 sand
uniform float under = 0.0;           // 1 = the packed layer below: follows the height of the bed
uniform sampler2D hmap : filter_linear, repeat_disable, hint_default_black;
#include "res://shaders/caustics.gdshaderinc"
#include "res://shaders/waves.gdshaderinc"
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
		float bend = make == 3 ? 0.09 : (make == 2 ? 0.2 : 0.13);
		vec3 k1 = (id - 0.5) * 3.6;
		vec3 k2 = (id.yzx - 0.5) * 6.5;
		float a1 = dot(n, k1) + id.x * 6.28;
		float a2 = dot(n, k2) + id.y * 6.28;
		float r = 1.0 + bend * sin(a1) + bend * 0.5 * sin(a2);
		vec3 g = bend * cos(a1) * k1 + bend * 0.5 * cos(a2) * k2;
		vec3 nn = normalize(n * r - (g - n * dot(g, n)));
		// broken faces with worn edges: a stone is a lump that lost its corners, never a ball
		int cuts = make == 2 ? 7 : (make == 3 ? 3 : 6);
		float worn = make == 2 ? 0.05 : (make == 3 ? 0.16 : 0.13);
		for (int i = 0; i < cuts; i++) {
			vec3 c = normalize(h3(id.x * 91.0 + id.z * 37.0 + float(i) * 5.3) - 0.5);
			float cut = (make == 3 ? 0.82 : 0.6) + 0.22 * fract(id.y * 13.0 + float(i) * 0.37);
			float over = dot(n * r, c) - cut;
			float k = smoothstep(-worn, worn, over);
			if (k > 0.0) {
				float flat_r = cut / max(dot(n, c), 0.2);
				r = mix(r, min(r, flat_r), k);
				nn = normalize(mix(nn, c, k * 0.92));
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
	// light only reaches down so far between the stones: sides fall off into shadow, tops stand in the light
	float up = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
	float open = smoothstep(-0.55, 0.85, up);
	tone = COLOR.rgb * mix(mix(0.1 + 0.95 * open, 0.97 + 0.03 * open, sandy), (make == 2 ? 0.2 : 0.05) + 0.32 * open, under);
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
		// real stone, projected from three sides (every pebble gets its own piece of it)
		float big = noise(q * 1.5);
		vec3 side = pow(abs(normalize(op + vec3(1e-5))) + 1e-4, vec3(4.0));
		side /= side.x + side.y + side.z;
		vec3 t = q * (make == 3 ? 0.3 : 0.2);
		vec3 scan = texture(rock, t.zy).rgb * side.x + texture(rock, t.xz).rgb * side.y + texture(rock, t.xy).rgb * side.z;
		vec3 c = col;
		float bump = 0.0;
		if (make == 0) {
			float sort = fract(id.x * 5.0);
			float d = sort < 0.35 ? scan.r : (sort < 0.75 ? scan.g : scan.b);
			c *= (0.35 + 1.3 * d) * (0.82 + 0.36 * big);
			c = mix(c, c * vec3(1.12, 0.94, 0.78), smoothstep(0.45, 0.8, noise(q * 2.7)) * 0.5);     // rusty stains
			if (sort > 0.6 && sort < 0.72) {              // one white quartz vein
				float vein = abs(dot(op, normalize(id.zxy - 0.5)) + (big - 0.5) * 0.4 - 0.1);
				c = mix(c, vec3(0.7, 0.66, 0.6), smoothstep(0.09, 0.02, vein) * 0.65);
			}
			rough = sort < 0.75 ? 0.45 : 0.7;
			bump = d * 0.8;
		} else if (make == 1) {                      // a coat of paint: evens the stone out, thin on some edges
			c *= (0.72 + 0.56 * scan.g) * (0.86 + 0.24 * big);
			c = mix(c, vec3(0.5, 0.46, 0.4) * (0.4 + scan.r), smoothstep(0.62, 0.8, noise(q * 3.4)) * 0.45 * step(0.6, id.y));
			bump = scan.g * 0.4;
		} else if (make == 2) {                      // coral skeleton: chalky, with shallow pores
			float pore = smoothstep(0.4, 0.16, noise(q * 6.5));
			c *= (0.55 + 0.8 * scan.b) * (0.85 + 0.25 * big);
			c *= mix(vec3(1.0), vec3(0.74, 0.66, 0.57), pore);
			c = mix(c, c * vec3(1.03, 0.8, 0.72), step(0.88, id.z) * 0.6);     // a pink piece now and then
			bump = scan.b * 0.55 - pore * 0.4;
			rough = 0.95;
		} else if (make == 3) {                      // baked mud: crumbly and dead matt
			c *= vec3(0.8, 0.8, 0.86) * (0.05 + 1.35 * scan.b) * (0.8 + 0.4 * big);
			bump = scan.b * 1.3;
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
		NORMAL = normalize(max(abs(det), 1e-9) * NORMAL - grad * 0.42 * see);
	}
	col = mix(col, vec3(0.25, 0.3, 0.1), dirt * 0.5);
	col *= mix(0.68, 0.62, sandy);          // looked at from above under the lamp: keep the colour, no glare
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = make == 3 ? 0.1 : 0.35;
	if (heat > 0.0) {
		float hd = min(length((wp - heat_pos) * vec3(1.0, 0.35, 1.0)), length((wp - heat_twin) * vec3(1.0, 0.35, 1.0)));
		EMISSION += (col + 0.06) * vec3(1.0, 0.33, 0.09) * heat * pow(clamp(1.0 - hd / 0.42, 0.0, 1.0), 1.7);
	}
	if (caustic > 0.0) {
		float dim;
		float c = caustics(wp.xz, surface_y - wp.y, TIME, lamp_soft + dirt * 0.6, chop, dim) * (1.0 - 0.45 * wave_on) + wave_light(wp) * 0.8;
		ALBEDO *= 1.0 - dim * min(caustic * 1.6, 1.0) * (1.0 - dirt * 0.7);
		// part of the colour, not a glow of its own: no light gets to where a leaf throws its shadow
		ALBEDO += min(col * caustic_color.rgb * c * caustic * (1.0 - dirt * 0.7) * mix(1.0, glare, 0.9 * clamp(c, 0.0, 1.0)), vec3(0.35 * glare));
	}
}
