shader_type spatial;
// Metal pegboard back panel: powder-coated sheet with a regular grid of punched holes.
// The holes fade to an even tone once they're too small on screen to draw cleanly, so the
// board doesn't shimmer as you walk past.
uniform vec4 color : source_color = vec4(0.88, 0.9, 0.92, 1.0);
varying vec3 lp;
varying vec3 ln;
void vertex() { lp = VERTEX; ln = NORMAL; }
void fragment() {
	vec2 q = lp.xy / 0.025;
	vec2 g = fract(q) - 0.5;
	float px = max(length(fwidth(q)), 1e-4);            // grid cells per pixel
	float d = length(g);
	float hole = 1.0 - smoothstep(0.17 - px, 0.17 + px, d);
	float far = smoothstep(0.12, 0.35, px);              // holes only a pixel or two wide
	hole = mix(hole, 0.09, far);                         // ...blend to their average darkness
	hole *= step(0.9, abs(ln.z));                        // holes only on the faces, never the thin edges
	hole *= smoothstep(0.15, 0.45, abs(dot(normalize(NORMAL), normalize(VIEW))));   // and fade when seen edge-on
	vec3 c = color.rgb;
	ALBEDO = mix(c, vec3(0.08, 0.08, 0.09), hole);
	ROUGHNESS = mix(0.45, 1.0, hole);
	METALLIC = 0.3;
}
