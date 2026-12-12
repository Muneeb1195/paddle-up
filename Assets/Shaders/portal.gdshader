shader_type canvas_item;

uniform float flow_dir = 1.0;
uniform vec4 rim_color : source_color = vec4(0.38, 0.90, 0.78, 1.0);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float outer = 1.0 - smoothstep(0.90, 1.0, r);

	float wave = 0.5 + 0.5 * sin(r * 14.0 - TIME * 9.0 * flow_dir);
	float rim = smoothstep(0.55, 0.85, r) * outer;
	vec3 core_col = vec3(0.06, 0.07, 0.09);
	vec3 col = mix(core_col, rim_color.rgb, clamp(rim * 0.85 + wave * 0.30 * (1.0 - r * 0.4), 0.0, 1.0));

	COLOR = vec4(col, COLOR.a * outer);
}
