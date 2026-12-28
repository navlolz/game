shader_type canvas_item;
// A fish's photo (nose to the left) swimming: the body sways a little, the tail a lot.
uniform float phase = 0.0;
uniform float amount = 0.05;
uniform float dim = 0.0;
varying float shade;
void vertex() { }
void fragment() {
	float k = smoothstep(0.25, 1.0, UV.x);
	vec2 uv = UV;
	uv.x = 0.5 + (uv.x - 0.5) * (1.0 + 0.08 * k * sin(phase));       // the tail swings towards us and away
	uv.y += sin(phase - UV.x * 3.2) * amount * k;
	vec4 c = texture(TEXTURE, uv);
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) c.a = 0.0;
	c.rgb = mix(c.rgb * 1.12, vec3(0.16, 0.42, 0.56), dim);
	COLOR = c;
}
