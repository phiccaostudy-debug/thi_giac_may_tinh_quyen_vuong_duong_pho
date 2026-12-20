extends Node

## Campaign & Street Fighter 1v1 Ladder State (5-Match Story Ladder across 4 3D Arenas)
## Supports 3 Play Modes:
##   - "STORY"    : 5-match Arcade Story Ladder (BO3 Rounds + Upgrade Dojo between fights)
##   - "TRAINING" : Free Practice vs Training Dummy (infinite HP/Energy, test all 12 CV moves)
##   - "PVP"      : Local 1v1 PvP (P1: Webcam CV / WASD+JKL vs P2: Arrow Keys + Numpad)

signal stats_changed

var hero_model: String = "Hero_Punk_Male"
var p2_model: String = "Boss_Suit_Male"
var game_mode: String = "STORY" # "STORY", "TRAINING", "PVP"
var current_match_idx: int = 0  # 0..4
var street_points: int = 0
var total_score: int = 0

# 10-Node Branching Martial-Arts Skill Tree (Root -> 3 Branches x 3 Tiers), persisted to JSON!
var unlocked_nodes: Dictionary = {} # node_id -> true

const SAVE_PATH := "user://quyen_vuong_save.json"

const SKILL_TREE: Dictionary = {
	"root": {
		"name": "Nền Tảng Võ Đạo",
		"desc": "+25 Máu & +15 Thể Lực",
		"cost": 40, "parent": "", "branch": "root", "tier": 0,
	},
	# --- Branch 1: CÔNG (Offense) ---
	"atk_1": {
		"name": "Thiết Quyền",
		"desc": "+18% Sát thương đòn đánh",
		"cost": 65, "parent": "root", "branch": "atk", "tier": 1,
	},
	"atk_2": {
		"name": "Phá Tâm Kích",
		"desc": "+30% Phá Stress & +12% Chí mạng",
		"cost": 105, "parent": "atk_1", "branch": "atk", "tier": 2,
	},
	"atk_3": {
		"name": "★ Long Quyền Đỉnh",
		"desc": "+25% Sát thương & Chí mạng hồi 8 HP",
		"cost": 165, "parent": "atk_2", "branch": "atk", "tier": 3,
	},
	# --- Branch 2: THỦ (Defense / Stamina) ---
	"def_1": {
		"name": "Thể Lực Bền Bỉ",
		"desc": "+35 Thể Lực & +25% Hồi Thể Lực",
		"cost": 65, "parent": "root", "branch": "def", "tier": 1,
	},
	"def_2": {
		"name": "Tinh Thần Thép",
		"desc": "+45 Thanh Thủ & -0.8s Choáng",
		"cost": 105, "parent": "def_1", "branch": "def", "tier": 2,
	},
	"def_3": {
		"name": "★ Phản Chấn Tối Thượng",
		"desc": "+0.16s Khung Phản Chấn & Phá Ulti +50% sát thương",
		"cost": 165, "parent": "def_2", "branch": "def", "tier": 3,
	},
	# --- Branch 3: KHÍ (Energy / Anti-Debuff / Beam) ---
	"ki_1": {
		"name": "Tụ Khí Nhanh",
		"desc": "+35% Tốc độ tích EX Điện Quang",
		"cost": 65, "parent": "root", "branch": "ki", "tier": 1,
	},
	"ki_2": {
		"name": "Kháng Độc Lực",
		"desc": "-45% Thời gian Debuff & +40 Máu",
		"cost": 105, "parent": "ki_1", "branch": "ki", "tier": 2,
	},
	"ki_3": {
		"name": "★ Siêu Điện Quang Xuyên Thủ",
		"desc": "100% EX Siêu Tia XUYÊN THỦ cả khi Boss còn Tỉnh!",
		"cost": 165, "parent": "ki_2", "branch": "ki", "tier": 3,
	},
}


func _ready() -> void:
	load_profile()

const HERO_OUTFIT := {
	"primary": Color(0.93, 0.95, 0.98),
	"secondary": Color(0.14, 0.18, 0.30),
	"accent": Color(0.92, 0.16, 0.18),
	"metallic": false,
	"pauldrons": false,
}

const P2_PVP_OUTFIT := {
	"primary": Color(0.14, 0.16, 0.22),
	"secondary": Color(0.10, 0.12, 0.16),
	"accent": Color(0.18, 0.78, 1.0),
	"metallic": false,
	"pauldrons": true,
}

