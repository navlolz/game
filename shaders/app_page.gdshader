shader_type canvas_item;
// The page of a program: its colour, lighter at the top, with small pixel fish and bubbles drifting across.
uniform vec4 col : source_color = vec4(0.2, 0.5, 0.8, 1.0);
uniform vec2 size = vec2(1280.0, 640.0);
const float PX = 4.0;
void fragment() {
	vec2 p = floor(UV * size / PX);
	vec3 c = mix(col.rgb * 0.74, col.rgb * 0.5 + vec3(0.02, 0.0, 0.05), UV.y + (mod(p.x + p.y, 2.0) - 0.5) * 0.04);
	float t = floor(TIME * 5.0);
	vec2 cell = vec2(30.0, 24.0);
	float row = floor(p.y / cell.y);
	float dir = mod(row, 2.0) < 1.0 ? 1.0 : -1.0;
	vec2 q = vec2(p.x + mod(row, 2.0) * 15.0 - dir * floor(t * 0.5), p.y);
	vec2 id = floor(q / cell);
	q = mod(q, cell) - vec2(14.0, 11.0 + floor(sin(t * 0.2 + id.x) + 0.5));
	q.x *= dir;
	float k = mod(id.x + row, 2.0);
	bool on;
	if (k < 1.0) {      // a fish
		on = q.x * q.x / 20.0 + q.y * q.y / 6.0 < 1.0 || (q.x < -3.0 && q.x > -8.0 && abs(q.y) <= -q.x - 3.0);
		if (q == vec2(2.0, -1.0)) on = false;
	} else {            // bubbles
		on = abs(length(q) - 2.5) < 0.6 || abs(length(q - vec2(5.0, -4.0)) - 1.4) < 0.5;
	}
	if (on) c = mix(c, col.rgb, 0.2);
	COLOR = vec4(c, 1.0);
}
