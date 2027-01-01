shader_type spatial;
// Shafts of light in the water, seen on a few sheets that hang in the tank. The brightness of a shaft at any depth is
// what the ripples above it focus there (water_light), so it narrows on the way down and lands on its own bright patch
// on the gravel. Light in water is only visible where something scatters it: hardly at all in clean water, more with
// waste floating about, and mostly when you look towards the lamp.
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shaders/caustics.gdshaderinc"
global uniform float glare;
uniform vec4 color : source_color = vec4(1.0);
uniform float strength = 0.0;
uniform float surface_y = 1.0;
uniform float soft = 0.4;
uniform float murk = 0.0;
uniform vec4 chop = vec4(0.0);
uniform vec2 mid = vec2(0.0);          // the lamp, seen from above
uniform float reach = 0.4;             // depth of the water
varying vec3 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float depth = max(surface_y - wp.y, 0.0);
	// the light spreads from the lamp, so the shafts fan out a little
	vec2 from_mid = wp.xz - mid;
	vec2 q = mid + from_mid / (1.0 + 0.32 * depth / reach) + vec2(0.05, 0.02) * depth;
	float l = water_light(q * 0.62, (0.12 + depth) * 0.75, TIME * 0.6, soft + 0.25, choppy_at(q, chop), 4);
	// not everywhere at once: slow, wide swells make some shafts stand out and others fade
	float swell = 0.5 + 0.5 * sin(q.x * 9.0 + q.y * 5.0 + TIME * 0.21) * sin(q.x * 4.3 - q.y * 7.0 - TIME * 0.13);
	float shaft = smoothstep(0.85, 1.9, l) * mix(0.25, 1.5, swell) * smoothstep(0.0, 0.05, depth);
	vec3 look = normalize((INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz);
	float towards = clamp(look.y * 0.5 + 0.5, 0.0, 1.0);                  // looking up, into the light
	float phase = 0.55 + 1.5 * towards * towards * towards;
	float side = smoothstep(0.0, 0.1, UV.x) * smoothstep(1.0, 0.9, UV.x);
	float foot = smoothstep(1.0, 0.8, UV.y) * mix(1.0, 0.45, UV.y);
	ALBEDO = color.rgb * through_water(depth) * exp(-depth * murk * 3.0) * shaft * phase * side * foot * strength * mix(1.0, glare, 0.3);
}
