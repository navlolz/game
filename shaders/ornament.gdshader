shader_type spatial;
// Aquarium ornaments: vertex colour plus weathering. COLOR.a picks the surface:
// 1.0 stone, 0.8 stone blocks, 0.6 wood grain along UV.x, 0.5 wood grain along UV.y, 0.2 metal, 0.0 plain.
uniform float sc = 6.0;                                   // 1 / size of the ornament
uniform vec4 crust : source_color = vec4(0.3, 0.38, 0.2, 1.0);   // what grows on it (moss, coralline algae)
uniform float crust_amount = 0.35;
uniform float pits = 0.3;

varying vec3 op;
varying vec3 on;

float h3(vec3 p) { p = fract(p * 0.3183 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vn(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	op = VERTEX * sc;
	on = NORMAL;
}

void fragment() {
	float a = COLOR.a;
	vec3 p = op + 20.0;
	float far = clamp(fwidth(op.x) + fwidth(op.y) + fwidth(op.z), 0.0, 1.0);   // fine detail fades with distance
	float fine = 1.0 - smoothstep(0.02, 0.12, far);
	float big = vn(p * 5.0);
	float mid = vn(p * 17.0);
	float grit = mix(0.5, vn(p * 55.0), fine);
	vec3 col = pow(max(COLOR.rgb, vec3(0.0)), vec3(1.9));   // vertex colours are stored as sRGB (kept a touch bright)
	col = mix(vec3(dot(col, vec3(0.3, 0.6, 0.1))), col, a > 0.9 ? 0.75 : 1.0);
	float rough = 0.9;
	float metal = 0.0;
	float bump = 0.0;
	if (a > 0.7) {
		col *= 0.68 + 0.34 * big + 0.24 * mid + 0.18 * (grit - 0.5);
		float hole = smoothstep(0.62, 0.8, vn(p * 26.0)) * pits * mix(0.4, 1.0, fine);
		col *= 1.0 - 0.7 * hole;
		bump = (mid * 0.5 + grit * 0.25 - hole) * 0.6;
		if (a < 0.9) {
			vec2 q = UV / vec2(0.17, 0.085);
			q.x += 0.5 * mod(floor(q.y), 2.0);
			vec2 e = min(fract(q), 1.0 - fract(q)) * vec2(2.0, 1.0);
			float mortar = 1.0 - smoothstep(0.05, 0.14, min(e.x, e.y));
			col *= 0.86 + 0.28 * h3(vec3(floor(q), 3.0));
			col *= 1.0 - 0.55 * mortar;
			bump -= mortar * 0.6;
		}
	} else if (a > 0.4) {
		vec2 q = a > 0.55 ? UV.yx : UV;
		float g = vn(vec3(q.x * 42.0, q.y * 3.0, 1.0));
		float g2 = mix(0.5, vn(vec3(q.x * 110.0, q.y * 6.0, 5.0)), fine);
		col *= 0.55 + 0.5 * g + 0.25 * g2 + 0.15 * big;
		bump = g * 0.4 + g2 * 0.3;
		rough = 0.85;
	} else if (a > 0.1) {
		metal = 0.75;
		rough = 0.32 + 0.3 * mid;
		col *= 0.75 + 0.35 * big;
		col = mix(col, vec3(0.16, 0.3, 0.24), smoothstep(0.62, 0.85, mid) * 0.35);   // verdigris
	} else {
		rough = 0.45;
	}
	if (a > 0.1) {
		// growth settles on the parts that face up
		float up = clamp(normalize(on).y * 0.7 + 0.45, 0.0, 1.0);
		float m = smoothstep(0.52, 0.72, big * 0.7 + mid * 0.35 + up * 0.18) * up * crust_amount * (a < 0.4 ? 0.4 : 1.0);
		col = mix(col, crust.rgb * (0.6 + 0.7 * grit), m);
		metal *= 1.0 - m;
		rough = mix(rough, 0.95, m);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.35;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 gr = sign(det) * (dFdx(bump) * r1 + dFdy(bump) * r2) * 0.018 / sc * fine;
	NORMAL = normalize(max(abs(det), 1e-9) * NORMAL - gr);
}
