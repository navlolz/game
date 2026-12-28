shader_type canvas_item;
// A picture with round corners (the phone's wallpaper), a little darker above so white letters read well.
uniform vec2 size = vec2(380.0, 800.0);
uniform float rad = 45.0;
uniform float dim = 0.0;
uniform float shade = 0.0;
void fragment() {
	vec2 q = abs((UV - 0.5) * size) - size * 0.5 + rad;
	float d = length(max(q, 0.0)) - rad;
	vec4 c = texture(TEXTURE, UV);
	c.rgb *= mix(1.0 - shade, 1.0, smoothstep(0.0, 0.3, UV.y)) * (1.0 - dim);
	c.a = clamp(0.5 - d, 0.0, 1.0);
	COLOR = c;
}
