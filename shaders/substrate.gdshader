shader_type spatial;
// Aquarium gravel / sand: individual stones (Voronoi cells) with their own tone, rounded shading
// and dark gaps between them. Projected in world space so it never stretches.
uniform vec4 color : source_color = vec4(0.66, 0.55, 0.38, 1.0);
uniform float grain = 0.008;      // stone size in metres
uniform float sandy = 0.0;        // 1 = fine sand: tiny grains, no gaps
uniform float dirt = 0.0;
uniform float mixed = 0.5;        // how much stone colours vary
uniform float caustic = 0.0;      // strength of the light ripples (0 when the tank light is off)
uniform vec3 heat_pos = vec3(0.0); // a heater that's on warms the stones around it (world position)
uniform float heat = 0.0;
uniform vec4 caustic_color : source_color = vec4(1.0);
#include "res://shaders/caustics.gdshaderinc"

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec2 h2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}
float h1(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 15731.743);
}

void fragment() {
	vec2 uv = abs(wn.y) > 0.5 ? wp.xz : (abs(wn.x) > 0.5 ? wp.zy : wp.xy);
	vec2 p = uv / grain;
	vec2 ip = floor(p);
	vec2 fp = fract(p);
	float f1 = 8.0;
	float f2 = 8.0;
	vec2 cell = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = 0.05 + 0.9 * h2(ip + g);
			float d = length(g + o - fp);
			if (d < f1) { f2 = f1; f1 = d; cell = ip + g; }
			else if (d < f2) { f2 = d; }
		}
	}
	float r = h1(cell);
	float r2 = h1(cell + 17.0);
	vec3 col = color.rgb * (1.0 - mixed * 0.45 + mixed * 0.75 * r);
	col = mix(col, col * vec3(1.12, 0.96, 0.84), mixed * step(0.6, r2));     // warm stones
	col = mix(col, col * vec3(0.88, 0.95, 1.08), mixed * step(r2, 0.2));     // cool stones
	float stone = smoothstep(0.01, 0.1, f2 - f1);
	float dome = 1.0 - 0.45 * smoothstep(0.0, 0.75, f1);                     // lit tops, darker edges
	vec3 gravel = col * dome * mix(0.3, 1.0, stone);
	// sand: a fine speckle instead of stones
	float sp = h1(floor(uv / 0.0012));
	vec3 sand = color.rgb * (0.86 + 0.22 * sp) * (0.95 + 0.1 * r);
	col = mix(gravel, sand, sandy);
	col = mix(col, vec3(0.25, 0.3, 0.1), dirt * 0.5);
	ALBEDO = col;
	ROUGHNESS = mix(0.55 + 0.4 * (1.0 - stone), 0.9, sandy);
	SPECULAR = 0.35;
	if (heat > 0.0) {
		float hd = length((wp - heat_pos) * vec3(1.0, 0.35, 1.0));
		EMISSION += (col + 0.06) * vec3(1.0, 0.33, 0.09) * heat * pow(clamp(1.0 - hd / 0.42, 0.0, 1.0), 1.7);
	}
	// light rippling across the bottom from the tank light above the moving surface
	if (caustic > 0.0) {
		float c = caustics(wp.xz * 9.0, TIME * 0.9);
		EMISSION += min(col * caustic_color.rgb * c * caustic * (1.0 - dirt * 0.7), vec3(0.35));
	}
}
