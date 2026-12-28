shader_type canvas_item;

// Normalized position of the cigarette tip in anna_shirt.png.
uniform vec2 tip = vec2(0.336, 0.560);

void fragment() {
	vec4 art = COLOR;
	float ink = dot(art.rgb, vec3(0.299, 0.587, 0.114));
	vec2 p = UV - tip;
	float h = clamp(-p.y / 0.41, 0.0, 1.0);
	float phase = h * 10.0 - TIME * 2.1;
	float x = p.x + 0.19 * (1.0 - exp(-h * 3.2))
		+ h * (0.047 * sin(phase) + 0.018 * sin(phase * 1.7));
	float width = 0.004 + h * 0.021;
	float smoke = exp(-x*x / (width*width)) * (1.0 - smoothstep(0.1, 1.0, h));
	smoke *= smoothstep(0.0, 0.025, h) * (0.48 + 0.1 * sin(phase));
	float heat = pow(0.5 + 0.5 * sin(TIME * 1.85), 3.0);
	float radius = length(p);
	float ember = 1.0 - smoothstep(0.005, 0.009, radius);
	float glow = exp(-radius * 88.0) * (0.24 + heat * 0.47);
	float ash = art.a + smoke * (1.0 - art.a);
	vec3 col = mix(vec3(ink), vec3(0.8), smoke);
	float fire = max(ember, glow);
	col = mix(col, vec3(0.92 + 0.08 * heat, 0.26 + 0.34 * heat, 0.06), fire);
	COLOR = vec4(col, max(ash, fire));
}
