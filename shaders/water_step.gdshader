shader_type canvas_item;
// One step of the water: height (RG, 16 bit) and speed (BA, 16 bit) of every little column. Neighbours pull on
// each other as a stretched, heavy surface does, the glass throws waves back.
render_mode blend_disabled, unshaded;
uniform sampler2D prev : filter_nearest, repeat_disable;
uniform vec2 cells = vec2(128.0, 48.0);
uniform vec2 size = vec2(1.0, 0.5);        // metres
uniform float dt = 0.0166;
uniform float speed = 0.25;                // m/s: water ripples of 1 to 4 cm all run at 23 to 28 cm/s
uniform float fade = 0.55;                  // how much of a wave is lost per second
uniform vec4 drops[10];                    // x, z (metres from the corner), radius, push (m/s)
uniform int drop_n = 0;
uniform float wipe = 0.0;                 // 1 = start from flat water
const float H_MAX = 0.012;
const float V_MAX = 1.6;

float two(vec2 b) { return (floor(b.x * 255.0 + 0.5) * 256.0 + floor(b.y * 255.0 + 0.5) - 32768.0) / 32767.0; }
vec2 split(float v) {
	float n = floor(clamp(v, -1.0, 1.0) * 32767.0 + 0.5) + 32768.0;
	return vec2(floor(n / 256.0), mod(n, 256.0)) / 255.0;
}
vec2 at(vec2 c) {
	vec4 t = texture(prev, (clamp(c, vec2(0.0), cells - 1.0) + 0.5) / cells);
	return vec2(two(t.rg) * H_MAX, two(t.ba) * V_MAX);
}
void fragment() {
	vec2 c = floor(UV * cells);
	vec2 dx = size / cells;
	if (wipe > 0.5) {
		COLOR = vec4(split(0.0), split(0.0));
	} else {
	vec2 me = at(c);
	vec2 l = at(c - vec2(1, 0)); vec2 r = at(c + vec2(1, 0));
	vec2 u = at(c - vec2(0, 1)); vec2 d = at(c + vec2(0, 1));
	float bend = (l.x + r.x - 2.0 * me.x) / (dx.x * dx.x) + (u.x + d.x - 2.0 * me.x) / (dx.y * dx.y);
	float v = me.y + speed * speed * bend * dt;
	v += (l.y + r.y + u.y + d.y - 4.0 * me.y) * 0.004;          // the finest ripples die first
	v = v * exp(-fade * dt) - me.x * 2.0 * dt;                  // and the tank finds its level again
	vec2 p = (c + 0.5) * dx;
	for (int i = 0; i < drop_n; i++) {
		vec2 q = (p - drops[i].xy) / drops[i].z;
		float k = dot(q, q);
		v += drops[i].w * (1.0 - k) * exp(-k);                 // pushed down in the middle, up around it: no water is added
	}
	COLOR = vec4(split((me.x + v * dt) / H_MAX), split(v / V_MAX));
	}
}
