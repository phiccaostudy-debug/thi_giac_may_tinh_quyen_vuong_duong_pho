extends RefCounted
class_name UIDesignTokens

## Shared Cyberpunk Arcade Fighting UI Design Tokens, Shader Backdrops & Angled Plates.
## Zero static Resource caches to keep exit reference count at 0.

const COL_BG_DARK    := Color(0.032, 0.048, 0.098, 0.92)
const COL_BG_CARD    := Color(0.055, 0.078, 0.145, 0.95)
const COL_GOLD       := Color(1.00, 0.80, 0.22)
const COL_CYAN       := Color(0.18, 0.88, 1.00)
const COL_CRIMSON    := Color(0.98, 0.24, 0.34)
const COL_EMERALD    := Color(0.20, 0.95, 0.56)
const COL_VIOLET     := Color(0.76, 0.32, 1.00)
const COL_TEXT_MAIN  := Color(0.95, 0.97, 1.00)
const COL_TEXT_MUTED := Color(0.68, 0.76, 0.88)

const BRANCH_COLORS := {
	"root": Color(1.0, 0.82, 0.24),
	"atk":  Color(1.0, 0.34, 0.28),
	"def":  Color(0.22, 0.94, 0.58),
	"ki":   Color(0.24, 0.84, 1.0),
}

const FONT_DISPLAY_PATH := "res://assets_new/ui/fonts/ChakraPetch-Bold.ttf"
const FONT_BODY_BOLD_PATH := "res://assets_new/ui/fonts/BeVietnamPro-Bold.ttf"
const FONT_BODY_PATH := "res://assets_new/ui/fonts/BeVietnamPro-Regular.ttf"
const SHADER_PANEL_PATH := "res://shaders/ui_cyber_panel.gdshader"
const SHADER_BAR_PATH := "res://shaders/ui_energy_bar.gdshader"


static func get_font_display() -> Font:
	return load(FONT_DISPLAY_PATH) as Font if ResourceLoader.exists(FONT_DISPLAY_PATH) else null


static func get_font_body_bold() -> Font:
	return load(FONT_BODY_BOLD_PATH) as Font if ResourceLoader.exists(FONT_BODY_BOLD_PATH) else null


static func get_font_body() -> Font:
	return load(FONT_BODY_PATH) as Font if ResourceLoader.exists(FONT_BODY_PATH) else null


static func make_glass(
	bg: Color = COL_BG_DARK,
	border: Color = Color(1, 1, 1, 0.16),
	radius: int = 8,
	pad_x: int = 16,
	pad_y: int = 12
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.border_width_top = 2
	sb.border_width_left = 3
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0, 0, 0, 0.50)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0, 5)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


static func make_slanted_bar(
	fill_col: Color,
	skew_x: float = 0.0,
	radius: int = 3,
	border_col: Color = Color(0, 0, 0, 0)
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill_col
	sb.skew = Vector2(skew_x, 0.0)
	sb.set_corner_radius_all(radius)
	if border_col.a > 0.01:
		sb.border_color = border_col
		sb.set_border_width_all(1)
	return sb


static func make_badge_box(accent: Color, skew_x: float = -0.14) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(accent.r * 0.18, accent.g * 0.18, accent.b * 0.22, 0.94)
	sb.border_color = accent
	sb.set_border_width_all(2)
	sb.border_width_bottom = 3
	sb.skew = Vector2(skew_x, 0.0)
	sb.set_corner_radius_all(4)
	sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.28)
	sb.shadow_size = 10
	return sb


static func make_cyber_panel_backdrop(
	accent: Color,
	bg_top: Color = Color(0.032, 0.050, 0.115, 0.92),
	bg_bottom: Color = Color(0.014, 0.020, 0.052, 0.96)
) -> ColorRect:
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(SHADER_PANEL_PATH):
		var sh := load(SHADER_PANEL_PATH) as Shader
		if sh != null:
			var mat := ShaderMaterial.new()
			mat.shader = sh
			mat.set_shader_parameter("bg_top", bg_top)
			mat.set_shader_parameter("bg_bottom", bg_bottom)
			mat.set_shader_parameter("accent_color", Color(accent.r, accent.g, accent.b, 1.0))
			mat.set_shader_parameter("scanline_strength", 0.09)
			mat.set_shader_parameter("border_glow", 0.95)
			rect.material = mat
			return rect
	rect.color = bg_top
	return rect


