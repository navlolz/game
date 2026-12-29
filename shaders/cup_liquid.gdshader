shader_type spatial;
// Liquid in a tilting cup: the mesh is the inside of the cup, everything above the level line is cut away.
// Where you look in over the cut you see the back wall of the liquid: that is drawn as its flat top.
// Shaded by hand: under the tank's lamp it would burn out to white.
render_mode cull_disabled, unshaded, shadows_disabled;
uniform vec3 color : source_color = vec3(0.0, 0.36, 0.36);
uniform float level = 0.0;      // world height
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (wp.y > level) { discard; }
	if (FRONT_FACING) {
		float side = clamp(dot(NORMAL, VIEW), 0.0, 1.0);          // deeper in the middle, light creeping in at the edges
		vec3 c = mix(color * 1.9, color * 0.95, smoothstep(0.0, 0.75, side));
		c += vec3(0.5, 0.6, 0.6) * exp(-(level - wp.y) * 1400.0) * 0.35;      // the skin climbing the wall
		c += vec3(0.55) * smoothstep(0.93, 1.0, dot(NORMAL, normalize(vec3(-0.55, 0.15, 0.8)))) * 0.3;
		ALBEDO = c;
	} else {
		ALBEDO = color * 1.7 + vec3(0.03, 0.05, 0.05);
	}
}
