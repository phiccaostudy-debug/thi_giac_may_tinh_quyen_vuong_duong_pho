extends CanvasLayer
class_name GameHUD

## Cyberpunk Street Fighter UI/UX Pro Max Interface:
##   - Custom Arcade/Vietnamese Typography (ChakraPetch-Bold + BeVietnamPro)
##   - Kenney CC0 9-Slice UI Buttons & Neon Glassmorphic Cards
##   - Zero-Allocation Slanted Health/Guard/Stamina/EX Bars (cached StyleBoxes)
##   - Tween Juice on Combo, Callouts & Round Announcements
##   - In-Combat Pause Modal [ESC] with Live Music/SFX Sliders & Mute Toggle
##   - Asymmetric Live-3D Title Screen with P1 & PvP P2 Character Selectors

signal start_mode_requested(mode: String, match_idx: int, p1_model: String, p2_model: String, pvp_theme: String)
signal story_continue_requested
signal next_match_requested
signal retry_match_requested
signal return_to_menu_requested

const DesignTokens = preload("res://scripts/UIDesignTokens.gd")

const COL_BG_DARK    := DesignTokens.COL_BG_DARK
const COL_BG_CARD    := DesignTokens.COL_BG_CARD
const COL_GOLD       := DesignTokens.COL_GOLD
const COL_CYAN       := DesignTokens.COL_CYAN
const COL_CRIMSON    := DesignTokens.COL_CRIMSON
const COL_EMERALD    := DesignTokens.COL_EMERALD
const COL_VIOLET     := DesignTokens.COL_VIOLET
const COL_TEXT_MAIN  := DesignTokens.COL_TEXT_MAIN
const COL_TEXT_MUTED := DesignTokens.COL_TEXT_MUTED

# Fonts
var font_display: Font = null
var font_body_bold: Font = null
var font_body: Font = null

# Root overlays
var menu_panel: Control
var story_panel: Control
var hud_root: Control
var upgrade_panel: Control
var end_panel: Control
var help_panel: Control
var pause_panel: Control

# Menu state & widgets
var selected_hero: String = "Hero_Punk_Male"
var selected_p2_hero: String = "Boss_Suit_Male"
var selected_pvp_theme: String = "harbor_night"
var p1_hero_buttons: Dictionary = {}
var p2_hero_buttons: Dictionary = {}
var menu_cv_label: Label
var menu_dojo_btn: Button
var menu_story_btn: Button
var story_continue_btn: Button
var pause_resume_btn: Button
var end_retry_btn: Button
var help_close_btn: Button
var ulti_banner_sb: StyleBoxFlat

# Story modal
var story_title: Label
var story_vs_lbl: Label
var story_subtitle: Label
var story_body: Label
var story_card: PanelContainer
var help_card: PanelContainer
var pip_panel: PanelContainer
var pip_texture_rect: TextureRect
var pause_card: PanelContainer
var upgrade_card: PanelContainer
var end_card: PanelContainer

# Fighting HUD Top Bar (cached StyleBoxes for zero per-frame allocations!)
var p1_name_lbl: Label
var p1_hp_trail: ProgressBar
var p1_hp_bar: ProgressBar
var p1_hp_shader_mat: ShaderMaterial = null
var p1_guard_bar: ProgressBar
var p1_stamina_bar: ProgressBar
var p1_stress_lbl: Label
var p1_rounds_lbl: Label

var p1_hp_fill_sb: StyleBoxFlat
var p1_guard_fill_sb: StyleBoxFlat
var p1_stam_fill_sb: StyleBoxFlat
var p1_ex_fill_sb: StyleBoxFlat
var p2_guard_fill_sb: StyleBoxFlat

var timer_lbl: Label
var match_banner_lbl: Label

var p2_name_lbl: Label
var p2_tag_lbl: Label
var p2_hp_trail: ProgressBar
var p2_hp_bar: ProgressBar
var p2_hp_shader_mat: ShaderMaterial = null
var p2_guard_bar: ProgressBar
var p2_stress_lbl: Label
var p2_rounds_lbl: Label

var ulti_banner_panel: PanelContainer
var ulti_beats_lbl: Label

# Fighting HUD Bottom Bar
var p1_ex_bar: ProgressBar
var p1_ex_shader_mat: ShaderMaterial = null
var p1_ex_lbl: Label
var p2_ex_bar: ProgressBar
var p2_ex_shader_mat: ShaderMaterial = null
var p2_ex_lbl: Label

var cv_status_lbl: Label
var cv_action_lbl: Label
var cv_conf_bar: ProgressBar

# Center Arcade Announcements & Combos
var announce_banner: PanelContainer
var announce_banner_sb: StyleBoxFlat
var announce_lbl: Label
var announce_timer: float = 0.0
var callout_lbl: Label
var callout_timer: float = 0.0
var p1_combo_lbl: Label
var p2_combo_lbl: Label

# Upgrade Dojo (Skill Tree)
var upg_sp_lbl: Label
var upg_summary_lbl: Label
var upg_next_btn: Button
var skill_tree_canvas: SkillTreeCanvas
var upg_from_menu: bool = false

# End screen
var end_title: Label
var end_stats_left: Label
var end_stats_right: Label

# Pause Audio Controls
var pause_mute_btn: Button
var pause_music_slider: HSlider
var pause_sfx_slider: HSlider


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_fonts()
	_build_fighting_hud()
	_build_help_overlay()
	_build_pause_overlay()
	_build_title_menu()
	_build_story_modal()
	_build_upgrade_modal()
	_build_end_modal()
	show_menu()


func _load_fonts() -> void:
	font_display = DesignTokens.get_font_display()
	font_body_bold = DesignTokens.get_font_body_bold()
	font_body = DesignTokens.get_font_body()


# ==================== DESIGN SYSTEM HELPERS ====================

func _make_glass(bg: Color = COL_BG_DARK, border: Color = Color(1, 1, 1, 0.14), radius: int = 12, pad_x: int = 16, pad_y: int = 12) -> StyleBoxFlat:
	return DesignTokens.make_glass(bg, border, radius, pad_x, pad_y)


