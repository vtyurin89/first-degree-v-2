shader_type spatial;

// Local coordinates keep runoff aligned with the 2.25 m window bays.
uniform vec3 brick : source_color;
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D masonry : repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool evening;
varying vec3 local_pos;
varying vec3 face;

void vertex() {
	local_pos = VERTEX;
	face = NORMAL;
}

void fragment() {
	float x = abs(face.x) > 0.5 ? local_pos.z : local_pos.x;
	float y = local_pos.y + MODEL_MATRIX[3].y + 6.9;
	vec2 p = vec2(x, y);
	vec2 pattern = texture(masonry, p / vec2(4.96, 3.36)).rg;
	float grit = texture(grain, p * 0.47).r;
	float patches = texture(grain, p * 0.091).r;
	vec3 clay = brick * (0.68 + 0.48 * pattern.r + 0.36 * grit);
	clay = mix(clay, vec3(0.16, 0.14, 0.13), pattern.g * 0.48);
	float sill = abs(mod(x, 2.25) - 1.125);
	float below = mod(1.5 - y, 3.15);
	float streak = texture(grain, p * vec2(1.9, 0.14)).r;
	float runoff = (1.0 - smoothstep(0.46, 0.67, sill)) * (1.0 - smoothstep(0.0, 0.9, below));
	clay *= (0.78 + patches * 0.55) * (1.0 - runoff * (0.16 + streak * 0.45));
	clay *= mix(0.56, 1.0, smoothstep(0.95, 2.1, y));
	ALBEDO = clay * (evening ? vec3(0.32, 0.43, 0.61) : vec3(1.0));
	ROUGHNESS = 0.96;
}
