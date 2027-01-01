shader_type spatial;
render_mode cull_disabled;
// Brown kraft paper: fine fibres and flecks, soft vertical creases, darker on the inside.
// UV is in metres (x = around the bag, y = up).
uniform vec4 color : source_color = vec4(0.66, 0.5, 0.33, 1.0);
uniform vec3 size = vec3(0.2, 0.24, 0.3);

float hash(vec2 p) { return fract(sin(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = UV;
	float close = 1.0 - smoothstep(1.5, 4.0, -VERTEX.z);     // fine detail only where it can be seen cleanly
	float fibre = vnoise(p * vec2(700.0, 420.0)) - 0.5;
	float fleck = smoothstep(0.93, 1.0, vnoise(p * 420.0));
	float blotch = vnoise(p * 28.0) - 0.5;
	// crumple: ridges where two noise fields cross
	float cr = abs(vnoise(p * vec2(34.0, 22.0) + 3.7) - 0.5) + abs(vnoise(p * vec2(18.0, 40.0) + 9.1) - 0.5);
	float ridge = 1.0 - smoothstep(0.0, 0.16, cr);
	vec3 c = color.rgb * (1.0 + 0.06 * blotch + (0.07 * fibre - 0.1 * fleck) * close + 0.045 * ridge);
	// the bottom gets folded: a crease a few centimetres up, and shading toward the base
	c *= 1.0 - 0.14 * (1.0 - smoothstep(0.0, 0.003, abs(p.y - size.y * 0.2)));
	c *= mix(0.86, 1.0, smoothstep(0.0, 0.05, p.y));
	if (!FRONT_FACING) {
		c *= mix(0.42, 0.85, smoothstep(0.0, size.y, p.y));  // dark down inside the bag
	}
	ALBEDO = c;
	ROUGHNESS = 0.93;
	SPECULAR = 0.2;
}
