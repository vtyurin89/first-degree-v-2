shader_type sky;
render_mode disable_fog;

uniform vec3 horizon : source_color;
uniform vec3 zenith : source_color;
uniform vec3 cloud_light : source_color;

float hash21(vec2 p) {
	vec3 h = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

float noise_field(vec2 p) {
	vec2 i = floor(p);
	vec2 t = fract(p);
	t = t * t * (3.0 - 2.0 * t);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), t.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0)), t.x), t.y);
}

float cloud_bank(vec2 p) {
	float density = 0.0;
	float weight = 0.52;
	for (int i = 0; i < 5; i++) {
		density += weight * noise_field(p);
		p = mat2(vec2(1.62, 1.23), vec2(-1.23, 1.62)) * p + vec2(7.0, 4.0);
		weight *= 0.5;
	}
	return density;
}

void sky() {
	float altitude = max(EYEDIR.y, 0.0);
	vec2 p = EYEDIR.xz / (altitude + 0.12);
	float low = cloud_bank(p * vec2(1.9, 2.8));
	float high = cloud_bank(p * 5.3 + low * 0.65);
	float light = smoothstep(0.22, 0.81, low * 0.72 + high * 0.28);
	vec3 base = mix(horizon, zenith, smoothstep(0.0, 0.92, altitude));
	vec3 clouds = mix(base * 0.55, cloud_light, light);
	COLOR = mix(horizon, clouds, smoothstep(0.01, 0.34, altitude));
}
