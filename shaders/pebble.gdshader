shader_type spatial;
// Loose stones and sand grains on top of the gravel bed. Same light ripples, dirt and heater glow as the
// bed underneath; they shrink away at a distance, where the bed's own texture takes over.
uniform float grow = 1.0;
uniform float dirt = 0.0;
uniform float caustic = 0.0;
uniform vec4 caustic_color : source_color = vec4(1.0);
uniform vec3 heat_pos = vec3(0.0);
uniform float heat = 0.0;
uniform float sandy = 0.0;
uniform float gloss = 0.0;
uniform float under = 0.0;           // 1 = the packed layer below: follows the height of the bed
uniform sampler2D hmap : filter_linear, repeat_disable, hint_default_black;
#include "res://shaders/caustics.gdshaderinc"
varying vec3 wp;
varying vec3 tone;

void vertex() {
	VERTEX *= grow;
	if (under > 0.5) {
		VERTEX.y += textureLod(hmap, INSTANCE_CUSTOM.xy, 0.0).r * INSTANCE_CUSTOM.z;
	}
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tone = COLOR.rgb * mix(mix(0.62, 0.97, sandy), 1.0, smoothstep(-0.8, 0.5, (MODEL_NORMAL_MATRIX * NORMAL).y)) * mix(1.0, 0.6, under);     // darker down between the stones
}

void fragment() {
	vec3 col = mix(tone, vec3(0.25, 0.3, 0.1), dirt * 0.5);
	col *= mix(0.68, 0.62, sandy);          // looked at from above under the lamp: keep the colour, no glare
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.55, 0.2, gloss), 0.9, sandy);
	SPECULAR = 0.35;
	if (heat > 0.0) {
		float hd = length((wp - heat_pos) * vec3(1.0, 0.35, 1.0));
		EMISSION += (col + 0.06) * vec3(1.0, 0.33, 0.09) * heat * pow(clamp(1.0 - hd / 0.42, 0.0, 1.0), 1.7);
	}
	if (caustic > 0.0) {
		float c = caustics(wp.xz * 9.0, TIME * 0.9);
		EMISSION += min(col * caustic_color.rgb * c * caustic * (1.0 - dirt * 0.7), vec3(0.35));
	}
}
