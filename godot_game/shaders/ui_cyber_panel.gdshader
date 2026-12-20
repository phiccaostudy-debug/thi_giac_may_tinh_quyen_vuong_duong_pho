shader_type canvas_item;

uniform vec4 bg_top : source_color = vec4(0.03, 0.05, 0.11, 0.94);
uniform vec4 bg_bottom : source_color = vec4(0.015, 0.02, 0.055, 0.96);
uniform vec4 accent_color : source_color = vec4(0.18, 0.88, 1.0, 1.0);
uniform float scanline_strength : hint_range(0.0, 0.3) = 0.08;
uniform float border_glow : hint_range(0.0, 2.0) = 0.85;

void fragment() {
	vec3 col = mix(bg_top.rgb, bg_bottom.rgb, UV.y);

	// Subtle horizontal arcade scanlines
	float scan = sin(UV.y * 220.0) * 0.5 + 0.5;
	col *= 1.0 - scanline_strength * (1.0 - scan);

	// Soft diagonal cyber sheen
	float diag = smoothstep(0.18, 0.5, fract((UV.x * 0.65 + UV.y * 0.35) - TIME * 0.06));
	col += accent_color.rgb * diag * 0.035;

	// Neon edge highlight along top and left edge
	float top_edge = 1.0 - smoothstep(0.0, 0.025, UV.y);
	float left_edge = 1.0 - smoothstep(0.0, 0.014, UV.x);
	float edge = clamp(top_edge * 0.85 + left_edge, 0.0, 1.0);
	col += accent_color.rgb * edge * border_glow * 0.45;

	float alpha = clamp(mix(bg_top.a, bg_bottom.a, UV.y) + edge * 0.08, 0.0, 0.98);
	COLOR = vec4(col, alpha);
}
