extends Fighter
class_name EnemyAI

## Rhythmic, High-Difficulty, Distinct-Boss Street Fighter AI!
##
## Each Boss has unique Stress capacity & signature tactics (NO noisy screen text spam —
## read clear 3D windup body poses, height telegraphs, and rhythmic pauses!):
##   1. boxer    (Hổ Đen, Stress 80)        : Fast close boxer + Feints + jump hops (never crosses over!)
##   2. whip     (Ám Ảnh Đỏ, Stress 110)    : WHIP BOSS — Long 4.4m LOW ground whip (JUMP!) & HIGH whip lash (DUCK / 2 straight arms!)
##   3. enforcer (Thiết Quyền, Stress 165)  : Iron Fortress — High Stress guard + long slams + 5-Beat Full-Map Ulti!
##   4. bomber   (Bác Sĩ Cuồng Nộ, Stress 105): BOMBER BOSS — Retreats to hold range, alternates 3 Bombs ON player & 3 Bombs IN FRONT of player!
##   5. boss     (Đại Ca Bóng Tối, Stress 195): FINAL BOSS — High/Low Whip + 3-Bomb Volleys + Dark Beam + Phase 2 + 5-Beat Full-Map Ulti!

signal boss_phase_changed(boss_name: String, phase: int)
signal ulti_ui_updated(active: bool, beat_idx: int, total_beats: int, is_real_now: bool)

enum AIState { FOOTSIES, APPROACH, RETREAT, BLOCKING, WINDUP, FEINT_PAUSE, RECOVER, ULTI_CHARGE, ULTI_BEAT }

var archetype: String = "boxer"
var ai_state: AIState = AIState.FOOTSIES
var state_timer: float = 0.40
var is_boss: bool = false
var has_boss_ulti: bool = false
var has_whip: bool = false
var has_bombs: bool = false
var has_debuff: bool = false
var boss_phase: int = 1
var is_training_dummy: bool = false
var debuff_cooldown: float = 5.0
var approach_stall_timer: float = 0.0
var last_approach_dist: float = 99.0
var player_block_hold: float = 0.0
var player_air_pressure: float = 0.0

# Slower, deliberate rhythmic windup beats (0.52s per beat; 1..4 beats scaled by reach!)
const WINDUP_BEAT_SEC := 0.52
const ULTI_BEAT_SEC := 1.05 # 1 full second per Boss Ulti beat (5 deliberate seconds!)
var windup_total_beats: int = 1
var windup_current_beat: int = 1
var windup_beat_timer: float = 0.0
var pending_intent_tag: String = "CẬN CHIẾN"
var pending_intent_color: Color = Color(1.0, 0.42, 0.16)

var pending_attack_code: String = "JAB_LEFT"
var pending_windup_anim: String = "WINDUP"
var pending_is_high: bool = false
var pending_is_low_ground: bool = false # Hits grounded only -> JUMP dodges cleanly!
var pending_breaks_guard: bool = false
var pending_range: float = 2.2
var pending_dmg: float = 15.0
var pending_stress_dmg: float = 24.0
var pending_is_feint: bool = false
var pending_is_bomb: bool = false
var pending_is_beam: bool = false
var pending_is_debuff: bool = false
var preferred_range: float = 2.2

# Bomber alternating pattern: false = 3 bombs ON player, true = 3 bombs IN FRONT of player!
var bomb_front_wall_next: bool = false

# 5-Beat Random-Real-Hit Full-Map Ultimate state
var ulti_cooldown: float = 8.5
var ulti_total_beats: int = 5
var ulti_current_beat: int = 0
var ulti_real_beat: int = 2
var ulti_beat_resolved: bool = false
var ulti_real_blocked_by_player: bool = false


