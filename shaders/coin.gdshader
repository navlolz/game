shader_type spatial;
// Minted coin: raised rim, embossed relief (a fish and lettering ring) bent into the normals,
// ridged (reeded) edge on the side, slight wear and tarnish. Uses local position, so it works
// on a plain cylinder: faces where |normal.y| is large, the edge everywhere else.
uniform vec4 metal_color : source_color = vec4(0.8, 0.82, 0.85, 1.0);
uniform float radius = 0.02;
uniform bool reeded = true;
varying vec3 lp;
varying vec3 ln;

float hash(vec2 p) { return fract(sin(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1) * 43758.5453); }
float relief(vec2 q) {
	float r = length(q);
	float h = smoothstep(0.86, 0.9, r) * smoothstep(1.0, 0.96, r);                 // rim
	h += smoothstep(0.78, 0.8, r) * smoothstep(0.84, 0.82, r) * 0.6;               // inner ring
	// lettering band: little raised dashes around the ring
	float a = atan(q.y, q.x);
	h += step(0.68, r) * step(r, 0.76) * step(0.55, fract(a * 9.0)) * step(fract(a * 9.0 * 4.0), 0.7) * 0.5;
	// fish in the field
	vec2 f = q * vec2(1.0, 1.7);
	float body = 1.0 - smoothstep(0.38, 0.42, length(f - vec2(0.05, 0.0)));
	float tail = step(abs(f.y), (-f.x - 0.3) * 0.9) * step(-0.62, f.x);
	h += max(body, tail) * 0.7;
	return h;
}
void vertex() { lp = VERTEX; ln = NORMAL; }
void fragment() {
	vec3 base = metal_color.rgb;
	float face = step(0.5, abs(ln.y));
	vec2 q = lp.xz / radius;
	float tarnish = hash(floor(q * 18.0)) * 0.08;
	if (face > 0.5) {
		float e = 0.04;
		float h = relief(q);
		vec2 grad = vec2(relief(q + vec2(e, 0.0)) - h, relief(q + vec2(0.0, e)) - h) / e;
		vec3 nl = normalize(vec3(-grad.x * 0.06, 1.0, -grad.y * 0.06));
		NORMAL = normalize((VIEW_MATRIX * vec4((MODEL_MATRIX * vec4(nl * sign(ln.y), 0.0)).xyz, 0.0)).xyz);
		ALBEDO = base * (0.85 + 0.15 * h - tarnish);
		ROUGHNESS = mix(0.5, 0.3, h);
	} else {
		float ang = atan(lp.z, lp.x);
		float ridge = reeded ? 0.5 + 0.5 * sin(ang * 110.0) : 0.5;
		ALBEDO = base * (0.75 + 0.2 * ridge);
		ROUGHNESS = 0.3;
	}
	METALLIC = 0.95;
}
