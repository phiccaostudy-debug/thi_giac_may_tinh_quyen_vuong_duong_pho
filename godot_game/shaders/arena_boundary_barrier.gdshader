shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 barrier_color : source_color = vec4(0.20, 0.85, 1.0, 1.0);
uniform vec4 accent_color : source_color = vec4(1.0, 0.30, 0.65, 1.0);
uniform float scroll_speed : hint_range(0.0, 4.0) = 0.5;
uniform float pulse_speed : hint_range(0.0, 6.0) = 2.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.48;

void fragment() {
	float diag = fract((UV.x * 4.0 + UV.y * 6.0) - TIME * scroll_speed);
	float stripe = smoothstep(0.68, 0.82, diag) * (1.0 - smoothstep(0.90, 0.99, diag));
	float scanline = 0.78 + 0.22 * sin(UV.y * 96.0);

	float floor_edge = smoothstep(0.88, 1.0, UV.y);
	float top_edge = 1.0 - smoothstep(0.0, 0.08, UV.y);
	float side_edge = (1.0 - smoothstep(0.0, 0.06, UV.x)) + smoothstep(0.94, 1.0, UV.x);
	float border = clamp(floor_edge + top_edge + side_edge, 0.0, 1.0);

	float fresnel = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.6);

	vec3 col = mix(barrier_color.rgb, accent_color.rgb, clamp(stripe * 0.72 + floor_edge * 0.65, 0.0, 1.0));
	float pulse = 1.35 + 0.25 * sin(TIME * pulse_speed);
	ALBEDO = col * pulse;

	float alpha_val = (0.12 + stripe * 0.34 + border * 0.58 + fresnel * 0.28) * scanline * opacity * 1.45;
	ALPHA = clamp(alpha_val, 0.0, 0.92);
}
