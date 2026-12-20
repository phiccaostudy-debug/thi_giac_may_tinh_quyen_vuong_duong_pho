extends CanvasLayer
class_name DialoguePopup

## Bottom-third Pop-up Dialogue Overlay with Typewriter Effect, Character Portraits,
## and Dual Control (Keyboard SPACE/ENTER/J + Mouse + MediaPipe Hands PUNCH/JUMP).

signal dialogue_finished

const DesignTokens = preload("res://scripts/UIDesignTokens.gd")
const CHAR_INTERVAL := 0.030  # ~30ms per character
const GESTURE_COOLDOWN := 0.40  # 400ms cooldown for MediaPipe Hands advance

var is_active: bool = false
var _queue: Array[Dictionary] = []
var _line_idx: int = 0
var _full_text: String = ""
var _shown_chars: int = 0
var _char_timer: float = 0.0
var _is_typing: bool = false
var _blink_timer: float = 0.0
var _last_advance_sec: float = -10.0

var _dim_bg: ColorRect
var _box_panel: PanelContainer
var _box_style: StyleBoxFlat
var _portrait_panel: PanelContainer
var _portrait_style: StyleBoxFlat
var _portrait_icon: Label
var _portrait_role: Label
var _speaker_panel: PanelContainer
var _speaker_style: StyleBoxFlat
var _speaker_lbl: Label
var _body_lbl: RichTextLabel
var _prompt_lbl: Label
var _skip_btn: Button


func _ready() -> void:
	layer = 20
	visible = false
	_build_ui()
	if not CVReceiver.action_received.is_connected(_on_cv_action):
		CVReceiver.action_received.connect(_on_cv_action)


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.gui_input.connect(_on_root_gui_input)
	add_child(root)

	_dim_bg = ColorRect.new()
	_dim_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim_bg.color = Color(0.02, 0.03, 0.06, 0.38)
	_dim_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_dim_bg)

	# Bottom 1/3 horizontal dialogue container (24px margins)
	var anchor_wrap := Control.new()
	anchor_wrap.anchor_left = 0.0; anchor_wrap.anchor_right = 1.0
	anchor_wrap.anchor_top = 1.0; anchor_wrap.anchor_bottom = 1.0
	anchor_wrap.offset_left = 24; anchor_wrap.offset_right = -24
	anchor_wrap.offset_top = -224; anchor_wrap.offset_bottom = -24
	anchor_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(anchor_wrap)

	_box_panel = PanelContainer.new()
	_box_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_box_panel.offset_top = 18
	_box_style = StyleBoxFlat.new()
	_box_style.bg_color = Color(0.039, 0.059, 0.110, 0.92)
	_box_style.border_color = DesignTokens.COL_CYAN
	_box_style.set_border_width_all(2)
	_box_style.set_corner_radius_all(12)
	_box_style.set_content_margin_all(18)
	_box_style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	_box_style.shadow_size = 14
	_box_panel.add_theme_stylebox_override("panel", _box_style)
	_box_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_wrap.add_child(_box_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box_panel.add_child(hbox)

	# Portrait Box (Left)
	_portrait_panel = PanelContainer.new()
	_portrait_panel.custom_minimum_size = Vector2(124, 124)
	_portrait_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_portrait_style = StyleBoxFlat.new()
	_portrait_style.bg_color = Color(0.06, 0.09, 0.16, 0.96)
	_portrait_style.border_color = DesignTokens.COL_CYAN
	_portrait_style.set_border_width_all(2)
	_portrait_style.set_corner_radius_all(10)
	_portrait_panel.add_theme_stylebox_override("panel", _portrait_style)
	_portrait_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_portrait_panel)

	var pv := VBoxContainer.new()
	pv.alignment = BoxContainer.ALIGNMENT_CENTER
	pv.add_theme_constant_override("separation", 4)
	pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_panel.add_child(pv)

	_portrait_icon = Label.new()
	_portrait_icon.text = "⚡"
	_portrait_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_portrait_icon.add_theme_font_size_override("font_size", 46)
	pv.add_child(_portrait_icon)

	_portrait_role = Label.new()
	_portrait_role.text = "HERO"
	_portrait_role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_portrait_role.add_theme_font_size_override("font_size", 11)
	_portrait_role.add_theme_color_override("font_color", DesignTokens.COL_TEXT_MUTED)
	pv.add_child(_portrait_role)

	# Right Text Column
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 8)
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(right_col)

	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_col.add_child(top_row)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(spacer)

	_skip_btn = Button.new()
	_skip_btn.text = "Bỏ qua (ESC)"
	_skip_btn.custom_minimum_size = Vector2(118, 28)
	_skip_btn.add_theme_font_size_override("font_size", 12)
	_skip_btn.pressed.connect(skip_all)
	top_row.add_child(_skip_btn)

	_body_lbl = RichTextLabel.new()
	_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_lbl.bbcode_enabled = false
	_body_lbl.scroll_active = false
	_body_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body_lbl.add_theme_font_size_override("normal_font_size", 20)
	_body_lbl.add_theme_color_override("default_color", Color(0.95, 0.97, 1.0))
	right_col.add_child(_body_lbl)

	_prompt_lbl = Label.new()
	_prompt_lbl.text = "[Phím SPACE / J] hoặc [Nắm đấm PUNCH] để tiếp tục ▶"
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_prompt_lbl.add_theme_font_size_override("font_size", 13)
	_prompt_lbl.add_theme_color_override("font_color", DesignTokens.COL_GOLD)
	right_col.add_child(_prompt_lbl)

	# Floating Speaker Tag at top-left edge
	_speaker_panel = PanelContainer.new()
	_speaker_panel.position = Vector2(20, 0)
	_speaker_style = StyleBoxFlat.new()
	_speaker_style.bg_color = Color(0.08, 0.14, 0.24, 0.98)
	_speaker_style.border_color = DesignTokens.COL_CYAN
	_speaker_style.set_border_width_all(2)
	_speaker_style.set_corner_radius_all(6)
	_speaker_style.content_margin_left = 14
	_speaker_style.content_margin_right = 14
	_speaker_style.content_margin_top = 4
	_speaker_style.content_margin_bottom = 4
	_speaker_panel.add_theme_stylebox_override("panel", _speaker_style)
	_speaker_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_wrap.add_child(_speaker_panel)

	_speaker_lbl = Label.new()
	_speaker_lbl.text = "NHÂN VẬT CHÍNH"
	_speaker_lbl.add_theme_font_size_override("font_size", 14)
	_speaker_lbl.add_theme_color_override("font_color", DesignTokens.COL_CYAN)
	_speaker_panel.add_child(_speaker_lbl)