# 4-Chapter / 4-Unique-Boss Street Fighter Arcade Campaign (Each Boss has distinct Stress & Signature Skill!)
var story_matches: Array[Dictionary] = [
	{
		"id": 1,
		"chapter": "Chương 1: Phố Đêm Bến Cảng",
		"arena_theme": "harbor_night",
		"story": "BOSS 1: ÁM ẢNH ĐỎ — Nữ Sát Thủ Dùng Roi Điện tầm siêu dài (4.4m)! Quan sát thế chuẩn bị: Roi thấp dưới đất (Cam) -> NHẢY; Roi vung trên cao (Xanh) -> DUỖI THẲNG 2 TAY né!",
		"reward_sp": 140,
		"opponent": {
			"name": "ÁM ẢNH ĐỎ",
			"title": "BOSS 1 — Sát Thủ Roi Điện (Stress: 105)",
			"type": "whip",
			"model": "Boss_Punk_Female",
			"hp": 360.0,
			"atk": 16.0,
			"stress": 105.0,
			"scale": 1.02,
			"outfit": {"primary": Color(0.68, 0.10, 0.18), "secondary": Color(0.12, 0.08, 0.12), "accent": Color(1.0, 0.80, 0.18), "metallic": false, "pauldrons": false},
		},
	},
	{
		"id": 2,
		"chapter": "Chương 2: Ngã Tư Thép Đỏ",
		"arena_theme": "industrial_crossroads",
		"story": "BOSS 2: BÁC SĨ CUỒNG NỘ — Chuyên gia Ném Bom luôn lùi giữ khoảng cách! Hắn luân phiên ném 3 quả bom ngay chỗ bạn đứng và 3 quả chặn trước mặt bạn, kèm Ulti Toàn Map 5 nhịp!",
		"reward_sp": 180,
		"opponent": {
			"name": "BÁC SĨ CUỒNG NỘ",
			"title": "BOSS 2 — Quái Kiệt 3 Quả Bom (Stress: 120)",
			"type": "bomber",
			"model": "Boss_Swat_Male",
			"hp": 420.0,
			"atk": 18.0,
			"stress": 120.0,
			"scale": 1.08,
			"outfit": {"primary": Color(0.88, 0.96, 0.94), "secondary": Color(0.14, 0.26, 0.28), "accent": Color(0.18, 0.96, 0.65), "metallic": false, "pauldrons": true},
		},
	},
	{
		"id": 3,
		"chapter": "Chương 3: Trạm Y Tế Ngầm",
		"arena_theme": "underground_clinic",
		"story": "BOSS 3: HUYẾT ĐỘC SƯ — Bậc thầy Debuff Trọng Lực & Độc Dược! Khi dính lời nguyền tím của hắn, ngay cả DI CHUYỂN cũng sẽ tiêu hao Thể Lực! Nhảy né sóng độc hoặc quản lý nhịp bước thật chuẩn!",
		"reward_sp": 230,
		"opponent": {
			"name": "HUYẾT ĐỘC SƯ",
			"title": "BOSS 3 — Debuff Hút Thể Lực (Stress: 155)",
			"type": "debuff",
			"model": "Boss_SciFi_Female",
			"hp": 480.0,
			"atk": 19.0,
			"stress": 155.0,
			"scale": 1.14,
			"outfit": {"primary": Color(0.24, 0.10, 0.34), "secondary": Color(0.10, 0.08, 0.16), "accent": Color(0.72, 0.25, 1.0), "metallic": true, "pauldrons": true},
		},
	},
	{
		"id": 4,
		"chapter": "Chương 4: Đại Lộ Hoàng Hôn — TRÙM CUỐI",
		"arena_theme": "grand_boulevard",
		"story": "BOSS 4 (TRÙM CUỐI): ĐẠI CA BÓNG TỐI (Stress: 195)! Quy tụ Roi Hắc Ám thấp/cao, Mưa 3 quả bom, Trọng Quyền, Phase 2 Cuồng Nộ và Ulti Toàn Map 5 nhịp!",
		"reward_sp": 400,
		"opponent": {
			"name": "ĐẠI CA BÓNG TỐI",
			"title": "BOSS 4 — Quyền Vương Hắc Ám (Stress: 195)",
			"type": "boss",
			"model": "Boss_Suit_Male",
			"hp": 600.0,
			"atk": 22.0,
			"stress": 195.0,
			"scale": 1.16,
			"outfit": {"primary": Color(0.14, 0.08, 0.22), "secondary": Color(0.08, 0.06, 0.12), "accent": Color(0.95, 0.22, 0.82), "metallic": true, "pauldrons": true},
		},
	},
]


