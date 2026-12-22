shader_type spatial;
render_mode depth_draw_opaque;
// Printed and lit parts of the shops on the street, all from one picture (assets/town.webp).
// Vertex colour alpha says what a piece is: 1 = printed poster, 0.75 = lit sign, 0.5 = shop window
// (looks through the glass into a real room: back wall, side walls, floor and ceiling lights).
// Windows: UV = position on the glass in metres (x from the middle of the shop, y up from the pavement),
// UV2 = which interior picture (x) and half the shop's width (y).
uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic;
uniform float night = 0.0;
const vec2 TILE = vec2(682.0 / 2048.0, 213.0 / 2048.0);
const float DEEP = 3.6;
const float TALL = 2.95;
varying float kind;
varying vec3 wpos;
varying vec3 wnor;
void vertex() {
	kind = COLOR.a;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnor = mat3(MODEL_MATRIX) * NORMAL;
}
void fragment() {
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	if (kind > 0.9) {
		ALBEDO = texture(art, UV).rgb * COLOR.rgb;
		EMISSION = ALBEDO * night * 0.25;
		ROUGHNESS = 0.45;
	} else if (kind > 0.6) {
		vec3 c = texture(art, UV).rgb;
		ALBEDO = c * 0.75;
		EMISSION = c * mix(0.3, 1.15, night);
		ROUGHNESS = 0.3;
	} else {
		vec3 n = normalize(wnor);
		vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), n));
		vec3 d = normalize(wpos - CAMERA_POSITION_WORLD);
		vec3 q = vec3(dot(d, side), d.y, max(dot(d, -n), 0.02));     // x along the shop, y up, z into it
		float hw = UV2.y;
		float t_back = DEEP / q.z;
		float t_side = (sign(q.x) * hw - UV.x) / (abs(q.x) < 0.0001 ? 0.0001 : q.x);
		float t_vert = ((q.y > 0.0 ? TALL : 0.0) - UV.y) / (abs(q.y) < 0.0001 ? 0.0001 : q.y);
		float t = min(t_back, min(t_side, t_vert));
		vec3 p = vec3(UV, 0.0) + q * t;
		vec2 cell = vec2(mod(UV2.x + 0.5, 3.0) - 0.5, floor((UV2.x + 0.5) / 3.0));
		vec2 e = vec2(clamp(p.x / hw * 0.5 + 0.5, 0.004, 0.996), clamp(1.0 - p.y / TALL, 0.01, 0.99));
		vec2 base = cell * TILE;
		vec2 gx = dx / vec2(hw * 2.0, -TALL) * TILE * (1.0 + DEEP * 0.12);
		vec2 gy = dy / vec2(hw * 2.0, -TALL) * TILE * (1.0 + DEEP * 0.12);
		vec3 col;
		if (t == t_back) {
			col = textureGrad(art, base + e * TILE, gx, gy).rgb;
		} else if (t == t_side) {      // the wall colour carries on round the corner
			col = textureLod(art, base + vec2(q.x > 0.0 ? 0.99 : 0.01, e.y) * TILE, 3.0).rgb * 0.72;
		} else if (q.y > 0.0) {        // ceiling with rows of strip lights
			vec2 g = abs(fract(vec2(p.x / 2.2, p.z / 1.5)) - 0.5);
			float lamp = step(g.x, 0.32) * step(g.y, 0.07);
			col = mix(vec3(0.42, 0.42, 0.4), vec3(1.5, 1.5, 1.4), lamp);
		} else {                       // lino floor tiles
			vec3 f = textureLod(art, base + vec2(0.5, 0.97) * TILE, 4.0).rgb;
			float w = fwidth(p.x) + fwidth(p.z);
			float chk = mod(floor(p.x / 0.4) + floor(p.z / 0.4), 2.0);
			col = f * mix(mix(0.72, 1.12, chk), 0.92, clamp(w * 2.5, 0.0, 1.0));
			col += 0.12 * exp(-abs(p.z - 1.6));
		}
		col *= mix(1.0, 0.72, p.z / DEEP);
		float fres = pow(1.0 - clamp(q.z, 0.0, 1.0), 4.0);
		ALBEDO = vec3(0.02);
		EMISSION = col * mix(0.62, 0.95, night) * (1.0 - fres * 0.7) + vec3(0.35, 0.45, 0.55) * (fres * 0.55 + 0.045) * (1.0 - night);
		ROUGHNESS = 0.06;
		SPECULAR = 0.6;
	}
}