func _make_slanted_bar(fill_col: Color, skew_x: float = 0.0, radius: int = 4, border_col: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	return DesignTokens.make_slanted_bar(fill_col, skew_x, radius, border_col)


func _make_kenney_btn_style(_tex_name: String, tint: Color, pad_x: int = 14, pad_y: int = 8) -> StyleBox:
	return _make_glass(tint, tint.lightened(0.25), 4, pad_x, pad_y)


func _style_button(btn: Button, accent: Color, filled: bool = false, font_sz: int = 15) -> void:
	DesignTokens.style_button(btn, accent, filled, font_sz, font_body_bold)


func _style_label_shadow(lbl: Label, size: int, col: Color, use_display: bool = false) -> void:
	DesignTokens.style_label_shadow(lbl, size, col, use_display, font_display, font_body_bold)


# ==================== 1. FIGHTING ARCADE HUD ====================

func _build_fighting_hud() -> void:
	hud_root = Control.new()
	hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud_root)

	# --- TOP BAR: P1 | TIMER | P2 (Street Fighter / Tekken Cyberpunk Arcade) ---
	var top_bar := HBoxContainer.new()
	top_bar.anchor_left = 0.0; top_bar.anchor_right = 1.0
	top_bar.offset_left = 22; top_bar.offset_right = -22
	top_bar.offset_top = 14; top_bar.offset_bottom = 116
	top_bar.add_theme_constant_override("separation", 12)
	hud_root.add_child(top_bar)

	# --- P1 EMBLEM BADGE ---
	var p1_badge := PanelContainer.new()
	p1_badge.custom_minimum_size = Vector2(52, 52)
	p1_badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	p1_badge.add_theme_stylebox_override("panel", DesignTokens.make_badge_box(COL_GOLD, -0.14))
	top_bar.add_child(p1_badge)
	var p1_tag := Label.new()
	p1_tag.text = "P1"
	p1_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p1_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label_shadow(p1_tag, 20, COL_GOLD, true)
	p1_badge.add_child(p1_tag)

	# --- P1 LEFT BLOCK ---
	var p1_box := VBoxContainer.new()
	p1_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p1_box.add_theme_constant_override("separation", 4)
	top_bar.add_child(p1_box)

	var p1_hdr := HBoxContainer.new()
	p1_box.add_child(p1_hdr)
	p1_name_lbl = Label.new()
	p1_name_lbl.text = "P1: QUYỀN VƯƠNG"
	_style_label_shadow(p1_name_lbl, 17, COL_GOLD, true)
	p1_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p1_hdr.add_child(p1_name_lbl)

	p1_rounds_lbl = Label.new()
	p1_rounds_lbl.text = "◇ ◇"
	_style_label_shadow(p1_rounds_lbl, 18, COL_GOLD)
	p1_hdr.add_child(p1_rounds_lbl)

	var p1_hp_wrap := Control.new()
	p1_hp_wrap.custom_minimum_size = Vector2(0, 30)
	p1_box.add_child(p1_hp_wrap)

	p1_hp_trail = ProgressBar.new()
	p1_hp_trail.set_anchors_preset(Control.PRESET_FULL_RECT)
	p1_hp_trail.min_value = 0; p1_hp_trail.max_value = 175; p1_hp_trail.value = 175
	p1_hp_trail.show_percentage = false
	p1_hp_trail.fill_mode = ProgressBar.FILL_END_TO_BEGIN
	p1_hp_trail.add_theme_stylebox_override("background", _make_slanted_bar(Color(0.05, 0.06, 0.11, 0.92), -0.18, 3, Color(1.0, 0.85, 0.35, 0.45)))
	p1_hp_trail.add_theme_stylebox_override("fill", _make_slanted_bar(Color(0.95, 0.16, 0.22), -0.18, 3))
	p1_hp_wrap.add_child(p1_hp_trail)

	p1_hp_bar = ProgressBar.new()
	p1_hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	p1_hp_bar.min_value = 0; p1_hp_bar.max_value = 175; p1_hp_bar.value = 175
	p1_hp_bar.show_percentage = false
	p1_hp_bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN
	p1_hp_bar.add_theme_stylebox_override("background", _make_slanted_bar(Color(0, 0, 0, 0), -0.18, 3))
	p1_hp_fill_sb = _make_slanted_bar(Color(0.98, 0.80, 0.16, 0.0), -0.18, 3)
	p1_hp_bar.add_theme_stylebox_override("fill", p1_hp_fill_sb)
	p1_hp_wrap.add_child(p1_hp_bar)

	var p1_hp_fx := DesignTokens.make_energy_bar_rect(Color(0.95, 0.46, 0.10), Color(1.0, 0.88, 0.24), Color(1.0, 0.98, 0.86), 0.0, 0.65, 0.16)
	p1_hp_fx.offset_left = 2; p1_hp_fx.offset_right = -2; p1_hp_fx.offset_top = 3; p1_hp_fx.offset_bottom = -3
	p1_hp_shader_mat = p1_hp_fx.material as ShaderMaterial
	p1_hp_wrap.add_child(p1_hp_fx)

	var p1_sub := HBoxContainer.new()
	p1_sub.add_theme_constant_override("separation", 6)
	p1_box.add_child(p1_sub)

	p1_stamina_bar = ProgressBar.new()
	p1_stamina_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p1_stamina_bar.min_value = 0; p1_stamina_bar.max_value = 100; p1_stamina_bar.value = 100
	p1_stamina_bar.show_percentage = false
	p1_stamina_bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN
	p1_stamina_bar.custom_minimum_size = Vector2(0, 10)
	p1_stamina_bar.add_theme_stylebox_override("background", _make_slanted_bar(Color(0.05, 0.10, 0.08, 0.90), -0.18, 2, Color(0.2, 0.95, 0.56, 0.25)))
	p1_stam_fill_sb = _make_slanted_bar(COL_EMERALD, -0.18, 2)
	p1_stamina_bar.add_theme_stylebox_override("fill", p1_stam_fill_sb)
	p1_sub.add_child(p1_stamina_bar)

	p1_guard_bar = ProgressBar.new()
	p1_guard_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p1_guard_bar.min_value = 0; p1_guard_bar.max_value = 100; p1_guard_bar.value = 100
	p1_guard_bar.show_percentage = false
	p1_guard_bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN
	p1_guard_bar.custom_minimum_size = Vector2(0, 10)
	p1_guard_bar.add_theme_stylebox_override("background", _make_slanted_bar(Color(0.05, 0.09, 0.16, 0.90), -0.18, 2, Color(0.18, 0.88, 1.0, 0.25)))
	p1_guard_fill_sb = _make_slanted_bar(COL_CYAN, -0.18, 2)
	p1_guard_bar.add_theme_stylebox_override("fill", p1_guard_fill_sb)
	p1_sub.add_child(p1_guard_bar)

	p1_stress_lbl = Label.new()
	p1_stress_lbl.text = "THỂ LỰC 100%  •  THỦ 100%"
	_style_label_shadow(p1_stress_lbl, 11, COL_TEXT_MUTED)
	p1_box.add_child(p1_stress_lbl)

	# --- CENTER FRAMED 99s TIMER SHIELD ---
	var timer_card := PanelContainer.new()
	timer_card.custom_minimum_size = Vector2(118, 88)
	timer_card.add_theme_stylebox_override("panel", _make_glass(Color(0.035, 0.048, 0.10, 0.96), COL_GOLD, 10, 8, 4))
	top_bar.add_child(timer_card)

	var tv := VBoxContainer.new()
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.add_theme_constant_override("separation", 0)
	timer_card.add_child(tv)

	timer_lbl = Label.new()
	timer_lbl.text = "99"
	timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label_shadow(timer_lbl, 40, Color(1.0, 0.93, 0.50), true)
	tv.add_child(timer_lbl)

	match_banner_lbl = Label.new()
	match_banner_lbl.text = "BOSS 1 / 4"
	match_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label_shadow(match_banner_lbl, 10, COL_CYAN, true)
	tv.add_child(match_banner_lbl)

	# --- P2 RIGHT BLOCK ---
	var p2_box := VBoxContainer.new()
	p2_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p2_box.add_theme_constant_override("separation", 4)
	top_bar.add_child(p2_box)

	var p2_hdr := HBoxContainer.new()
	p2_box.add_child(p2_hdr)
	p2_rounds_lbl = Label.new()
	p2_rounds_lbl.text = "◇ ◇"
	_style_label_shadow(p2_rounds_lbl, 18, COL_CRIMSON)
	p2_hdr.add_child(p2_rounds_lbl)

	p2_name_lbl = Label.new()
	p2_name_lbl.text = "ÁM ẢNH ĐỎ"
	p2_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label_shadow(p2_name_lbl, 17, Color(1.0, 0.52, 0.48), true)
	p2_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p2_hdr.add_child(p2_name_lbl)

	var p2_hp_wrap := Control.new()
	p2_hp_wrap.custom_minimum_size = Vector2(0, 30)
	p2_box.add_child(p2_hp_wrap)

	p2_hp_trail = ProgressBar.new()
	p2_hp_trail.set_anchors_preset(Control.PRESET_FULL_RECT)
	p2_hp_trail.min_value = 0; p2_hp_trail.max_value = 360; p2_hp_trail.value = 360
	p2_hp_trail.show_percentage = false
	p2_hp_trail.add_theme_stylebox_override("background", _make_slanted_bar(Color(0.08, 0.05, 0.08, 0.92), 0.18, 3, Color(1.0, 0.30, 0.42, 0.45)))
	p2_hp_trail.add_theme_stylebox_override("fill", _make_slanted_bar(Color(0.95, 0.16, 0.22), 0.18, 3))
	p2_hp_wrap.add_child(p2_hp_trail)

	p2_hp_bar = ProgressBar.new()
	p2_hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	p2_hp_bar.min_value = 0; p2_hp_bar.max_value = 360; p2_hp_bar.value = 360
	p2_hp_bar.show_percentage = false
	p2_hp_bar.add_theme_stylebox_override("background", _make_slanted_bar(Color(0, 0, 0, 0), 0.18, 3))
	p2_hp_bar.add_theme_stylebox_override("fill", _make_slanted_bar(Color(0.98, 0.42, 0.22, 0.0), 0.18, 3))
	p2_hp_wrap.add_child(p2_hp_bar)

	var p2_hp_fx := DesignTokens.make_energy_bar_rect(Color(1.0, 0.20, 0.36), Color(1.0, 0.52, 0.22), Color(1.0, 0.88, 0.90), 1.0, 0.65, -0.16)
	p2_hp_fx.offset_left = 2; p2_hp_fx.offset_right = -2; p2_hp_fx.offset_top = 3; p2_hp_fx.offset_bottom = -3
	p2_hp_shader_mat = p2_hp_fx.material as ShaderMaterial
	p2_hp_wrap.add_child(p2_hp_fx)

	p2_guard_bar = ProgressBar.new()
	p2_guard_bar.min_value = 0; p2_guard_bar.max_value = 105; p2_guard_bar.value = 105
	p2_guard_bar.show_percentage = false
	p2_guard_bar.custom_minimum_size = Vector2(0, 10)
	p2_guard_bar.add_theme_stylebox_override("background", _make_slanted_bar(Color(0.06, 0.07, 0.15, 0.90), 0.18, 2, Color(0.18, 0.88, 1.0, 0.25)))
	p2_guard_fill_sb = _make_slanted_bar(COL_CYAN, 0.18, 2)
	p2_guard_bar.add_theme_stylebox_override("fill", p2_guard_fill_sb)
	p2_box.add_child(p2_guard_bar)

	p2_stress_lbl = Label.new()
	p2_stress_lbl.text = "STRESS 105 / 105"
	p2_stress_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label_shadow(p2_stress_lbl, 11, COL_TEXT_MUTED)
	p2_box.add_child(p2_stress_lbl)

	# --- P2 EMBLEM BADGE ---
	var p2_badge := PanelContainer.new()
	p2_badge.custom_minimum_size = Vector2(52, 52)
	p2_badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	p2_badge.add_theme_stylebox_override("panel", DesignTokens.make_badge_box(COL_CRIMSON, 0.14))
	top_bar.add_child(p2_badge)
	p2_tag_lbl = Label.new()
	p2_tag_lbl.text = "BOSS"
	p2_tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p2_tag_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label_shadow(p2_tag_lbl, 16, COL_CRIMSON, true)
	p2_badge.add_child(p2_tag_lbl)

	# --- MINIMAL BOSS ULTI PIPS ---
	ulti_banner_panel = PanelContainer.new()
	ulti_banner_panel.anchor_left = 0.5; ulti_banner_panel.anchor_right = 0.5
	ulti_banner_panel.offset_left = -165; ulti_banner_panel.offset_right = 165
	ulti_banner_panel.offset_top = 106; ulti_banner_panel.offset_bottom = 146
	ulti_banner_sb = _make_glass(Color(0.14, 0.03, 0.07, 0.90), COL_CRIMSON, 18, 12, 4)
	ulti_banner_panel.add_theme_stylebox_override("panel", ulti_banner_sb)
	ulti_banner_panel.visible = false
	hud_root.add_child(ulti_banner_panel)

	ulti_beats_lbl = Label.new()
	ulti_beats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label_shadow(ulti_beats_lbl, 17, COL_CRIMSON, true)
	ulti_banner_panel.add_child(ulti_beats_lbl)

	# --- COMBO & CENTER ANNOUNCEMENTS ---
	p1_combo_lbl = Label.new()
	p1_combo_lbl.position = Vector2(28, 132)
	_style_label_shadow(p1_combo_lbl, 30, COL_GOLD, true)
	hud_root.add_child(p1_combo_lbl)

	p2_combo_lbl = Label.new()
	p2_combo_lbl.anchor_left = 1.0; p2_combo_lbl.anchor_right = 1.0
	p2_combo_lbl.offset_left = -320; p2_combo_lbl.offset_right = -28
	p2_combo_lbl.offset_top = 132; p2_combo_lbl.offset_bottom = 192
	p2_combo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label_shadow(p2_combo_lbl, 30, COL_CRIMSON, true)
	hud_root.add_child(p2_combo_lbl)

	callout_lbl = Label.new()
	callout_lbl.anchor_left = 0.5; callout_lbl.anchor_right = 0.5
	callout_lbl.offset_left = -320; callout_lbl.offset_right = 320
	callout_lbl.offset_top = 154; callout_lbl.offset_bottom = 204
	callout_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label_shadow(callout_lbl, 26, COL_GOLD, true)
	callout_lbl.visible = false
	hud_root.add_child(callout_lbl)

	announce_banner = PanelContainer.new()
	announce_banner.anchor_left = 0.0; announce_banner.anchor_right = 1.0
	announce_banner.anchor_top = 0.5; announce_banner.anchor_bottom = 0.5
	announce_banner.offset_left = 0; announce_banner.offset_right = 0
	announce_banner.offset_top = -62; announce_banner.offset_bottom = 62
	announce_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	announce_banner_sb = StyleBoxFlat.new()
	announce_banner_sb.bg_color = Color(0.02, 0.03, 0.08, 0.86)
	announce_banner_sb.border_color = COL_GOLD
	announce_banner_sb.border_width_top = 3
	announce_banner_sb.border_width_bottom = 3
	announce_banner.add_theme_stylebox_override("panel", announce_banner_sb)
	announce_banner.visible = false
	hud_root.add_child(announce_banner)
	announce_banner.add_child(DesignTokens.make_cyber_panel_backdrop(COL_GOLD, Color(0.03, 0.04, 0.10, 0.55), Color(0.01, 0.02, 0.05, 0.65)))

	announce_lbl = Label.new()
	announce_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	announce_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label_shadow(announce_lbl, 64, COL_GOLD, true)
	announce_banner.add_child(announce_lbl)

	# --- SLEEK BOTTOM BAR ---
	var bot_bar := HBoxContainer.new()
	bot_bar.anchor_left = 0.0; bot_bar.anchor_right = 1.0
	bot_bar.anchor_top = 1.0; bot_bar.anchor_bottom = 1.0
	bot_bar.offset_left = 26; bot_bar.offset_right = -26
	bot_bar.offset_top = -66; bot_bar.offset_bottom = -14
	bot_bar.add_theme_constant_override("separation", 18)
	hud_root.add_child(bot_bar)

	var p1_ex_box := VBoxContainer.new()
	p1_ex_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p1_ex_box.alignment = BoxContainer.ALIGNMENT_END
	p1_ex_box.add_theme_constant_override("separation", 3)
	bot_bar.add_child(p1_ex_box)

	p1_ex_lbl = Label.new()
	p1_ex_lbl.text = "EX 40%  •  SP 0"
	_style_label_shadow(p1_ex_lbl, 12, COL_CYAN, true)
	p1_ex_box.add_child(p1_ex_lbl)

	var p1_ex_wrap := Control.new()
	p1_ex_wrap.custom_minimum_size = Vector2(0, 18)
	p1_ex_box.add_child(p1_ex_wrap)

	p1_ex_bar = ProgressBar.new()
	p1_ex_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	p1_ex_bar.min_value = 0; p1_ex_bar.max_value = 100; p1_ex_bar.value = 40
	p1_ex_bar.show_percentage = false
	p1_ex_bar.add_theme_stylebox_override("background", _make_slanted_bar(Color(0.04, 0.07, 0.14, 0.90), 0.18, 3, Color(0.2, 0.85, 1.0, 0.45)))
	p1_ex_fill_sb = _make_slanted_bar(Color(0.18, 0.88, 1.0, 0.0), 0.18, 3)
	p1_ex_bar.add_theme_stylebox_override("fill", p1_ex_fill_sb)
	p1_ex_wrap.add_child(p1_ex_bar)

	var p1_ex_fx := DesignTokens.make_energy_bar_rect(Color(0.10, 0.56, 0.98), Color(0.25, 0.96, 1.0), Color(0.86, 0.99, 1.0), 1.0, 0.95, -0.16)
	p1_ex_fx.offset_left = 2; p1_ex_fx.offset_right = -2; p1_ex_fx.offset_top = 2; p1_ex_fx.offset_bottom = -2
	p1_ex_shader_mat = p1_ex_fx.material as ShaderMaterial
	p1_ex_wrap.add_child(p1_ex_fx)

	var cv_card := PanelContainer.new()
	cv_card.custom_minimum_size = Vector2(360, 48)
	cv_card.add_theme_stylebox_override("panel", _make_glass(Color(0.04, 0.07, 0.12, 0.88), Color(0.18, 0.90, 0.72, 0.45), 22, 16, 6))
	bot_bar.add_child(cv_card)
	var cvv := VBoxContainer.new()
	cvv.alignment = BoxContainer.ALIGNMENT_CENTER
	cvv.add_theme_constant_override("separation", 2)
	cv_card.add_child(cvv)

	cv_status_lbl = Label.new()
	cv_status_lbl.text = "○ BÀN PHÍM  •  [H] Phím tắt  •  [ESC] Tạm dừng"
	cv_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label_shadow(cv_status_lbl, 11, COL_GOLD)
	cvv.add_child(cv_status_lbl)

	var cv_row := HBoxContainer.new()
	cv_row.add_theme_constant_override("separation", 8)
	cvv.add_child(cv_row)

	cv_action_lbl = Label.new()
	cv_action_lbl.text = "Thế thủ"
	cv_action_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label_shadow(cv_action_lbl, 12, COL_EMERALD)
	cv_row.add_child(cv_action_lbl)

	cv_conf_bar = ProgressBar.new()
	cv_conf_bar.min_value = 0; cv_conf_bar.max_value = 100; cv_conf_bar.value = 0
	cv_conf_bar.show_percentage = false
	cv_conf_bar.custom_minimum_size = Vector2(90, 7)
	cv_conf_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cv_conf_bar.add_theme_stylebox_override("background", _make_slanted_bar(Color(0.10, 0.14, 0.22), 0.0, 4))
	cv_conf_bar.add_theme_stylebox_override("fill", _make_slanted_bar(COL_EMERALD, 0.0, 4))
	cv_row.add_child(cv_conf_bar)

	# --- PiP WEBCAM PREVIEW (MediaPipe Hands 21-pt overlay) ---
	pip_panel = PanelContainer.new()
	pip_panel.anchor_left = 0.0; pip_panel.anchor_right = 0.0
	pip_panel.anchor_top = 1.0; pip_panel.anchor_bottom = 1.0
	pip_panel.offset_left = 18; pip_panel.offset_right = 230
	pip_panel.offset_top = -254; pip_panel.offset_bottom = -94
	pip_panel.add_theme_stylebox_override("panel", _make_glass(Color(0.04, 0.06, 0.11, 0.88), COL_EMERALD, 10, 6, 4))
	pip_panel.visible = false
	hud_root.add_child(pip_panel)

	pip_texture_rect = TextureRect.new()
	pip_texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pip_texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pip_panel.add_child(pip_texture_rect)

	if not CVReceiver.preview_updated.is_connected(_on_cv_preview_updated):
		CVReceiver.preview_updated.connect(_on_cv_preview_updated)
	if CVReceiver.preview_texture != null:
		pip_texture_rect.texture = CVReceiver.preview_texture
		pip_panel.visible = true

	var p2_ex_box := VBoxContainer.new()
	p2_ex_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p2_ex_box.alignment = BoxContainer.ALIGNMENT_END
	p2_ex_box.add_theme_constant_override("separation", 3)
	bot_bar.add_child(p2_ex_box)

	p2_ex_lbl = Label.new()
	p2_ex_lbl.text = "EX ĐỐI THỦ 40%"
	p2_ex_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label_shadow(p2_ex_lbl, 12, Color(1.0, 0.52, 0.58), true)
	p2_ex_box.add_child(p2_ex_lbl)

	var p2_ex_wrap := Control.new()
	p2_ex_wrap.custom_minimum_size = Vector2(0, 18)
	p2_ex_box.add_child(p2_ex_wrap)

	p2_ex_bar = ProgressBar.new()
	p2_ex_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	p2_ex_bar.min_value = 0; p2_ex_bar.max_value = 100; p2_ex_bar.value = 40
	p2_ex_bar.show_percentage = false
	p2_ex_bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN
	p2_ex_bar.add_theme_stylebox_override("background", _make_slanted_bar(Color(0.12, 0.04, 0.08, 0.90), -0.18, 3, Color(1.0, 0.3, 0.45, 0.45)))
	p2_ex_bar.add_theme_stylebox_override("fill", _make_slanted_bar(Color(0.98, 0.24, 0.34, 0.0), -0.18, 3))
	p2_ex_wrap.add_child(p2_ex_bar)

	var p2_ex_fx := DesignTokens.make_energy_bar_rect(Color(0.68, 0.12, 0.38), Color(1.0, 0.28, 0.44), Color(1.0, 0.86, 0.92), 0.0, 0.95, 0.16)
	p2_ex_fx.offset_left = 2; p2_ex_fx.offset_right = -2; p2_ex_fx.offset_top = 2; p2_ex_fx.offset_bottom = -2
	p2_ex_shader_mat = p2_ex_fx.material as ShaderMaterial
	p2_ex_wrap.add_child(p2_ex_fx)


