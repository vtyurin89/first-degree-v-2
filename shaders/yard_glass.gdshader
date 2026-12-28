shader_type spatial;
render_mode shadows_disabled;

uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color;
uniform vec3 dust : source_color;

void fragment() {
	vec2 margin = min(UV, 1.0 - UV) * vec2(2.6, 1.8);
	float edge = 1.0 - smoothstep(0.0, 0.23, min(margin.x, margin.y));
	float streak = texture(grain, UV * vec2(9.0, 0.62)).r;
	float speck = texture(grain, UV * vec2(5.3, 3.7)).r;
	float grime = smoothstep(0.64, 0.79, mix(streak, speck, 0.44)) * (0.13 + edge * 0.78);
	ALBEDO = mix(tint, dust, grime);
	ROUGHNESS = 0.45 + grime * 0.38;
	SPECULAR = 0.05;
	ALPHA = 0.08 + grime * 0.22;
}
