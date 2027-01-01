shader_type spatial;
// Aquarium gravel / sand: individual stones (Voronoi cells) with their own tone, rounded shading
// and dark gaps between them. Projected in world space so it never stretches.
global uniform float glare;
uniform vec4 color : source_color = vec4(0.66, 0.55, 0.38, 1.0);
uniform float grain = 0.008;      // stone size in metres
uniform float sandy = 0.0;        // 1 = fine sand: tiny grains, no gaps
uniform float dirt = 0.0;
uniform float mixed = 0.5;        // how much stone colours vary
uniform float surface_y = 1.0;      // height of the water above it (world)
uniform float lamp_soft = 0.4;
uniform vec4 chop = vec4(0.0);       // see caustics.gdshaderinc
uniform float caustic = 0.0;      // strength of the light ripples (0 when the tank light is off)
uniform vec3 heat_pos = vec3(0.0); // a heater that's on warms the stones around it (world position)
uniform vec3 heat_twin = vec3(1e4); // its reflection in the glass beside it, for the mirrored bed (fish_mirror.gd)
uniform float heat = 0.0;
uniform vec4 caustic_color : source_color = vec4(1.0);
#include "res://shaders/caustics.gdshaderinc"
#include "res://shaders/waves.gdshaderinc"

uniform sampler2D hmap : filter_linear, repeat_disable, hint_default_black;   // hollows and mounds (metres)
uniform vec2 half_size = vec2(0.5);
uniform float bumpy = 0.0;
uniform float loose = 0.0;           // 1 = real stones lie on it and stand against the glass

uniform float deep = 0.0;            // 1 = real stones cover it completely: only shadow shows between them

varying vec3 wp;
varying vec3 wn;