# ==================== 2. ASYMMETRIC CYBERPUNK TITLE SCREEN ====================

func _build_title_menu() -> void:
	menu_panel = Control.new()
	menu_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(menu_panel)

	var scrim_grad := Gradient.new()
	scrim_grad.colors = PackedColorArray([Color(0.015, 0.022, 0.055, 0.92), Color(0.015, 0.022, 0.055, 0.55), Color(0.015, 0.022, 0.055, 0.0)])
	scrim_grad.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
	var scrim_tex := GradientTexture2D.new()
	scrim_tex.gradient = scrim_grad
	scrim_tex.width = 256; scrim_tex.height = 16
	var left_scrim := TextureRect.new()
	left_scrim.anchor_left = 0.0; left_scrim.anchor_right = 0.62
	left_scrim.anchor_top = 0.0; left_scrim.anchor_bottom = 1.0
	left_scrim.texture = scrim_tex
	left_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	left_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_panel.add_child(left_scrim)

	var rail := PanelContainer.new()
	rail.anchor_left = 0.0; rail.anchor_top = 0.0; rail.anchor_bottom = 1.0
	rail.offset_left = 26; rail.offset_right = 474
	rail.offset_top = 24; rail.offset_bottom = -24
	rail.add_theme_stylebox_override("panel", _make_glass(Color(0.025, 0.036, 0.082, 0.88), Color(1.0, 0.80, 0.24, 0.55), 10, 22, 20))
	menu_panel.add_child(rail)
	rail.add_child(DesignTokens.make_cyber_panel_backdrop(COL_GOLD, Color(0.03, 0.05, 0.12, 0.55), Color(0.015, 0.02, 0.06, 0.72)))

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	rail.add_child(rv)

	var badge := Label.new()
	badge.text = "CYBERPUNK 3D  •  TEMPORAL CV FIGHTER"
	_style_label_shadow(badge, 11, COL_CYAN, true)
	rv.add_child(badge)

	var title := Label.new()
	title.text = "QUYỀN VƯƠNG"
	_style_label_shadow(title, 44, COL_GOLD, true)
	rv.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "ĐƯỜNG PHỐ"
	_style_label_shadow(subtitle, 30, COL_CRIMSON, true)
	rv.add_child(subtitle)

	var accent_line := ColorRect.new()
	accent_line.custom_minimum_size = Vector2(0, 3)
	accent_line.color = COL_CYAN
	rv.add_child(accent_line)

	menu_cv_label = Label.new()
	menu_cv_label.text = "○ Chế độ Bàn phím (Bật Webcam CV bất cứ lúc nào)"
	menu_cv_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	if font_body != null:
		menu_cv_label.add_theme_font_override("font", font_body)
	menu_cv_label.add_theme_font_size_override("font_size", 12)
	rv.add_child(menu_cv_label)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 4)
	rv.add_child(spacer)

	menu_story_btn = Button.new()
	menu_story_btn.text = "▸   CHIẾN DỊCH CỐT TRUYỆN (4 BOSS — BO3)"
	menu_story_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	menu_story_btn.custom_minimum_size = Vector2(0, 52)
	_style_button(menu_story_btn, COL_GOLD, true, 16)
	menu_story_btn.pressed.connect(func():
		SoundManager.play_ui_confirm()
		start_mode_requested.emit("STORY", 0, selected_hero, selected_p2_hero, "harbor_night")
	)
	rv.add_child(menu_story_btn)

	var train_btn := Button.new()
	train_btn.text = "◈   TẬP LUYỆN CỬ CHỈ WEBCAM (TRAINING)"
	train_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	train_btn.custom_minimum_size = Vector2(0, 46)
	_style_button(train_btn, COL_CYAN, false, 14)
	train_btn.pressed.connect(func():
		SoundManager.play_ui_confirm()
		start_mode_requested.emit("TRAINING", 0, selected_hero, "Cyber_Mech_Enemy", selected_pvp_theme)
	)
	rv.add_child(train_btn)

	var pvp_btn := Button.new()
	pvp_btn.text = "⚔   ĐỐI KHÁNG 2 NGƯỜI TẠI MÁY (LOCAL PvP)"
	pvp_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	pvp_btn.custom_minimum_size = Vector2(0, 46)
	_style_button(pvp_btn, COL_CRIMSON, false, 14)
	pvp_btn.pressed.connect(func():
		SoundManager.play_ui_confirm()
		start_mode_requested.emit("PVP", 0, selected_hero, selected_p2_hero, selected_pvp_theme)
	)
	rv.add_child(pvp_btn)

	menu_dojo_btn = Button.new()
	menu_dojo_btn.text = "✦   CÂY KỸ NĂNG VÕ ĐẠO  [SP: %d]" % GameState.street_points
	menu_dojo_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	menu_dojo_btn.custom_minimum_size = Vector2(0, 46)
	_style_button(menu_dojo_btn, COL_EMERALD, false, 14)
	menu_dojo_btn.pressed.connect(func():
		SoundManager.play_ui_click()
		open_dojo_from_menu()
	)
	rv.add_child(menu_dojo_btn)

	var flex := Control.new()
	flex.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(flex)

	var help_btn := Button.new()
	help_btn.text = "ℹ   Xem bảng 9 cử chỉ Webcam & Phím tắt  [H]"
	help_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	help_btn.custom_minimum_size = Vector2(0, 38)
	_style_button(help_btn, Color(0.55, 0.65, 0.85), false, 12)
	help_btn.pressed.connect(func():
		SoundManager.play_ui_click()
		help_panel.visible = not help_panel.visible
		if help_panel.visible:
			_animate_modal_open(help_card)
			if help_close_btn != null:
				help_close_btn.call_deferred("grab_focus")
	)
	rv.add_child(help_btn)

	# --- RIGHT FLOATING QUICK-SELECT DOCK ---
	var dock := PanelContainer.new()
	dock.anchor_left = 1.0; dock.anchor_right = 1.0
	dock.anchor_top = 1.0; dock.anchor_bottom = 1.0
	dock.offset_left = -616; dock.offset_right = -26
	dock.offset_top = -290; dock.offset_bottom = -24
	dock.add_theme_stylebox_override("panel", _make_glass(Color(0.03, 0.05, 0.10, 0.88), Color(0.18, 0.88, 1.0, 0.50), 10, 16, 14))
	menu_panel.add_child(dock)
	dock.add_child(DesignTokens.make_cyber_panel_backdrop(COL_CYAN, Color(0.03, 0.05, 0.12, 0.45), Color(0.015, 0.02, 0.06, 0.65)))

	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	dock.add_child(dv)

	# P1 Hero selector row
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 6)
	dv.add_child(hrow)

	var hlbl := Label.new()
	hlbl.text = "VÕ SĨ P1:"
	hlbl.custom_minimum_size = Vector2(82, 0)
	_style_label_shadow(hlbl, 11, COL_GOLD, true)
	hrow.add_child(hlbl)

	var p1_choices := [
		["Hero_Punk_Male", "Punk Nam"],
		["Boss_Punk_Female", "Punk Nữ"],
		["Cyber_Fighter", "Cyber Agent"],
	]
	for item in p1_choices:
		var m_name: String = str(item[0])
		var m_label: String = str(item[1])
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 34)
		btn.pressed.connect(func():
			SoundManager.play_ui_click()
			_select_hero(m_name)
		)
		hrow.add_child(btn)
		p1_hero_buttons[m_name] = [btn, m_label]

	# P2 PvP selector row
	var p2row := HBoxContainer.new()
	p2row.add_theme_constant_override("separation", 6)
	dv.add_child(p2row)

	var p2lbl := Label.new()
	p2lbl.text = "P2 (PvP):"
	p2lbl.custom_minimum_size = Vector2(82, 0)
	_style_label_shadow(p2lbl, 11, COL_CRIMSON, true)
	p2row.add_child(p2lbl)

	var p2_choices := [
		["Boss_Suit_Male", "Đại Ca Suit"],
		["Boss_Swat_Male", "SWAT Bọc Thép"],
		["Cyber_Mech_Enemy", "Cyber Mech"],
	]
	for item in p2_choices:
		var m_name: String = str(item[0])
		var m_label: String = str(item[1])
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 34)
		btn.pressed.connect(func():
			SoundManager.play_ui_click()
			_select_p2_hero(m_name)
		)
		p2row.add_child(btn)
		p2_hero_buttons[m_name] = [btn, m_label]

	_select_hero(selected_hero)
	_select_p2_hero(selected_p2_hero)

	var blbl := Label.new()
	blbl.text = "CHỌN NHANH TRẬN BOSS / SÀN ĐẤU:"
	_style_label_shadow(blbl, 11, COL_CYAN, true)
	dv.add_child(blbl)

	var bgrid := GridContainer.new()
	bgrid.columns = 2
	bgrid.add_theme_constant_override("h_separation", 8)
	bgrid.add_theme_constant_override("v_separation", 8)
	dv.add_child(bgrid)

	var bosses := [
		["Ch.1 • ÁM ẢNH ĐỎ (Roi)", "harbor_night", Color(1.0, 0.48, 0.20)],
		["Ch.2 • BÁC SĨ (Mưa Bom)", "industrial_crossroads", Color(0.24, 0.94, 0.65)],
		["Ch.3 • HUYẾT ĐỘC SƯ (Lab)", "underground_clinic", COL_VIOLET],
		["Ch.4 • ĐẠI CA BÓNG TỐI", "grand_boulevard", COL_CRIMSON],
	]
	for i in range(4):
		var b := Button.new()
		b.text = str(bosses[i][0])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 40)
		var b_col: Color = bosses[i][2]
		_style_button(b, b_col, false, 12)
		var m_idx: int = i
		var th: String = str(bosses[i][1])
		b.pressed.connect(func():
			SoundManager.play_ui_confirm()
			selected_pvp_theme = th
			start_mode_requested.emit("STORY", m_idx, selected_hero, selected_p2_hero, th)
		)
		bgrid.add_child(b)


