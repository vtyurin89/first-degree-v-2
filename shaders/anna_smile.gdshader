shader_type canvas_item;
uniform sampler2D base : source_color, filter_linear;

// Keep the outer silhouette from the final cel. Only expose the mouth and cheek.
void fragment() {
	vec2 p = UV;
	float top = mix(0.37, 0.24, smoothstep(0.46, 0.75, p.x));
	float bottom = mix(0.65, 0.46, smoothstep(0.55, 0.96, p.x));
	float right = 0.99 - 0.20 * p.y;
	float mask = smoothstep(top, top + 0.035, p.y) * (1.0 - smoothstep(bottom - 0.035, bottom, p.y));
	mask *= smoothstep(0.09, 0.11, p.x) * (1.0 - smoothstep(right - 0.012, right, p.x));
	COLOR = mix(texture(base, p), COLOR, mask);
}