void vertex() {
	VERTEX.xz -= sign(VERTEX.xz) * step(half_size - 0.001, abs(VERTEX.xz)) * 0.0055 * loose * bumpy * (1.0 - sandy);     // room for the stones at the glass
	if (bumpy > 0.5 && VERTEX.y > 0.0) {
		vec2 uv = VERTEX.xz / half_size * 0.5 + 0.5;
		VERTEX.y += textureLod(hmap, uv, 0.0).r - 0.001 - deep * (1.0 - sandy) * grain * 1.1;     // out of sight below the real stones
		if (NORMAL.y > 0.5) {
			vec2 e = vec2(0.01) / half_size * 0.5;
			float dx = textureLod(hmap, uv + vec2(e.x, 0.0), 0.0).r - textureLod(hmap, uv - vec2(e.x, 0.0), 0.0).r;
			float dz = textureLod(hmap, uv + vec2(0.0, e.y), 0.0).r - textureLod(hmap, uv - vec2(0.0, e.y), 0.0).r;
			NORMAL = normalize(vec3(-dx / 0.02, 1.0, -dz / 0.02));
		}
	}
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec2 h2(vec2 p) {
	p = vec2(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1, round(dot(p, vec2(269.5, 183.3)) * 10.0) * 0.1);
	return fract(sin(p) * 43758.5453);
}
float h1(vec2 p) {
	return fract(sin(round(dot(p, vec2(41.3, 289.1)) * 10.0) * 0.1) * 15731.743);
}

void fragment() {
	vec2 uv = abs(wn.y) > 0.5 ? wp.xz : (abs(wn.x) > 0.5 ? wp.zy : wp.xy);
	vec2 p = uv / (grain * mix(1.3, 1.0, sandy));
	vec2 ip = floor(p);
	vec2 fp = fract(p);
	// rounded stones lying on each other, not tiles: every one its own size, shape, turn and colour; the highest shows
	float top = -1.0;
	vec2 cell = vec2(0.0);
	vec2 lean = vec2(0.0);
	float second = -1.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			for (int lay = 0; lay < 2; lay++) {
				vec2 g = vec2(float(x), float(y));
				vec2 id = ip + g + float(lay) * 57.0;
				vec2 o = h2(id);
				float turn = h1(id + 3.0) * 6.283;
				vec2 v = g + o - fp;
				v = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * v;
				vec2 size = mix(vec2(0.5, 0.42), vec2(0.95, 0.72), h1(id + 5.0));
				vec2 q = v / size;
				float hgt = 1.0 - dot(q, q);
				if (hgt <= 0.0) continue;
				hgt = sqrt(hgt) * (0.7 + 0.3 * size.x) + 0.35 * h1(id + 11.0) - (lay == 1 ? 0.3 : 0.0);
				if (hgt > top) {
					second = top;
					top = hgt;
					cell = id;
					lean = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn))) * (q / size);
				} else {
					second = max(second, hgt);
				}
			}
		}
	}
	float r = h1(cell);
	float r2 = h1(cell + 17.0);
	vec3 col = color.rgb * (1.0 - mixed * 0.45 + mixed * 0.75 * r);
	col = mix(col, col * vec3(1.12, 0.96, 0.84), mixed * step(0.6, r2));     // warm stones
	col = mix(col, col * vec3(0.88, 0.95, 1.08), mixed * step(r2, 0.2));     // cool stones
	col = mix(col, vec3(dot(col, vec3(0.3, 0.59, 0.11))) * vec3(1.03, 1.0, 0.95), mixed * 0.75 * h1(cell + 29.0) * (1.0 - sandy));      // greyer ones among them
	float stone = smoothstep(-0.4, 0.75, top);
	float under = mix(0.5, 1.0, smoothstep(0.0, 0.2, top - second));       // a soft shade where one lies on another
	vec3 gravel = col * mix(0.5, 1.12, stone) * under * (0.8 + 0.4 * fract(r2 * 5.3)) * (0.93 + 0.14 * h1(floor(uv / 0.0009)));
	float near_by = clamp(1.6 - length(fwidth(uv / grain)) * 1.6, 0.0, 1.0);
	if (sandy < 0.5 && top > 0.0) {
		vec3 bump = normalize(wn - (abs(wn.y) > 0.5 ? vec3(lean.x, 0.0, lean.y) : (abs(wn.z) > 0.5 ? vec3(lean.x, lean.y, 0.0) : vec3(0.0, lean.y, lean.x))) * 0.55 * near_by);
		NORMAL = normalize((VIEW_MATRIX * vec4(bump, 0.0)).xyz);
	}
	// sand: a fine speckle instead of stones
	float sp = h1(floor(uv / 0.0012));
	float sp2 = h1(floor(uv / 0.0021) + 9.0);
	vec3 sand = color.rgb * vec3(1.03, 0.97, 0.87) * (0.8 + 0.26 * sp) * (0.95 + 0.1 * r);
	vec2 gp = fract(uv / 0.0021) - 0.5;
	sand *= mix(1.0, 0.86, step(0.93, sp2) * smoothstep(0.45, 0.2, length(gp)));      // a few darker grains
	col = mix(gravel, sand, sandy);
	col = mix(col, vec3(0.25, 0.3, 0.1), dirt * 0.5);
	if (loose > 0.0) {
		col = mix(col, mix(max(col, color.rgb * 0.3) * 0.62, col * 0.6, sandy), loose);     // the packed layer under the loose stones
	}
	if (deep > 0.5 && wn.y > 0.5) {
		if (sandy < 0.5) {
			col = color.rgb * 0.16;
		} else {
			// sand seen from very close: every grain a rounded little stone of its own
			vec2 q = uv / 0.00135;
			vec2 iq = floor(q);
			vec2 fq = fract(q);
			float a1 = 8.0;
			vec2 to = vec2(0.0);
			vec2 id = vec2(0.0);
			for (int y = -1; y <= 1; y++) {
				for (int x = -1; x <= 1; x++) {
					vec2 g = vec2(float(x), float(y));
					vec2 v = g + 0.1 + 0.8 * h2(iq + g) - fq;
					float d = dot(v, v) / (0.6 + 0.6 * h1(iq + g + 3.0));
					if (d < a1) { a1 = d; to = v; id = iq + g; }
				}
			}
			float far = clamp(length(fwidth(q)) * 1.1 - 0.35, 0.0, 1.0);      // too small to see: no shimmer
			float t1 = h1(id);
			float t2 = h1(id + 31.0);
			vec3 gc = color.rgb * vec3(1.03, 0.97, 0.87) * (0.55 + 0.5 * t1);
			gc = mix(gc, vec3(0.38, 0.27, 0.18), step(1.0 - 0.13 * mixed, t2) * 0.75);      // rust and dark minerals
			gc = mix(gc, gc * vec3(1.05, 0.8, 0.6), step(0.8, fract(t2 * 7.0)) * mixed * 0.6);
			gc = mix(gc, vec3(0.95, 0.93, 0.88), step(t2, 0.12) * 0.5);
			gc *= mix(1.0, 0.45, smoothstep(0.12, 0.75, a1));
			gc = mix(gc, vec3(0.25, 0.3, 0.1), dirt * 0.5) * 0.56;
			col = mix(gc, col, far);
			vec3 up = normalize(wn + vec3(-to.x, 0.0, -to.y) * 1.1 * (1.0 - far));
			NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
		}
	}
	if (sandy > 0.5) col *= 0.82;          // pale sand under a strong lamp: keep its colour
	ALBEDO = col;
	ROUGHNESS = mix(0.55 + 0.4 * (1.0 - stone), 0.9, sandy);
	SPECULAR = mix(0.35, 0.08, loose);
	if (heat > 0.0) {
		float hd = min(length((wp - heat_pos) * vec3(1.0, 0.35, 1.0)), length((wp - heat_twin) * vec3(1.0, 0.35, 1.0)));
		EMISSION += (col + 0.06) * vec3(1.0, 0.33, 0.09) * heat * pow(clamp(1.0 - hd / 0.42, 0.0, 1.0), 1.7);
	}
	// light rippling across the bottom from the tank light above the moving surface
	if (caustic > 0.0) {
		float dim;
		float c = caustics(wp.xz, surface_y - wp.y, TIME, lamp_soft + dirt * 0.6, chop, dim) * (1.0 - 0.45 * wave_on) + wave_light(wp) * 0.8;
		ALBEDO *= 1.0 - dim * min(caustic * 1.6, 1.0) * (1.0 - dirt * 0.7);
		// part of the colour, not a glow of its own: no light gets to where a leaf throws its shadow
		ALBEDO += min(col * caustic_color.rgb * c * caustic * (1.0 - dirt * 0.7) * mix(1.0, glare, 0.9 * clamp(c, 0.0, 1.0)), vec3(0.35 * glare));
	}
}