func _select_hero(model_name: String) -> void:
	selected_hero = model_name
	for k in p1_hero_buttons.keys():
		var pair: Array = p1_hero_buttons[k]
		var btn: Button = pair[0]
		var lbl: String = str(pair[1])
		var active := (str(k) == model_name)
		btn.text = ("✓ " + lbl) if active else lbl
		_style_button(btn, COL_GOLD if active else Color(0.45, 0.55, 0.72), false, 12)


func _select_p2_hero(model_name: String) -> void:
	selected_p2_hero = model_name
	for k in p2_hero_buttons.keys():
		var pair: Array = p2_hero_buttons[k]
		var btn: Button = pair[0]
		var lbl: String = str(pair[1])
		var active := (str(k) == model_name)
		btn.text = ("✓ " + lbl) if active else lbl
		_style_button(btn, COL_CRIMSON if active else Color(0.45, 0.55, 0.72), false, 12)


# ==================== 3. HELP OVERLAY [H] ====================

func _build_help_overlay() -> void:
	help_panel = ColorRect.new()
	help_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	help_panel.color = Color(0.02, 0.03, 0.06, 0.75)
	help_panel.visible = false
	add_child(help_panel)

	help_card = PanelContainer.new()
	help_card.anchor_left = 0.5; help_card.anchor_right = 0.5
	help_card.anchor_top = 0.5; help_card.anchor_bottom = 0.5
	help_card.offset_left = -450; help_card.offset_right = 450
	help_card.offset_top = -255; help_card.offset_bottom = 255
	help_card.add_theme_stylebox_override("panel", _make_glass(COL_BG_DARK, COL_CYAN, 12, 22, 18))
	help_panel.add_child(help_card)
	help_card.add_child(DesignTokens.make_cyber_panel_backdrop(COL_CYAN, Color(0.03, 0.05, 0.12, 0.55), Color(0.015, 0.02, 0.06, 0.72)))

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	help_card.add_child(v)

	var title := Label.new()
	title.text = "HƯỚNG DẪN 9 CỬ CHỈ WEBCAM CV & PHÍM TẮT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label_shadow(title, 20, COL_GOLD, true)
	v.add_child(title)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(cols)

	var cv_box := PanelContainer.new()
	cv_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv_box.add_theme_stylebox_override("panel", _make_glass(Color(0.04, 0.07, 0.13, 0.85), Color(0.18, 0.88, 1.0, 0.40), 8, 14, 12))
	cols.add_child(cv_box)
	var cv_body := Label.new()
	cv_body.text = (
		"9 CỬ CHỈ WEBCAM (AI CV):\n\n" +
		"• THẾ THỦ GỐC (IDLE):\n  Giơ 2 nắm đấm song song (tự động thủ)\n" +
		"• TIẾN / LÙI: Đẩy lùi tay trái / tay phải\n" +
		"• NHẢY LÊN: Kéo cả 2 tay lùi cùng lúc\n" +
		"• ĐẤM COMBO: Tay phải đấm thẳng (3 đòn)\n" +
		"• ĐÁ TẦM XA: Tay trái đấm / đá (chống nhảy)\n" +
		"• ĐIỆN QUANG (+): Tạo chữ thập (+) >=50% EX\n" +
		"• PHẢN CHẤN: Bắt chéo chữ X trước mặt\n" +
		"• NÉ TẦM CAO: Duỗi thẳng 2 tay ra trước"
	)
	if font_body != null:
		cv_body.add_theme_font_override("font", font_body)
	cv_body.add_theme_font_size_override("font_size", 12)
	cv_body.add_theme_color_override("font_color", COL_TEXT_MAIN)
	cv_body.autowrap_mode = TextServer.AUTOWRAP_WORD
	cv_box.add_child(cv_body)

	var kb_box := PanelContainer.new()
	kb_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kb_box.add_theme_stylebox_override("panel", _make_glass(Color(0.06, 0.05, 0.12, 0.85), Color(1.0, 0.80, 0.22, 0.40), 8, 14, 12))
	cols.add_child(kb_box)
	var kb_body := Label.new()
	kb_body.text = (
		"PHÍM TẮT & LOCAL PvP:\n\n" +
		"• [A / D] Di chuyển   • [W] Nhảy   • [S] Né cao\n" +
		"• [J] Đấm Combo (1.7m)   • [K] Đá Xa (2.7m)\n" +
		"• [L] Tia Điện Quang (+)   • [Space] Phản chấn\n\n" +
		"WEBCAM HOTKEYS:\n" +
		"• [C] Hiệu chỉnh tư thế ngồi   • [M] Đổi chế độ\n" +
		"• [1 / 2 / 3] Đổi BiLSTM / TCN / Transformer\n\n" +
		"NGƯỜI CHƠI 2 (LOCAL PvP):\n" +
		"• [←/→/↑/↓] Di chuyển   • [Num0 /] Thủ\n" +
		"• [Num1/N] Đấm • [Num2/M] Đá • [Num3/P] Tia"
	)
	if font_body != null:
		kb_body.add_theme_font_override("font", font_body)
	kb_body.add_theme_font_size_override("font_size", 12)
	kb_body.add_theme_color_override("font_color", COL_TEXT_MAIN)
	kb_body.autowrap_mode = TextServer.AUTOWRAP_WORD
	kb_box.add_child(kb_body)

	help_close_btn = Button.new()
	help_close_btn.text = "ĐÓNG HƯỚNG DẪN  [H]"
	help_close_btn.custom_minimum_size = Vector2(0, 40)
	_style_button(help_close_btn, COL_CYAN, false, 14)
	help_close_btn.pressed.connect(func():
		SoundManager.play_ui_back()
		help_panel.visible = false
	)
	v.add_child(help_close_btn)


