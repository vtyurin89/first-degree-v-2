shader_type spatial;
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 enamel : source_color;
uniform vec3 oxide : source_color;
uniform vec3 exposed : source_color;
uniform bool kick_plate;
varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

float contact(vec2 p, vec2 half_size) {
	vec2 dist = max(abs(p) - half_size, vec2(0.0));
	return 1.0 - smoothstep(0.0, 0.042, length(dist));
}

void fragment() {
	vec2 p = local_pos.xy;
	float dirt = texture(grain, p * 1.7).r - 0.68;
	float chips = texture(grain, p * 8.5).r - 0.68;
	float scratches = texture(grain, p * vec2(1.3, 24.0)).r - 0.68;
	if (kick_plate) {
		float scuffs = smoothstep(0.035, 0.17, scratches + dirt * 0.7) * (1.0 - smoothstep(0.17, 0.48, abs(p.x)));
		ALBEDO = exposed * (0.72 + dirt * 0.92 + scratches * 0.9 - scuffs * 0.28);
		METALLIC = 0.62;
		ROUGHNESS = 0.46 + scuffs * 0.26;
	} else {
		float outside = step(0.0, local_pos.z);
		float edge = min(0.5 - abs(p.x), 1.075 - abs(p.y));
		float rim = 1.0 - smoothstep(0.008, 0.035, edge + chips * 0.07);
		float wet = 1.0 - smoothstep(0.0, 0.18 + outside * 0.22, p.y + 1.075 + dirt * 0.38);
		float run = texture(grain, p * vec2(9.0, 0.55)).r - 0.68;
		float drip = (1.0 - smoothstep(0.0, 0.46, 0.92 - p.y)) * step(p.y, 0.92) * step(p.x, -0.14);
		float rub = 1.0 - smoothstep(0.05, 0.19, length(p - vec2(0.39, -0.06)));
		float chip = smoothstep(0.02, 0.145, chips + dirt * 0.6);
		float rust = (rim + wet * 0.8 + outside * 0.12) * chip;
		vec3 paint = enamel * (1.0 + dirt * 0.92 - wet * 0.36 - rim * 0.28 - run * (drip * 1.6 + outside));
		paint = mix(paint, exposed, (rim + rub * 0.38) * smoothstep(0.08, 0.18, scratches));
		// Recesses under the hardware stay darker even in diffuse window light.
		float bar = contact(p - vec2(0.0, -0.076), vec2(0.437, 0.058));
		float closer = contact(p - vec2(-0.267, 0.915), vec2(0.15, 0.046));
		float lock = contact(p - vec2(0.39, -0.041), vec2(0.048, 0.135));
		float shadow = mix(max(bar, closer), lock, outside);
		ALBEDO = mix(paint, oxide, clamp(rust, 0.0, 1.0)) * (1.0 - 0.48 * shadow);
		AO = 1.0 - 0.44 * shadow;
		METALLIC = 0.16;
		ROUGHNESS = clamp(0.68 + dirt - rub * 0.21 + rust * 0.18, 0.35, 0.94);
	}
}
