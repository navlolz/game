shader_type canvas_item;
// Liquid glass: what is behind, softly blurred and tinted, bent at the round edge like a thick pane, with light on the rim.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec4 tint = vec4(0.1, 0.12, 0.16, 0.5);
uniform vec2 size = vec2(100.0, 40.0);
uniform float rad = 20.0;
uniform float blur = 3.2;
uniform float bend = 14.0;
varying vec2 p;
void vertex() { p = VERTEX; }
float box(vec2 q, vec2 h, float r) {
	vec2 d = abs(q) - h + r;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
}
void fragment() {
	vec2 h = size * 0.5;
	float r = min(rad, min(h.x, h.y));
	vec2 q = p - h;
	float d = box(q, h, r);
	vec2 n = vec2(box(q + vec2(1.0, 0.0), h, r) - box(q - vec2(1.0, 0.0), h, r), box(q + vec2(0.0, 1.0), h, r) - box(q - vec2(0.0, 1.0), h, r));
	n /= max(length(n), 0.001);
	float edge = clamp(1.0 + d / min(18.0, r), 0.0, 1.0);
	vec2 uv = SCREEN_UV - n * edge * edge * bend * SCREEN_PIXEL_SIZE;
	vec3 c = vec3(0.0);
	float w = exp2(blur) * 0.9;
	for (int i = 0; i < 6; i++) {
		float a = float(i) * 1.0472;
		c += textureLod(screen, uv + vec2(cos(a), sin(a)) * w * SCREEN_PIXEL_SIZE, blur).rgb;
	}
	c /= 6.0;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(vec3(l), c, 1.25);
	c = mix(c, tint.rgb, tint.a);
	float lit = abs(dot(n, vec2(-0.45, -0.89)));
	float rim = smoothstep(2.2, 0.4, -d);
	c += rim * (0.1 + 0.38 * lit * lit) + edge * edge * edge * 0.05 * lit;
	c += (1.0 - p.y / size.y) * 0.025;
	float inside = clamp(0.5 - d, 0.0, 1.0);
	COLOR = mix(vec4(COLOR.rgb * 0.0, COLOR.a), vec4(c, 1.0), inside);
	if (d > 0.5 && COLOR.a > 0.6) COLOR.a = 0.0;
}