func start_dialogue(lines: Array[Dictionary], dim_background: bool = true) -> void:
	if lines.is_empty():
		dialogue_finished.emit()
		return
	_queue = lines.duplicate()
	_line_idx = 0
	_dim_bg.visible = dim_background
	is_active = true
	visible = true
	_last_advance_sec = Time.get_ticks_msec() / 1000.0
	_show_current_line()


func skip_all() -> void:
	if not is_active:
		return
	SoundManager.play_ui_back()
	_close()


func _close() -> void:
	is_active = false
	_is_typing = false
	visible = false
	_queue.clear()
	dialogue_finished.emit()


func _show_current_line() -> void:
	var entry: Dictionary = _queue[_line_idx]
	var speaker: String = str(entry.get("speaker", ""))
	var role: String = str(entry.get("role", "NARRATOR"))
	var badge: String = str(entry.get("badge", "📜"))
	var col: Color = entry.get("themeColor", Color(0.84, 0.88, 0.96))

	_box_style.border_color = col
	_portrait_style.border_color = col
	_speaker_style.border_color = col
	_speaker_lbl.text = speaker
	_speaker_lbl.add_theme_color_override("font_color", col)
	_portrait_icon.text = badge
	_portrait_role.text = role

	_full_text = str(entry.get("text", ""))
	_shown_chars = 0
	_char_timer = 0.0
	_is_typing = true
	_body_lbl.text = ""
	_prompt_lbl.modulate.a = 0.35


func advance_or_complete() -> void:
	if not is_active:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if (now - _last_advance_sec) < 0.12:
		return
	_last_advance_sec = now

	if _is_typing:
		_is_typing = false
		_shown_chars = _full_text.length()
		_body_lbl.text = _full_text
		SoundManager.play_ui_click()
		return

	SoundManager.play_ui_click()
	_line_idx += 1
	if _line_idx >= _queue.size():
		_close()
	else:
		_show_current_line()


func _process(delta: float) -> void:
	if not is_active:
		return
	if _is_typing:
		_char_timer += delta
		while _char_timer >= CHAR_INTERVAL and _shown_chars < _full_text.length():
			_char_timer -= CHAR_INTERVAL
			_shown_chars += 1
		_body_lbl.text = _full_text.substr(0, _shown_chars)
		if _shown_chars >= _full_text.length():
			_is_typing = false
	else:
		_blink_timer += delta * 4.5
		_prompt_lbl.modulate.a = 0.55 + 0.45 * sin(_blink_timer)


func _input(event: InputEvent) -> void:
	if not is_active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_J]:
			get_viewport().set_input_as_handled()
			advance_or_complete()
		elif event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			skip_all()


func _on_root_gui_input(event: InputEvent) -> void:
	if not is_active:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance_or_complete()


func _on_cv_action(action_code: String, _confidence: float, _is_sustained: bool, _payload: Dictionary) -> void:
	if not is_active:
		return
	if action_code != "PUNCH" and action_code != "JUMP":
		return
	var now := Time.get_ticks_msec() / 1000.0
	if (now - _last_advance_sec) < GESTURE_COOLDOWN:
		return
	advance_or_complete()
