shader_type canvas_item;
// The computer's wallpaper: a photo of the store's aquarium with light playing through the water (the fish swim in desk_tank.gd).
uniform float night = 0.0;
void fragment() {
	float t = TIME;
	vec2 uv = UV;
	float deep = smoothstep(0.86, 0.2, UV.y);
	uv.x += sin(UV.y * 7.0 + t * 0.7) * 0.0022 * deep;               // plants stir
	vec3 c = texture(TEXTURE, uv).rgb;
	float a = UV.x * 1.78 + UV.y * 0.42;
	float ray = sin(a * 9.0 + t * 0.17) * sin(a * 23.0 - t * 0.11) + 0.5 * sin(a * 41.0 + t * 0.23);
	c += vec3(0.5, 0.8, 0.85) * max(ray, 0.0) * 0.11 * (1.0 - UV.y);
	c = mix(c, c * vec3(0.3, 0.42, 0.72), night * 0.8);
	COLOR = vec4(c, 1.0);
}