# ==================== 3B. PAUSE & AUDIO SETTINGS OVERLAY [ESC] ====================

func _build_pause_overlay() -> void:
	pause_panel = ColorRect.new()
	pause_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_panel.color = Color(0.02, 0.03, 0.07, 0.78)
	pause_panel.visible = false
	add_child(pause_panel)

	pause_card = PanelContainer.new()
	pause_card.anchor_left = 0.5; pause_card.anchor_right = 0.5
	pause_card.anchor_top = 0.5; pause_card.anchor_bottom = 0.5
	pause_card.offset_left = -245; pause_card.offset_right = 245
	pause_card.offset_top = -198; pause_card.offset_bottom = 198
	pause_card.add_theme_stylebox_override("panel", _make_glass(COL_BG_DARK, COL_CYAN, 12, 26, 20))
	pause_panel.add_child(pause_card)
	pause_card.add_child(DesignTokens.make_cyber_panel_backdrop(COL_CYAN, Color(0.03, 0.05, 0.12, 0.55), Color(0.015, 0.02, 0.06, 0.72)))

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pause_card.add_child(v)

	var title := Label.new()
	title.text = "TẠM DỪNG TRẬN ĐẤU"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label_shadow(title, 24, COL_GOLD, true)
	v.add_child(title)

	# Music Volume Row
	var m_row := HBoxContainer.new()
	m_row.add_theme_constant_override("separation", 10)
	v.add_child(m_row)
	var m_lbl := Label.new()
	m_lbl.text = "Nhạc nền:"
	m_lbl.custom_minimum_size = Vector2(96, 0)
	_style_label_shadow(m_lbl, 13, COL_TEXT_MAIN)
	m_row.add_child(m_lbl)
	pause_music_slider = HSlider.new()
	pause_music_slider.min_value = 0.0; pause_music_slider.max_value = 1.0; pause_music_slider.step = 0.05
	pause_music_slider.value = SoundManager.get_bus_volume("Music")
	pause_music_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_music_slider.value_changed.connect(func(val: float): SoundManager.set_bus_volume("Music", val))
	m_row.add_child(pause_music_slider)

	# SFX Volume Row
	var s_row := HBoxContainer.new()
	s_row.add_theme_constant_override("separation", 10)
	v.add_child(s_row)
	var s_lbl := Label.new()
	s_lbl.text = "Hiệu ứng:"
	s_lbl.custom_minimum_size = Vector2(96, 0)
	_style_label_shadow(s_lbl, 13, COL_TEXT_MAIN)
	s_row.add_child(s_lbl)
	pause_sfx_slider = HSlider.new()
	pause_sfx_slider.min_value = 0.0; pause_sfx_slider.max_value = 1.0; pause_sfx_slider.step = 0.05
	pause_sfx_slider.value = SoundManager.get_bus_volume("SFX")
	pause_sfx_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_sfx_slider.value_changed.connect(func(val: float):
		SoundManager.set_bus_volume("SFX", val)
		SoundManager.set_bus_volume("Ambience", val * 0.85)
	)
	s_row.add_child(pause_sfx_slider)

	pause_mute_btn = Button.new()
	pause_mute_btn.text = "🔊 ÂM THANH: ĐANG BẬT"
	pause_mute_btn.custom_minimum_size = Vector2(0, 38)
	_style_button(pause_mute_btn, COL_CYAN, false, 13)
	pause_mute_btn.pressed.connect(func():
		var muted := SoundManager.toggle_mute()
		pause_mute_btn.text = "🔇 ÂM THANH: ĐÃ TẮT" if muted else "🔊 ÂM THANH: ĐANG BẬT"
		if not muted:
			SoundManager.play_ui_click()
	)
	v.add_child(pause_mute_btn)

	pause_resume_btn = Button.new()
	pause_resume_btn.text = "▶   TIẾP TỤC CHIẾN ĐẤU  [ESC]"
	pause_resume_btn.custom_minimum_size = Vector2(0, 44)
	_style_button(pause_resume_btn, COL_GOLD, true, 15)
	pause_resume_btn.pressed.connect(func():
		SoundManager.play_ui_confirm()
		_toggle_pause(false)
	)
	v.add_child(pause_resume_btn)

	var retry_btn := Button.new()
	retry_btn.text = "↺   ĐẤU LẠI TRẬN NÀY"
	retry_btn.custom_minimum_size = Vector2(0, 42)
	_style_button(retry_btn, COL_EMERALD, false, 14)
	retry_btn.pressed.connect(func():
		SoundManager.play_ui_click()
		_toggle_pause(false)
		retry_match_requested.emit()
	)
	v.add_child(retry_btn)

	var menu_btn := Button.new()
	menu_btn.text = "⌂   VỀ MENU CHÍNH"
	menu_btn.custom_minimum_size = Vector2(0, 42)
	_style_button(menu_btn, COL_CRIMSON, false, 14)
	menu_btn.pressed.connect(func():
		SoundManager.play_ui_back()
		_toggle_pause(false)
		return_to_menu_requested.emit()
	)
	v.add_child(menu_btn)


