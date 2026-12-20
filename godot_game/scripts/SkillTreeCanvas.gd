extends Control
class_name SkillTreeCanvas

## UI/UX Pro Max Visual Branching Skill Tree Canvas:
##   - Uses shared UIDesignTokens colors, fonts & card styles
##   - Double-layered glowing connector lines (soft halo + bright core)
##   - Keyboard / D-pad focus support with focus_first_available()

signal node_clicked(node_id: String)

const DesignTokens = preload("res://scripts/UIDesignTokens.gd")

var node_buttons: Dictionary = {}
var font_body_bold: Font = null

const NODE_POS := {
	"root":  Vector2(310, 12),
	"atk_1": Vector2(24,  122),
	"atk_2": Vector2(24,  218),
	"atk_3": Vector2(24,  314),
	"def_1": Vector2(310, 122),
	"def_2": Vector2(310, 218),
	"def_3": Vector2(310, 314),
	"ki_1":  Vector2(596, 122),
	"ki_2":  Vector2(596, 218),
	"ki_3":  Vector2(596, 314),
}

const NODE_SIZE := Vector2(236, 76)


func _ready() -> void:
	custom_minimum_size = Vector2(856, 404)
	font_body_bold = DesignTokens.get_font_body_bold()
	_build_nodes()


func _build_nodes() -> void:
	var headers := [
		["⚔ NHÁNH CÔNG", Vector2(24, 96), DesignTokens.BRANCH_COLORS["atk"]],
		["🛡 NHÁNH THỦ & THỂ LỰC", Vector2(310, 96), DesignTokens.BRANCH_COLORS["def"]],
		["⚡ NHÁNH KHÍ & ĐIỆN QUANG", Vector2(596, 96), DesignTokens.BRANCH_COLORS["ki"]],
	]
	for h in headers:
		var lbl := Label.new()
		lbl.text = str(h[0])
		lbl.position = h[1]
		lbl.custom_minimum_size = Vector2(236, 20)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 12)
		if font_body_bold != null:
			lbl.add_theme_font_override("font", font_body_bold)
		lbl.add_theme_color_override("font_color", h[2])
		add_child(lbl)

	for nid in NODE_POS.keys():
		var btn := Button.new()
		btn.position = NODE_POS[nid]
		btn.size = NODE_SIZE
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.add_theme_font_size_override("font_size", 11)
		if font_body_bold != null:
			btn.add_theme_font_override("font", font_body_bold)
		var captured_id: String = str(nid)
		btn.pressed.connect(func(): node_clicked.emit(captured_id))
		add_child(btn)
		node_buttons[captured_id] = btn

	refresh_tree()


