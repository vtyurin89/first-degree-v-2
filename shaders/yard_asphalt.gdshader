shader_type spatial;

uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 asphalt : source_color;
uniform vec3 sky : source_color;
uniform bool evening;
varying vec2 road;

void vertex() {
	road = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float grit = texture(grain, road * 1.75).r;
	float stain = texture(grain, road * vec2(0.19, 0.11)).r;
	float patches = texture(grain, road * vec2(0.31, 0.16) + stain * 0.42).r;
	float gutter = 1.0 - smoothstep(0.0, 0.48, abs(road.x - 23.15));
	float wet = smoothstep(0.685, 0.748, mix(stain, patches, 0.54) + gutter * 0.065);
	// Shallow pools collect at broken intervals on the road side of the curb.
	float shore = abs(road.x - 22.97) + (patches - 0.68) * 1.6;
	float pool = (1.0 - smoothstep(0.12, 0.18, shore)) * smoothstep(0.65, 0.73, stain);
	wet = max(wet, pool);
	float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = asphalt * (evening ? 0.53 : 1.0) * (0.34 + grit) * (1.0 - wet * 0.38);
	EMISSION = sky * wet * (0.048 + 0.44 * grazing + 0.13 * pool);
	ROUGHNESS = mix(0.91, 0.28, wet) - 0.19 * pool;
}