func _toggle_pause(paused_now: bool) -> void:
	pause_panel.visible = paused_now
	get_tree().paused = paused_now
	SoundManager.set_music_muffled(paused_now)
	if paused_now:
		_animate_modal_open(pause_card)
		if pause_resume_btn != null:
			pause_resume_btn.call_deferred("grab_focus")


# ==================== 4. STORY BRIEFING MODAL ====================

func _build_story_modal() -> void:
	story_panel = ColorRect.new()
	story_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	story_panel.color = Color(0.02, 0.03, 0.07, 0.78)
	story_panel.visible = false
	add_child(story_panel)

	story_card = PanelContainer.new()
	story_card.anchor_left = 0.5; story_card.anchor_right = 0.5
	story_card.anchor_top = 0.5; story_card.anchor_bottom = 0.5
	story_card.offset_left = -365; story_card.offset_right = 365
	story_card.offset_top = -190; story_card.offset_bottom = 190
	story_card.add_theme_stylebox_override("panel", _make_glass(COL_BG_DARK, COL_GOLD, 12, 26, 22))
	story_panel.add_child(story_card)
	story_card.add_child(DesignTokens.make_cyber_panel_backdrop(COL_GOLD, Color(0.03, 0.05, 0.12, 0.55), Color(0.015, 0.02, 0.06, 0.72)))

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	story_card.add_child(v)

	story_title = Label.new()
	story_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label_shadow(story_title, 24, COL_GOLD, true)
	v.add_child(story_title)

	story_vs_lbl = Label.new()
	story_vs_lbl.text = "P1: QUYỀN VƯƠNG   ⚡ VS ⚡   BOSS"
	story_vs_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label_shadow(story_vs_lbl, 15, COL_CYAN, true)
	v.add_child(story_vs_lbl)

	story_subtitle = Label.new()
	story_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label_shadow(story_subtitle, 14, COL_CRIMSON, true)
	v.add_child(story_subtitle)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 2)
	sep.color = Color(1, 1, 1, 0.14)
	v.add_child(sep)

	story_body = Label.new()
	story_body.autowrap_mode = TextServer.AUTOWRAP_WORD
	if font_body != null:
		story_body.add_theme_font_override("font", font_body)
	story_body.add_theme_font_size_override("font_size", 15)
	story_body.add_theme_color_override("font_color", COL_TEXT_MAIN)
	story_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(story_body)

	story_continue_btn = Button.new()
	story_continue_btn.text = "▶   VÀO TRẬN ĐẤU (BO3)"
	story_continue_btn.custom_minimum_size = Vector2(0, 48)
	_style_button(story_continue_btn, COL_GOLD, true, 17)
	story_continue_btn.pressed.connect(func():
		SoundManager.play_ui_confirm()
		story_continue_requested.emit()
	)
	v.add_child(story_continue_btn)


# ==================== 5. SKILL TREE UPGRADE MODAL ====================

func _build_upgrade_modal() -> void:
	upgrade_panel = ColorRect.new()
	upgrade_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	upgrade_panel.color = Color(0.02, 0.03, 0.07, 0.84)
	upgrade_panel.visible = false
	add_child(upgrade_panel)

	upgrade_card = PanelContainer.new()
	upgrade_card.anchor_left = 0.5; upgrade_card.anchor_right = 0.5
	upgrade_card.anchor_top = 0.5; upgrade_card.anchor_bottom = 0.5
	upgrade_card.offset_left = -456; upgrade_card.offset_right = 456
	upgrade_card.offset_top = -312; upgrade_card.offset_bottom = 312
	upgrade_card.add_theme_stylebox_override("panel", _make_glass(COL_BG_DARK, COL_EMERALD, 12, 22, 16))
	upgrade_panel.add_child(upgrade_card)
	upgrade_card.add_child(DesignTokens.make_cyber_panel_backdrop(COL_EMERALD, Color(0.03, 0.05, 0.12, 0.55), Color(0.015, 0.02, 0.06, 0.72)))

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	upgrade_card.add_child(v)

	var title := Label.new()
	title.text = "CÂY KỸ NĂNG VÕ ĐẠO"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label_shadow(title, 24, COL_EMERALD, true)
	v.add_child(title)

	upg_summary_lbl = Label.new()
	upg_summary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if font_body != null:
		upg_summary_lbl.add_theme_font_override("font", font_body)
	upg_summary_lbl.add_theme_font_size_override("font_size", 12)
	upg_summary_lbl.add_theme_color_override("font_color", COL_TEXT_MUTED)
	v.add_child(upg_summary_lbl)

	upg_sp_lbl = Label.new()
	upg_sp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label_shadow(upg_sp_lbl, 18, COL_GOLD, true)
	v.add_child(upg_sp_lbl)

	var tree_holder := CenterContainer.new()
	v.add_child(tree_holder)
	skill_tree_canvas = SkillTreeCanvas.new()
	skill_tree_canvas.node_clicked.connect(func(nid: String):
		if GameState.try_unlock_node(nid):
			SoundManager.play_ui_confirm()
			refresh_upgrades()
	)
	tree_holder.add_child(skill_tree_canvas)

	var bot_row := HBoxContainer.new()
	bot_row.add_theme_constant_override("separation", 12)
	v.add_child(bot_row)

	var refund_btn := Button.new()
	refund_btn.text = "↺ Hoàn Điểm (Tẩy Cây)"
	refund_btn.custom_minimum_size = Vector2(200, 44)
	_style_button(refund_btn, COL_CRIMSON, false, 13)
	refund_btn.pressed.connect(func():
		SoundManager.play_ui_back()
		GameState.refund_skill_tree()
		refresh_upgrades()
	)
	bot_row.add_child(refund_btn)

	upg_next_btn = Button.new()
	upg_next_btn.text = "ĐỐI THỦ TIẾP THEO →"
	upg_next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upg_next_btn.custom_minimum_size = Vector2(0, 44)
	_style_button(upg_next_btn, COL_GOLD, true, 16)
	upg_next_btn.pressed.connect(func():
		SoundManager.play_ui_confirm()
		if upg_from_menu:
			show_menu()
		else:
			next_match_requested.emit()
	)
	bot_row.add_child(upg_next_btn)


# ==================== 6. MATCH RESULT / END MODAL ====================

func _build_end_modal() -> void:
	end_panel = ColorRect.new()
	end_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	end_panel.color = Color(0.02, 0.03, 0.06, 0.84)
	end_panel.visible = false
	add_child(end_panel)

	end_card = PanelContainer.new()
	end_card.anchor_left = 0.5; end_card.anchor_right = 0.5
	end_card.anchor_top = 0.5; end_card.anchor_bottom = 0.5
	end_card.offset_left = -380; end_card.offset_right = 380
	end_card.offset_top = -225; end_card.offset_bottom = 225
	end_card.add_theme_stylebox_override("panel", _make_glass(COL_BG_DARK, COL_GOLD, 12, 26, 22))
	end_panel.add_child(end_card)
	end_card.add_child(DesignTokens.make_cyber_panel_backdrop(COL_GOLD, Color(0.03, 0.05, 0.12, 0.55), Color(0.015, 0.02, 0.06, 0.72)))

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	end_card.add_child(v)

	end_title = Label.new()
	end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label_shadow(end_title, 26, COL_GOLD, true)
	v.add_child(end_title)

	var stats_row := HBoxContainer.new()
	stats_row.add_theme_constant_override("separation", 14)
	stats_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(stats_row)

	var s_left_box := PanelContainer.new()
	s_left_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_left_box.add_theme_stylebox_override("panel", _make_glass(Color(0.04, 0.06, 0.12, 0.85), Color(1.0, 0.80, 0.22, 0.40), 8, 14, 12))
	stats_row.add_child(s_left_box)
	end_stats_left = Label.new()
	end_stats_left.autowrap_mode = TextServer.AUTOWRAP_WORD
	if font_body != null:
		end_stats_left.add_theme_font_override("font", font_body)
	end_stats_left.add_theme_font_size_override("font_size", 13)
	end_stats_left.add_theme_color_override("font_color", COL_TEXT_MAIN)
	s_left_box.add_child(end_stats_left)

	var s_right_box := PanelContainer.new()
	s_right_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_right_box.add_theme_stylebox_override("panel", _make_glass(Color(0.04, 0.07, 0.13, 0.85), Color(0.18, 0.88, 1.0, 0.40), 8, 14, 12))
	stats_row.add_child(s_right_box)
	end_stats_right = Label.new()
	end_stats_right.autowrap_mode = TextServer.AUTOWRAP_WORD
	if font_body != null:
		end_stats_right.add_theme_font_override("font", font_body)
	end_stats_right.add_theme_font_size_override("font_size", 13)
	end_stats_right.add_theme_color_override("font_color", COL_TEXT_MAIN)
	s_right_box.add_child(end_stats_right)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)

	end_retry_btn = Button.new()
	end_retry_btn.text = "↺ ĐẤU LẠI"
	end_retry_btn.custom_minimum_size = Vector2(180, 46)
	_style_button(end_retry_btn, COL_GOLD, true, 15)
	end_retry_btn.pressed.connect(func():
		SoundManager.play_ui_confirm()
		retry_match_requested.emit()
	)
	row.add_child(end_retry_btn)

	var dojo_btn := Button.new()
	dojo_btn.text = "🌳 CÂY KỸ NĂNG"
	dojo_btn.custom_minimum_size = Vector2(190, 46)
	_style_button(dojo_btn, COL_EMERALD, false, 14)
	dojo_btn.pressed.connect(func():
		SoundManager.play_ui_click()
		open_dojo_from_menu()
	)
	row.add_child(dojo_btn)

	var menu_btn := Button.new()
	menu_btn.text = "MENU"
	menu_btn.custom_minimum_size = Vector2(120, 46)
	_style_button(menu_btn, Color(0.55, 0.65, 0.85), false, 14)
	menu_btn.pressed.connect(func():
		SoundManager.play_ui_back()
		return_to_menu_requested.emit()
	)
	row.add_child(menu_btn)


