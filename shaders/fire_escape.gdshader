shader_type spatial;

uniform vec3 steel : source_color;
uniform vec3 oxide : source_color;
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tread : repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool evening;
uniform bool checker_plate = false;
varying vec3 world_pos;
varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float up = (mat3(INV_VIEW_MATRIX) * NORMAL).y;
	float sky = smoothstep(-0.18, 0.95, up);
	vec2 p = world_pos.xz + world_pos.y * vec2(0.63, -0.84);
	float mottling = texture(grain, p * 1.35).r - 0.68;
	float brushing = texture(grain, p * vec2(2.5, 12.0)).r - 0.68;
	float finish = clamp(mottling * 1.6 + brushing * 1.1, -0.29, 0.29);
	// The grain breaks up deposits along seams, rather than tinting the whole surface.
	float chips = texture(grain, p * 5.2).r - 0.68;
	float fleck = smoothstep(-0.085, 0.095, chips + mottling * 0.75);
	vec2 edge = min(UV, 1.0 - UV);
	// Thin posts pick up oxidation around the welded collars.
	float radius = length(local_pos.xz);
	float seam = 1.0 - smoothstep(0.0, 0.13, edge.y);
	float grime = seam * 0.34;
	float corrosion = seam * fleck * 0.62;
	float polished = sky * smoothstep(0.0, 0.08, edge.y) * (0.22 + finish);
	ALBEDO = steel * mix(0.42, 1.12, sky) * (evening ? 0.64 : 1.0) * (1.0 + finish);
	AO = mix(0.58, 1.0, sky);
	METALLIC = 0.5;
	ROUGHNESS = 0.54 - finish * 0.46;
	if (checker_plate) {
		// Recessed tread edges collect dirt while foot traffic burnishes the raised pattern.
		float border = 1.0 - smoothstep(0.02, 0.21, min(edge.x, edge.y) + mottling * 0.42);
		float traffic = smoothstep(0.04, 0.41, edge.x + chips * 0.35);
		grime = border * 0.52 + (1.0 - traffic) * 0.12;
		corrosion = border * smoothstep(-0.055, 0.095, chips + mottling) * 0.9;
		vec3 plate = texture(tread, world_pos.xz / 0.135).rgb;
		polished = traffic * sky * (0.13 + 0.58 * plate.r);
		vec2 slope = (plate.gb * 2.0 - 1.0) * sky;
		vec3 bevel = mat3(VIEW_MATRIX) * vec3(slope.x, 0.0, slope.y);
		NORMAL = normalize(NORMAL + 0.65 * bevel);
		ALBEDO *= 1.0 + sky * (0.56 * plate.r - 0.12) + 0.53 * slope.x;
		ROUGHNESS += sky * (0.06 - plate.r * 0.22);
	}
	if (!checker_plate) {
		float near_joint = 1.0 - smoothstep(0.0, 0.17, abs(local_pos.y) > 0.38 ? abs(abs(local_pos.y) - 0.49) : 1.0);
		float post = (1.0 - smoothstep(0.03, 0.05, radius)) * near_joint;
		float patina = smoothstep(0.66, 0.77, texture(grain, p * 0.64).r + 0.65 * chips);
		corrosion = max(corrosion, post * 0.88 + (1.0 - post) * patina * 0.32);
		grime += 0.25 * post + patina * 0.24;
		ROUGHNESS += 0.075;
	}
	ALBEDO = mix(ALBEDO, oxide * (evening ? 0.45 : 0.78), corrosion);
	ALBEDO *= 1.0 - grime + polished * 0.32;
	ROUGHNESS = clamp(ROUGHNESS + grime * 0.32 + corrosion * 0.26 - polished * 0.19, 0.3, 0.94);
	METALLIC = clamp(0.5 + polished * 0.26 - corrosion * 0.54 - grime * 0.26, 0.08, 0.8);
}
