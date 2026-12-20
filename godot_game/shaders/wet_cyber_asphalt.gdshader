shader_type spatial;

uniform vec4 asphalt_color : source_color = vec4(0.06, 0.07, 0.10, 1.0);
uniform vec4 puddle_tint : source_color = vec4(0.10, 0.15, 0.22, 1.0);
uniform vec4 neon_left_color : source_color = vec4(0.20, 0.85, 1.0, 1.0);
uniform vec4 neon_right_color : source_color = vec4(1.0, 0.30, 0.65, 1.0);
uniform float wetness : hint_range(0.0, 1.0) = 0.65;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Smooth deterministic multi-frequency puddle mask without sharp subpixel aliasing
	float w1 = sin(world_pos.x * 0.42 + world_pos.z * 0.31) * cos(world_pos.x * 0.27 - world_pos.z * 0.53);
	float w2 = sin(world_pos.x * 0.85 - world_pos.z * 0.72) * 0.5;
	float puddle_raw = smoothstep(0.05, 0.55, (w1 + w2) * 0.5 + 0.32);
	float puddle = clamp(puddle_raw * wetness, 0.0, 1.0);

	// Subtle asphalt aggregate micro-variation
	float grain = 0.94 + 0.06 * sin(world_pos.x * 3.1 + world_pos.z * 2.7);
	vec3 base_col = asphalt_color.rgb * grain;
	ALBEDO = mix(base_col, puddle_tint.rgb, puddle * 0.55);

	ROUGHNESS = mix(0.82, 0.10, puddle);
	METALLIC = mix(0.04, 0.28, puddle);
	SPECULAR = mix(0.35, 0.85, puddle);

	// Directional neon sheen on wet puddles from left and right street signage
	float left_band = 1.0 - smoothstep(-10.0, 4.5, world_pos.x);
	float right_band = smoothstep(-4.5, 10.0, world_pos.x);
	float lane_focus = 1.0 - smoothstep(1.5, 10.5, abs(world_pos.z + 1.2));
	vec3 neon_refl = (neon_left_color.rgb * left_band + neon_right_color.rgb * right_band) * lane_focus;
	EMISSION = neon_refl * puddle * 0.24;
}