# ==================== LIVE ANIMATION & TELEMETRY LOOP ====================

func _process(delta: float) -> void:
	if p1_hp_trail.value > p1_hp_bar.value:
		p1_hp_trail.value = lerpf(p1_hp_trail.value, p1_hp_bar.value, clampf(delta * 5.0, 0.0, 1.0))
	else:
		p1_hp_trail.value = p1_hp_bar.value

	if p2_hp_trail.value > p2_hp_bar.value:
		p2_hp_trail.value = lerpf(p2_hp_trail.value, p2_hp_bar.value, clampf(delta * 5.0, 0.0, 1.0))
	else:
		p2_hp_trail.value = p2_hp_bar.value

	if callout_timer > 0.0:
		callout_timer -= delta
		if callout_timer <= 0.0:
			callout_lbl.visible = false
	if announce_timer > 0.0:
		announce_timer -= delta
		if announce_timer <= 0.0:
			announce_banner.visible = false

	if CVReceiver.is_cv_connected:
		cv_status_lbl.text = "● HANDS + BÀN PHÍM • %.0f FPS • %.0fms" % [
			CVReceiver.last_fps, CVReceiver.last_latency_ms,
		]
		cv_status_lbl.add_theme_color_override("font_color", COL_EMERALD)
		cv_action_lbl.text = "%s (%.0f%%)" % [CVReceiver.last_vi_name, CVReceiver.last_confidence * 100.0]
		cv_conf_bar.value = CVReceiver.last_confidence * 100.0
		menu_cv_label.text = "● Webcam MediaPipe Hands + Bàn phím đang hoạt động (%.0f FPS)" % [CVReceiver.last_fps]
		menu_cv_label.add_theme_color_override("font_color", COL_EMERALD)
		if pip_panel != null and CVReceiver.preview_texture != null:
			pip_panel.visible = true
	elif CVReceiver.has_camera_error:
		cv_status_lbl.text = "○ %s  •  [H] Phím tắt" % [CVReceiver.camera_status_msg]
		cv_status_lbl.add_theme_color_override("font_color", COL_GOLD)
		menu_cv_label.text = "○ %s" % [CVReceiver.camera_status_msg]
		menu_cv_label.add_theme_color_override("font_color", COL_GOLD)
		if pip_panel != null:
			pip_panel.visible = false
	else:
		cv_status_lbl.text = "○ %s  •  [H] Phím tắt" % [CVReceiver.camera_status_msg]
		cv_status_lbl.add_theme_color_override("font_color", COL_GOLD)
		menu_cv_label.text = "○ %s" % [CVReceiver.camera_status_msg]
		menu_cv_label.add_theme_color_override("font_color", COL_TEXT_MUTED)


func _on_cv_preview_updated(tex: ImageTexture) -> void:
	if pip_texture_rect != null:
		pip_texture_rect.texture = tex
	if pip_panel != null and CVReceiver.is_cv_connected:
		pip_panel.visible = true


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_H:
		SoundManager.play_ui_click()
		help_panel.visible = not help_panel.visible
		if help_panel.visible:
			_animate_modal_open(help_card)
			if help_close_btn != null:
				help_close_btn.call_deferred("grab_focus")
	elif event.keycode == KEY_ESCAPE:
		if help_panel.visible:
			SoundManager.play_ui_back()
			help_panel.visible = false
		elif hud_root.visible and not story_panel.visible and not upgrade_panel.visible and not end_panel.visible:
			SoundManager.play_ui_click()
			_toggle_pause(not pause_panel.visible)


# ==================== PUBLIC API (COMPATIBLE WITH MAIN.GD) ====================

func show_menu() -> void:
	_toggle_pause(false)
	menu_panel.visible = true
	story_panel.visible = false
	hud_root.visible = false
	upgrade_panel.visible = false
	end_panel.visible = false
	help_panel.visible = false
	if menu_dojo_btn != null:
		menu_dojo_btn.text = "🌳   CÂY KỸ NĂNG VÕ ĐẠO  [SP: %d]" % GameState.street_points
	if menu_story_btn != null:
		menu_story_btn.call_deferred("grab_focus")


func _animate_modal_open(card: Control) -> void:
	if card == null or not is_instance_valid(card):
		return
	card.pivot_offset = card.size * 0.5
	card.scale = Vector2(0.94, 0.94)
	card.modulate.a = 0.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.set_ease(Tween.EASE_OUT)
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(card, "scale", Vector2.ONE, 0.18)
	tw.tween_property(card, "modulate:a", 1.0, 0.16)


func open_dojo_from_menu() -> void:
	upg_from_menu = true
	menu_panel.visible = false
	end_panel.visible = false
	upgrade_panel.visible = true
	_animate_modal_open(upgrade_card)
	upg_summary_lbl.text = "Mở khóa từng tầng từ Gốc → 3 Nhánh chuyên biệt. Tiến trình được lưu tự động!"
	upg_next_btn.text = "← QUAY VỀ MENU CHÍNH"
	refresh_upgrades()
	if not (skill_tree_canvas != null and skill_tree_canvas.focus_first_available()) and upg_next_btn != null:
		upg_next_btn.call_deferred("grab_focus")


func show_story(match_data: Dictionary) -> void:
	_toggle_pause(false)
	menu_panel.visible = false
	story_panel.visible = true
	_animate_modal_open(story_card)
	hud_root.visible = true
	upgrade_panel.visible = false
	end_panel.visible = false
	var opp: Dictionary = match_data["opponent"]
	story_title.text = str(match_data["chapter"])
	story_vs_lbl.text = "P1: QUYỀN VƯƠNG   ⚡ VS ⚡   %s" % str(opp["name"])
	story_subtitle.text = str(opp["title"])
	story_body.text = str(match_data["story"])
	if story_continue_btn != null:
		story_continue_btn.call_deferred("grab_focus")


func show_combat() -> void:
	_toggle_pause(false)
	menu_panel.visible = false
	story_panel.visible = false
	hud_root.visible = true
	upgrade_panel.visible = false
	end_panel.visible = false


func show_upgrade(session_summary: Dictionary) -> void:
	_toggle_pause(false)
	upg_from_menu = false
	upgrade_panel.visible = true
	_animate_modal_open(upgrade_card)
	upg_next_btn.text = "ĐỐI THỦ TIẾP THEO →"
	upg_summary_lbl.text = (
		"Chế độ: %s  •  Thời gian: %.1fs  •  Max Combo: %d  •  Phản chấn: %d  •  CV Latency: %.1fms" % [
			session_summary["control_mode"], session_summary["duration_sec"],
			session_summary["max_combo"], session_summary["perfect_parries"],
			session_summary["avg_cv_latency_ms"],
		]
	)
	refresh_upgrades()
	if not (skill_tree_canvas != null and skill_tree_canvas.focus_first_available()) and upg_next_btn != null:
		upg_next_btn.call_deferred("grab_focus")


func refresh_upgrades() -> void:
	upg_sp_lbl.text = "Điểm Võ Thuật (SP): %d   •   Đã mở: %d / %d nhánh" % [
		GameState.street_points, GameState.unlocked_nodes.size(), GameState.SKILL_TREE.size()
	]
	if menu_dojo_btn != null:
		menu_dojo_btn.text = "🌳   CÂY KỸ NĂNG VÕ ĐẠO  [SP: %d]" % GameState.street_points
	if skill_tree_canvas != null:
		skill_tree_canvas.refresh_tree()


func show_end(title_text: String, title_col: Color, session_summary: Dictionary) -> void:
	_toggle_pause(false)
	end_panel.visible = true
	_animate_modal_open(end_card)
	end_title.text = title_text
	end_title.add_theme_color_override("font_color", title_col)
	end_stats_left.text = (
		"THÀNH TÍCH CHIẾN ĐẤU\n\n" +
		"• Tổng điểm: %d\n" +
		"• SP hiện có: %d\n" +
		"• Max Combo: %d HIT\n" +
		"• Phản chấn: %d  •  Phá thủ: %d\n" +
		"• Sát thương gây: %d  •  Nhận: %d"
	) % [
		GameState.total_score, GameState.street_points,
		session_summary["max_combo"],
		session_summary["perfect_parries"], session_summary["guard_breaks"],
		session_summary["damage_dealt"], session_summary["damage_taken"],
	]
	end_stats_right.text = (
		"CHỈ SỐ ĐIỀU KHIỂN & CV\n\n" +
		"• Chế độ P1: %s\n" +
		"• Thời gian: %.1f giây\n" +
		"• Đòn CV: %d  •  Phím: %d\n" +
		"• Độ trễ CV TB: %.1f ms\n" +
		"• CV FPS TB: %.1f"
	) % [
		session_summary["control_mode"],
		session_summary["duration_sec"],
		session_summary["cv_actions"], session_summary["kb_actions"],
		session_summary["avg_cv_latency_ms"], session_summary["avg_cv_fps"],
	]
	if end_retry_btn != null:
		end_retry_btn.call_deferred("grab_focus")


