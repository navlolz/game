shader_type spatial;
// Tree foliage: each quad is cut into a few leaf shapes (alpha scissor), shaded with varied greens,
// lit from behind, and moved by a soft breeze.
render_mode cull_disabled;
uniform vec4 base : source_color = vec4(0.22, 0.4, 0.14, 1.0);
varying vec3 wpos;
// one colour per leaf card: passed flat (not blended across the card), which also keeps some
// WebGL rasterisers from producing invalid values that showed up as white specks
varying flat vec3 card;
float h1(vec2 p) { return fract(sin(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1) * 43758.5453); }
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wpos = w;
	float b = sin(TIME * 1.3 + w.x * 0.7 + w.z * 0.5) * 0.5 + sin(TIME * 2.9 + w.y * 3.0) * 0.25;
	VERTEX += vec3(b * 0.03, b * 0.015, b * 0.02) * COLOR.r;
	card = clamp(COLOR.rgb, vec3(0.0), vec3(1.0));
}
void fragment() {
	// 2x2 leaves per card, each an almond shape with a midrib
	vec2 g = UV * 2.0;
	vec2 cell = floor(g);
	vec2 f = fract(g) - 0.5;
	float r = h1(cell + card.g * 13.0);
	float a = r * 6.283;
	f = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a))) * f;
	// soft, pixel-wide leaf edges (alpha-to-coverage) so the canopy doesn't sparkle as you move;
	// far away, where a leaf is only a pixel or two, the card is drawn solid instead of cut out
	float edge = abs(f.x) - 0.22 * (1.0 - pow(min(abs(f.y) * 2.2, 1.0), 1.6));
	float w = max(fwidth(edge), 0.001);
	float leaf = 1.0 - smoothstep(-w, w, edge);
	leaf *= 1.0 - smoothstep(0.45 - w, 0.45 + w, abs(f.y));
	leaf *= step(0.15, r + 0.2);
	float far = smoothstep(0.25, 0.6, length(fwidth(g)));
	leaf = mix(leaf, 1.0, far * 0.85);
	ALPHA = leaf;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	float tone = h1(cell * 3.1 + card.g * 7.0);
	vec3 col = base.rgb * (0.8 + 0.35 * tone);
	col = mix(col, vec3(0.45, 0.5, 0.18), step(0.85, tone) * 0.5);
	col *= 1.0 - 0.25 * (1.0 - smoothstep(0.0, 0.02, abs(f.x)));        // midrib
	col *= mix(0.55, 1.0, card.b);                                        // darker inside the canopy
	ALBEDO = col;
	ROUGHNESS = 0.85;
	SPECULAR = 0.15;   // waxy but not glittering
	BACKLIGHT = col * 0.6;
}
