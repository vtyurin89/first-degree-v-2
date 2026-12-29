shader_type spatial;

uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 enamel : source_color;
uniform vec3 steel : source_color;
varying vec3 position;

void vertex() {
	position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Oblique projection keeps grain visible on jambs in both corridor directions.
	vec2 uv = vec2(position.x + position.z, position.y + 0.37 * (position.x - position.z));
	float mottle = texture(grain, uv * 1.6).r - 0.68;
	float fleck = texture(grain, uv * 9.0).r - 0.68;
	float base = 1.0 - smoothstep(0.02, 0.32, position.y);
	// Keep the enamel intact. Slight polishing is most visible on lower bevels.
	float wear = COLOR.g * (0.2 + 0.8 * base) * smoothstep(0.025, 0.16, mottle + fleck * 0.25);
	vec3 paint = enamel * (1.12 + mottle * 0.32 + fleck * 0.08);
	ALBEDO = mix(paint, steel, wear * 0.025) * COLOR.r * (1.0 - base * 0.08);
	ROUGHNESS = 0.60 + mottle * 0.25 - wear * 0.055;
	METALLIC = 0.23;
}
