shader_type spatial;
// Checkout conveyor belt: black rubber with fine ribs, slowly running toward the scanner.
uniform float speed = 0.05;
void fragment() {
	float z = UV.y * 40.0 + TIME * speed * 40.0;
	float rib = smoothstep(0.35, 0.5, abs(fract(z) - 0.5));
	float grain = fract(sin(dot(floor(UV * vec2(80.0, 600.0)), vec2(12.9898, 78.233))) * 43758.5453);
	ALBEDO = vec3(0.05 + 0.025 * rib + 0.01 * grain);
	ROUGHNESS = 0.75 - 0.2 * rib;
	SPECULAR = 0.3;
}