func init_enemy(cfg: Dictionary, p_opponent: Fighter) -> void:
	opponent = p_opponent
	archetype = str(cfg.get("type", "boxer"))
	is_boss = (archetype == "boss")
	is_training_dummy = (archetype == "dummy")
	# STRICTLY 1 SIGNATURE ULTIMATE PER BOSS:
	#   - Boss 1 (whip)   : 5-Beat Full-Map Ulti
	#   - Boss 2 (bomber) : 5-Beat Full-Map Ulti (3-Bomb volleys are regular zoning attacks)
	#   - Boss 3 (debuff) : Toxic Debuff Wave Ulti ONLY (no 5-Beat Ulti!)
	#   - Boss 4 (boss)   : 5-Beat Full-Map Ulti ONLY (no extra Debuff Wave or Dark Beam!)
	has_whip = archetype in ["whip", "boss"]
	has_bombs = archetype in ["bomber", "boss"]
	has_debuff = (archetype == "debuff")
	has_boss_ulti = archetype in ["whip", "bomber", "boss"]

	var model_name: String = str(cfg.get("model", "Orc_Male"))
	var ename: String = str(cfg.get("name", "Đối Thủ"))
	var etitle: String = str(cfg.get("title", "Võ Sĩ Đường Phố"))
	var e_hp := float(cfg.get("hp", 200.0))
	var e_atk := float(cfg.get("atk", 16.0))
	var e_stress := float(cfg.get("stress", 100.0))
	var e_scale := float(cfg.get("scale", 1.0))
	var outfit: Dictionary = cfg.get("outfit", {})

	match archetype:
		"boxer":
			move_speed = 5.6
			preferred_range = 1.95
		"whip":
			move_speed = 5.8
			preferred_range = 3.85 # Long whip range!
		"enforcer":
			move_speed = 4.9
			preferred_range = 2.80
		"debuff":
			move_speed = 5.4
			preferred_range = 2.85
		"bomber":
			move_speed = 5.3
			preferred_range = 5.40 # Holds long bombing range!
		"boss":
			move_speed = 5.8
			preferred_range = 3.55
		"dummy":
			move_speed = 3.4
			preferred_range = 2.2

	setup_fighter(ename, etitle, "p2", model_name, e_hp, e_atk, e_scale, outfit, e_stress)
	state_timer = 0.45
	ulti_cooldown = 7.0 if is_boss else 9.0


func reset_for_round(spawn_x: float, p_facing: float, keep_energy: bool = true) -> void:
	super.reset_for_round(spawn_x, p_facing, keep_energy)
	boss_phase = 1
	ai_state = AIState.FOOTSIES
	state_timer = 0.45
	bomb_front_wall_next = false
	player_block_hold = 0.0
	player_air_pressure = 0.0
	ulti_cooldown = 7.0 if is_boss else 9.0
	ulti_ui_updated.emit(false, 0, ulti_total_beats, false)


