shader_type canvas_item;

uniform int skin_id = 0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float aa = 0.06;
	float alpha = 0.0;
	vec3 col = COLOR.rgb;

	if (skin_id == 0) {
		alpha = 1.0 - smoothstep(1.0 - aa, 1.0, r);
	} else if (skin_id == 1) {
		float outer = 1.0 - smoothstep(1.0 - aa, 1.0, r);
		float inner = smoothstep(0.50, 0.50 + aa, r);
		alpha = outer * inner;
	} else if (skin_id == 2) {
		float outer = (1.0 - smoothstep(1.0 - aa, 1.0, r)) * smoothstep(0.68, 0.68 + aa, r);
		float core = 1.0 - smoothstep(0.36 - aa, 0.36, r);
		alpha = max(outer, core);
	} else if (skin_id == 3) {
		float d = abs(p.x) + abs(p.y);
		alpha = 1.0 - smoothstep(0.95 - aa, 0.95, d);
	} else if (skin_id == 4) {
		float ring = (1.0 - smoothstep(1.0 - aa, 1.0, r)) * smoothstep(0.70, 0.70 + aa, r);
		float cross_h = (1.0 - smoothstep(0.14, 0.14 + aa, abs(p.y))) * (1.0 - smoothstep(0.85, 0.9, abs(p.x)));
		float cross_v = (1.0 - smoothstep(0.14, 0.14 + aa, abs(p.x))) * (1.0 - smoothstep(0.85, 0.9, abs(p.y)));
		alpha = max(ring, max(cross_h, cross_v));
	} else if (skin_id == 5) {
		float outer = (1.0 - smoothstep(1.0 - aa, 1.0, r)) * smoothstep(0.80, 0.80 + aa, r);
		float mid = (1.0 - smoothstep(0.62 - aa, 0.62, r)) * smoothstep(0.44, 0.44 + aa, r);
		float core = 1.0 - smoothstep(0.24 - aa, 0.24, r);
		alpha = max(outer, max(mid, core));
	} else if (skin_id == 6) {
		// Upright 5-pointed star SDF (completely distinct from Diamond)
		float ang = atan(p.y, p.x) + 1.5707963;
		float sector = 1.2566371; // 2*PI / 5
		float a = mod(ang + sector * 0.5, sector) - sector * 0.5;
		float ca = cos(a);
		float sa = abs(sin(a));
		vec2 q = vec2(ca, sa) * r;
		float outer_r = 0.96;
		float inner_r = 0.42;
		vec2 v0 = vec2(outer_r, 0.0);
		vec2 v1 = vec2(cos(sector * 0.5), sin(sector * 0.5)) * inner_r;
		vec2 e = v1 - v0;
		vec2 w = q - v0;
		vec2 proj = w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0);
		float sgn = (e.x * w.y - e.y * w.x < 0.0) ? -1.0 : 1.0;
		float d = length(proj) * sgn;
		alpha = 1.0 - smoothstep(-aa * 0.5, aa * 0.5, d);
	} else if (skin_id == 7) {
		vec2 ap = abs(p);
		float hex = max(ap.x * 0.866025 + ap.y * 0.5, ap.y);
		alpha = 1.0 - smoothstep(0.90 - aa, 0.90, hex);
	} else if (skin_id == 8) {
		float core = 1.0 - smoothstep(0.55 - aa, 0.55, r);
		float halo = (1.0 - smoothstep(0.55, 1.0, r)) * 0.55;
		alpha = max(core, halo);
	} else {
		alpha = 1.0 - smoothstep(1.0 - aa, 1.0, r);
		float hue = fract(TIME * 0.35 + (p.x + p.y) * 0.25);
		vec3 prism = clamp(abs(mod(hue * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
		col = prism;
	}

	COLOR = vec4(col, COLOR.a * alpha);
}
