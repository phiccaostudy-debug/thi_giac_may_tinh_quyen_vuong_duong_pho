extends Fighter
class_name PlayerController

## Rhythmic Footsies Street Fighter Player Controller:
##   - STAMINA: Moving is FREE; Punch (18), Kick (24), Jump (22) cost Stamina (no mindless spam!).
##   - AUTO-GUARD: Standing still in IDLE = automatic guard; empty Guard/Stress -> STUNNED (2.2s)!
##   - RHYTHMIC STEP CADENCE: Each move step has a subtle crisp stride-and-settle beat!
##   - REACH TIERS: Punch (1.70m short/fast) < Kick (2.65m long + HIGH anti-air!) < Ultraman Beam (Full-Map)!
##   - NO CROSSUP: Full-height wall prevents jumping over opponent's head.

signal combo_updated(team: String, combo_count: int, combo_title: String)

const JUMP_VELOCITY := 11.8
const STAMINA_PUNCH := 18.0
const STAMINA_KICK := 24.0
const STAMINA_JUMP := 22.0

var player_slot: int = 1
var combo_count: int = 0
var combo_reset_timer: float = 0.0
var punch_chain_step: int = 0
var kick_chain_step: int = 0
var chain_window_timer: float = 0.0
var last_parry_time: float = -10.0

# Smooth footwork with subtle momentum (plus periodic stamina tick ONLY when debuffed)
const UnifiedInputManagerScript = preload("res://scripts/UnifiedInputManager.gd")
var input_manager = UnifiedInputManagerScript.new()
var debuff_move_tick: float = 0.0
var pending_hit: Dictionary = {}
var pending_hit_timer: float = 0.0

const STRIKE_DELAYS := {
	"JAB_LEFT": 0.06,
	"HOOK_LEFT": 0.08,
	"UPPERCUT_RIGHT": 0.10,
	"FRONT_KICK": 0.10,
	"ROUNDHOUSE_KICK": 0.11,
	"AIR_KICK": 0.08,
}

# Balanced damage & snappy webcam-friendly timing
# Move specs: [dmg, reach_x, reach_y, duration, energy_gain, knockback, breaks_guard, is_high, launch_y, stress_dmg]
const MOVE_TABLE := {
	"JAB_LEFT":        [8.0,  1.70, 1.55, 0.22, 10.0, 2.2, false, false, 0.0, 14.0], # Shortest reach!
	"HOOK_LEFT":       [11.0, 1.80, 1.65, 0.27, 12.0, 3.6, false, true,  0.0, 18.0],
	"UPPERCUT_RIGHT":  [15.0, 1.88, 2.40, 0.34, 15.0, 5.2, true,  false, 5.4, 24.0],
	"FRONT_KICK":      [11.0, 2.65, 2.95, 0.30, 13.0, 6.0, true,  false, 0.0, 22.0], # Long + HIGH anti-air!
	"ROUNDHOUSE_KICK": [14.0, 2.90, 3.10, 0.36, 15.0, 5.8, false, true,  0.0, 20.0], # Longest + HIGH anti-air!
	"AIR_KICK":        [13.0, 2.55, 2.50, 0.28, 14.0, 5.2, true,  true,  0.0, 22.0],
	"SPECIAL_BEAM":    [26.0, 15.0, 2.10, 0.42,  0.0, 8.8, false, true,  0.0, 28.0], # Full-map!
}


func _ready() -> void:
	parried_attack.connect(_on_player_parry)


func init_player(p_slot: int = 1, model_name: String = "Elf_Male", p_name: String = "QUYỀN VƯƠNG", outfit: Dictionary = {}) -> void:
	player_slot = p_slot
	var p_team := "p1" if p_slot == 1 else "p2"
	var p_title := "Võ Sĩ Đường Phố (P1)" if p_slot == 1 else "Đấu Sĩ Thách Đấu (P2)"
	var pal := outfit if not outfit.is_empty() else (GameState.HERO_OUTFIT if p_slot == 1 else GameState.P2_PVP_OUTFIT)
	var p_stress := GameState.get_max_stress() if p_slot == 1 else 100.0
	setup_fighter(p_name, p_title, p_team, model_name, GameState.get_max_hp(), 1.0, 1.0, pal, p_stress)
	max_stamina = GameState.get_max_stamina() if p_slot == 1 else 100.0
	stamina = max_stamina
	move_speed = 6.2
	energy = 40.0
	if player_slot == 1 and not CVReceiver.action_received.is_connected(_on_cv_action):
		CVReceiver.action_received.connect(_on_cv_action)


