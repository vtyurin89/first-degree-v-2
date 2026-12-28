shader_type spatial;

uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 asphalt : source_color;

uniform vec2 blue_car;
uniform vec2 maroon_car;
uniform bool evening;
varying vec2 road;

void vertex() {
	road = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float under_car(vec2 offset, float length_half) {
	vec2 d = abs(offset) - vec2(0.7, length_half - 0.35);
	return 1.0 - smoothstep(0.0, 0.62, length(max(d, vec2(0.0))));
}

void fragment() {
	float grit = texture(grain, road * 1.75).r;
	float stain = texture(grain, road * vec2(0.12, 0.075)).r;
	float damp = smoothstep(0.56, 0.82, stain);
	// Keep the wet sheen close to the curb. Only reflected light brightens it.
	float gutter = 1.0 - smoothstep(0.09, 0.43, abs(road.x - 23.02));
	float pool = gutter * smoothstep(0.62, 0.77, stain);
	float shade = max(under_car(road - blue_car, 2.48), under_car(road - maroon_car, 2.3));
	float worn = texture(grain, road * vec2(0.38, 0.16)).r;
	float tone = clamp(1.0 + (grit - 0.68) * 0.65 + (worn - 0.68) * 1.1, 0.74, 1.24);
	ALBEDO = asphalt * (evening ? 0.85 : 1.85) * tone * (1.0 - 0.14 * damp - 0.16 * pool);
	AO = (1.0 - 0.8 * shade) * (1.0 - 0.22 * gutter);
	ROUGHNESS = mix(0.84 - 0.12 * damp, 0.4, pool);
	SPECULAR = mix(0.23, 0.36, pool);
}
