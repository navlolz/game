shader_type spatial;
// Falling / pouring water sheet: bright streaks scrolling along -V (downwards).
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform vec4 tint : source_color = vec4(0.82, 0.93, 1.0, 1.0);
uniform float speed = 2.2;
uniform float opacity = 0.55;

float hash(float n) { return fract(sin(n) * 43758.5453); }

void fragment() {
	float x = UV.x;
	float col = floor(x * 14.0);
	float off = hash(col) * 10.0;
	float sp = speed * (0.8 + hash(col + 3.0) * 0.5);
	float s = fract(UV.y * 3.0 - TIME * sp + off);
	float streak = smoothstep(0.0, 0.25, s) * smoothstep(1.0, 0.55, s);
	float edge = smoothstep(0.0, 0.12, x) * smoothstep(1.0, 0.88, x);
	float a = (0.35 + streak * 0.65) * edge * opacity;
	// thins out and breaks up towards the bottom
	a *= mix(1.0, 0.55, UV.y);
	ALBEDO = tint.rgb * (0.85 + streak * 0.4);
	ALPHA = clamp(a, 0.0, 1.0);
}
