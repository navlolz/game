shader_type spatial;
// Cabinet wood from photographs of real veneer. Every board has its own piece of the photograph, with the grain running
// along the board: up and down on doors and posts, sideways on rails and tops. Vertex colour: r = how light the board is,
// g and b = which piece of the photograph, a below 0.5 = grain runs sideways.
uniform sampler2D photo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform vec3 stain = vec3(1.0);
uniform float gloss = 0.0;          // 0 = satin oil, 1 = lacquer
varying vec2 at;
varying vec4 board;

void vertex() {
	vec3 a = abs(NORMAL);
	vec3 side = vec3(1.0, 0.0, 0.0), up = vec3(0.0, 1.0, 0.0);
	if (a.y > a.x && a.y > a.z) { up = vec3(0.0, 0.0, -1.0); }
	else if (a.x > a.z) { side = vec3(0.0, 0.0, -1.0); }
	board = COLOR;
	vec2 p = vec2(dot(VERTEX, side), dot(VERTEX, up));
	bool lying = COLOR.a < 0.5;
	at = (lying ? vec2(-p.y, p.x) : p) + COLOR.gb * 3.7;
	at.y = -at.y;
	TANGENT = normalize(lying ? -up : side);
	BINORMAL = normalize(lying ? side : up);
}

void fragment() {
	vec3 c = texture(photo, at).rgb;
	vec3 d = texture(detail, at).rgb;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(vec3(l), c, 1.12) * stain * (0.8 + 0.4 * board.r);
	ALBEDO = c;
	vec2 b = d.rg * 2.0 - 1.0;
	NORMAL_MAP = vec3(b * 0.5 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 0.7;
	ROUGHNESS = clamp(mix(0.42, 0.24, gloss) + 0.35 * (d.b - 0.5), 0.16, 0.8);
	SPECULAR = 0.24;
}