func _physics_process(delta: float) -> void:
	if is_training_dummy and is_alive:
		if hp < max_hp and action_lock_timer <= 0.0 and stun_timer <= 0.0:
			hp = minf(max_hp, hp + 85.0 * delta)
			hp_changed.emit(hp, max_hp)
		if input_enabled and opponent != null and is_instance_valid(opponent):
			var d := absf(opponent.global_position.x - global_position.x)
			if d > 2.4:
				velocity.x = lerpf(velocity.x, facing_dir * 3.0, delta * 8.0)
				animator.play("WALK")
			else:
				velocity.x = lerpf(velocity.x, 0.0, delta * 10.0)
				if action_lock_timer <= 0.0 and stun_timer <= 0.0:
					animator.play("IDLE")
		super._physics_process(delta)
		return

	if not input_enabled or not is_alive or opponent == null or not is_instance_valid(opponent) or not opponent.is_alive:
		velocity.x = lerpf(velocity.x, 0.0, delta * 9.0)
		hide_telegraphs()
		ulti_ui_updated.emit(false, 0, ulti_total_beats, false)
		super._physics_process(delta)
		return

	if ulti_cooldown > 0.0:
		ulti_cooldown -= delta
	if debuff_cooldown > 0.0:
		debuff_cooldown -= delta

	# Boss Phase 2 Enraged at <= 55% HP (harder & faster!)
	if is_boss and boss_phase == 1 and hp <= max_hp * 0.55:
		boss_phase = 2
		move_speed *= 1.15
		base_atk *= 1.18
		add_energy(55.0)
		ulti_cooldown = minf(ulti_cooldown, 2.0)
		spawn_ring_vfx(Color(1.0, 0.15, 0.45), 2.0)
		boss_phase_changed.emit(fighter_name, 2)

	if stun_timer > 0.0 or (action_lock_timer > 0.0 and ai_state != AIState.ULTI_BEAT):
		velocity.x = lerpf(velocity.x, 0.0, delta * 10.0)
		hide_telegraphs()
		super._physics_process(delta)
		return

	var dist_x := absf(opponent.global_position.x - global_position.x)
	if opponent.is_blocking and dist_x < 4.0:
		player_block_hold += delta
	else:
		player_block_hold = maxf(0.0, player_block_hold - delta * 1.5)
	if not opponent.is_on_floor() and dist_x < 4.2:
		player_air_pressure += delta
	else:
		player_air_pressure = 0.0

	state_timer -= delta

	match ai_state:
		AIState.FOOTSIES:
			is_blocking = false
			hide_telegraphs()
			if _try_react_to_projectile():
				super._physics_process(delta)
				return
			if dist_x > preferred_range + 0.45:
				_enter_state(AIState.APPROACH, 2.2, dist_x)
			else:
				var desired_dir := 0.0
				if dist_x > preferred_range - 0.15:
					desired_dir = facing_dir # step closer into attack range
				elif (archetype == "bomber" and dist_x < preferred_range - 1.1) or dist_x < 1.35:
					desired_dir = -facing_dir # only Bomber kites or backs off when nose-to-nose

				if absf(desired_dir) > 0.01 and is_on_floor():
					velocity.x = lerpf(velocity.x, desired_dir * move_speed, delta * 12.0)
					animator.play("WALK")
				else:
					velocity.x = lerpf(velocity.x, 0.0, delta * 14.0)
					animator.play("IDLE" if is_on_floor() else "JUMP")

				if state_timer <= 0.0:
					_pick_next_intent(dist_x)

		AIState.APPROACH:
			is_blocking = false
			hide_telegraphs()
			if _try_react_to_projectile():
				super._physics_process(delta)
				return
			velocity.x = lerpf(velocity.x, facing_dir * move_speed * 1.18, delta * 15.0)
			animator.play("WALK")
			var target_dist := preferred_range if archetype == "bomber" else (preferred_range - 0.30)
			approach_stall_timer += delta
			if dist_x < last_approach_dist - 0.35:
				last_approach_dist = dist_x
				approach_stall_timer = 0.0
			if dist_x <= target_dist:
				_begin_windup(dist_x)
			elif state_timer <= 0.0 or approach_stall_timer >= 1.2:
				_pick_next_intent(dist_x)

		AIState.RETREAT:
			is_blocking = false
			hide_telegraphs()
			# Bomber actively retreats & hops back to hold range (can jump without ever crossing over P1!)
			velocity.x = lerpf(velocity.x, -facing_dir * move_speed * 1.08, delta * 16.0)
			animator.play("WALK" if is_on_floor() else "JUMP")
			if state_timer <= 0.0 or global_position.x >= STAGE_MAX_X - 0.4:
				_enter_state(AIState.FOOTSIES, 0.25)

		AIState.BLOCKING:
			if not can_block():
				is_blocking = false
				if dist_x <= preferred_range - 0.15:
					_begin_windup(dist_x)
				else:
					_enter_state(AIState.APPROACH, 2.0, dist_x)
			else:
				is_blocking = true
				hide_telegraphs()
				velocity.x = lerpf(velocity.x, 0.0, delta * 14.0)
				animator.play("BLOCK")
				if state_timer <= 0.0:
					is_blocking = false
					if dist_x <= preferred_range - 0.15:
						_begin_windup(dist_x)
					else:
						_enter_state(AIState.APPROACH, 2.0, dist_x)

		AIState.WINDUP:
			# Rhythmic beat-by-beat windup: Skill Name + 1..4 beat pips + subtle translucent range indicator
			is_blocking = false
			velocity.x = lerpf(velocity.x, 0.0, delta * 14.0)
			var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.025) * 0.14
			telegraph_ring.scale = Vector3.ONE * pulse
			if not pending_is_bomb and not pending_is_beam and not pending_is_debuff:
				var h_y := 1.48 if pending_is_high else 0.06
				show_range_preview(pending_range, pending_intent_color, h_y)
			elif pending_is_debuff:
				show_full_map_preview(Color(0.76, 0.28, 1.0), 0.20)

			windup_beat_timer -= delta
			if windup_beat_timer <= 0.0:
				if windup_current_beat < windup_total_beats:
					windup_current_beat += 1
					windup_beat_timer = WINDUP_BEAT_SEC * (0.90 if boss_phase == 2 else 1.0)
					spawn_ring_vfx(pending_intent_color, 0.85 + 0.10 * windup_current_beat)
					show_intent_placeholder(pending_intent_tag, windup_current_beat, windup_total_beats, pending_intent_color)
					SoundManager.play_windup_charge(windup_current_beat, windup_total_beats)
				else:
					hide_telegraphs()
					if pending_is_feint:
						spawn_ring_vfx(Color(0.85, 0.32, 1.0), 1.05)
						animator.play("IDLE")
						ai_state = AIState.FEINT_PAUSE
						state_timer = 0.34
					else:
						_execute_attack(dist_x)

		AIState.FEINT_PAUSE:
			velocity.x = lerpf(velocity.x, 0.0, delta * 14.0)
			if state_timer <= 0.0:
				if dist_x <= preferred_range and randf() < 0.82:
					_begin_windup(dist_x, false, true)
				elif dist_x > preferred_range:
					ai_state = AIState.APPROACH
					state_timer = 2.0
				else:
					ai_state = AIState.FOOTSIES
					state_timer = 0.22

		AIState.ULTI_CHARGE:
			is_blocking = false
			velocity.x = lerpf(velocity.x, 0.0, delta * 14.0)
			set_telegraph_color(Color(1.0, 0.20, 0.35), true)
			show_full_map_preview(Color(1.0, 0.16, 0.30), 0.18)
			show_intent_placeholder("ULTI TOÀN MAP", 1, 1, Color(1.0, 0.25, 0.38))
			if state_timer <= 0.0:
				ulti_current_beat = 0
				_advance_ulti_beat()

		AIState.ULTI_BEAT:
			# 1-SECOND-PER-BEAT DELIBERATE BOSS ULTIMATE — ALWAYS SPANS FULL MAP [-7.3, +7.3]!
			is_blocking = false
			velocity.x = lerpf(velocity.x, 0.0, delta * 14.0)
			var is_real := (ulti_current_beat == ulti_real_beat)
			var in_reveal_window := (state_timer <= 0.45)

			if in_reveal_window:
				if is_real:
					set_telegraph_color(Color(1.0, 0.08, 0.08), true)
					show_full_map_preview(Color(1.0, 0.08, 0.10), 0.30)
					if animator.state != "UPPERCUT_RIGHT":
						animator.play("UPPERCUT_RIGHT", 0.45)
						spawn_ring_vfx(Color(1.0, 0.08, 0.08), 1.85)
				else:
					set_telegraph_color(Color(0.85, 0.62, 0.20), true)
					show_full_map_preview(Color(0.95, 0.65, 0.18), 0.16)
			else:
				set_telegraph_color(Color(0.65, 0.22, 0.35), true)
				show_full_map_preview(Color(0.85, 0.18, 0.30), 0.15)

			var now_sec := Time.get_ticks_msec() / 1000.0
			var pressed_active_block := (now_sec - opponent.block_start_sec) <= 0.38 and opponent.can_block()

			if not ulti_beat_resolved:
				if is_real and in_reveal_window and pressed_active_block:
					ulti_beat_resolved = true
					ulti_real_blocked_by_player = true
					_on_ulti_cancelled_by_player()
					return
				elif (not is_real or not in_reveal_window) and pressed_active_block and state_timer < (ULTI_BEAT_SEC - 0.12):
					# Baited into blocking during a fake beat or way too early -> heavy Stress penalty!
					ulti_beat_resolved = true
					opponent.apply_stress_damage(32.0)

			if state_timer <= 0.0:
				if is_real and not ulti_real_blocked_by_player:
					_unleash_full_map_ultimate()
					return
				elif ulti_current_beat < ulti_total_beats:
					_advance_ulti_beat()
				else:
					_end_ulti_sequence()

		AIState.RECOVER:
			is_blocking = false
			hide_telegraphs()
			velocity.x = lerpf(velocity.x, 0.0, delta * 12.0)
			animator.play("IDLE")
			if state_timer <= 0.0:
				if archetype == "bomber" and dist_x < 4.2 and global_position.x < STAGE_MAX_X - 0.8:
					ai_state = AIState.RETREAT
					state_timer = 0.48
				elif dist_x > preferred_range + 0.20:
					ai_state = AIState.APPROACH
					state_timer = 2.2
				elif dist_x < 2.1 and randf() < 0.14:
					ai_state = AIState.RETREAT
					state_timer = randf_range(0.26, 0.40)
				else:
					ai_state = AIState.FOOTSIES
					state_timer = randf_range(0.18, 0.32)

	super._physics_process(delta)


