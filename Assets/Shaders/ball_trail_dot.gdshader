shader_type canvas_item;

uniform int trail_id = 1;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec3 col = COLOR.rgb;
	float alpha = 0.0;

	if (trail_id == 1) {
		// Comet: crisp circle with bright center
		alpha = 1.0 - smoothstep(0.78, 0.96, r);
		col = mix(col, vec3(1.0), (1.0 - smoothstep(0.0, 0.45, r)) * 0.55);
	} else if (trail_id == 2) {
		// Fade: soft diffused radial wisp
		alpha = (1.0 - smoothstep(0.05, 1.0, r)) * 0.55;
	} else if (trail_id == 3) {
		// Dashed: crisp compact rounded square dash
		vec2 ap = abs(p);
		float sq = max(ap.x, ap.y);
		alpha = 1.0 - smoothstep(0.62, 0.78, sq);
	} else if (trail_id == 4) {
		// Glow: bright inner core + soft radiant halo
		float core = 1.0 - smoothstep(0.30, 0.50, r);
		float halo = exp(-r * r * 3.2) * 0.7;
		col = mix(col, vec3(1.0), core * 0.7);
		alpha = clamp(core + halo, 0.0, 1.0);
	} else if (trail_id == 5) {
		// Spark: twinkling 4-point star flare
		vec2 ap = abs(p);
		float star = max(
			(1.0 - smoothstep(0.05, 0.24, ap.x)) * (1.0 - smoothstep(0.25, 0.98, ap.y)),
			(1.0 - smoothstep(0.05, 0.24, ap.y)) * (1.0 - smoothstep(0.25, 0.98, ap.x))
		);
		float core = 1.0 - smoothstep(0.18, 0.40, r);
		col = mix(vec3(0.98, 0.80, 0.08), vec3(1.0, 0.99, 0.82), core);
		alpha = clamp(max(star, core), 0.0, 1.0);
	} else if (trail_id == 6) {
		// Frost: sharp crystalline diamond
		float dm = abs(p.x) + abs(p.y);
		alpha = 1.0 - smoothstep(0.80, 0.94, dm);
		col = mix(vec3(0.22, 0.74, 0.97), vec3(0.92, 0.98, 1.0), 1.0 - smoothstep(0.0, 0.55, dm));
	} else if (trail_id == 7) {
		// Ember: flame-gradient dot (yellow core -> orange -> crimson rim)
		float body = 1.0 - smoothstep(0.65, 0.98, r);
		vec3 outer_c = vec3(0.86, 0.15, 0.15);
		vec3 mid_c = vec3(0.98, 0.57, 0.24);
		vec3 core_c = vec3(1.0, 0.96, 0.65);
		col = mix(core_c, mid_c, smoothstep(0.15, 0.55, r));
		col = mix(col, outer_c, smoothstep(0.55, 0.92, r));
		alpha = body * (0.82 + 0.18 * sin(TIME * 14.0));
	} else if (trail_id == 8) {
		// Neon: hollow glowing ring
		float ring = smoothstep(0.44, 0.60, r) * (1.0 - smoothstep(0.78, 0.96, r));
		float dot_c = (1.0 - smoothstep(0.0, 0.24, r)) * 0.55;
		col = mix(vec3(0.75, 0.35, 0.99), vec3(0.22, 0.94, 0.98), ring);
		alpha = clamp(ring + dot_c, 0.0, 1.0);
	} else if (trail_id == 9) {
		// Rainbow: cycling spectrum dot
		alpha = 1.0 - smoothstep(0.78, 0.96, r);
		float hue = fract(TIME * 0.55 + (p.x + p.y) * 0.22);
		col = clamp(abs(mod(hue * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
	}

	COLOR = vec4(col, COLOR.a * alpha);
}
