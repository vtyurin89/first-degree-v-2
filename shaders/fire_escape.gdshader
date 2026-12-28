shader_type spatial;

uniform vec3 steel : source_color;
uniform bool evening;
uniform bool checker_plate = false;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Upward-facing steel catches more diffuse skylight than the vertical webs.
	float up = (mat3(INV_VIEW_MATRIX) * NORMAL).y;
	float sky = smoothstep(-0.18, 0.95, up);
	ALBEDO = steel * mix(0.42, 1.12, sky) * (evening ? 0.64 : 1.0);
	AO = mix(0.58, 1.0, sky);
	METALLIC = 0.5;
	ROUGHNESS = 0.54;
	if (checker_plate) {
		vec2 tile = world_pos.xz * 22.0;
		vec2 cell = fract(tile) - 0.5;
		float tilt = mod(floor(tile.x) + floor(tile.y), 2.0) * 2.0 - 1.0;
		vec2 stamp = vec2(cell.x + tilt * cell.y, cell.x - tilt * cell.y);
		float d = length(stamp * vec2(1.8, 7.5));
		float lod = 1.0 - smoothstep(0.1, 0.48, length(fwidth(tile)));
		float relief = (1.0 - smoothstep(0.6, 1.0, d)) * lod * sky;
		NORMAL = normalize(NORMAL - 0.04 * vec3(dFdx(relief), dFdy(relief), 0.0));
		ROUGHNESS = 0.57 - relief * 0.1;
	}
}