func _enter_state(next_state: AIState, duration: float, dist_x: float = 99.0) -> void:
	ai_state = next_state
	state_timer = duration
	if next_state == AIState.APPROACH:
		approach_stall_timer = 0.0
		last_approach_dist = dist_x


func _try_react_to_projectile() -> bool:
	if get_tree() == null:
		return false
	for node in get_tree().get_nodes_in_group("projectiles"):
		if not is_instance_valid(node) or not (node is Node3D):
			continue
		var dx := absf((node as Node3D).global_position.x - global_position.x)
		if dx < 4.8:
			var owner_ref = node.get("owner_fighter")
			if owner_ref != self:
				if archetype in ["whip", "bomber"] and is_on_floor() and randf() < 0.45:
					velocity.y = 10.6
					animator.play("JUMP", 0.5)
					return true
				if can_block():
					ai_state = AIState.BLOCKING
					state_timer = 0.45
					return true
	return false


func _pick_next_intent(dist_x: float) -> void:
	# 1. Boss Full-Map 5-Beat Ultimate when off cooldown!
	if has_boss_ulti and ulti_cooldown <= 0.0 and randf() < 0.70:
		_start_boss_ultimate()
		return

	# 1.5 Boss 3 (Huyết Độc Sư) ONLY Signature Ultimate: Toxic Stamina-Drain Wave (4 beats)
	if has_debuff and debuff_cooldown <= 0.0 and randf() < 0.55:
		pending_is_debuff = true
		pending_is_bomb = false
		pending_is_beam = false
		pending_is_feint = false
		pending_attack_code = "SPECIAL_BEAM"
		debuff_cooldown = 11.0
		_start_windup_beats(4, "SÓNG ĐỘC", Color(0.78, 0.32, 1.0), "WINDUP_HIGH")
		return

	# 2. Bomber Boss ALWAYS backs up to maintain space, then throws alternating 3-Bomb volleys!
	if archetype == "bomber":
		if dist_x < 3.6 and global_position.x < STAGE_MAX_X - 1.2:
			ai_state = AIState.RETREAT
			state_timer = 0.55
			if is_on_floor() and randf() < 0.35:
				velocity.y = 9.5 # Tactical backward hop (never crosses over player!)
				spawn_dust_vfx()
			return
		if dist_x >= 2.8:
			_begin_windup(dist_x, true)
			return

	# 3. Final Boss 3-Bomb throw at mid/long distance
	if is_boss and dist_x > 3.6 and randf() < 0.30:
		_begin_windup(dist_x, true)
		return

	# 4. Defensive Guard (only when Calm / can_block())
	if can_block() and dist_x < 3.2 and (archetype == "enforcer" or randf() < 0.25):
		ai_state = AIState.BLOCKING
		state_timer = randf_range(0.85, 1.35)
		return

	# 5. Occasional tactical defensive hop (cannot cross over P1!)
	if is_on_floor() and dist_x < 2.6 and randf() < 0.14:
		velocity.y = 10.2
		velocity.x = -facing_dir * 3.5
		animator.play("JUMP", 0.5)
		state_timer = 0.48
		return

	if dist_x <= preferred_range - 0.10:
		_begin_windup(dist_x)
	else:
		ai_state = AIState.APPROACH
		state_timer = 2.2


