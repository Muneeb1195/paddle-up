shader_type canvas_item;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint : source_color = vec3(0.96, 0.20, 0.30);

void fragment() {
	vec2 centered = (UV - 0.5) * 2.0;
	float edge_x = smoothstep(0.68, 1.0, abs(centered.x));
	float edge_y = smoothstep(0.76, 1.0, abs(centered.y));
	float corner = smoothstep(0.78, 1.28, length(centered));
	float vignette = clamp(max(max(edge_x, edge_y), corner * 0.85), 0.0, 1.0);
	vignette = vignette * vignette;
	COLOR = vec4(tint, vignette * 0.28 * intensity);
}
