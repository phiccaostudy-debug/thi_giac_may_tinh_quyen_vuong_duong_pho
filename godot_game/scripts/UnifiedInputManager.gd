extends RefCounted
class_name UnifiedInputManager

## Unified Input Manager merging Keyboard (P1 & P2) and MediaPipe Hands Camera (P1).
##
## Rules:
##   1. OR Logic: Action triggers if Keyboard OR Camera requests it.
##   2. Anti-IDLE Overwrite: Camera IDLE never interrupts held Keyboard keys (and vice versa).
##      Fighter returns to IDLE only when BOTH Keyboard and Camera are idle.
##   3. Unified Debounce: Enforces shared per-action cooldowns regardless of input source.

const ACTION_COOLDOWNS := {
	"JUMP": 0.25,
	"PUNCH": 0.16,
	"KICK": 0.20,
	"SPECIAL_BEAM": 0.50,
}

var _last_action_time: Dictionary = {}


func reset() -> void:
	_last_action_time.clear()


func can_trigger_impulse(action_code: String) -> bool:
	"""Shared debounce/cooldown gate for Keyboard and Camera impulse actions."""
	if not ACTION_COOLDOWNS.has(action_code):
		return true
	var now := Time.get_ticks_msec() / 1000.0
	var last_t: float = float(_last_action_time.get(action_code, -10.0))
	var cd: float = float(ACTION_COOLDOWNS[action_code])
	if (now - last_t) < cd:
		return false
	_last_action_time[action_code] = now
	return true


func get_sustained_state(player_slot: int, facing_dir: float, action_lock_timer: float) -> Dictionary:
	"""Compute merged sustained movement & stance state (OR logic, no IDLE overwrite)."""
	var kb_block := false
	var kb_duck := false
	var kb_dir := 0.0

	if player_slot == 1:
		kb_block = Input.is_key_pressed(KEY_SPACE)
		kb_duck = Input.is_key_pressed(KEY_S)
		if action_lock_timer <= 0.0:
			if Input.is_key_pressed(KEY_A):
				kb_dir -= 1.0
			if Input.is_key_pressed(KEY_D):
				kb_dir += 1.0
	else:
		kb_block = Input.is_key_pressed(KEY_KP_0) or Input.is_key_pressed(KEY_SLASH)
		kb_duck = Input.is_key_pressed(KEY_DOWN)
		if action_lock_timer <= 0.0:
			if Input.is_key_pressed(KEY_LEFT):
				kb_dir -= 1.0
			if Input.is_key_pressed(KEY_RIGHT):
				kb_dir += 1.0

	var cv_act := "IDLE"
	if player_slot == 1 and CVReceiver.is_cv_connected:
		cv_act = CVReceiver.active_sustained_action

	# OR logic for movement: Keyboard takes priority if pressed; otherwise Camera moves fighter
	var want_dir := kb_dir
	if action_lock_timer <= 0.0 and absf(want_dir) < 0.01:
		if cv_act == "MOVE_FORWARD":
			want_dir = facing_dir
		elif cv_act == "MOVE_BACK":
			want_dir = -facing_dir

	# OR logic for BLOCK / DUCK: Camera IDLE never overrides held Keyboard keys
	var want_block := kb_block or (cv_act == "BLOCK")
	var want_duck := kb_duck or (cv_act == "DUCK")

	var is_all_idle := (
		absf(want_dir) < 0.01
		and not want_block
		and not want_duck
		and cv_act == "IDLE"
	)

	return {
		"want_dir": want_dir,
		"want_block": want_block,
		"want_duck": want_duck,
		"is_all_idle": is_all_idle,
	}
