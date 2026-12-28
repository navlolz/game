// The live water surface above this spot (see water_sim.gd): slope in RG, height in B, curvature in A.
uniform sampler2D wave_map : filter_linear, repeat_disable, hint_default_transparent;
uniform vec4 wave_at = vec4(0.0, 0.0, 1.0, 0.0);      // the tank's middle (world x, z) and how it is turned (cos, sin)
uniform vec2 wave_size = vec2(1.0);
uniform float wave_on = 0.0;
// Crests work as lenses: they gather the lamp's light into bright lines on the bottom, troughs spread it out.
float wave_light(vec3 at) {
	if (wave_on <= 0.0) { return 0.0; }
	vec2 d = at.xz - wave_at.xy;
	vec2 uv = vec2(d.x * wave_at.z - d.y * wave_at.w, d.x * wave_at.w + d.y * wave_at.z) / wave_size + 0.5;
	float bend = 0.5 - texture(wave_map, uv).a;
	return smoothstep(0.012, 0.24, bend) * wave_on;
}