func reset_for_round(spawn_x: float, p_facing: float, keep_energy: bool = true) -> void:
	super.reset_for_round(spawn_x, p_facing, keep_energy)
	input_manager.reset()
	pending_hit.clear()
	pending_hit_timer = 0.0
	combo_count = 0
	punch_chain_step = 0
	kick_chain_step = 0


func _on_player_parry(_defender: Fighter, _attacker: Fighter) -> void:
	last_parry_time = Time.get_ticks_msec() / 1000.0
	if player_slot == 1:
		TelemetryLogger.record_parry()
	callout_triggered.emit("PHẢN CHẤN!", Color(1.0, 0.9, 0.22))


func _on_cv_action(action_code: String, _confidence: float, _is_sustained: bool, payload: Dictionary) -> void:
	if player_slot != 1 or not input_enabled or not is_alive:
		return
	# Anti-IDLE overwrite: CV IDLE must NOT clear held keyboard BLOCK/DUCK;
	# sustained states are resolved every physics frame via UnifiedInputManager.
	if action_code == "IDLE" or action_code == "MOVE_FORWARD" or action_code == "MOVE_BACK" or action_code == "BLOCK" or action_code == "DUCK":
		return
	if not input_manager.can_trigger_impulse(action_code):
		return
	TelemetryLogger.record_action("CV", float(payload.get("latency_ms", 0.0)), float(payload.get("fps", 0.0)))
	perform_action(action_code, true)


func _physics_process(delta: float) -> void:
	if combo_reset_timer > 0.0:
		combo_reset_timer -= delta
		if combo_reset_timer <= 0.0:
			combo_count = 0
			combo_updated.emit(team, 0, "")

	if chain_window_timer > 0.0:
		chain_window_timer -= delta
		if chain_window_timer <= 0.0:
			punch_chain_step = 0
			kick_chain_step = 0

	if GameState.game_mode == "TRAINING" and is_alive:
		if hp < max_hp:
			hp = minf(max_hp, hp + 95.0 * delta)
			hp_changed.emit(hp, max_hp)
		if energy < max_energy:
			energy = minf(max_energy, energy + 30.0 * delta)
			energy_changed.emit(energy, max_energy)
		if stamina < max_stamina:
			stamina = minf(max_stamina, stamina + 45.0 * delta)
			stamina_changed.emit(stamina, max_stamina)

	if input_enabled and is_alive and stun_timer <= 0.0:
		_handle_movement_and_holds(delta)
	else:
		velocity.x = lerpf(velocity.x, 0.0, delta * 10.0)
		pending_hit.clear()
		pending_hit_timer = 0.0

	if not pending_hit.is_empty():
		pending_hit_timer -= delta
		if pending_hit_timer <= 0.0:
			var hit_spec := pending_hit.duplicate()
			pending_hit.clear()
			_resolve_melee_hit(hit_spec)

	super._physics_process(delta)


func _handle_movement_and_holds(delta: float) -> void:
	var merged := input_manager.get_sustained_state(player_slot, facing_dir, action_lock_timer)
	var want_dir: float = float(merged["want_dir"])
	var grounded := is_on_floor()
	var active_block_input := grounded and bool(merged["want_block"])
	var want_duck := grounded and bool(merged["want_duck"])

	# Smooth, responsive footwork (NO choppy stop-pause!).
	# Under Boss 3/4 Debuff, moving drains Stamina smoothly every 0.32s.
	if debuff_move_tick > 0.0:
		debuff_move_tick -= delta

	var can_walk := absf(want_dir) > 0.01 and action_lock_timer <= 0.0 and not want_duck and not active_block_input
	if can_walk and grounded and move_stamina_debuff_timer > 0.0:
		if debuff_move_tick <= 0.0:
			if spend_stamina(8.0):
				debuff_move_tick = 0.32
			else:
				can_walk = false

	var is_moving_ground := can_walk and grounded

	# Auto-Guard when standing still in neutral IDLE
	if want_duck:
		if not is_ducking:
			SoundManager.play_duck()
		is_ducking = true
		is_blocking = false
		if action_lock_timer <= 0.0:
			animator.play("DUCK")
	elif active_block_input and can_block():
		if not is_blocking:
			block_start_sec = Time.get_ticks_msec() / 1000.0
		is_blocking = true
		is_ducking = false
		if action_lock_timer <= 0.0:
			animator.play("BLOCK")
	elif grounded and not is_moving_ground and action_lock_timer <= 0.0 and can_block():
		is_blocking = true
		is_ducking = false
		animator.play("IDLE")
	else:
		is_blocking = false
		is_ducking = false

	# Smooth weighted acceleration & crisp stop (Moving is FREE unless debuffed)
	if action_lock_timer <= 0.0 and not want_duck and not active_block_input:
		if is_moving_ground:
			var spd := move_speed if (signf(want_dir) == facing_dir) else move_speed * 0.90
			velocity.x = lerpf(velocity.x, signf(want_dir) * spd, delta * 13.0)
			animator.play("WALK")
		elif not grounded:
			velocity.x = lerpf(velocity.x, want_dir * 3.4, delta * 5.0)
			animator.play("JUMP")
		else:
			velocity.x = lerpf(velocity.x, 0.0, delta * 15.0)
	elif grounded:
		velocity.x = lerpf(velocity.x, 0.0, delta * 14.0)


