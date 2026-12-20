shader_type canvas_item;

uniform vec4 color_start : source_color = vec4(0.95, 0.42, 0.12, 1.0);
uniform vec4 color_end : source_color = vec4(1.0, 0.88, 0.24, 1.0);
uniform vec4 sheen_color : source_color = vec4(1.0, 0.98, 0.88, 1.0);
uniform float fill_ratio : hint_range(0.0, 1.0) = 1.0;
uniform float right_to_left : hint_range(0.0, 1.0) = 0.0;
uniform float skew_x : hint_range(-0.4, 0.4) = 0.0;
uniform float sheen_speed : hint_range(0.0, 3.0) = 0.75;
uniform float pulse_danger : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float half_skew = abs(skew_x) * 0.5;
	float sx = UV.x + (UV.y - 0.5) * skew_x;
	float x_norm = (sx - half_skew) / max(1.0 - 2.0 * half_skew, 0.2);

	if (x_norm < 0.0 || x_norm > 1.0) {
		COLOR = vec4(0.0);
	} else {
		// If right_to_left > 0.5, fill anchors from left edge (0..fill_ratio);
		// otherwise (P1 right-aligned bar), fill anchors from right edge toward center Timer!
		float u = mix(1.0 - x_norm, x_norm, step(0.5, right_to_left));
		if (u > fill_ratio) {
			COLOR = vec4(0.0);
		} else {
			float grad_t = clamp(u / max(fill_ratio, 0.001), 0.0, 1.0);
			vec3 col = mix(color_start.rgb, color_end.rgb, grad_t);

			// Top half glass bevel highlight
			float bevel = (1.0 - smoothstep(0.06, 0.50, UV.y)) * 0.26;
			col += vec3(bevel);

			// Subtle 10-segment arcade gauge tick lines
			float tick_pos = fract(x_norm * 10.0);
			float tick_line = 1.0 - smoothstep(0.0, 0.06, min(tick_pos, 1.0 - tick_pos));
			col *= 1.0 - tick_line * 0.16;

			// Animated diagonal energy sweep inside filled region
			float sweep_pos = fract(TIME * sheen_speed);
			float dist_sweep = abs((x_norm + UV.y * 0.22) - sweep_pos * 1.4 + 0.2);
			float sheen = (1.0 - smoothstep(0.0, 0.12, dist_sweep)) * 0.44;
			col += sheen_color.rgb * sheen;

			// Bright crisp leading edge at current HP/EX tip
			float tip = 1.0 - smoothstep(0.0, 0.03, abs(u - fill_ratio));
			col += sheen_color.rgb * tip * 0.62;

			// Danger / Full-EX pulse
			float pulse = (sin(TIME * 10.0) * 0.5 + 0.5) * pulse_danger;
			col *= 1.0 + pulse * 0.36;

			COLOR = vec4(col, 1.0);
		}
	}
}
