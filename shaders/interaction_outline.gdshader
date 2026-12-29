shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;
// The unshifted pass marks the visible union of all parts first.
// Each following pass paints only pixels outside that union, once.
stencil_mode read, write, compare_not_equal, 1;

uniform vec3 ivory : source_color = vec3(1.0, 0.96, 0.84);
uniform vec2 direction = vec2(0.0);
uniform float fade = 1.0;
uniform sampler2D cutout : hint_default_white, filter_linear_mipmap;
uniform float threshold = 0.0;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	float pixels = clamp(VIEWPORT_SIZE.y / 540.0, 1.5, 3.0);
	clip.xy += direction * (2.0 * pixels / VIEWPORT_SIZE) * clip.w;
	POSITION = clip;
}

void fragment() {
	if (threshold > 0.0 && texture(cutout, UV).a < threshold) {
		discard;
	}
	bool edge = dot(direction, direction) > 0.0;
	ALBEDO = ivory * (edge ? 2.0 : 1.0);
	ALPHA = fade * (edge ? 0.96 : 0.085);
}
