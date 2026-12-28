shader_type spatial;

uniform vec3 glass : source_color;
uniform vec3 fabric : source_color;
uniform vec3 lamp : source_color;
uniform int style;
uniform int light_mode;
uniform bool evening;

varying flat vec3 apartment;

void vertex() {
	apartment = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	int dressing = apartment.x > 0.5 ? int(apartment.y) : style;
	int mode = apartment.x > 0.5 ? int(apartment.z) : light_mode;
	bool illuminated = mode == 1 || (evening && mode == 2);
	float x = UV.x;
	float y = UV.y;
	vec2 footprint = fwidth(UV);
	vec3 pane = glass * (1.25 - 0.78 * y);
	float transmission = 1.0;
	if (dressing == 1 || dressing == 2) {
		float drop = dressing == 1 ? 0.47 : 0.91;
		float slat = 0.76 + 0.24 * cos(y * 175.93) * (1.0 - smoothstep(0.2, 0.5, footprint.y * 28.0));
		if (y < drop) {
			pane = fabric * slat;
			transmission = 0.34 * slat;
		}
	} else if (dressing >= 3) {
		float folds = 0.68 + (0.22 * sin(x * 48.0 + y * 0.9) + 0.1 * sin(x * 84.0)) * (1.0 - smoothstep(0.015, 0.04, footprint.x));
		float gap = dressing == 3 ? 0.015 : 0.09 + 0.13 * y;
		if (abs(x - 0.51) > gap) {
			pane = fabric * folds;
			transmission = 0.72 * folds;
		}
	}
	float rim = smoothstep(0.0, 0.09, min(min(x, 1.0 - x), min(y, 1.0 - y)));
	ALBEDO = pane * (evening ? 0.18 : 0.68) * (0.48 + rim * 0.52);
	EMISSION = illuminated ? lamp * transmission * (0.38 + 0.3 * rim) : glass * (evening ? 0.025 : 0.13);
	ROUGHNESS = 0.58;
}