func _unhandled_key_input(event: InputEvent) -> void:
	if not input_enabled or not is_alive or stun_timer > 0.0:
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return

	var act := ""
	if player_slot == 1:
		match event.keycode:
			KEY_W: act = "JUMP"
			KEY_J: act = "PUNCH"
			KEY_K: act = "KICK"
			KEY_L: act = "SPECIAL_BEAM"
			KEY_SPACE: act = "BLOCK"
	else:
		match event.keycode:
			KEY_UP: act = "JUMP"
			KEY_KP_1, KEY_N: act = "PUNCH"
			KEY_KP_2, KEY_M: act = "KICK"
			KEY_KP_3, KEY_P: act = "SPECIAL_BEAM"
			KEY_KP_0, KEY_SLASH: act = "BLOCK"

	if act != "":
		if not input_manager.can_trigger_impulse(act):
			return
		if player_slot == 1:
			TelemetryLogger.record_action("KB")
		perform_action(act, false)


func perform_action(action_code: String, _from_cv: bool) -> void:
	if not is_alive or stun_timer > 0.0:
		return

	if action_code == "MOVE_FORWARD" or action_code == "MOVE_BACK":
		return

	if action_code == "BLOCK":
		if can_block() and is_on_floor():
			block_start_sec = Time.get_ticks_msec() / 1000.0
			is_blocking = true
			is_ducking = false
			animator.play("BLOCK")
		return

	if action_code == "DUCK":
		if is_on_floor():
			if not is_ducking:
				SoundManager.play_duck()
			is_ducking = true
			is_blocking = false
			animator.play("DUCK")
		return

	if action_code == "JUMP":
		if is_on_floor() and action_lock_timer <= 0.08:
			if not spend_stamina(STAMINA_JUMP):
				return
			is_blocking = false
			is_ducking = false
			velocity.y = JUMP_VELOCITY
			SoundManager.play_jump()
			play_squash_stretch(Vector3(0.90, 1.14, 0.90), 0.11)
			animator.play("JUMP", 0.55)
			spawn_ring_vfx(Color(0.45, 0.95, 1.0), 0.72)
		return

	if action_lock_timer > 0.05:
		return

	var move_code := action_code
	var combo_title := ""
	var combo_mult := 1.0
	var now := Time.get_ticks_msec() / 1000.0

	if action_code == "PUNCH":
		if not spend_stamina(STAMINA_PUNCH):
			return
		if (now - last_parry_time) < 1.15:
			move_code = "UPPERCUT_RIGHT"
			combo_title = "PHẢN KÍCH!"
			combo_mult = 1.35
			punch_chain_step = 0
		elif punch_chain_step == 0:
			move_code = "JAB_LEFT"
			punch_chain_step = 1
		elif punch_chain_step == 1:
			move_code = "HOOK_LEFT"
			punch_chain_step = 2
		else:
			move_code = "UPPERCUT_RIGHT"
			combo_title = "TAM QUYỀN!"
			combo_mult = 1.22
			punch_chain_step = 0
		chain_window_timer = 1.15

	elif action_code == "KICK":
		if not spend_stamina(STAMINA_KICK):
			return
		if not is_on_floor():
			move_code = "AIR_KICK"
			combo_mult = 1.15
		elif kick_chain_step == 0:
			move_code = "FRONT_KICK"
			kick_chain_step = 1
		else:
			move_code = "ROUNDHOUSE_KICK"
			combo_mult = 1.18
			kick_chain_step = 0
		chain_window_timer = 1.15

	elif action_code == "SPECIAL_BEAM":
		if energy < 50.0:
			return
		var is_super := (energy >= 99.0)
		energy = 0.0 if is_super else maxf(0.0, energy - 50.0)
		energy_changed.emit(energy, max_energy)
		is_blocking = false
		is_ducking = false
		action_lock_timer = 0.44
		animator.play("SPECIAL_BEAM", 0.42)
		var dmg := 26.0 * (GameState.get_atk_multiplier() if player_slot == 1 else 1.0) * (1.38 if is_super else 1.0)
		var pierce := is_super and player_slot == 1 and GameState.has_armor_pierce_super_beam()
		SoundManager.play_beam()
		fire_hadouken(dmg, pierce)
		return

	if not MOVE_TABLE.has(move_code):
		return

	is_blocking = false
	is_ducking = false

	var spec: Array = MOVE_TABLE[move_code]
	var mult := GameState.get_atk_multiplier() if player_slot == 1 else 1.0
	var dmg: float = spec[0] * mult
	var rng_x: float = spec[1]
	var rng_y: float = spec[2]
	var dur: float = spec[3]
	var egain: float = spec[4] * (GameState.get_energy_multiplier() if player_slot == 1 else 1.0)
	var kb: float = spec[5]
	var breaks_guard: bool = spec[6]
	var is_high: bool = spec[7]
	var launch_y: float = spec[8]
	var stress_dmg: float = spec[9] * (GameState.get_stress_dmg_multiplier() if player_slot == 1 else 1.0)

	action_lock_timer = dur
	animator.play(move_code, dur)
	SoundManager.play_whoosh()

	if move_code == "UPPERCUT_RIGHT" and is_on_floor():
		velocity.y = 4.2
	elif is_on_floor():
		velocity.x += facing_dir * 2.4

	pending_hit_timer = float(STRIKE_DELAYS.get(move_code, 0.07))
	pending_hit = {
		"move_code": move_code,
		"dmg": dmg,
		"rng_x": rng_x,
		"rng_y": rng_y,
		"egain": egain,
		"kb": kb,
		"breaks_guard": breaks_guard,
		"is_high": is_high,
		"launch_y": launch_y,
		"stress_dmg": stress_dmg,
		"combo_mult": combo_mult,
		"combo_title": combo_title,
	}


