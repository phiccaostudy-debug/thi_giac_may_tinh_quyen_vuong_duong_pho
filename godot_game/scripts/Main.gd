extends Node3D

## Street Fighter 1v1 Arcade Match & Camera Controller.
## Manages:
##   - Dynamic side-view 2.5D/3D fighting camera (auto-tracks & zooms between P1 and P2)
##   - Crisp Street Fighter Hit-Stop freeze frames & Camera Shake
##   - Best-of-3 Round Loop (ROUND 1 -> FIGHT! -> K.O.! / TIME OVER! / PERFECT!)
##   - 3 Play Modes: Arcade Story (5 Matches), Training Mode (CV Practice), Local PvP 1v1

const StoryDataScript = preload("res://scripts/StoryData.gd")
const DialoguePopupScript = preload("res://scripts/DialoguePopup.gd")

var arena_builder: ArenaBuilder
var hud: GameHUD
var dialogue_popup
var camera: Camera3D
var entities_root: Node3D
var _dialogue_frozen: bool = false
var _dialogue_callback: Callable = Callable()

var p1: PlayerController = null
var p2: Fighter = null

var current_match_data: Dictionary = {}
var p1_round_wins: int = 0
var p2_round_wins: int = 0
var current_round: int = 1
var round_timer: float = 99.0
var round_active: bool = false
var match_running: bool = false

var camera_trauma: float = 0.0
var _shake_time: float = 0.0
var _low_hp_bgm_triggered: bool = false
var fov_punch: float = 0.0
var target_fov: float = 44.0
var _boss_in_phase_2: bool = false


func _ready() -> void:
	entities_root = Node3D.new()
	entities_root.name = "Fighters"
	add_child(entities_root)

	arena_builder = ArenaBuilder.new()
	add_child(arena_builder)

	camera = Camera3D.new()
	camera.fov = 44.0
	camera.current = true
	camera.position = Vector3(0, 2.35, 7.6)
	add_child(camera)
	camera.look_at(Vector3(0, 1.35, 0))

	hud = GameHUD.new()
	add_child(hud)
	hud.start_mode_requested.connect(_on_start_mode)
	hud.story_continue_requested.connect(_on_story_continue)
	hud.next_match_requested.connect(_on_next_match)
	hud.retry_match_requested.connect(_on_retry_match)
	hud.return_to_menu_requested.connect(_on_return_menu)

	arena_builder.build_stage("harbor_night")
	SoundManager.play_bgm("menu")

	dialogue_popup = DialoguePopupScript.new()
	add_child(dialogue_popup)
	dialogue_popup.dialogue_finished.connect(_on_dialogue_finished)
	_play_dialogue(StoryDataScript.get_prologue(), true)


func _set_combat_frozen(frozen: bool) -> void:
	_dialogue_frozen = frozen
	if p1 != null and is_instance_valid(p1):
		p1.input_enabled = (not frozen) and round_active
		if frozen:
			p1.velocity.x = 0.0
	if p2 != null and is_instance_valid(p2):
		p2.input_enabled = (not frozen) and round_active
		p2.set_physics_process(not frozen)
		p2.set_process(not frozen)
		if frozen:
			p2.velocity.x = 0.0


func _play_dialogue(lines: Array[Dictionary], dim_bg: bool = true, on_done: Callable = Callable()) -> void:
	_dialogue_callback = on_done
	if lines.is_empty():
		if _dialogue_callback.is_valid():
			var cb := _dialogue_callback
			_dialogue_callback = Callable()
			cb.call()
		return
	_set_combat_frozen(true)
	dialogue_popup.start_dialogue(lines, dim_bg)


func _on_dialogue_finished() -> void:
	_set_combat_frozen(false)
	if _dialogue_callback.is_valid():
		var cb := _dialogue_callback
		_dialogue_callback = Callable()
		cb.call()


