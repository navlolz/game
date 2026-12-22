shader_type spatial;
render_mode cull_disabled;

uniform vec4 c1 : source_color = vec4(1.0, 0.5, 0.1, 1.0);
uniform vec4 c2 : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 c3 : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform int pattern = 0;
uniform float sick = 0.0;
uniform float dead = 0.0;
uniform float seed = 0.0;
uniform float bend = 0.0;
uniform float fry = 0.0;    // babies: pale, washed-out colours   // tail-driven sway of the back half (unit-space x)

varying vec3 lp;

void vertex() {
	lp = VERTEX;
	float k = clamp((VERTEX.z + 0.1) / 0.55, 0.0, 1.0);
	VERTEX.x += bend * k * k * (1.0 - dead);
}

float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719)) + seed) * 43758.5453);
}

void fragment() {
	// lp: unit-ish sphere space, z = length axis (front -0.5), y = up
	vec3 col = c1.rgb;
	float z = lp.z;
	float y = lp.y;
	if (pattern == 1) {
		float b = fract(z * 4.0 + 0.15);
		if (b < 0.28) col = c2.rgb;
	} else if (pattern == 2) {
		col = c1.rgb * 0.7;
		if (y < -0.02 && z > -0.15) col = c3.rgb;
		if (abs(y - 0.06) < 0.07) col = c2.rgb;
	} else if (pattern == 3) {
		if (hash3(floor(lp * 14.0)) > 0.72) col = c2.rgb;
	} else if (pattern == 4) {
		if (y < -0.05) col = c2.rgb;
	} else if (pattern == 5) {
		if (z > 0.05) col = c2.rgb;
	} else if (pattern == 6) {
		if (fract(y * 7.0 + 0.2) < 0.4) col = c2.rgb;
	} else if (pattern == 7) {
		float d = min(min(abs(z + 0.28), abs(z - 0.02)), abs(z - 0.3));
		if (d < 0.07) col = c2.rgb;
		if (d >= 0.07 && d < 0.09) col = c3.rgb;
	} else if (pattern == 8) {
		// irregular patches, different on every fish (bent waves, so no checkerboard)
		vec2 q = vec2(z * 7.0 + seed * 3.1, y * 6.0 + lp.x * 5.0 + seed * 1.7);
		q += 1.1 * vec2(sin(q.y * 1.3 + seed), sin(q.x * 1.1 + seed * 2.0));
		q += 0.45 * vec2(sin(q.y * 2.9), sin(q.x * 2.6 + 1.0));
		float n = sin(q.x) * 0.6 + sin(q.y * 0.9 + 0.7) * 0.5;
		col = mix(c1.rgb, c2.rgb, smoothstep(0.12, 0.3, n) * 0.92);
	}
	// countershading: darker back, paler belly, like real fish
	col *= mix(1.12, 0.72, smoothstep(-0.35, 0.45, y));
	// fine scale texture
	float sc = sin(z * 90.0 + y * 40.0) * sin(z * 90.0 - y * 40.0);
	col *= 1.0 - 0.06 * smoothstep(0.3, 1.0, sc) * step(-0.38, z);
	// gill cover line behind the head
	float gz = -0.27 + 0.5 * y * y;
	if (abs(z - gz) < 0.008 && abs(y) < 0.28) col *= 0.72;
	// silvery sheen at grazing angles
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	col = mix(col, vec3(0.9, 0.95, 1.0), fres * 0.25 * (1.0 - dead));
	col = mix(col, vec3(dot(col, vec3(0.3, 0.5, 0.2))) * 0.6 + vec3(0.42, 0.4, 0.34), fry * 0.6);
	// sickness: pale and white spots
	if (sick > 0.0) {
		col = mix(col, vec3(0.85, 0.85, 0.8), 0.35 * sick);
		if (hash3(floor(lp * 30.0) + 7.0) > 0.88) col = mix(col, vec3(1.0), sick);
	}
	if (dead > 0.0) {
		col = mix(col, vec3(0.55, 0.55, 0.5), 0.7 * dead);
	}
	ALBEDO = col * mix(1.0, 0.8, smoothstep(0.6, 1.0, max(col.r, max(col.g, col.b))));      // pale fish keep their shading under the lamp
	ROUGHNESS = 0.3;
	METALLIC = 0.15;
	SPECULAR = 0.7;
	if (pattern == 2) EMISSION = c2.rgb * 0.25 * (1.0 - dead) * step(abs(y - 0.06), 0.07);
}
