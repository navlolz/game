shader_type spatial;
// A fish's mouth: lips on a short tube that pushes forward and opens round, with a dark throat inside.
// The mesh only carries angle (UV.x) and how far along the tube (UV.y): 0 at the head, 0.6 on the lips, 1 in the throat.
render_mode cull_disabled;
uniform vec3 lip : source_color = vec3(1.0, 0.7, 0.6);
uniform float open = 0.1;
uniform float jut = 0.0;
uniform vec3 col : source_color = vec3(1.0, 0.6, 0.3);
uniform float r = 0.01;            // half width
uniform float reach = 0.01;        // how far it can push out
uniform float faded = 0.0;
varying float along;

void vertex() {
	float a = UV.x * TAU;
	float k = UV.y;
	along = k;
	float wide = r * (1.0 - 0.2 * open);
	float tall = r * mix(0.16, 1.05, open);
	float base_tall = r * 1.15;
	float out_k = smoothstep(0.0, 0.6, k);                       // head -> lips
	float in_k = smoothstep(0.6, 1.0, k);                        // lips -> throat
	float fat = r * 0.24 * smoothstep(0.3, 0.55, k) * smoothstep(0.85, 0.65, k);    // rounded lips
	vec2 rad = mix(vec2(r * 2.3, base_tall * 2.0), vec2(wide, tall) + fat, pow(out_k, 0.8));
	rad = mix(rad, vec2(wide, tall) * 0.72, in_k);
	float z = mix(r * 1.9, -r * 0.35 - reach * jut, out_k) + in_k * r * 1.1;
	VERTEX = vec3(cos(a) * rad.x, sin(a) * rad.y - open * r * 0.2, z);
	NORMAL = normalize(vec3(cos(a), sin(a), mix(-0.7, -1.0, out_k * (1.0 - in_k))) * mix(1.0, -1.0, step(0.8, k)));
}

void fragment() {
	vec3 c = mix(col, vec3(0.06, 0.02, 0.02), smoothstep(0.66, 0.86, along));
	c = mix(c, lip, smoothstep(0.42, 0.56, along) * (1.0 - smoothstep(0.62, 0.7, along)));      // pinker lips
	ALBEDO = mix(c, vec3(0.7, 0.7, 0.68), faded * 0.5) * 0.8;
	ROUGHNESS = 0.4;
	SPECULAR = 0.3;
}
