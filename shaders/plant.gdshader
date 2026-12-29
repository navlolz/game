shader_type spatial;
render_mode cull_disabled;
// Water plants. What bends them is worked out in plant_motion.gd; here every leaf follows: rooted at the bottom, it curves
// over like a flexible blade held at one end, and keeps its length (it gets lower as it leans, it doesn't stretch).

uniform vec4 color : source_color = vec4(0.2, 0.6, 0.2, 1.0);
uniform float sway = 1.0;                  // how limp it is
uniform float wiggle = 0.0;                // a nibble makes it tremble
uniform float height = 0.3;
uniform vec2 lean = vec2(0.0);             // how far the top is pushed over, in plant heights
uniform vec3 wave = vec3(1.0, 0.0, 0.012); // the way the current runs, and how far its eddies rock the leaves (heights)
uniform float beat = 1.0;                  // how quickly they come by
uniform vec4 lo_hi = vec4(-99.0, -99.0, 99.0, 99.0);       // the glass, seen from the plant
uniform int push_n = 0;                    // fish among the leaves: nose and radius, and where its wake ends; or a tool
uniform vec4 push_a[4];
uniform vec4 push_b[4];
uniform float tip_glow = 0.0;              // tentacle tips (vertex alpha 0)

void vertex() {
	float h = clamp(VERTEX.y / max(height, 0.01), 0.0, 1.15);
	float s = h * h * (3.0 - h) * 0.5;                          // the curve of a blade held at the bottom
	vec3 wp = NODE_POSITION_WORLD;
	vec2 at = VERTEX.xz;
	vec2 mid = UV2.x > 0.5 ? UV2 - 10.0 : at;                    // the midrib: a leaf moves as one, it doesn't tear
	// eddies carried along by the current: the plants downstream answer a moment later
	float run = dot(mid + wp.xz, wave.xy) * 11.0;
	float own = (mid.x * 31.0 + mid.y * 47.0) + wp.x * 5.0 + wp.z * 3.0;
	float t = TIME * beat;
	vec2 w = wave.xy * (sin(t - run + own * 0.12) + 0.45 * sin(t * 1.83 - run * 1.4 + own * 0.3))
		+ vec2(-wave.y, wave.x) * 0.5 * sin(t * 0.71 + own * 0.35);
	vec2 d = (lean + w * wave.z) * s * height;
	d.x += sin(TIME * 16.0 + own) * wiggle * 0.0016 * h * sway;
	vec3 p = VERTEX;
	p.xz += d;
	float up = VERTEX.y;
	float dd = min(dot(d, d), up * up * 0.96);
	p.y = up > 0.0 ? sqrt(up * up - dd) : up;
	// fish push the leaves apart, and they close again behind the tail
	vec3 m = vec3(mid.x + d.x, p.y, mid.y + d.y);
	float give = smoothstep(0.02, 0.45, h) * clamp(sway, 0.0, 1.0);
	vec2 part = vec2(0.0);
	for (int i = 0; i < push_n; i++) {
		vec3 a = push_a[i].xyz;
		vec3 ab = push_b[i].xyz - a;
		float k = clamp(dot(m - a, ab) / max(dot(ab, ab), 1e-6), 0.0, 1.0);
		vec3 off = m - (a + ab * k);
		float solid = push_b[i].w;                                // 1: a tool, not a fish
		float r = push_a[i].w * (1.0 - 0.75 * k * (1.0 - solid)); // narrower towards the end of the wake
		float far = length(off * vec3(1.0, 0.8, 1.0));
		float need = max(r * 2.2 - far, 0.0) * smoothstep(r * 2.2, r * 0.9, far + 0.0005);
		if (solid > 0.5) {                                        // the whole leaf stays outside it
			far = length(off);
			need = max(r + 0.004 - far, 0.0) * smoothstep(0.02, 0.2, h) / max(give, 0.05);
		}
		vec2 way = off.xz / max(length(off.xz), 0.002);
		part += way * need;
	}
	p.xz += part * give;
	// never through the glass
	vec2 keep_lo = min(lo_hi.xy, VERTEX.xz);
	vec2 keep_hi = max(lo_hi.zw, VERTEX.xz);
	p.xz = clamp(p.xz, keep_lo, keep_hi);
	VERTEX = p;
}

void fragment() {
	// UV.x across the leaf (0.5 = midrib), UV.y along it (0 = stalk, 1 = tip)
	float x = abs(UV.x - 0.5) * 2.0;
	vec3 c = color.rgb * COLOR.rgb;
	c *= mix(0.55, 1.08, smoothstep(0.0, 0.7, UV.y));                 // darker towards the stalk
	c = mix(c, c * 1.3 + vec3(0.03, 0.05, 0.0), (1.0 - smoothstep(0.0, 0.07, x)) * 0.7);   // pale midrib
	float v = abs(fract(UV.y * 9.0 - x * 2.2) - 0.5);                 // side veins angled to the tip
	c *= 1.0 - 0.13 * (1.0 - smoothstep(0.0, 0.07, v)) * step(0.12, x) * step(x, 0.9);
	c *= 1.0 - 0.18 * smoothstep(0.75, 1.0, x);                      // darker edges
	float tip = step(COLOR.a, 0.5);
	c = mix(c, COLOR.rgb, tip);
	ALBEDO = c;
	ROUGHNESS = 0.5;
	SPECULAR = 0.4;
	EMISSION = c * tip * tip_glow;
	BACKLIGHT = c * 0.35;                                              // light glows through the leaves
}
