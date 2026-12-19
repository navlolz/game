shader_type spatial;
// A raindrop hitting the ground: a quick bright splash in the middle, then a ring that spreads and
// fades. Each splash snaps to the ground height (the road sits a little lower than the sidewalks).
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.8, 0.84, 0.9);
uniform float brightness = 0.6;
uniform float density = 1.0;
varying float ph;

void vertex() {
	ph = INSTANCE_CUSTOM.y;
	vec3 c = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float keep = step(fract(sin(float(INSTANCE_ID) * 78.233) * 43758.5453), density);
	float gy = (c.z > 11.15 && c.z < 19.85) ? -0.112 : 0.027;
	vec3 w = vec3(c.x + VERTEX.x, gy, c.z + VERTEX.z);
	// the centre splash jumps up a little
	w.y += (1.0 - length(VERTEX.xz) / 0.08) * 0.03 * sin(clamp(ph * 6.0, 0.0, 3.14159));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0) * keep;
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = length(d);
	float rad = 0.12 + ph * 0.85;
	float ring = smoothstep(0.09, 0.0, abs(r - rad)) * (1.0 - ph) * 0.55;
	float burst = smoothstep(0.35, 0.0, r) * (1.0 - smoothstep(0.0, 0.25, ph)) * 0.8;
	ALBEDO = tint * brightness;
	ALPHA = clamp(ring + burst, 0.0, 1.0) * 0.6;
}
