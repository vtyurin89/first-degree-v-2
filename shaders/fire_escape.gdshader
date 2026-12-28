shader_type spatial;

uniform sampler2D grain : source_color, repeat_enable;
uniform vec3 paint : source_color;
uniform vec3 rust : source_color;
uniform vec3 bare : source_color;
uniform bool evening;
uniform bool checker_plate = false;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = vec2(world_pos.x + world_pos.z, world_pos.y + world_pos.z * 0.37);
	float wear = texture(grain, p * 1.8).r;
	float fleck = texture(grain, p * 6.5).r;
	float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	float exposed = (1.0 - smoothstep(0.0, 0.06, edge)) * smoothstep(0.63, 0.81, fleck);
	vec3 coat = mix(paint, rust, smoothstep(0.72, 0.79, wear * 0.7 + fleck * 0.3));
	if (checker_plate) {
		vec2 tile = world_pos.xz * 22.0;
		vec2 cell = fract(tile) - 0.5;
		float tilt = mod(floor(tile.x) + floor(tile.y), 2.0) * 2.0 - 1.0;
		vec2 stamp = vec2(cell.x + tilt * cell.y, cell.x - tilt * cell.y);
		float d = length(stamp * vec2(1.8, 7.5));
		float lod = 1.0 - smoothstep(0.1, 0.48, length(fwidth(tile)));
		float relief = (1.0 - smoothstep(0.6, 1.0, d)) * lod;
		NORMAL = normalize(NORMAL - 0.04 * vec3(dFdx(relief), dFdy(relief), 0.0));
		exposed = max(exposed, relief * 0.55);
	}
	ALBEDO = mix(coat, bare, exposed * 0.58) * (evening ? 0.52 : 1.0);
	METALLIC = 0.24 + exposed * 0.32;
	ROUGHNESS = 0.8 - exposed * 0.33;
}
