shader_type spatial;
// Store floor. mode 0 = checkerboard tiles, 1 = wood planks, 2 = single-colour tiles with grout lines.
uniform vec4 a : source_color = vec4(0.78, 0.78, 0.76, 1.0);
uniform vec4 b : source_color = vec4(0.55, 0.62, 0.66, 1.0);
uniform float tile = 1.0;
uniform int mode = 0;
varying vec3 wp;
float hash(vec2 p) { return fract(sin(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1) * 43758.5453); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 uv = wp.xz / tile;
	vec3 col;
	float rough = 0.35;
	if (mode == 1) {
		// planks run along x: each row is offset, each plank gets its own shade and some grain
		float row = floor(uv.y);
		float plank_len = 6.0;
		float u = uv.x / plank_len + hash(vec2(row, 3.0));
		float id = floor(u);
		float h = hash(vec2(id, row));
		col = mix(a.rgb, b.rgb, h);
		float grain = sin(uv.y * 40.0 + sin(uv.x * 2.5 + h * 10.0) * 2.0) * 0.5 + 0.5;
		col *= 0.9 + grain * 0.12;
		float seam = step(0.96, fract(uv.y)) + step(0.995, fract(u));
		col = mix(col, col * 0.45, clamp(seam, 0.0, 1.0));
		rough = 0.55;
	} else {
		vec2 c = floor(uv);
		vec2 f = fract(uv);
		float k = mode == 0 ? mod(c.x + c.y, 2.0) : hash(c);
		col = mix(a.rgb, b.rgb, k);
		float grout = step(0.97, max(f.x, f.y));
		col = mix(col, vec3(0.5), grout * 0.5);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
}