static func make_energy_bar_rect(
	col_start: Color,
	col_end: Color,
	sheen_col: Color = Color(1.0, 0.98, 0.88, 1.0),
	right_to_left: float = 0.0,
	sheen_speed: float = 0.72,
	skew_x: float = 0.0
) -> ColorRect:
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(SHADER_BAR_PATH):
		var sh := load(SHADER_BAR_PATH) as Shader
		if sh != null:
			var mat := ShaderMaterial.new()
			mat.shader = sh
			mat.set_shader_parameter("color_start", Color(col_start.r, col_start.g, col_start.b, 1.0))
			mat.set_shader_parameter("color_end", Color(col_end.r, col_end.g, col_end.b, 1.0))
			mat.set_shader_parameter("sheen_color", Color(sheen_col.r, sheen_col.g, sheen_col.b, 1.0))
			mat.set_shader_parameter("fill_ratio", 1.0)
			mat.set_shader_parameter("right_to_left", right_to_left)
			mat.set_shader_parameter("skew_x", skew_x)
			mat.set_shader_parameter("sheen_speed", sheen_speed)
			mat.set_shader_parameter("pulse_danger", 0.0)
			rect.material = mat
			return rect
	rect.color = col_end
	return rect


static func style_button(btn: Button, accent: Color, filled: bool = false, font_sz: int = 15, font_bold: Font = null) -> void:
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", font_sz)
	var f := font_bold if font_bold != null else get_font_body_bold()
	if f != null:
		btn.add_theme_font_override("font", f)

	if not btn.has_meta("_hover_sfx_wired"):
		btn.set_meta("_hover_sfx_wired", true)
		var play_hover := func():
			if btn.is_inside_tree() and not btn.disabled:
				var sm := btn.get_tree().root.get_node_or_null("SoundManager")
				if sm != null and sm.has_method("play_ui_hover"):
					sm.play_ui_hover()
		btn.mouse_entered.connect(play_hover)
		btn.focus_entered.connect(play_hover)

	var normal := StyleBoxFlat.new()
	normal.skew = Vector2(-0.10 if filled else -0.07, 0.0)
	normal.set_corner_radius_all(4)
	normal.content_margin_left = 18 if filled else 14
	normal.content_margin_right = 16 if filled else 14
	normal.content_margin_top = 10 if filled else 8
	normal.content_margin_bottom = 10 if filled else 8

	if filled:
		normal.bg_color = Color(accent.r * 0.24, accent.g * 0.22, accent.b * 0.14, 0.96)
		normal.border_color = accent
		normal.border_width_left = 7
		normal.border_width_top = 2
		normal.border_width_right = 2
		normal.border_width_bottom = 2
		normal.shadow_color = Color(accent.r, accent.g, accent.b, 0.34)
		normal.shadow_size = 12
		normal.shadow_offset = Vector2(0, 4)

		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = Color(accent.r * 0.42, accent.g * 0.38, accent.b * 0.22, 1.0)
		hover.border_color = accent.lightened(0.35)
		hover.shadow_size = 16

		var pressed := normal.duplicate() as StyleBoxFlat
		pressed.bg_color = Color(accent.r * 0.16, accent.g * 0.15, accent.b * 0.10, 1.0)
		pressed.shadow_size = 4

		btn.add_theme_stylebox_override("normal", normal)
		btn.add_theme_stylebox_override("hover", hover)
		btn.add_theme_stylebox_override("focus", hover)
		btn.add_theme_stylebox_override("pressed", pressed)
		btn.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90))
		btn.add_theme_color_override("font_hover_color", Color.WHITE)
		btn.add_theme_color_override("font_focus_color", Color.WHITE)
		btn.add_theme_color_override("font_pressed_color", accent.lightened(0.4))
		return

	normal.bg_color = Color(0.055, 0.080, 0.150, 0.90)
	normal.border_color = Color(accent.r, accent.g, accent.b, 0.78)
	normal.border_width_left = 5
	normal.border_width_top = 1
	normal.border_width_right = 1
	normal.border_width_bottom = 2
	normal.shadow_color = Color(0, 0, 0, 0.40)
	normal.shadow_size = 8
	normal.shadow_offset = Vector2(0, 3)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.095, 0.140, 0.255, 0.98)
	hover.border_color = accent.lightened(0.32)
	hover.border_width_top = 2
	hover.border_width_right = 2

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.035, 0.055, 0.110, 1.0)
	pressed.shadow_size = 2

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_color_override("font_color", COL_TEXT_MAIN)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)


static func make_skill_card_style(bg: Color, accent_left: Color, shadow_a: float = 0.35, highlight_border: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_width_left = 5
	sb.border_width_top = 2 if highlight_border else 1
	sb.border_width_right = 2 if highlight_border else 1
	sb.border_width_bottom = 2
	sb.border_color = accent_left
	sb.set_corner_radius_all(8)
	sb.shadow_color = Color(0, 0, 0, shadow_a)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 3)
	sb.content_margin_left = 12
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


static func style_label_shadow(
	lbl: Label,
	size: int,
	col: Color,
	use_display: bool = false,
	font_disp: Font = null,
	font_bold: Font = null
) -> void:
	if use_display:
		var fd := font_disp if font_disp != null else get_font_display()
		if fd != null:
			lbl.add_theme_font_override("font", fd)
	else:
		var fb := font_bold if font_bold != null else get_font_body_bold()
		if fb != null:
			lbl.add_theme_font_override("font", fb)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.88))
	lbl.add_theme_constant_override("shadow_offset_x", 2)
	lbl.add_theme_constant_override("shadow_offset_y", 2)
