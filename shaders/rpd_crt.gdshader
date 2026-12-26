shader_type spatial;
render_mode unshaded;
uniform sampler2D display : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color;

void vertex() {
	// Project across the curved glass of crt.glb in model coordinates.
	UV = vec2(0.5) + (VERTEX.xy - vec2(0.0, 0.257)) / vec2(0.328, -0.242);
}

void fragment() {
	vec2 edge = UV - 0.5;
	ALBEDO = tint.rgb * texture(display, UV).r * (0.87 - dot(edge, edge) * 0.55);
}