func _compute_beats_for_reach(reach_m: float) -> int:
	# Longer attack reach adds +1 windup beat, capped at 4 beats max!
	if reach_m <= 2.4:
		return 1
	elif reach_m <= 3.5:
		return 2
	elif reach_m <= 5.2:
		return 3
	return 4


func _start_windup_beats(beats: int, tag: String, col: Color, anim_name: String) -> void:
	ai_state = AIState.WINDUP
	windup_total_beats = clampi(beats, 1, 4)
	windup_current_beat = 1
	var beat_len := WINDUP_BEAT_SEC * (0.88 if boss_phase == 2 else 1.0)
	windup_beat_timer = beat_len
	pending_intent_tag = tag
	pending_intent_color = col
	set_telegraph_color(col, true)
	show_intent_placeholder(tag, 1, windup_total_beats, col)
	spawn_ring_vfx(col, 0.88)
	SoundManager.play_windup_charge(1, windup_total_beats)
	animator.play(anim_name, beat_len * windup_total_beats)


func _begin_windup(dist_x: float, force_bomb: bool = false, force_real: bool = false) -> void:
	pending_is_bomb = force_bomb
	pending_is_beam = false
	pending_is_debuff = false
	pending_is_high = false
	pending_is_low_ground = false
	pending_breaks_guard = false
	pending_stress_dmg = 24.0
	pending_dmg = base_atk
	pending_range = preferred_range
	pending_windup_anim = "WINDUP"

	var feint_prob := 0.24
	if archetype in ["whip", "boss"]:
		feint_prob = 0.30
	pending_is_feint = (not force_bomb) and (not force_real) and (randf() < feint_prob)

	if force_bomb:
		pending_attack_code = "HOOK_LEFT"
		# Skill Name ONLY — do NOT reveal whether bombs target player or in front!
		_start_windup_beats(3, "MƯA BOM", Color(1.0, 0.58, 0.14), "WINDUP_BOMB")
		return

	# Adaptive counters against turtle-blocking or airborne pressure
	if player_air_pressure >= 0.35 and not opponent.is_on_floor() and dist_x < 3.4:
		player_air_pressure = 0.0
		if archetype in ["whip", "debuff", "boss"]:
			pending_attack_code = "WHIP_HIGH"
			pending_windup_anim = "WINDUP_HIGH"
			pending_is_high = true
			pending_range = 4.40 if archetype in ["whip", "boss"] else 3.45
			_start_windup_beats(_compute_beats_for_reach(pending_range), "CHỐNG KHÔNG", Color(0.24, 0.94, 1.0), pending_windup_anim)
			return
		elif archetype == "boxer":
			pending_attack_code = "ROUNDHOUSE_KICK"
			pending_windup_anim = "WINDUP_HIGH"
			pending_is_high = true
			pending_range = 2.90
			_start_windup_beats(_compute_beats_for_reach(pending_range), "ĐÁ CAO", Color(0.24, 0.94, 1.0), pending_windup_anim)
			return

	if player_block_hold >= 2.0 and dist_x <= preferred_range + 0.4:
		player_block_hold = 0.0
		if archetype == "bomber":
			pending_is_bomb = true
			pending_attack_code = "HOOK_LEFT"
			_start_windup_beats(3, "MƯA BOM", Color(1.0, 0.58, 0.14), "WINDUP_BOMB")
			return
		pending_attack_code = "WHIP_LOW" if archetype in ["whip", "boss"] else "FRONT_KICK"
		pending_windup_anim = "WINDUP_LOW" if pending_attack_code == "WHIP_LOW" else "WINDUP"
		pending_breaks_guard = true
		pending_is_low_ground = (pending_attack_code == "WHIP_LOW")
		pending_stress_dmg = 36.0
		pending_range = 4.45 if pending_attack_code == "WHIP_LOW" else 3.20
		_start_windup_beats(_compute_beats_for_reach(pending_range), "PHÁ THỦ", Color(1.0, 0.44, 0.14), pending_windup_anim)
		return

	var tag := "CẬN CHIẾN"
	var col := Color(1.0, 0.38, 0.16)

	match archetype:
		"boxer":
			if randf() < 0.5:
				pending_attack_code = "JAB_LEFT"
				pending_windup_anim = "WINDUP"
				tag = "ĐẤM THẲNG"
			else:
				pending_attack_code = "UPPERCUT_RIGHT"
				pending_windup_anim = "WINDUP_LOW"
				pending_breaks_guard = true
				pending_stress_dmg = 28.0
				tag = "MÓC NGƯỢC"
			pending_range = 2.20

		"whip":
			pending_range = 4.40
			pending_stress_dmg = 28.0
			if randf() < 0.52:
				pending_attack_code = "WHIP_LOW"
				pending_windup_anim = "WINDUP_LOW"
				pending_is_low_ground = true
				pending_breaks_guard = true
				tag = "ROI ĐẤT"
				col = Color(1.0, 0.50, 0.14)
			else:
				pending_attack_code = "WHIP_HIGH"
				pending_windup_anim = "WINDUP_HIGH"
				pending_is_high = true
				tag = "ROI TRỜI"
				col = Color(0.24, 0.92, 1.0)

		"enforcer":
			pending_attack_code = "FRONT_KICK" if randf() < 0.55 else "UPPERCUT_RIGHT"
			pending_windup_anim = "WINDUP_LOW" if pending_attack_code == "UPPERCUT_RIGHT" else "WINDUP"
			pending_breaks_guard = true
			pending_range = 3.25
			pending_stress_dmg = 34.0
			pending_dmg = base_atk * 1.15
			tag = "ĐÁ PHÁ THỦ" if pending_attack_code == "FRONT_KICK" else "TRỌNG QUYỀN"

		"debuff":
			if randf() < 0.50:
				pending_attack_code = "UPPERCUT_RIGHT"
				pending_windup_anim = "WINDUP_LOW"
				pending_breaks_guard = true
				pending_range = 3.15
				pending_stress_dmg = 34.0
				tag = "LAO ĐÁNH"
				col = Color(1.0, 0.35, 0.20)
			else:
				pending_attack_code = "WHIP_HIGH"
				pending_windup_anim = "WINDUP_HIGH"
				pending_is_high = true
				pending_range = 3.45
				pending_stress_dmg = 28.0
				tag = "CHÉM NGANG"
				col = Color(0.24, 0.94, 1.0)
			pending_dmg = base_atk * 1.12

		"bomber":
			pending_attack_code = "FRONT_KICK"
			pending_windup_anim = "WINDUP"
			pending_range = 2.65
			pending_breaks_guard = true
			tag = "ĐÁ ĐẨY LÙI"

		"boss":
			var r := randf()
			var use_uppercut := (dist_x <= 3.05 and r >= 0.72)
			if use_uppercut:
				pending_attack_code = "UPPERCUT_RIGHT"
				pending_windup_anim = "WINDUP_LOW"
				pending_breaks_guard = true
				pending_range = 3.20
				pending_dmg = base_atk * 1.30
				pending_stress_dmg = 36.0
				tag = "TRỌNG QUYỀN"
			elif r < 0.50:
				pending_attack_code = "WHIP_LOW"
				pending_windup_anim = "WINDUP_LOW"
				pending_is_low_ground = true
				pending_breaks_guard = true
				pending_range = 4.55
				pending_dmg = base_atk * 1.18
				pending_stress_dmg = 32.0
				tag = "ROI ĐẤT"
				col = Color(1.0, 0.48, 0.14)
			else:
				pending_attack_code = "WHIP_HIGH"
				pending_windup_anim = "WINDUP_HIGH"
				pending_is_high = true
				pending_range = 4.55
				pending_dmg = base_atk * 1.18
				pending_stress_dmg = 30.0
				tag = "ROI TRỜI"
				col = Color(0.24, 0.92, 1.0)

	var beats := _compute_beats_for_reach(pending_range)
	_start_windup_beats(beats, tag, col, pending_windup_anim)