func _resolve_melee_hit(spec: Dictionary) -> void:
	if not is_alive or stun_timer > 0.0 or opponent == null or not is_instance_valid(opponent) or not opponent.is_alive:
		return
	var move_code: String = str(spec["move_code"])
	var rng_x: float = float(spec["rng_x"])
	var rng_y: float = float(spec["rng_y"])
	var dist_x := absf(opponent.global_position.x - global_position.x)
	var dy := absf(opponent.global_position.y - global_position.y)
	if dist_x <= rng_x and dy <= rng_y:
		var is_crit := randf() < (GameState.get_crit_chance() if player_slot == 1 else 0.10)
		var dealt := float(spec["dmg"]) * float(spec["combo_mult"]) * (1.28 if is_crit else 1.0)
		var res := opponent.receive_hit(
			self, dealt, move_code, float(spec["kb"]),
			bool(spec["breaks_guard"]), bool(spec["is_high"]), is_crit,
			float(spec["launch_y"]), float(spec["stress_dmg"])
		)
		if res["hit"]:
			if player_slot == 1:
				TelemetryLogger.record_damage_dealt(res["damage"])
				if is_crit and GameState.get_crit_lifesteal() > 0.0:
					hp = minf(max_hp, hp + GameState.get_crit_lifesteal())
					hp_changed.emit(hp, max_hp)
			if res["guard_broken"] and player_slot == 1:
				TelemetryLogger.record_guard_break()
			combo_count += 1
			combo_reset_timer = 2.0
			if player_slot == 1:
				TelemetryLogger.record_combo(combo_count)
			var combo_title: String = str(spec["combo_title"])
			add_energy(float(spec["egain"]) * (1.25 if combo_title != "" else 1.0))
			combo_updated.emit(team, combo_count, combo_title)
			hit_landed.emit(self, opponent, res["damage"], move_code, is_crit, res["guard_broken"])
