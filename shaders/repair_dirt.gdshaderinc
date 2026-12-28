// A part at the repair bench and the gunk on it. How much is left where is kept in a little 3D grid, laid out as slices
// in one picture (red = dirt, green = foam that turns into water), so any shape can be scrubbed without texture
// coordinates. The part itself has moulded grain, faint scuffs and the bench lamp and window mirrored in it.
uniform sampler2D mask : filter_linear, repeat_disable, hint_default_white;
uniform sampler2D plates : source_color, filter_linear_mipmap_anisotropic, repeat_disable, hint_default_transparent;
uniform vec3 origin = vec3(0.0);
uniform vec3 dims = vec3(1.0);
uniform float cell = 1.0;
uniform float across = 1.0;
uniform vec3 slime = vec3(0.10, 0.13, 0.03);
uniform vec3 crust = vec3(0.30, 0.22, 0.12);
uniform float slimy = 0.0;         // 1 = wet algae, 0 = dry crust
uniform float rough = 0.4;
uniform float metal = 0.0;
uniform float flash = 0.0;
uniform float glow = 0.0;
uniform float gleam = -1.0;
uniform float span = 0.2;
uniform float whole = 0.0;         // no grid: dirty all over (standing on the bench, waiting)
uniform float plate = -1.0;        // which printed plate is on its front, and where
uniform vec2 plate_at = vec2(0.0);
uniform vec2 plate_size = vec2(0.1, 0.025);
uniform float plate_z = 0.0;
varying vec3 lp;
varying vec3 ln;
varying vec3 vcol;
varying vec3 wp;
varying float stuff;               // what it is made of (RepairBuild.STUFF), kept in the vertex colour's alpha

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	stuff = COLOR.a;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vcol = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), COLOR.rgb));
	vcol = vcol * vec3(0.9, 0.88, 0.84) + vec3(0.053, 0.052, 0.032) * (abs(COLOR.a - 0.4) < 0.03 ? 0.1 : 1.0);      // plastic is never pitch black under a lamp
}