func _process(delta: float) -> void:
	# Round timer countdown (paused automatically while DialoguePopup is open)
	if round_active and not _dialogue_frozen and GameState.game_mode != "TRAINING":
		round_timer -= delta
		hud.update_timer(round_timer, false)
		if round_timer <= 0.0:
			round_timer = 0.0
			_finish_round_by_timeout()

	# Dynamic Street Fighter side-view 3D camera tuned for wider [-7.0, +7.0] arena!
	if p1 != null and is_instance_valid(p1) and p2 != null and is_instance_valid(p2):
		var mid_x := clampf(0.5 * (p1.global_position.x + p2.global_position.x), -3.2, 3.2)
		var sep := absf(p1.global_position.x - p2.global_position.x)
		var cam_z := clampf(sep * 0.68 + 4.5, 5.2, 9.6)
		var target_cam := Vector3(mid_x, 2.15 + sep * 0.05, cam_z)
		var shake_roll := 0.0
		if camera_trauma > 0.0:
			camera_trauma = maxf(0.0, camera_trauma - delta * 1.8)
			_shake_time += delta * 34.0
			var shake := camera_trauma * camera_trauma
			target_cam += Vector3(sin(_shake_time * 1.7) * 0.34 * shake, sin(_shake_time * 2.3) * 0.24 * shake, 0.0)
			shake_roll = 0.032 * shake * sin(_shake_time * 1.1)
		camera.global_position = camera.global_position.lerp(target_cam, clampf(delta * 8.0, 0.0, 1.0))
		camera.look_at(Vector3(mid_x, 1.32, 0.0), Vector3.UP)
		camera.rotation.z = shake_roll
		fov_punch = lerpf(fov_punch, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		camera.fov = lerpf(camera.fov, target_fov + fov_punch, clampf(delta * 8.0, 0.0, 1.0))
		arena_builder.set_crowd_focus_x(mid_x)
	else:
		# Slow scenic pan across the compact neon street behind Title Screen
		camera.fov = lerpf(camera.fov, 44.0, clampf(delta * 4.0, 0.0, 1.0))
		var t := Time.get_ticks_msec() / 1000.0
		camera.position = Vector3(sin(t * 0.28) * 2.6, 2.25, 6.2)
		camera.look_at(Vector3(0, 1.45, -1.0), Vector3.UP)


func _clear_fighters() -> void:
	Engine.time_scale = 1.0
	camera_trauma = 0.0
	for node in get_tree().get_nodes_in_group("hazards"):
		if is_instance_valid(node):
			node.queue_free()
	for node in get_tree().get_nodes_in_group("projectiles"):
		if is_instance_valid(node):
			node.queue_free()
	hud.update_ulti_banner(false, 0, 5, false)
	target_fov = 44.0
	arena_builder.set_drama_mood(1 if _boss_in_phase_2 else 0)
	for ch in entities_root.get_children():
		ch.queue_free()
	p1 = null
	p2 = null


func _on_start_mode(mode: String, match_idx: int, p1_model: String, p2_model: String, pvp_theme: String) -> void:
	GameState.reset_campaign(true) # Keep saved SP & Dojo upgrades!
	GameState.game_mode = mode
	GameState.hero_model = p1_model
	GameState.p2_model = p2_model
	GameState.current_match_idx = match_idx
	_setup_match(match_idx, pvp_theme)


func _setup_match(match_idx: int, override_theme: String = "") -> void:
	round_active = false
	match_running = false
	_low_hp_bgm_triggered = false
	_boss_in_phase_2 = false
	target_fov = 44.0
	fov_punch = 0.0
	p1_round_wins = 0
	p2_round_wins = 0
	current_round = 1
	_clear_fighters()

	var theme := override_theme
	var banner := ""
	if GameState.game_mode == "STORY":
		current_match_data = GameState.get_match_data(match_idx)
		theme = str(current_match_data["arena_theme"])
		banner = "TRẬN %d / %d" % [match_idx + 1, GameState.story_matches.size()]
	elif GameState.game_mode == "TRAINING":
		theme = "harbor_night" if theme == "" else theme
		banner = "TRAINING"
	else:
		theme = "harbor_night" if theme == "" else theme
		banner = "LOCAL PvP"

	var stage_seed := (match_idx + 1) * 1009 if GameState.game_mode == "STORY" else -1
	arena_builder.build_stage(theme, stage_seed)
	var bgm_key := "boss" if (GameState.game_mode == "STORY" and match_idx >= 3) else "combat"
	SoundManager.play_bgm(bgm_key)

	# Spawn Player 1 (Left side)
	p1 = PlayerController.new()
	entities_root.add_child(p1)
	p1.init_player(1, GameState.hero_model, "P1: QUYỀN VƯƠNG", GameState.HERO_OUTFIT)

	# Spawn Player 2 / AI Opponent / Training Dummy (Right side)
	if GameState.game_mode == "PVP":
		var p2_ctrl := PlayerController.new()
		entities_root.add_child(p2_ctrl)
		p2_ctrl.init_player(2, GameState.p2_model, "P2: THÁCH ĐẤU", GameState.P2_PVP_OUTFIT)
		p2_ctrl.combo_updated.connect(hud.update_combo)
		p2 = p2_ctrl
	elif GameState.game_mode == "TRAINING":
		var dummy := EnemyAI.new()
		entities_root.add_child(dummy)
		dummy.init_enemy({
			"name": "HÌNH NỘM TẬP LUYỆN",
			"title": "Hồi máu tự động — Test 12 đòn CV",
			"type": "dummy",
			"model": "Cyber_Mech_Enemy",
			"hp": 300.0,
			"atk": 10.0,
			"scale": 1.05,
			"outfit": {"primary": Color(0.25, 0.28, 0.34), "secondary": Color(0.14, 0.16, 0.20), "accent": Color(0.95, 0.72, 0.18)},
		}, p1)
		p2 = dummy
	else:
		var ai := EnemyAI.new()
		entities_root.add_child(ai)
		ai.init_enemy(current_match_data["opponent"], p1)
		ai.boss_phase_changed.connect(func(bname, _ph):
			_boss_in_phase_2 = true
			arena_builder.set_drama_mood(1)
			hud.show_callout("%s — CUỒNG NỘ (PHASE 2)!" % bname, Color(1.0, 0.22, 0.55))
			add_camera_trauma(0.78)
			fov_punch = -3.4
			SoundManager.play_bgm("boss")
			SoundManager.duck_music(0.9)
			SoundManager.play_guard_break()
			SoundManager.play_crowd_cheer(1.2)
			arena_builder.cheer_crowd(1.8, "CUỒNG NỘ!")
		)
		ai.ulti_ui_updated.connect(func(active: bool, beat_idx: int, total_beats: int, is_real_now: bool):
			hud.update_ulti_banner(active, beat_idx, total_beats, is_real_now)
			arena_builder.set_drama_mood(2 if active else (1 if _boss_in_phase_2 else 0))
		)
		p2 = ai

	# Cross-link opponents
	p1.opponent = p2
	p2.opponent = p1

	# Wire signals to HUD & Camera
	p1.hp_changed.connect(func(_c, _m): _sync_p1_hud())
	p1.energy_changed.connect(func(_c, _m): _sync_p1_hud())
	p1.stress_changed.connect(func(_c, _m, _b): _sync_p1_hud())
	p1.stamina_changed.connect(func(_c, _m): _sync_p1_hud())
	p1.combo_updated.connect(hud.update_combo)
	p1.callout_triggered.connect(hud.show_callout)
	p1.hitstop_requested.connect(_apply_hitstop)
	p1.hit_landed.connect(_on_hit_landed)
	p1.died.connect(_on_fighter_ko)

	p2.hp_changed.connect(func(_c, _m): _sync_p2_hud())
	p2.energy_changed.connect(func(_c, _m): _sync_p2_hud())
	p2.stress_changed.connect(func(_c, _m, _b): _sync_p2_hud())
	p2.callout_triggered.connect(hud.show_callout)
	p2.hitstop_requested.connect(_apply_hitstop)
	p2.hit_landed.connect(_on_hit_landed)
	p2.died.connect(_on_fighter_ko)

	p1.reset_for_round(-2.6, 1.0, false)
	p2.reset_for_round(2.6, -1.0, false)
	hud.set_fighter_headers(p1.fighter_name, p2.fighter_name, banner)
	hud.update_rounds(0, 0)
	_sync_p1_hud()
	_sync_p2_hud()

	if GameState.game_mode == "STORY":
		hud.show_story(current_match_data)
	else:
		hud.show_combat()
		TelemetryLogger.start_stage_session(GameState.current_match_idx + 1)
		_begin_round()


func _on_story_continue() -> void:
	hud.show_combat()
	TelemetryLogger.start_stage_session(GameState.current_match_idx + 1)
	var chapter_id := int(current_match_data.get("id", GameState.current_match_idx + 1))
	_play_dialogue(StoryDataScript.get_chapter_start(chapter_id), false, func():
		target_fov = 39.0
		_play_dialogue(StoryDataScript.get_boss_spawn(chapter_id), true, func():
			target_fov = 44.0
			_begin_round()
		)
	)


func _begin_round() -> void:
	match_running = true
	round_active = false
	round_timer = 99.0
	p1.input_enabled = false
	p2.input_enabled = false
	for node in get_tree().get_nodes_in_group("hazards"):
		if is_instance_valid(node):
			node.queue_free()
	for node in get_tree().get_nodes_in_group("projectiles"):
		if is_instance_valid(node):
			node.queue_free()
	hud.update_ulti_banner(false, 0, 5, false)
	target_fov = 44.0
	arena_builder.set_drama_mood(1 if _boss_in_phase_2 else 0)
	p1.reset_for_round(-2.6, 1.0, current_round > 1)
	p2.reset_for_round(2.6, -1.0, current_round > 1)
	hud.update_timer(round_timer, GameState.game_mode == "TRAINING")

	if GameState.game_mode == "TRAINING":
		hud.show_announcement("TRAINING MODE!", Color(0.3, 1.0, 0.72), 1.0)
		p1.input_enabled = true
		p2.input_enabled = true
		round_active = true
		return

	hud.show_announcement("ROUND %d" % current_round, Color(1.0, 0.88, 0.22), 1.0)
	SoundManager.play_round_bell()
	get_tree().create_timer(1.05).timeout.connect(func():
		if not match_running:
			return
		hud.show_announcement("FIGHT!", Color(1.0, 0.32, 0.20), 0.75)
		SoundManager.play_fight_horn()
		arena_builder.cheer_crowd(0.9, "CHIẾN!")
		p1.input_enabled = true
		p2.input_enabled = true
		round_active = true
	)


func add_camera_trauma(amount: float) -> void:
	camera_trauma = clampf(camera_trauma + maxf(0.0, amount), 0.0, 1.0)


func _on_hit_landed(attacker: Fighter, _target: Fighter, damage: float, attack_code: String, is_crit: bool, _gb: bool) -> void:
	if attacker == p1:
		GameState.total_score += int(damage * (15 if is_crit else 10))
	if attack_code == "SPECIAL_BEAM":
		SoundManager.play_beam()
	elif is_crit or attack_code in ["UPPERCUT_RIGHT", "ROUNDHOUSE_KICK", "BOSS_ULTIMATE"]:
		SoundManager.play_hit_heavy()
	else:
		SoundManager.play_hit_light()
	if is_crit or attack_code == "SPECIAL_BEAM" or _gb:
		SoundManager.play_crowd_cheer(0.95)
		arena_builder.cheer_crowd(1.25)
	var trauma_amt := 0.68 if attack_code == "SPECIAL_BEAM" else (0.48 if (is_crit or _gb) else 0.26)
	add_camera_trauma(trauma_amt)
	if attack_code == "SPECIAL_BEAM" or is_crit or _gb or attack_code in ["UPPERCUT_RIGHT", "ROUNDHOUSE_KICK", "BOSS_ULTIMATE"]:
		fov_punch = -3.2 if attack_code == "SPECIAL_BEAM" else -2.0


func _apply_hitstop(_duration: float) -> void:
	pass


func _on_fighter_ko(loser: Fighter) -> void:
	if not round_active:
		return
	round_active = false
	p1.input_enabled = false
	p2.input_enabled = false

	var winner: Fighter = p2 if loser == p1 else p1
	winner.animator.play("VICTORY", 1.5)
	var is_perfect := (winner.hp >= winner.max_hp * 0.99)
	hud.show_announcement("PERFECT K.O.!" if is_perfect else "K.O.!", Color(1.0, 0.25, 0.22), 1.7)
	SoundManager.play_ko()
	SoundManager.duck_music(1.2)
	SoundManager.play_crowd_cheer(1.3)
	arena_builder.cheer_crowd(2.4, "K.O.!")
	add_camera_trauma(0.95)
	target_fov = 38.0
	fov_punch = -2.5
	_award_round_win(winner)


func _finish_round_by_timeout() -> void:
	if not round_active:
		return
	round_active = false
	p1.input_enabled = false
	p2.input_enabled = false
	var winner: Fighter = p1 if (p1.hp / p1.max_hp) >= (p2.hp / p2.max_hp) else p2
	winner.animator.play("VICTORY", 1.5)
	hud.show_announcement("TIME OVER!", Color(1.0, 0.75, 0.2), 1.6)
	_award_round_win(winner)


func _award_round_win(winner: Fighter) -> void:
	if winner == p1:
		p1_round_wins += 1
	else:
		p2_round_wins += 1
	hud.update_rounds(p1_round_wins, p2_round_wins)

	get_tree().create_timer(2.0).timeout.connect(func():
		if not match_running:
			return
		if p1_round_wins >= 2 or p2_round_wins >= 2:
			_finish_match(p1_round_wins >= 2)
		else:
			current_round += 1
			_begin_round()
	)


func _finish_match(p1_won: bool) -> void:
	match_running = false
	target_fov = 44.0
	arena_builder.set_drama_mood(0)
	if p1_won:
		SoundManager.play_victory_fanfare()
	else:
		SoundManager.play_defeat_stinger()
	var summary := TelemetryLogger.finish_stage_session(p1_won)

	if GameState.game_mode == "PVP":
		var title := "NGƯỜI CHƠI 1 CHIẾN THẮNG!" if p1_won else "NGƯỜI CHƠI 2 CHIẾN THẮNG!"
		var col := Color(0.3, 0.95, 1.0) if p1_won else Color(1.0, 0.42, 0.45)
		hud.show_end(title, col, summary)
		return

	if p1_won:
		GameState.add_sp(int(current_match_data.get("reward_sp", 140)))
		GameState.total_score += 500
		var chapter_id := int(current_match_data.get("id", GameState.current_match_idx + 1))
		_play_dialogue(StoryDataScript.get_boss_defeated(chapter_id), true, func():
			if GameState.current_match_idx < GameState.story_matches.size() - 1:
				hud.show_upgrade(summary)
			else:
				hud.show_end("VÔ ĐỊCH QUYỀN VƯƠNG! THÀNH PHỐ ĐƯỢC GIẢI CỨU!", Color(1.0, 0.86, 0.22), summary)
		)
	else:
		# Consolation SP reward so you can upgrade at the Dojo and come back stronger!
		GameState.add_sp(40)
		hud.show_end("THẤT BẠI! (+40 SP — HÃY NÂNG CẤP & THỬ LẠI!)", Color(1.0, 0.3, 0.32), summary)


func _on_next_match() -> void:
	GameState.current_match_idx += 1
	_setup_match(GameState.current_match_idx)


func _on_retry_match() -> void:
	_setup_match(GameState.current_match_idx)


func _on_return_menu() -> void:
	match_running = false
	round_active = false
	_clear_fighters()
	arena_builder.build_stage("harbor_night")
	SoundManager.play_bgm("menu")
	hud.show_menu()


func _sync_p1_hud() -> void:
	if p1 != null and is_instance_valid(p1):
		hud.update_p1_bars(
			p1.hp, p1.max_hp, p1.energy, p1.max_energy,
			p1.stress_hp, p1.max_stress, p1.stress_broken,
			p1.stamina, p1.max_stamina, p1.move_stamina_debuff_timer > 0.0
		)
		_check_low_hp_bgm()


func _sync_p2_hud() -> void:
	if p2 != null and is_instance_valid(p2):
		hud.update_p2_bars(p2.hp, p2.max_hp, p2.energy, p2.max_energy, p2.stress_hp, p2.max_stress, p2.stress_broken)
		_check_low_hp_bgm()


func _check_low_hp_bgm() -> void:
	if _low_hp_bgm_triggered or not round_active or GameState.game_mode != "STORY" or GameState.current_match_idx >= 3:
		return
	var p1_low := p1 != null and is_instance_valid(p1) and p1.max_hp > 0.0 and (p1.hp / p1.max_hp) < 0.30
	var p2_low := p2 != null and is_instance_valid(p2) and p2.max_hp > 0.0 and (p2.hp / p2.max_hp) < 0.30
	if p1_low or p2_low:
		_low_hp_bgm_triggered = true
		SoundManager.play_bgm("boss")