func _execute_attack(dist_x: float) -> void:
	action_lock_timer = 0.46
	animator.play(pending_attack_code, 0.44)
	if not pending_is_bomb and not pending_is_debuff and not pending_is_beam and is_on_floor():
		if pending_attack_code in ["UPPERCUT_RIGHT", "FRONT_KICK", "JAB_LEFT"]:
			velocity.x = facing_dir * 3.2

	if pending_is_bomb:
		# ALTERNATING 3-BOMB VOLLEYS (3 quả mỗi lần!):
		#   - Lần 1: Ném 3 quả ngay vị trí người chơi (trái / tâm / phải quanh player.x)
		#   - Lần 2: Ném 3 quả dàn hàng trước mặt người chơi (chặn đường áp sát!)
		var targets: Array[float] = []
		var px := opponent.global_position.x
		if not bomb_front_wall_next:
			targets = [px - 1.25, px, px + 1.25]
		else:
			# In front of player (between P1 and Boss on +X side)
			targets = [px + 1.35, px + 2.65, px + 3.95]
		bomb_front_wall_next = not bomb_front_wall_next

		for tx in targets:
			var bomb := HazardBomb.new()
			get_parent().add_child(bomb)
			bomb.setup(self, opponent, global_position + Vector3(0, 1.65, 0), tx, base_atk * 1.28)
		spawn_ring_vfx(Color(1.0, 0.52, 0.12), 1.0)
	elif pending_is_debuff:
		# Toxic Gravity Wave across floor: JUMP (> 1.0m) dodges it; otherwise inflicts Move-Costs-Stamina Debuff for 7s!
		spawn_ring_vfx(Color(0.68, 0.18, 1.0), 3.6)
		if get_parent() != null:
			var wave := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(14.5, 0.55, 1.8)
			wave.mesh = bm
			var wmat := StandardMaterial3D.new()
			wmat.albedo_color = Color(0.62, 0.16, 1.0, 0.72)
			wmat.emission_enabled = true
			wmat.emission = Color(0.68, 0.20, 1.0)
			wmat.emission_energy_multiplier = 5.0
			wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			wave.material_override = wmat
			get_parent().add_child(wave)
			wave.global_position = Vector3(0.0, 0.32, 0.0)
			var tw := wave.create_tween()
			tw.set_parallel(true)
			tw.tween_property(wave, "scale", Vector3(1.02, 1.6, 1.2), 0.34)
			tw.tween_property(wmat, "albedo_color:a", 0.0, 0.34)
			tw.chain().tween_callback(wave.queue_free)
		if opponent != null and is_instance_valid(opponent) and opponent.is_alive:
			if opponent.global_position.y <= 1.0:
				opponent.apply_move_stamina_debuff(7.0)
				opponent.spend_stamina(20.0)
				callout_triggered.emit("⚠ DEBUFF: ĐI MẤT THỂ LỰC!", Color(0.78, 0.32, 1.0))
	elif pending_is_beam:
		energy = maxf(0.0, energy - 50.0)
		energy_changed.emit(energy, max_energy)
		fire_hadouken(pending_dmg)
	else:
		if pending_attack_code == "WHIP_LOW" or pending_attack_code == "WHIP_HIGH":
			var wy := 1.48 if pending_is_high else 0.32
			var wcol := Color(0.22, 0.94, 1.0) if pending_is_high else Color(1.0, 0.45, 0.12)
			spawn_whip_slash_vfx(pending_range, wy, wcol)

		if dist_x <= pending_range and opponent != null and is_instance_valid(opponent) and opponent.is_alive:
			# LOW ground whip/sweep is dodged cleanly by JUMPING (y > 0.75m)!
			var jumped_over_low := pending_is_low_ground and opponent.global_position.y > 0.75
			if not jumped_over_low and absf(opponent.global_position.y - global_position.y) <= 1.7:
				var launch := 4.8 if pending_attack_code == "UPPERCUT_RIGHT" else 0.0
				var res := opponent.receive_hit(
					self, pending_dmg, pending_attack_code, 6.2,
					pending_breaks_guard, pending_is_high, false, launch, pending_stress_dmg
				)
				if res["hit"]:
					add_energy(15.0)
					if opponent.team == "p1":
						TelemetryLogger.record_damage_taken(res["damage"])

	ai_state = AIState.RECOVER
	# Snappier recovery beat
	state_timer = randf_range(0.45, 0.72) if boss_phase == 1 else randf_range(0.34, 0.56)