func refresh_tree() -> void:
	for nid in node_buttons.keys():
		var spec: Dictionary = GameState.SKILL_TREE[nid]
		var branch: String = str(spec["branch"])
		var bcol: Color = DesignTokens.BRANCH_COLORS.get(branch, Color.WHITE)
		var btn: Button = node_buttons[nid]
		var unlocked: bool = GameState.has_skill(nid)
		var parent_ok: bool = GameState.is_parent_met(nid)
		var affordable: bool = GameState.can_unlock_node(nid)

		if unlocked:
			btn.text = "✓  %s\n%s" % [spec["name"], spec["desc"]]
			btn.disabled = true
			btn.mouse_default_cursor_shape = Control.CURSOR_ARROW
			btn.add_theme_stylebox_override("disabled", DesignTokens.make_skill_card_style(bcol.darkened(0.76), bcol, 0.45))
			btn.add_theme_color_override("font_disabled_color", Color(0.95, 1.0, 0.96))
		elif parent_ok:
			btn.text = "✦  %s  [%d SP]\n%s" % [spec["name"], int(spec["cost"]), spec["desc"]]
			btn.disabled = not affordable
			btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if affordable else Control.CURSOR_ARROW
			if affordable:
				var sb_focus := DesignTokens.make_skill_card_style(Color(0.16, 0.21, 0.34, 1.0), bcol.lightened(0.25), 0.6, true)
				btn.add_theme_stylebox_override("normal", DesignTokens.make_skill_card_style(Color(0.11, 0.14, 0.24, 0.96), bcol, 0.5))
				btn.add_theme_stylebox_override("hover", sb_focus)
				btn.add_theme_stylebox_override("focus", sb_focus)
				btn.add_theme_stylebox_override("pressed", DesignTokens.make_skill_card_style(Color(0.08, 0.12, 0.20, 1.0), bcol, 0.2))
				btn.add_theme_color_override("font_color", Color(1.0, 0.97, 0.88))
				btn.add_theme_color_override("font_hover_color", Color.WHITE)
				btn.add_theme_color_override("font_focus_color", Color.WHITE)
			else:
				btn.add_theme_stylebox_override("disabled", DesignTokens.make_skill_card_style(Color(0.09, 0.10, 0.16, 0.9), bcol.darkened(0.35), 0.3))
				btn.add_theme_color_override("font_disabled_color", Color(0.72, 0.74, 0.80))
		else:
			btn.text = "🔒  %s  [%d SP]\n%s" % [spec["name"], int(spec["cost"]), spec["desc"]]
			btn.disabled = true
			btn.mouse_default_cursor_shape = Control.CURSOR_ARROW
			btn.add_theme_stylebox_override("disabled", DesignTokens.make_skill_card_style(Color(0.06, 0.07, 0.11, 0.85), Color(0.26, 0.28, 0.36), 0.2))
			btn.add_theme_color_override("font_disabled_color", Color(0.44, 0.48, 0.56))

	queue_redraw()


func focus_first_available() -> bool:
	for nid in ["root", "atk_1", "def_1", "ki_1", "atk_2", "def_2", "ki_2", "atk_3", "def_3", "ki_3"]:
		if node_buttons.has(nid):
			var btn: Button = node_buttons[nid]
			if is_instance_valid(btn) and not btn.disabled and btn.is_visible_in_tree():
				btn.call_deferred("grab_focus")
				return true
	return false


func _draw() -> void:
	for nid in GameState.SKILL_TREE.keys():
		var spec: Dictionary = GameState.SKILL_TREE[nid]
		var parent_id: String = str(spec["parent"])
		if parent_id == "" or not NODE_POS.has(parent_id):
			continue
		var branch: String = str(spec["branch"])
		var bcol: Color = DesignTokens.BRANCH_COLORS.get(branch, Color.WHITE)
		var p_pos: Vector2 = NODE_POS[parent_id] + Vector2(NODE_SIZE.x * 0.5, NODE_SIZE.y)
		var c_pos: Vector2 = NODE_POS[nid] + Vector2(NODE_SIZE.x * 0.5, 0.0)
		var both_unlocked: bool = GameState.has_skill(parent_id) and GameState.has_skill(nid)
		var parent_unlocked: bool = GameState.has_skill(parent_id)

		var core_col: Color = bcol if both_unlocked else (bcol.darkened(0.25) if parent_unlocked else Color(0.26, 0.30, 0.40, 0.55))
		var glow_col := Color(bcol.r, bcol.g, bcol.b, 0.28 if both_unlocked else 0.10)
		var w_core: float = 3.5 if both_unlocked else 2.2

		if parent_id == "root":
			var mid_y: float = p_pos.y + 12.0
			if both_unlocked or parent_unlocked:
				draw_line(p_pos, Vector2(p_pos.x, mid_y), glow_col, 9.0, true)
				draw_line(Vector2(p_pos.x, mid_y), Vector2(c_pos.x, mid_y), glow_col, 9.0, true)
				draw_line(Vector2(c_pos.x, mid_y), c_pos, glow_col, 9.0, true)
			draw_line(p_pos, Vector2(p_pos.x, mid_y), core_col, w_core, true)
			draw_line(Vector2(p_pos.x, mid_y), Vector2(c_pos.x, mid_y), core_col, w_core, true)
			draw_line(Vector2(c_pos.x, mid_y), c_pos, core_col, w_core, true)
		else:
			if both_unlocked or parent_unlocked:
				draw_line(p_pos, c_pos, glow_col, 9.0, true)
			draw_line(p_pos, c_pos, core_col, w_core, true)
