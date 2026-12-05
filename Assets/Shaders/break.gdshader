shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float seed : hint_range(0.0, 100.0) = 0.0;
uniform float grid_size : hint_range(2.0, 10.0) = 5.0;
uniform float expand : hint_range(0.0, 1.5) = 0.55;

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p + seed) * 43758.5453123);
}

void vertex() {
	float scale = 1.0 + progress * expand;
	VERTEX *= scale;
	UV = (UV - 0.5) * scale + 0.5;
}

void fragment() {
	vec2 burst_uv = (UV - 0.5) / (1.0 + progress * 0.42) + 0.5;
	vec2 p = burst_uv * grid_size;
	vec2 ip = floor(p);
	vec2 fp = fract(p);

	float d1 = 8.0;
	float d2 = 8.0;
	vec2 best_cell = vec2(0.0);
	vec2 best_rnd = vec2(0.0);

	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 neighbor = vec2(float(x), float(y));
			vec2 cell_id = ip + neighbor;
			vec2 rnd = hash22(cell_id);
			vec2 point = neighbor + 0.15 + 0.7 * rnd;
			float d = length(point - fp);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				best_cell = cell_id + 0.15 + 0.7 * rnd;
				best_rnd = rnd;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}

	float edge_dist = (d2 - d1) * 0.5;
	vec2 cell_center = best_cell / grid_size;

	float rot = (best_rnd.x - 0.5) * progress * 1.6;
	float cs = cos(rot);
	float sn = sin(rot);
	vec2 local = burst_uv - cell_center;
	vec2 rotated = vec2(local.x * cs - local.y * sn, local.x * sn + local.y * cs);
	float shard_scale = max(1.0 - progress * 0.55, 0.05);
	vec2 sample_uv = cell_center + rotated / shard_scale;

	float in_bounds = step(0.0, sample_uv.x) * step(sample_uv.x, 1.0) * step(0.0, sample_uv.y) * step(sample_uv.y, 1.0);
	vec4 tex_color = texture(TEXTURE, clamp(sample_uv, vec2(0.0), vec2(1.0)));

	float shard_mask = smoothstep(0.0, 0.05, edge_dist - progress * 0.28);
	float crack_glow = (1.0 - smoothstep(0.0, 0.07, edge_dist)) * smoothstep(0.0, 0.08, progress) * (1.0 - smoothstep(0.15, 0.45, progress));
	float flash = (1.0 - smoothstep(0.0, 0.18, progress)) * 0.85;
	float fade_out = 1.0 - smoothstep(0.55, 1.0, progress);

	vec3 final_rgb = mix(tex_color.rgb * COLOR.rgb, vec3(1.0), clamp(flash + crack_glow * 0.8, 0.0, 1.0));
	float final_alpha = tex_color.a * COLOR.a * in_bounds * shard_mask * fade_out;

	COLOR = vec4(final_rgb, final_alpha);
}