# ==================== 1-SECOND-PER-BEAT FULL-MAP BOSS ULTIMATE ====================

func _start_boss_ultimate() -> void:
	ai_state = AIState.ULTI_CHARGE
	ulti_cooldown = 13.0 if boss_phase == 1 else 10.0
	ulti_total_beats = 5
	ulti_current_beat = 0
	ulti_real_beat = randi_range(1, 4) # Random 1 of first 4 seconds is REAL!
	ulti_real_blocked_by_player = false
	state_timer = 1.25
	animator.play("WINDUP_HIGH", 1.25)
	ulti_ui_updated.emit(true, 0, ulti_total_beats, false)


func _advance_ulti_beat() -> void:
	ulti_current_beat += 1
	ulti_beat_resolved = false
	ai_state = AIState.ULTI_BEAT
	state_timer = ULTI_BEAT_SEC # 1.05s deliberate beat!
	animator.play("WINDUP", 0.60)
	SoundManager.play_ulti_beat()
	spawn_ring_vfx(Color(0.82, 0.32, 0.45), 1.0)
	show_intent_placeholder("ULTI (%d/%d)" % [ulti_current_beat, ulti_total_beats], ulti_current_beat, mini(ulti_total_beats, 4), Color(1.0, 0.35, 0.45))
	# Send NEUTRAL beat progress (NO spoiler of which beat is real!)
	ulti_ui_updated.emit(true, ulti_current_beat, ulti_total_beats, false)


