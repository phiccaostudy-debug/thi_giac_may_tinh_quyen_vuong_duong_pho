extends Node

## Logs gameplay telemetry for Sheet 2 Requirement #9:
## Player Experience Comparison (CV Temporal Action Control vs Traditional Keyboard Control).

var session_active: bool = false
var start_msec: int = 0
var stage_num: int = 1

var cv_action_count: int = 0
var kb_action_count: int = 0
var max_combo: int = 0
var perfect_parries: int = 0
var guard_breaks: int = 0
var damage_dealt: float = 0.0
var damage_taken: float = 0.0
var latency_samples: Array[float] = []
var fps_samples: Array[float] = []


func start_stage_session(p_stage: int) -> void:
	session_active = true
	start_msec = Time.get_ticks_msec()
	stage_num = p_stage
	cv_action_count = 0
	kb_action_count = 0
	max_combo = 0
	perfect_parries = 0
	guard_breaks = 0
	damage_dealt = 0.0
	damage_taken = 0.0
	latency_samples.clear()
	fps_samples.clear()


func record_action(source: String, latency_ms: float = 0.0, fps: float = 0.0) -> void:
	if not session_active:
		return
	if source == "CV":
		cv_action_count += 1
		if latency_ms > 0.0:
			latency_samples.append(latency_ms)
		if fps > 0.0:
			fps_samples.append(fps)
	else:
		kb_action_count += 1


func record_combo(combo_val: int) -> void:
	if combo_val > max_combo:
		max_combo = combo_val


func record_parry() -> void:
	perfect_parries += 1


func record_guard_break() -> void:
	guard_breaks += 1


func record_damage_dealt(dmg: float) -> void:
	damage_dealt += dmg


func record_damage_taken(dmg: float) -> void:
	damage_taken += dmg


func finish_stage_session(cleared: bool) -> Dictionary:
	session_active = false
	var elapsed_sec := (Time.get_ticks_msec() - start_msec) / 1000.0
	var avg_lat := 0.0
	if latency_samples.size() > 0:
		for v in latency_samples:
			avg_lat += v
		avg_lat /= latency_samples.size()
	var avg_fps := 0.0
	if fps_samples.size() > 0:
		for v in fps_samples:
			avg_fps += v
		avg_fps /= fps_samples.size()

	var control_mode := "KEYBOARD"
	if cv_action_count > 0 and kb_action_count == 0:
		control_mode = "CV_ONLY"
	elif cv_action_count > 0:
		control_mode = "CV_HYBRID"

	var summary := {
		"timestamp": Time.get_datetime_string_from_system(),
		"stage": stage_num,
		"cleared": cleared,
		"control_mode": control_mode,
		"cv_mode": CVReceiver.last_mode,
		"cv_arch": CVReceiver.last_arch,
		"duration_sec": snappedf(elapsed_sec, 0.1),
		"cv_actions": cv_action_count,
		"kb_actions": kb_action_count,
		"max_combo": max_combo,
		"perfect_parries": perfect_parries,
		"guard_breaks": guard_breaks,
		"damage_dealt": int(damage_dealt),
		"damage_taken": int(damage_taken),
		"avg_cv_latency_ms": snappedf(avg_lat, 0.1),
		"avg_cv_fps": snappedf(avg_fps, 0.1),
	}

	_append_csv("user://playtest_comparison.csv", summary)
	return summary


func _append_csv(path: String, row: Dictionary) -> void:
	var header := "timestamp,stage,cleared,control_mode,cv_mode,cv_arch,duration_sec,cv_actions,kb_actions,max_combo,perfect_parries,guard_breaks,damage_dealt,damage_taken,avg_cv_latency_ms,avg_cv_fps"
	var exists := FileAccess.file_exists(path)
	var file: FileAccess
	if exists:
		file = FileAccess.open(path, FileAccess.READ_WRITE)
		if file:
			file.seek_end()
	else:
		file = FileAccess.open(path, FileAccess.WRITE)
		if file:
			file.store_line(header)
	if not file:
		return
	var vals := [
		row["timestamp"], row["stage"], row["cleared"], row["control_mode"],
		row["cv_mode"], row["cv_arch"], row["duration_sec"], row["cv_actions"],
		row["kb_actions"], row["max_combo"], row["perfect_parries"],
		row["guard_breaks"], row["damage_dealt"], row["damage_taken"],
		row["avg_cv_latency_ms"], row["avg_cv_fps"],
	]
	file.store_line(",".join(vals.map(func(x): return str(x))))
	file.close()
