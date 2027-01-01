shader_type spatial;
// Corrugated cardboard: faint flutes, paper fibres, blotchy tone, darker scuffed edges.
// white = 1 makes an insulated white shipping box instead.
uniform vec4 color : source_color = vec4(0.72, 0.55, 0.35, 1.0);
uniform vec3 size = vec3(0.45, 0.32, 0.35);
uniform float white = 0.0;
varying vec3 lp;
varying vec3 ln;
void vertex() { lp = VERTEX; ln = NORMAL; }
float h1(vec2 p) { return fract(sin(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 uv = abs(ln.y) > 0.5 ? lp.xz : (abs(ln.x) > 0.5 ? lp.zy : lp.xy);
	float blotch = noise(uv * 6.0) * 0.6 + noise(uv * 18.0) * 0.4;
	float fib = h1(floor(uv * 900.0));
	float flute = 0.5 + 0.5 * sin(uv.x * 900.0);
	vec3 col = color.rgb * (0.9 + 0.15 * blotch) * (0.97 + 0.05 * fib) * (0.985 + 0.02 * flute);
	// edges: darker, scuffed, slightly crushed
	vec3 e = size * 0.5 - abs(lp);
	float edge = min(min(abs(ln.x) > 0.5 ? 9.0 : e.x, abs(ln.y) > 0.5 ? 9.0 : e.y), abs(ln.z) > 0.5 ? 9.0 : e.z);
	col *= mix(0.78, 1.0, smoothstep(0.0, 0.012, edge));
	col = mix(col, col * 1.15, (1.0 - smoothstep(0.0, 0.004, edge)) * step(0.6, noise(uv * 80.0)));
	if (white > 0.5) {
		col = vec3(0.93, 0.94, 0.95) * (0.96 + 0.04 * blotch) * mix(0.85, 1.0, smoothstep(0.0, 0.01, edge));
	}
	ALBEDO = col;
	ROUGHNESS = white > 0.5 ? 0.7 : 0.92;
	SPECULAR = 0.2;
}
