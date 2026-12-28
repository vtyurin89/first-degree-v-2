shader_type spatial;

uniform vec3 steel : source_color;
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tread : repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool evening;
uniform bool checker_plate = false;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float up = (mat3(INV_VIEW_MATRIX) * NORMAL).y;
	float sky = smoothstep(-0.18, 0.95, up);
	vec2 p = world_pos.xz + world_pos.y * vec2(0.63, -0.84);
	float mottling = texture(grain, p * 1.35).r - 0.68;
	float brushing = texture(grain, p * vec2(2.5, 12.0)).r - 0.68;
	float finish = clamp(mottling * 1.6 + brushing * 1.1, -0.29, 0.29);
	ALBEDO = steel * mix(0.42, 1.12, sky) * (evening ? 0.64 : 1.0) * (1.0 + finish);
	AO = mix(0.58, 1.0, sky);
	METALLIC = 0.5;
	ROUGHNESS = 0.54 - finish * 0.46;
	if (checker_plate) {
		vec3 plate = texture(tread, world_pos.xz / 0.135).rgb;
		vec2 slope = (plate.gb * 2.0 - 1.0) * sky;
		vec3 bevel = mat3(VIEW_MATRIX) * vec3(slope.x, 0.0, slope.y);
		NORMAL = normalize(NORMAL + 0.65 * bevel);
		ALBEDO *= 1.0 + sky * (0.56 * plate.r - 0.12) + 0.53 * slope.x;
		ROUGHNESS += sky * (0.06 - plate.r * 0.22);
	}
}