float h31(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float vn(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// how far to the nearest and second nearest of a cloud of random points
vec2 cells(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	vec2 d = vec2(8.0);
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
		vec3 g = vec3(float(x), float(y), float(z));
		vec3 o = g + vec3(h31(i + g), h31(i + g + 17.3), h31(i + g + 41.9)) - f;
		float q = dot(o, o);
		d = q < d.x ? vec2(q, d.x) : vec2(d.x, min(d.y, q));
	}
	return sqrt(d);
}

bool made_of(float id) { return abs(stuff - id) < 0.03; }

// The bare surface: its colour, how dull it is, how far it stands out, and how much of a metal it is.
void surface(inout vec3 col, inout float ro, inout float hgt, out float met, float far) {
	met = 0.0;
	float near = 1.0 - far;
	float tone = vn(lp * 24.0);
	if (made_of(0.9)) {                 // rubber: dull, a grey bloom, hairline cracks
		float b = vn(lp * 90.0);
		vec2 c = cells(lp * 170.0);
		float crack = smoothstep(0.06, 0.0, c.y - c.x) * smoothstep(0.45, 0.7, tone);
		col = mix(col, vec3(0.2, 0.195, 0.19), 0.12 * b) * (1.0 - 0.5 * crack * near);
		ro = 0.62 + 0.2 * b;
		hgt -= crack * 0.00012;
	} else if (made_of(0.8)) {          // stainless steel: brushed lengthways, with wipe marks
		float br = vn(lp * vec3(26.0, 1500.0, 1500.0)) * 0.6 + vn(lp * vec3(60.0, 3600.0, 3600.0)) * 0.4;
		br = mix(br, 0.5, far * 0.85);
		col *= 0.9 + 0.2 * br;
		ro = 0.2 + 0.18 * br + 0.14 * tone;
		met = 0.85;
		hgt += br * 0.00002;
	} else if (made_of(0.7)) {          // copper wire, wound turn next to turn
		float w = lp.x / 0.00075;
		float turn = abs(fract(w) - 0.5) * 2.0;
		col *= (0.45 + 0.75 * sqrt(max(0.0, 1.0 - turn * turn))) * (0.88 + 0.24 * h31(vec3(floor(w), 3.0, 1.0)));
		ro = 0.24;
		met = 0.55;
		hgt += sqrt(max(0.0, 1.0 - turn * turn)) * 0.0002;
	} else if (made_of(0.6)) {          // open-cell foam: a web with a dark hole in every cell
		vec2 c = cells(lp * 480.0);
		float hole = smoothstep(0.62, 0.2, c.x) * smoothstep(0.05, 0.22, c.y - c.x);
		hole = mix(hole, 0.45, far);
		col *= 1.18 - 0.9 * hole;
		ro = 0.95;
		hgt -= hole * 0.0009;
	} else if (made_of(0.5)) {          // polyester floss: a mat of crossing fibres
		vec3 q = lp + 0.004 * vec3(vn(lp * 60.0), vn(lp * 60.0 + 7.0), 0.0);
		float f1 = vn(q * vec3(1300.0, 110.0, 300.0));
		float f2 = vn((q + q.yxz * vec3(0.8, -0.8, 0.0)) * vec3(150.0, 1300.0, 300.0) + 5.0);
		float fib = mix(max(f1, f2), 0.65, far);
		col *= 0.66 + 0.48 * fib;
		ro = 0.95;
		hgt += fib * 0.0004;
	} else if (made_of(0.4)) {          // walnut veneer: long grain, darker rings
		vec3 q = lp * vec3(7.0, 95.0, 95.0);
		float g = vn(q + 2.6 * vn(lp * vec3(9.0, 22.0, 22.0)));
		float pore = smoothstep(0.62, 0.85, vn(lp * vec3(70.0, 1300.0, 1300.0))) * near;
		float ring = abs(fract(g * 3.2) - 0.5) * 2.0;
		col *= (0.62 + 0.62 * g) * (0.84 + 0.22 * ring) * (1.0 - 0.4 * pore);
		ro = 0.34 + 0.15 * g;
		hgt -= pore * 0.00008;
	} else if (made_of(0.3)) {          // slate and stone: flaky layers and grit
		float l = vn(lp * vec3(60.0, 240.0, 60.0)), k = vn(lp * 520.0);
		col *= 0.62 + 0.4 * l + 0.3 * mix(k, 0.5, far);
		ro = 0.86;
		hgt += l * 0.0005 + k * 0.00022 * near;
	} else if (made_of(0.35)) {         // fired ceramic: off-white, specks, a faint glaze
		float sp = smoothstep(0.74, 0.86, vn(lp * 640.0)) * near;
		col = mix(col * (0.92 + 0.14 * tone), vec3(0.34, 0.26, 0.2), sp * 0.55);
		ro = 0.5 + 0.2 * vn(lp * 200.0);
		hgt += vn(lp * 420.0) * 0.00008;
	} else {                            // moulded plastic: spark-eroded grain, fine scratches, tired corners
		float grain = vn(lp * 1500.0) * 0.6 + vn(lp * 760.0) * 0.4;
		vec3 q = lp + 0.02 * vn(lp * 11.0);
		float sc = smoothstep(0.80, 0.93, vn(q * vec3(1700.0, 34.0, 60.0))) + smoothstep(0.82, 0.94, vn((q + q.yxz) * vec3(28.0, 1500.0, 50.0) + 9.0));
		sc *= near * smoothstep(0.3, 0.75, tone);
		col *= 0.9 + 0.12 * tone + 0.1 * mix(grain - 0.5, 0.0, far);
		col = mix(col, col * 1.7 + 0.035, clamp(sc, 0.0, 1.0) * 0.4);
		ro += 0.12 * (grain - 0.5) + 0.14 * smoothstep(0.55, 0.8, vn(lp * vec3(30.0, 210.0, 60.0))) - 0.1 * sc;
		hgt += grain * 0.00007 * near;
	}
	ro = clamp(ro, 0.05, 1.0);
}

vec2 slice(float s, vec2 q) {
	s = clamp(s, 0.0, dims.z - 1.0);
	vec2 at = vec2(mod(s, across), floor(s / across)) * dims.xy + clamp(q, vec2(0.5), dims.xy - 0.5);
	return texture(mask, at / vec2(textureSize(mask, 0))).rg;
}

vec2 grid() {
	if (whole > 0.0) return vec2(whole, 0.0);
	vec3 q = (lp - origin) / cell;
	float z = q.z - 0.5;
	return mix(slice(floor(z), q.xy), slice(floor(z) + 1.0, q.xy), fract(z));
}

// bends the normal by a height that changes over the screen
vec3 bump(vec3 n, vec3 at, float hx, float hy) {
	vec3 dx = dFdx(at), dy = dFdy(at);
	vec3 r1 = cross(dy, n), r2 = cross(n, dx);
	float det = dot(dx, r1);
	vec3 g = sign(det) * (hx * r1 + hy * r2);
	return normalize(abs(det) * n - g + n * 1e-12);
}

// a soft box lamp above, a window behind you, the warm wall and the green mat: what a glossy part would mirror
vec3 room(vec3 r, float ro) {
	float s = 0.05 + ro * 0.5;
	vec3 c = mix(vec3(0.05, 0.11, 0.09), vec3(0.30, 0.27, 0.23), smoothstep(-0.2, 0.25, r.y));
	vec2 a = r.xz / max(r.y, 0.05) - vec2(0.5, 0.15);
	float box = r.y > 0.05 ? (1.0 - smoothstep(0.42 - s, 0.42 + s, abs(a.x))) * (1.0 - smoothstep(0.26 - s, 0.26 + s, abs(a.y))) : 0.0;
	c += vec3(1.5, 1.38, 1.2) * box * (1.0 - ro * 0.7);
	return c;
}

// x = how covered with dirt, y = foam
vec2 paint(inout vec3 col, inout float ro, inout vec3 nrm, vec3 at, vec3 view, mat4 view_model, mat4 inv_view, out vec3 shine) {
	vec2 g = grid();
	float far = smoothstep(0.7, 1.9, length(at));       // fine detail fades before it can shimmer
	float fine = mix(vn(lp * 420.0), 0.5, far), mid = vn(lp * 130.0), big = vn(lp * 38.0);
	float hgt = 0.0, met = 0.0;
	surface(col, ro, hgt, met, far);
	if (plate >= 0.0 && ln.z > 0.6 && lp.z > plate_z) {
		vec2 u = (lp.xy - plate_at) / plate_size + 0.5;
		if (u.x > 0.0 && u.x < 1.0 && u.y > 0.0 && u.y < 1.0) {
			vec4 t = texture(plates, vec2(u.x, (plate + 1.0 - u.y) * 0.25));
			col = mix(col, t.rgb * 0.9 + 0.02, t.a);
			ro = mix(ro, 0.28, t.a);
		}
	}
	float n = mid * 0.5 + fine * 0.35 + 0.08;
	float c = smoothstep(n - 0.13, n + 0.11, g.r * 1.25);
	float lump = vn(lp * 75.0) * 0.6 + mid * 0.4;
	vec3 dirt = mix(slime, crust, smoothstep(0.35, 0.7, big * 0.65 + fine * 0.35)) * (0.55 + 0.85 * lump);
	// strands of algae, or the grain of a crust
	float strand = vn(lp * vec3(260.0, 60.0, 260.0));
	dirt *= mix(0.8 + 0.4 * fine, 0.65 + 0.7 * strand, slimy);
	// it is a layer: darker right at its rim
	dirt *= 1.0 - 0.4 * c * (1.0 - c) * 4.0;
	col = mix(col, dirt, c * 0.98);
	float dr = mix(0.78 + 0.2 * fine, 0.3 + 0.35 * strand, slimy);
	ro = mix(ro, dr, c);
	hgt = mix(hgt, 0.0, c) + c * (0.0011 + 0.0016 * lump + 0.0006 * mix(fine, strand, slimy)) * (1.0 - far * 0.6);
	// where the brush has been it is wet: smooth, a little darker, with beads of water
	float foam = smoothstep(0.55, 0.95, g.g);
	float wet = smoothstep(0.02, 0.35, g.g);
	vec3 dq = lp * 230.0;
	float bead = smoothstep(0.62, 0.86, vn(dq)) * wet * (1.0 - far);
	col *= 1.0 - 0.22 * wet;
	ro = mix(ro, 0.07, wet * (0.55 + 0.45 * bead));
	hgt += bead * 0.0006;
	float f = smoothstep(0.2, 0.8, foam * (0.5 + 1.0 * vn(lp * 170.0)));
	float suds = vn(lp * 520.0);
	col = mix(col, vec3(0.80, 0.88, 0.93) * (0.72 + 0.42 * suds), f * 0.93);
	ro = mix(ro, 0.22, f);
	hgt += f * (0.0014 + 0.0012 * suds);
	nrm = bump(nrm, at, dFdx(hgt), dFdy(hgt));
	vec3 vr = reflect(-view, nrm);
	vec3 r = (inv_view * vec4(vr, 0.0)).xyz;
	float fr = 0.045 + 0.95 * pow(1.0 - clamp(dot(nrm, view), 0.0, 1.0), 5.0);
	met *= 1.0 - max(c, f);
	vec3 bare = room(r, ro);
	shine = bare * fr * (1.0 - ro * 0.75) * 1.15 + (bare + 0.22) * col * met * 1.9;
	col *= 1.0 - 0.72 * met;
	return vec2(c, f);
}

vec3 lights(float c) {
	float band = gleam < -0.5 ? 0.0 : smoothstep(0.12, 0.0, abs((lp.x + lp.y) / span * 0.5 + 0.5 - gleam));
	return vec3(1.0, 0.62, 0.08) * c * flash * 0.8 + vec3(0.25, 0.5, 0.8) * glow * 0.35 + vec3(1.0) * band * 0.9;
}