func set_fighter_headers(p1_name: String, p2_name: String, banner_text: String) -> void:
	p1_name_lbl.text = p1_name
	p2_name_lbl.text = p2_name
	match_banner_lbl.text = banner_text
	if p2_tag_lbl != null:
		p2_tag_lbl.text = "BOT" if GameState.game_mode == "TRAINING" else ("P2" if GameState.game_mode == "PVP" else "BOSS")


func update_rounds(p1_wins: int, p2_wins: int) -> void:
	p1_rounds_lbl.text = ("◆" if p1_wins >= 1 else "◇") + " " + ("◆" if p1_wins >= 2 else "◇")
	p2_rounds_lbl.text = ("◆" if p2_wins >= 1 else "◇") + " " + ("◆" if p2_wins >= 2 else "◇")


func update_timer(sec_left: float, infinite: bool = false) -> void:
	timer_lbl.text = "∞" if infinite else ("%02d" % int(ceilf(maxf(sec_left, 0.0))))


func update_p1_bars(chp: float, mhp: float, ce: float, me: float, cs: float, ms: float, broken: bool = false, stam: float = 100.0, mstam: float = 100.0, move_debuffed: bool = false) -> void:
	p1_hp_bar.max_value = mhp
	p1_hp_bar.value = chp
	p1_hp_trail.max_value = mhp
	var hp_ratio := clampf(chp / maxf(mhp, 1.0), 0.0, 1.0)
	p1_hp_fill_sb.bg_color = COL_CRIMSON if hp_ratio < 0.25 else Color(0.98, 0.80, 0.16)
	if p1_hp_shader_mat != null:
		p1_hp_shader_mat.set_shader_parameter("fill_ratio", hp_ratio)
		p1_hp_shader_mat.set_shader_parameter("pulse_danger", 1.0 if hp_ratio < 0.25 else 0.0)
		p1_hp_shader_mat.set_shader_parameter("color_start", Color(0.85, 0.12, 0.20, 1.0) if hp_ratio < 0.25 else Color(0.95, 0.46, 0.10, 1.0))
		p1_hp_shader_mat.set_shader_parameter("color_end", Color(1.0, 0.36, 0.32, 1.0) if hp_ratio < 0.25 else Color(1.0, 0.88, 0.24, 1.0))

	p1_guard_bar.max_value = ms
	p1_guard_bar.value = cs
	p1_guard_fill_sb.bg_color = COL_CRIMSON if broken else COL_CYAN

	p1_stamina_bar.max_value = mstam
	p1_stamina_bar.value = stam
	p1_stam_fill_sb.bg_color = COL_VIOLET if move_debuffed else COL_EMERALD

	var debuff_tag := "  •  ⚠ ĐI MẤT THỂ LỰC" if move_debuffed else ""
	if broken:
		p1_stress_lbl.text = "⚠ VỠ THỦ (CHOÁNG)  •  THỂ LỰC %d%%%s" % [int(stam / maxf(mstam, 1.0) * 100.0), debuff_tag]
		p1_stress_lbl.add_theme_color_override("font_color", COL_CRIMSON)
	else:
		p1_stress_lbl.text = "THỂ LỰC %d%%  •  THỦ %d%%%s" % [int(stam / maxf(mstam, 1.0) * 100.0), int(cs / maxf(ms, 1.0) * 100.0), debuff_tag]
		p1_stress_lbl.add_theme_color_override("font_color", COL_VIOLET if move_debuffed else COL_TEXT_MUTED)

	p1_ex_bar.max_value = me
	p1_ex_bar.value = ce
	var ex_ratio := clampf(ce / maxf(me, 1.0), 0.0, 1.0)
	var pct := int(ex_ratio * 100.0)
	p1_ex_fill_sb.bg_color = COL_GOLD if pct >= 99 else COL_CYAN
	if p1_ex_shader_mat != null:
		p1_ex_shader_mat.set_shader_parameter("fill_ratio", ex_ratio)
		p1_ex_shader_mat.set_shader_parameter("pulse_danger", 1.0 if pct >= 99 else 0.0)
		p1_ex_shader_mat.set_shader_parameter("color_start", Color(0.95, 0.52, 0.12, 1.0) if pct >= 99 else Color(0.10, 0.56, 0.98, 1.0))
		p1_ex_shader_mat.set_shader_parameter("color_end", Color(1.0, 0.92, 0.30, 1.0) if pct >= 99 else Color(0.25, 0.96, 1.0, 1.0))
	var ready := "  ★ SIÊU ĐIỆN QUANG!" if pct >= 99 else ("  • Sẵn sàng (+)" if pct >= 50 else "")
	p1_ex_lbl.text = "EX %d%%%s  •  SP %d" % [pct, ready, GameState.street_points]


func update_p2_bars(chp: float, mhp: float, ce: float, me: float, cs: float, ms: float, broken: bool = false) -> void:
	p2_hp_bar.max_value = mhp
	p2_hp_bar.value = chp
	p2_hp_trail.max_value = mhp
	var hp2_ratio := clampf(chp / maxf(mhp, 1.0), 0.0, 1.0)
	if p2_hp_shader_mat != null:
		p2_hp_shader_mat.set_shader_parameter("fill_ratio", hp2_ratio)
		p2_hp_shader_mat.set_shader_parameter("pulse_danger", 1.0 if hp2_ratio < 0.25 else 0.0)
	p2_guard_bar.max_value = ms
	p2_guard_bar.value = cs
	p2_guard_fill_sb.bg_color = COL_CRIMSON if broken else COL_CYAN
	if broken:
		p2_stress_lbl.text = "★ VỠ STRESS (MẤT THỦ)"
		p2_stress_lbl.add_theme_color_override("font_color", Color(1.0, 0.35, 0.72))
	else:
		p2_stress_lbl.text = "STRESS %d / %d" % [int(cs), int(ms)]
		p2_stress_lbl.add_theme_color_override("font_color", COL_TEXT_MUTED)
	p2_ex_bar.max_value = me
	p2_ex_bar.value = ce
	var ex2_ratio := clampf(ce / maxf(me, 1.0), 0.0, 1.0)
	if p2_ex_shader_mat != null:
		p2_ex_shader_mat.set_shader_parameter("fill_ratio", ex2_ratio)
		p2_ex_shader_mat.set_shader_parameter("pulse_danger", 1.0 if ex2_ratio >= 0.99 else 0.0)
	p2_ex_lbl.text = "EX ĐỐI THỦ %d%%" % int(ex2_ratio * 100.0)


func update_ulti_banner(active: bool, beat_idx: int, total_beats: int, is_real_now: bool) -> void:
	ulti_banner_panel.visible = active
	if not active:
		return
	var parts: Array[String] = []
	for i in range(1, total_beats + 1):
		if i < beat_idx:
			parts.append("●")
		elif i == beat_idx:
			parts.append("◈")
		else:
			parts.append("○")
	var tag := "ULTI ⚡ ĐÁNH THẬT!  " if is_real_now else "ULTI   "
	ulti_beats_lbl.text = tag + "  ".join(parts)
	ulti_beats_lbl.add_theme_color_override("font_color", COL_GOLD if is_real_now else COL_CRIMSON)
	if ulti_banner_sb != null:
		ulti_banner_sb.border_color = COL_GOLD if is_real_now else COL_CRIMSON
		ulti_banner_sb.bg_color = Color(0.24, 0.05, 0.10, 0.96) if is_real_now else Color(0.14, 0.03, 0.07, 0.90)


func _pop_label_tween(lbl: Label, start_scale: float = 1.32) -> void:
	lbl.pivot_offset = lbl.size * 0.5
	lbl.scale = Vector2.ONE * start_scale
	lbl.modulate.a = 0.25
	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_ease(Tween.EASE_OUT)
	tw.set_trans(Tween.TRANS_BACK)
	tw.tween_property(lbl, "scale", Vector2.ONE, 0.22)
	tw.tween_property(lbl, "modulate:a", 1.0, 0.14)


func update_combo(team: String, count: int, title: String) -> void:
	var lbl := p1_combo_lbl if team == "p1" else p2_combo_lbl
	if count <= 0:
		lbl.text = ""
	else:
		lbl.text = "%d HIT%s" % [count, ("\n" + title) if title != "" else ""]
		_pop_label_tween(lbl, 1.24)


func show_callout(text: String, color: Color) -> void:
	callout_lbl.text = text
	callout_lbl.add_theme_color_override("font_color", color)
	callout_lbl.visible = true
	callout_timer = 1.35
	_pop_label_tween(callout_lbl, 1.28)


func show_announcement(text: String, color: Color = COL_GOLD, duration: float = 1.2) -> void:
	announce_lbl.text = text
	announce_lbl.add_theme_color_override("font_color", color)
	if announce_banner_sb != null:
		announce_banner_sb.border_color = color
	announce_banner.visible = true
	announce_banner.pivot_offset = Vector2(announce_banner.size.x * 0.5, 62.0)
	announce_banner.scale = Vector2(1.0, 0.05)
	announce_banner.modulate.a = 0.0
	announce_timer = duration
	var btw := create_tween()
	btw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	btw.set_parallel(true)
	btw.set_ease(Tween.EASE_OUT)
	btw.set_trans(Tween.TRANS_BACK)
	btw.tween_property(announce_banner, "scale:y", 1.0, 0.20)
	btw.tween_property(announce_banner, "modulate:a", 1.0, 0.14)
	_pop_label_tween(announce_lbl, 1.38)
