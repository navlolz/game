shader_type spatial;
// Aquarium volcano ornament: rough, pitted basalt with paler ash-coloured ridges, lava glowing in
// the crater and creeping down a few gullies. The lava has a cooling dark crust that drifts slowly
// downhill and cracks open to show the bright glow underneath.
// UV.x = around the cone (0..1), UV.y = 0 at the foot .. 1 at the rim, 1..1.35 down into the crater.
global uniform float glare;
uniform vec4 rock : source_color = vec4(0.22, 0.17, 0.15, 1.0);
uniform vec4 streams = vec4(0.08, 0.41, 0.73, 0.0);   // gully angles (fraction of a turn)
uniform vec4 reach = vec4(0.25, 0.45, 0.6, 1.0);      // how far down each stream gets (v)
uniform float glow = 1.0;

float hash(vec2 p) { return fract(sin(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 4; k++) { v += a * noise(p); p = p * 2.07 + 1.3; a *= 0.5; }
	return v;
}

// 0..1: how much lava is at this spot on the outside of the cone
float lava_at(vec2 uv) {
	float m = 0.0;
	for (int i = 0; i < 3; i++) {
		float a = streams[i];
		float stop = reach[i];
		float wig = 0.018 * sin(uv.y * 23.0 + float(i) * 2.1) + 0.01 * sin(uv.y * 51.0 + float(i));
		float d = abs(fract(uv.x - a + 0.5 + wig) - 0.5);           // distance around the cone
		float w = mix(0.012, 0.035, smoothstep(stop, 1.0, uv.y));    // narrows as it creeps down
		float along = smoothstep(stop - 0.04, stop + 0.08, uv.y);    // the stream's tongue
		m = max(m, (1.0 - smoothstep(w * 0.55, w, d)) * along);
	}
	return m;
}

void fragment() {
	vec2 uv = UV;
	float crater = step(1.0, uv.y);
	// basalt: pitted, with vertical erosion streaks and paler mineral crust on the ridges
	vec2 g = vec2(uv.x * 26.0, uv.y * 9.0);
	float n = fbm(g);
	float streak = fbm(vec2(uv.x * 60.0, uv.y * 3.0));
	float pits = smoothstep(0.62, 0.75, noise(g * 3.1));
	vec3 col = rock.rgb * (0.65 + 0.6 * n) * (0.85 + 0.3 * streak);
	col = mix(col, vec3(0.42, 0.38, 0.33), smoothstep(0.6, 0.8, n) * 0.5);     // ashy highlights
	col *= 1.0 - 0.45 * pits;
	col = mix(col, col * vec3(0.55, 0.62, 0.45), smoothstep(0.55, 0.15, uv.y) * 0.35 * fbm(g * 0.5 + 9.0));   // algae near the gravel
	float rough = 0.92;

	// lava streams and the crater pool
	float lava = lava_at(uv);
	lava = max(lava, crater * smoothstep(1.02, 1.12, uv.y));
	// scorched rock just beside the lava
	float scorch = max(lava_at(uv + vec2(0.012, 0.0)), lava_at(uv - vec2(0.012, 0.0)));
	col *= 1.0 - 0.45 * clamp(scorch - lava, 0.0, 1.0);
	// cooling crust plates drifting downhill, cracked open to the glow
	vec2 cuv = vec2(uv.x * 40.0, uv.y * 14.0 + TIME * 0.12);
	float crust = smoothstep(0.42, 0.62, fbm(cuv));
	float hot = (1.0 - crust) * (0.75 + 0.25 * sin(TIME * 1.7 + uv.y * 9.0 + uv.x * 13.0));
	hot = mix(hot, max(hot, 0.85), crater * 0.6);            // the crater stays brightest
	vec3 lava_col = mix(vec3(0.85, 0.12, 0.02), vec3(1.0, 0.62, 0.12), hot * hot);
	col = mix(col, mix(vec3(0.08, 0.05, 0.04), lava_col, hot), lava);
	ALBEDO = col;
	ROUGHNESS = mix(rough, 0.5, lava * (1.0 - crust));
	EMISSION = lava_col * lava * hot * 2.4 * glow * mix(1.0, glare, 0.6);
}
