shader_type spatial;
render_mode cull_disabled, shadows_disabled;

uniform vec3 wire : source_color;

void fragment() {
	vec2 p = UV * vec2(5.7, 1.84);
	vec2 lattice = vec2(p.x + p.y, p.x - p.y) / 0.135;
	vec2 width = max(fwidth(lattice), vec2(0.001));
	vec2 dist = abs(fract(lattice + 0.5) - 0.5);
	vec2 coverage = clamp((0.038 - dist) / width + 0.5, 0.0, 1.0);
	coverage = mix(coverage, vec2(0.076), smoothstep(vec2(0.13), vec2(0.75), width));
	ALBEDO = wire;
	ALPHA = 1.0 - (1.0 - coverage.x) * (1.0 - coverage.y);
}
