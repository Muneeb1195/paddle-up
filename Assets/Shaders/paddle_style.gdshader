shader_type canvas_item;

uniform int style_id = 0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 p = UV - 0.5;
	vec3 col = tex.rgb * COLOR.rgb;
	float alpha = tex.a * COLOR.a;

	if (style_id == 1) {
		float edge_x = min(UV.x, 1.0 - UV.x);
		float edge_y = min(UV.y, 1.0 - UV.y);
		float border = step(edge_x, 0.05) + step(edge_y, 0.20);
		alpha *= clamp(border, 0.22, 1.0);
	} else if (style_id == 2) {
		float stripe = step(abs(p.y), 0.10);
		col = mix(col, vec3(1.0), stripe * 0.55);
	} else if (style_id == 3) {
		float side = step(0.0, p.x);
		col = mix(col * 0.72, col * 1.15, side);
		float notch = step(abs(p.x), 0.015);
		col = mix(col, vec3(1.0), notch * 0.6);
	} else if (style_id == 4) {
		float chev = step(0.5, fract((abs(p.x) * 4.0 + p.y * 1.5)));
		col = mix(col, vec3(1.0), chev * 0.35);
	} else if (style_id == 5) {
		float rail = step(0.16, abs(p.y)) * (1.0 - step(0.32, abs(p.y)));
		col = mix(col * 0.55, col, rail);
	} else if (style_id == 6) {
		float core = 1.0 - smoothstep(0.08, 0.22, abs(p.x) * 0.4 + abs(p.y));
		col = mix(col, vec3(1.0), core * 0.75);
	} else if (style_id == 7) {
		float seg = step(0.28, fract(UV.x * 5.0));
		alpha *= mix(0.25, 1.0, seg);
	} else if (style_id == 8) {
		float glow = 1.0 - abs(p.y) * 2.0;
		col = mix(col, vec3(1.0), pow(clamp(glow, 0.0, 1.0), 2.0) * 0.65);
	} else if (style_id == 9) {
		float hue = fract(TIME * 0.35 + UV.x * 0.6);
		vec3 prism = clamp(abs(mod(hue * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
		col = prism;
	}

	COLOR = vec4(col, alpha);
}
