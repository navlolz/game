shader_type spatial;
render_mode cull_disabled, depth_draw_always;
// Fins: bony rays with clear skin stretched between them. UV.x across the rays, UV.y from the body to the edge,
// UV2.x = number of rays, UV2.y = 1 on the paddling side fins. Colour comes from the mesh.
uniform vec4 edge : source_color = vec4(1.0, 1.0, 1.0, 0.0);      // colour towards the rim (alpha = how much)
uniform vec4 mark_col : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform int mark = 0;            // 1 rows of spots, 2 bands, 3 dark at the base, 4 dark rim line, 5 bright front ray, 6 dark lobes top and bottom, 7 wavy lines
uniform float solid = 0.6;       // how see-through the skin is
uniform float amp = 0.004;
uniform float seed = 0.0;
uniform vec4 swim = vec4(0.0);     // as in fish.gdshader, but in metres
uniform float len = 0.0;           // of the fish: set for the fins on the body
uniform float trail = 0.0;         // tail: how far the water holds its edge back (metres)
uniform float fold = 0.0;
uniform float smooth_skin = 0.0;   // sharks: thick skin, no rays showing
varying float side;

void vertex() {
	float v = UV.y;
	side = UV2.y;
	VERTEX.y *= mix(1.0, 1.0 - 0.7 * fold, step(UV2.y, -0.5));
	float wave = sin(TIME * 5.0 + seed - v * 3.5 + UV.x * 4.0) * v * v;
	VERTEX.x += wave * amp * (1.0 - 0.6 * fold);
	if (len > 0.0 && side < 0.5) {      // the fins on the back and belly go along with the body
		float z = VERTEX.z / len;
		float k = clamp((z + 0.2) / 0.67, 0.0, 1.0);
		VERTEX.x += (swim.x * sin(swim.y - swim.w * (z - 0.47) - v * 0.5) + swim.z) * k * k;
	}
	VERTEX.x += trail * v * v * (1.0 - 0.6 * fold);
	if (UV2.y > 0.5) {      // side fins scull back and forth
		float flap = sin(TIME * 7.0 + seed + sign(VERTEX.x) * 0.6) * v;
		VERTEX.x += sign(VERTEX.x) * flap * amp * 2.4;
		VERTEX.z += cos(TIME * 7.0 + seed + sign(VERTEX.x) * 0.6) * v * amp * 1.2;
	}
}

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float n = max(UV2.x, 1.0);
	float q = u * n;
	float w = fwidth(q);
	float d = abs(fract(q) - 0.5);                          // 0 on a ray, 0.5 between two
	float split = smoothstep(0.45, 0.9, v);                   // rays fork towards the tip
	float d2 = abs(fract(q * 2.0) - 0.5);
	float ray = mix(smoothstep(0.2, 0.08, d), max(smoothstep(0.2, 0.08, d), smoothstep(0.24, 0.1, d2)) * 0.8, split);
	ray = mix(ray, 0.35, clamp(w * 1.6 - 0.3, 0.0, 1.0));
	ray *= 1.0 - 0.85 * smooth_skin;
	vec3 col = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	col = mix(col, edge.rgb, edge.a * smoothstep(0.35, 0.95, v));
	float opaque = 0.0;
	if (mark == 1) {
		vec2 c = vec2(q, v * 7.0 + 0.5 * mod(floor(q), 2.0));
		opaque = smoothstep(0.34, 0.24, length(fract(c) - 0.5)) * smoothstep(0.1, 0.2, v);
	} else if (mark == 2) {
		opaque = smoothstep(0.1, 0.45, sin(v * 26.0 + sin(u * 9.0) * 0.8));
	} else if (mark == 3) {
		opaque = smoothstep(0.6, 0.45, v);
	} else if (mark == 4) {
		opaque = smoothstep(0.8, 0.88, v);
	} else if (mark == 5) {
		opaque = smoothstep(0.1, 0.05, u);
	} else if (mark == 6) {
		opaque = smoothstep(0.62, 0.8, abs(u * 2.0 - 1.0));
	} else if (mark == 7) {
		opaque = smoothstep(0.2, 0.5, sin(v * 17.0 + sin(u * 14.0) * 1.8));
	}
	if (mark == 8) opaque = smoothstep(0.7, 0.78, v) * smoothstep(0.1, 0.2, u);
	col = mix(col, mark_col.rgb, opaque * mark_col.a);
	col *= mix(1.06, 0.72, ray);
	float fres = pow(clamp(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.0);
	col += vec3(0.16, 0.22, 0.26) * fres * 0.5;
	float skin = mix(solid, 1.0, smoothstep(0.35, 0.0, v)) * mix(1.0, 0.62, smoothstep(0.6, 1.0, v) * (1.0 - smooth_skin));
	float al = mix(skin, min(1.0, skin + 0.35), ray);
	al = max(al, opaque * mark_col.a * 0.92);
	// the skin dips a little between the ray tips
	al *= smoothstep(1.0, 0.985, v + 0.05 * (1.0 - smooth_skin) * smoothstep(0.1, 0.5, d) * (1.0 - clamp(w, 0.0, 1.0)));
	ALBEDO = col;
	ALPHA = clamp(al * COLOR.a, 0.0, 1.0);
	ROUGHNESS = 0.35;
	SPECULAR = 0.5;
	BACKLIGHT = col * 0.5;
}
