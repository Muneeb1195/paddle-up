shader_type canvas_item;

uniform int trail_id = 1;

void fragment() {
	float along = clamp(UV.x, 0.0, 1.0); // 0 = tail, 1 = head
	float d = abs(UV.y - 0.5) * 2.0;      // 0 = center, 1 = outer edge
	vec3 col = COLOR.rgb;
	float alpha = 0.0;

	if (trail_id == 1) {
		// Comet: crisp tapered ribbon with bright white-hot head
		float edge = 1.0 - smoothstep(0.65, 1.0, d);
		float fade = pow(along, 1.15);
		col = mix(col, vec3(1.0), smoothstep(0.6, 1.0, along) * (1.0 - smoothstep(0.0, 0.55, d)) * 0.85);
		alpha = edge * fade * 0.9;
	} else if (trail_id == 2) {
		// Fade: wide soft ghostly vapor
		float edge = 1.0 - smoothstep(0.08, 1.0, d);
		float fade = pow(along, 1.9);
		alpha = edge * fade * 0.62;
	} else if (trail_id == 3) {
		// Dashed: crisp scrolling dashed segments with clean gaps
		float edge = 1.0 - smoothstep(0.62, 0.92, d);
		float dash = step(0.42, fract(along * 7.0 - TIME * 4.5));
		float fade = smoothstep(0.0, 0.9, along);
		alpha = edge * dash * fade * 0.92;
	} else if (trail_id == 4) {
		// Glow: luminous energy aura with bright core + wide outer halo
		float core = 1.0 - smoothstep(0.18, 0.42, d);
		float halo = exp(-d * d * 3.0) * 0.72;
		col = mix(col, vec3(1.0), core * 0.75);
		alpha = clamp(core + halo, 0.0, 1.0) * pow(along, 0.9) * 0.92;
	} else if (trail_id == 5) {
		// Spark: electric gold-white crackling pulses
		float jitter = sin(along * 26.0 - TIME * 22.0) * 0.16;
		float dj = abs(d - abs(jitter) * 0.4);
		float core = 1.0 - smoothstep(0.0, 0.45, dj);
		float pulse = 0.35 + 0.65 * step(0.32, fract(along * 11.0 - TIME * 7.0));
		col = mix(vec3(0.98, 0.80, 0.08), vec3(1.0, 0.99, 0.82), core);
		alpha = core * pulse * pow(along, 0.85) * 0.95;
	} else if (trail_id == 6) {
		// Frost: crystalline icy cyan-white faceted diamonds
		float edge = 1.0 - smoothstep(0.55, 0.95, d);
		float cell = abs(fract(along * 6.5 - TIME * 2.5) - 0.5) * 2.0;
		float facet = 1.0 - smoothstep(0.42, 0.88, cell + d * 0.65);
		col = mix(vec3(0.22, 0.74, 0.97), vec3(0.92, 0.98, 1.0), facet);
		alpha = max(edge * 0.25, facet) * pow(along, 0.95) * 0.92;
	} else if (trail_id == 7) {
		// Ember: flickering flame ribbon with heat-wave wobble
		float wave = sin(along * 16.0 - TIME * 12.0) * 0.18 * (1.0 - along);
		float dw = abs((UV.y - 0.5) * 2.0 - wave);
		float body = 1.0 - smoothstep(0.32, 0.95, dw);
		vec3 tail_col = vec3(0.86, 0.15, 0.15);
		vec3 mid_col = vec3(0.98, 0.57, 0.24);
		vec3 head_col = vec3(1.0, 0.96, 0.65);
		col = mix(tail_col, mid_col, smoothstep(0.0, 0.55, along));
		col = mix(col, head_col, smoothstep(0.55, 1.0, along) * (1.0 - smoothstep(0.0, 0.5, dw)));
		float flicker = 0.78 + 0.22 * sin(along * 20.0 - TIME * 18.0);
		alpha = body * flicker * pow(along, 0.95) * 0.92;
	} else if (trail_id == 8) {
		// Neon: high-contrast hollow double-rail laser
		float rail = smoothstep(0.46, 0.62, d) * (1.0 - smoothstep(0.76, 0.94, d));
		float center = (1.0 - smoothstep(0.0, 0.20, d)) * (0.45 + 0.35 * sin(TIME * 8.0 + along * 8.0));
		col = mix(vec3(0.75, 0.35, 0.99), vec3(0.22, 0.94, 0.98), rail);
		alpha = clamp(rail + center, 0.0, 1.0) * pow(along, 0.85) * 0.95;
	} else if (trail_id == 9) {
		// Rainbow: spatial animated full-spectrum gradient along the trail
		float edge = 1.0 - smoothstep(0.62, 1.0, d);
		float hue = fract(along * 1.4 - TIME * 0.9);
		vec3 rainbow = clamp(abs(mod(hue * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
		col = mix(rainbow, vec3(1.0), (1.0 - smoothstep(0.0, 0.35, d)) * 0.25);
		alpha = edge * pow(along, 0.9) * 0.92;
	}

	COLOR = vec4(col, COLOR.a * alpha);
}