func _on_ulti_cancelled_by_player() -> void:
	hide_telegraphs()
	ulti_ui_updated.emit(false, 0, ulti_total_beats, false)
	var counter_dmg := 22.0 * GameState.get_atk_multiplier() * GameState.get_ulti_counter_mult()
	callout_triggered.emit("PHÁ ULTI!", Color(0.25, 1.0, 0.62))
	SoundManager.play_ulti_parry()
	SoundManager.play_crowd_cheer(1.2)
	spawn_burst_vfx(Color(0.25, 1.0, 0.72), 2.1)
	hitstop_requested.emit(0.15)
	opponent.add_energy(30.0)
	if opponent.team == "p1":
		TelemetryLogger.record_parry()
		TelemetryLogger.record_damage_dealt(counter_dmg)
	is_blocking = false
	apply_stress_damage(45.0)
	hp = maxf(1.0, hp - counter_dmg)
	hp_changed.emit(hp, max_hp)
	apply_stun(1.50)
	ai_state = AIState.RECOVER
	state_timer = 1.50


func _unleash_full_map_ultimate() -> void:
	hide_telegraphs()
	ulti_ui_updated.emit(false, 0, ulti_total_beats, false)
	animator.play("SPECIAL_BEAM", 0.70)
	SoundManager.play_bomb_explode()
	hitstop_requested.emit(0.10)

	# Full-map crimson shockwave visual across [-7.4, +7.4]
	if get_parent() != null:
		var blast := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(15.2, 1.25, 2.2)
		blast.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.15, 0.28, 0.86)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.12, 0.30)
		mat.emission_energy_multiplier = 6.5
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		blast.material_override = mat
		get_parent().add_child(blast)
		blast.global_position = Vector3(0.0, 0.75, 0.0)
		var tw := blast.create_tween()
		tw.set_parallel(true)
		tw.tween_property(blast, "scale", Vector3(1.04, 1.85, 1.4), 0.36)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.36)
		tw.chain().tween_callback(blast.queue_free)

	if opponent != null and is_instance_valid(opponent) and opponent.is_alive:
		if opponent.global_position.y > 1.38:
			opponent.spawn_ring_vfx(Color(0.35, 1.0, 0.65), 1.4)
		else:
			var ult_dmg := base_atk * 2.35
			var res := opponent.receive_hit(self, ult_dmg, "BOSS_ULTIMATE", 9.5, true, false, true, 5.4, 55.0)
			if res["hit"] and opponent.team == "p1":
				TelemetryLogger.record_damage_taken(res["damage"])

	_end_ulti_sequence()


func _end_ulti_sequence() -> void:
	hide_telegraphs()
	ulti_ui_updated.emit(false, 0, ulti_total_beats, false)
	ai_state = AIState.RECOVER
	state_timer = 0.85
