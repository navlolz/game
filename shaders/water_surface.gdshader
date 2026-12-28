shader_type spatial;
// Water surface. Close by it is the simulated water: its slopes mirror the lamp and the ceiling as water does
// (hardly at all looking straight down, fully at a glance). From afar, simple ripples from the filter do.
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform vec2 src = vec2(0.8, 0.1);      // outflow position in UV space
uniform vec2 size = vec2(1.0, 0.5);     // surface size in metres (for round ripples)
uniform vec2 flow = vec2(0.0, 1.0);     // current direction (UV space)
uniform float strength = 1.0;           // 0 = still water
uniform vec3 lamp_col = vec3(1.0);
uniform float lamp = 1.0;               // 0 = light off
uniform float lid = 1.0;                // 1 = the hood is closed: nothing but hood and lamp above the water
uniform vec4 lamp_box = vec4(0.4, 0.06, 0.2, 0.0);     // half length, half width, height above the water, z
#include "res://shaders/waves.gdshaderinc"
varying vec3 lp;
varying flat vec3 eye;

void vertex() {
	if (wave_on > 0.0) {
		VERTEX.z += (textureLod(wave_map, UV, 0.0).b * 2.0 - 1.0) * 0.012 * wave_on;
	}
	lp = VERTEX;
	eye = (inverse(MODEL_MATRIX) * INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}

void fragment() {
	float far_a = 0.0;
	if (wave_on < 1.0) {
		vec2 p = UV * size;
		float d = distance(p, src * size);
		float rings = sin(d * 90.0 - TIME * 9.0) * exp(-d * 5.0);
		float waves = sin(dot(p, normalize(flow)) * 55.0 - TIME * 5.0 + sin(p.x * 13.0 + p.y * 7.0) * 1.5);
		float calm = sin(p.x * 23.0 + TIME * 0.9) * sin(p.y * 29.0 - TIME * 0.7);
		far_a = max(rings, 0.0) * 0.45 * strength + max(waves, 0.0) * 0.10 * strength * exp(-d * 1.2) + max(calm, 0.0) * 0.05
			+ smoothstep(0.06, 0.0, d) * 0.35 * strength;
	}
	vec3 col = vec3(0.92, 0.97, 1.0);
	float a = clamp(far_a, 0.0, 0.6);
	if (wave_on > 0.0) {
		vec4 w = texture(wave_map, UV);
		vec2 sl = (w.rg * 2.0 - 1.0) * 0.6;
		// surface axes: x along the tank, y to the back, z up
		vec3 n = normalize(vec3(-sl.x, sl.y, 1.0));
		vec3 v = normalize(lp - eye);
		float above = step(0.0, -v.z);
		float cosi = clamp(abs(dot(v, n)), 0.0, 1.0);
		float f = 0.02 + 0.98 * pow(1.0 - cosi, 5.0);
		vec3 rd = reflect(v, n);
		// does the mirrored ray meet the lamp?
		vec2 hit = lp.xy + rd.xy / max(rd.z, 0.02) * lamp_box.z - vec2(0.0, lamp_box.w);
		vec2 off = abs(hit) - lamp_box.xy;
		float in_lamp = smoothstep(0.03, -0.015, off.x) * smoothstep(0.03, -0.015, off.y) * step(0.02, rd.z);
		vec3 room = mix(vec3(0.16, 0.17, 0.2), vec3(0.45, 0.48, 0.55), clamp(rd.z, 0.0, 1.0));
		// the shop's own ceiling lights, further up
		vec2 up = (lp.xy + rd.xy / max(rd.z, 0.05) * 1.5) / vec2(1.1, 0.8);
		vec2 cell = abs(fract(up) - 0.5);
		float tubes = smoothstep(0.3, 0.12, cell.x) * smoothstep(0.24, 0.1, cell.y) * step(0.05, rd.z) * (1.0 - lid);
		room = mix(room, vec3(0.035, 0.04, 0.05), lid);
		room += vec3(0.55, 0.62, 0.75) * tubes;
		vec3 near_c = mix(room, lamp_col * 1.5, in_lamp * lamp);
		// a mirrored lamp is so much brighter than the water that even two percent of it shows
		float near_a = clamp(f + in_lamp * lamp * (0.1 + f) + min(length(sl) * 0.9, 0.22) + tubes * 0.05, 0.0, 0.92);
		// from below: only the glitter where a slope throws the lamp towards you
		float glit = smoothstep(0.1, 0.45, 0.5 - w.a + length(sl) * 0.35) * lamp;
		near_c = mix(lamp_col * 1.2, near_c, above);
		near_a = mix(glit * 0.45, near_a, above);
		col = mix(col, near_c, wave_on);
		a = mix(a, near_a, wave_on);
	}
	ALBEDO = col;
	ALPHA = a;
}