func reset_campaign(keep_upgrades: bool = true) -> void:
	current_match_idx = 0
	total_score = 0
	if not keep_upgrades:
		street_points = 0
		unlocked_nodes.clear()
		save_profile()
	stats_changed.emit()


func refund_skill_tree() -> void:
	var refund := 0
	for nid in unlocked_nodes.keys():
		if SKILL_TREE.has(nid):
			refund += int(SKILL_TREE[nid]["cost"])
	unlocked_nodes.clear()
	street_points += refund
	save_profile()
	stats_changed.emit()


func add_sp(amount: int) -> void:
	street_points += amount
	save_profile()
	stats_changed.emit()


func save_profile() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	var data := {
		"street_points": street_points,
		"unlocked_nodes": unlocked_nodes.keys(),
	}
	f.store_string(JSON.stringify(data))
	f.close()


func load_profile() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	street_points = int(parsed.get("street_points", 0))
	unlocked_nodes.clear()
	var arr = parsed.get("unlocked_nodes", [])
	if typeof(arr) == TYPE_ARRAY:
		for nid in arr:
			if SKILL_TREE.has(str(nid)):
				unlocked_nodes[str(nid)] = true


func has_skill(node_id: String) -> bool:
	return unlocked_nodes.has(node_id)


func can_unlock_node(node_id: String) -> bool:
	if not SKILL_TREE.has(node_id) or has_skill(node_id):
		return false
	var spec: Dictionary = SKILL_TREE[node_id]
	var parent_id: String = str(spec["parent"])
	if parent_id != "" and not has_skill(parent_id):
		return false
	return street_points >= int(spec["cost"])


func is_parent_met(node_id: String) -> bool:
	if not SKILL_TREE.has(node_id):
		return false
	var parent_id: String = str(SKILL_TREE[node_id]["parent"])
	return parent_id == "" or has_skill(parent_id)


func try_unlock_node(node_id: String) -> bool:
	if not can_unlock_node(node_id):
		return false
	street_points -= int(SKILL_TREE[node_id]["cost"])
	unlocked_nodes[node_id] = true
	save_profile()
	stats_changed.emit()
	return true


func get_match_data(idx: int = -1) -> Dictionary:
	var i := current_match_idx if idx < 0 else idx
	i = clampi(i, 0, story_matches.size() - 1)
	return story_matches[i]


func get_max_hp() -> float:
	if game_mode == "PVP":
		return 200.0
	if game_mode == "TRAINING":
		return 999.0
	var bonus := (25.0 if has_skill("root") else 0.0) + (40.0 if has_skill("ki_2") else 0.0)
	return 175.0 + bonus


func get_max_stamina() -> float:
	if game_mode == "PVP":
		return 100.0
	var bonus := (15.0 if has_skill("root") else 0.0) + (35.0 if has_skill("def_1") else 0.0)
	return 100.0 + bonus


func get_stamina_regen_mult() -> float:
	if game_mode == "PVP":
		return 1.0
	return 1.25 if has_skill("def_1") else 1.0


func get_max_stress() -> float:
	if game_mode == "PVP":
		return 100.0
	return 145.0 if has_skill("def_2") else 100.0


func get_stun_duration() -> float:
	if game_mode == "PVP":
		return 2.2
	return 1.4 if has_skill("def_2") else 2.2


func get_atk_multiplier() -> float:
	if game_mode == "PVP":
		return 1.0
	var mult := 1.0
	if has_skill("atk_1"): mult += 0.18
	if has_skill("atk_3"): mult += 0.25
	return mult


func get_stress_dmg_multiplier() -> float:
	if game_mode == "PVP":
		return 1.0
	return 1.30 if has_skill("atk_2") else 1.0


func get_parry_window() -> float:
	return 0.44 if (game_mode != "PVP" and has_skill("def_3")) else 0.28


func get_ulti_counter_mult() -> float:
	return 1.50 if (game_mode != "PVP" and has_skill("def_3")) else 1.0


func get_crit_chance() -> float:
	return 0.22 if (game_mode != "PVP" and has_skill("atk_2")) else 0.10


func get_crit_lifesteal() -> float:
	return 8.0 if (game_mode != "PVP" and has_skill("atk_3")) else 0.0


func get_energy_multiplier() -> float:
	if game_mode == "PVP":
		return 1.0
	return 1.35 if has_skill("ki_1") else 1.0


func get_debuff_resist_mult() -> float:
	return 0.55 if (game_mode != "PVP" and has_skill("ki_2")) else 1.0


func has_armor_pierce_super_beam() -> bool:
	return game_mode != "PVP" and has_skill("ki_3")
