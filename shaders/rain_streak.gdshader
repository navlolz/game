shader_type spatial;
// A falling raindrop seen with motion blur: a thin streak that turns to face the camera around the
// vertical axis. density hides part of the drops so the rain can ease off without restarting.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.78, 0.82, 0.9);
uniform float brightness = 0.6;
uniform float opacity = 0.55;
uniform float density = 1.0;
uniform vec2 lean = vec2(0.0);       // wind: sideways slant per metre of streak

void vertex() {
	vec3 c = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float keep = step(fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453), density);
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 to = cam - c;
	to.y = 0.0;
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), to + vec3(0.0001, 0.0, 0.0)));
	// streaks close to the camera are a little wider (out-of-focus drops)
	float near = clamp(1.35 - length(cam - c) * 0.08, 1.0, 1.35);
	vec3 w = c + right * VERTEX.x * near + vec3(lean.x, 1.0, lean.y) * VERTEX.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0) * keep;
}

void fragment() {
	float edge = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = smoothstep(0.0, 0.6, UV.y) * smoothstep(1.0, 0.85, UV.y);
	ALBEDO = tint * brightness;
	ALPHA = edge * along * opacity;
}
