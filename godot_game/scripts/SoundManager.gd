extends Node

## Arcade Audio Engine for Quyền Vương Đường Phố (Godot 4.7).
## Features:
##   - 3 dedicated buses (Master -> Music / SFX / Ambience) + Master AudioEffectLimiter (-0.5 dB ceiling)
##   - Dual-player smooth BGM crossfade with Pause-safe Tween & per-track gain leveling
##   - Multi-clip random variation SFX banks (combat, UI, footsteps, landing)
##   - Clean _exit_tree() teardown freeing all AudioStream references (0 exit leaks)

const SAMPLE_RATE := 22050
const SFX_POOL_SIZE := 14
const BGM_GAIN_DB := {
	"menu": -10.5,
	"combat": -7.5,
	"boss": -8.2,
}

var sfx_players: Array[AudioStreamPlayer] = []
var sfx_idx: int = 0
var bgm_player: AudioStreamPlayer
var bgm_player_b: AudioStreamPlayer
var _active_bgm_slot: int = 0
var ambience_player: AudioStreamPlayer
var ambience_bed_player: AudioStreamPlayer
var _music_lpf_idx: int = -1
var _hover_last_msec: int = -1000

var sfx_banks: Dictionary = {}   # key -> Array[AudioStream]
var bgm_tracks: Dictionary = {}  # mode -> AudioStream
var current_bgm_mode: String = ""

var bus_volumes: Dictionary = {"Master": 1.0, "Music": 0.72, "SFX": 0.90, "Ambience": 0.75}
var is_muted: bool = false
var _duck_tween: Tween = null
var _bgm_fade_tween: Tween = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_audio_buses()

	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		p.volume_db = -3.0
		add_child(p)
		sfx_players.append(p)

	bgm_player = _create_bgm_player()
	bgm_player_b = _create_bgm_player()

	ambience_player = AudioStreamPlayer.new()
	ambience_player.bus = "Ambience"
	ambience_player.volume_db = -5.0
	add_child(ambience_player)

	ambience_bed_player = AudioStreamPlayer.new()
	ambience_bed_player.bus = "Ambience"
	ambience_bed_player.volume_db = -23.0
	add_child(ambience_bed_player)

	_load_audio_libraries()
	if ambience_bed_player != null and sfx_banks.has("cyber_ambience"):
		var bed_bank: Array = sfx_banks["cyber_ambience"]
		if not bed_bank.is_empty() and bed_bank[0] != null:
			ambience_bed_player.stream = bed_bank[0]
			ambience_bed_player.play()


func _create_bgm_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Music"
	p.volume_db = -10.5
	p.finished.connect(func():
		if p == _get_active_bgm_player() and current_bgm_mode != "" and bgm_tracks.has(current_bgm_mode) and p.stream != null:
			p.play()
	)
	add_child(p)
	return p


func _get_active_bgm_player() -> AudioStreamPlayer:
	return bgm_player if _active_bgm_slot == 0 else bgm_player_b


func _get_inactive_bgm_player() -> AudioStreamPlayer:
	return bgm_player_b if _active_bgm_slot == 0 else bgm_player


func _setup_audio_buses() -> void:
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx != -1:
		var has_limiter := false
		for i in range(AudioServer.get_bus_effect_count(master_idx)):
			if AudioServer.get_bus_effect(master_idx, i) is AudioEffectLimiter:
				has_limiter = true
				break
		if not has_limiter:
			var limiter := AudioEffectLimiter.new()
			limiter.ceiling_db = -0.5
			limiter.threshold_db = -2.0
			AudioServer.add_bus_effect(master_idx, limiter)

	for bname in ["Music", "SFX", "Ambience"]:
		if AudioServer.get_bus_index(bname) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bname)
			AudioServer.set_bus_send(idx, "Master")

	var music_idx := AudioServer.get_bus_index("Music")
	if music_idx != -1:
		var found_lpf := -1
		for i in range(AudioServer.get_bus_effect_count(music_idx)):
			if AudioServer.get_bus_effect(music_idx, i) is AudioEffectLowPassFilter:
				found_lpf = i
				break
		if found_lpf == -1:
			var lpf := AudioEffectLowPassFilter.new()
			lpf.cutoff_hz = 780.0
			lpf.resonance = 0.65
			AudioServer.add_bus_effect(music_idx, lpf)
			found_lpf = AudioServer.get_bus_effect_count(music_idx) - 1
		_music_lpf_idx = found_lpf
		AudioServer.set_bus_effect_enabled(music_idx, _music_lpf_idx, false)

	for bname in bus_volumes.keys():
		set_bus_volume(str(bname), float(bus_volumes[bname]))


func set_music_muffled(muffled: bool) -> void:
	var music_idx := AudioServer.get_bus_index("Music")
	if music_idx != -1 and _music_lpf_idx != -1 and _music_lpf_idx < AudioServer.get_bus_effect_count(music_idx):
		AudioServer.set_bus_effect_enabled(music_idx, _music_lpf_idx, muffled)


func set_bus_volume(bus_name: String, linear: float) -> void:
	var clamped := clampf(linear, 0.0, 1.0)
	bus_volumes[bus_name] = clamped
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var db := linear_to_db(maxf(clamped, 0.0001))
	AudioServer.set_bus_volume_db(idx, db)
	AudioServer.set_bus_mute(idx, clamped <= 0.001 or (bus_name == "Master" and is_muted))


func get_bus_volume(bus_name: String) -> float:
	return float(bus_volumes.get(bus_name, 1.0))


func toggle_mute() -> bool:
	is_muted = not is_muted
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx != -1:
		AudioServer.set_bus_mute(master_idx, is_muted or get_bus_volume("Master") <= 0.001)
	return is_muted


func duck_music(duration: float = 0.85, target_db: float = -18.0) -> void:
	var active := _get_active_bgm_player()
	if active == null or not active.playing:
		return
	if _duck_tween != null and is_instance_valid(_duck_tween):
		_duck_tween.kill()
	active.volume_db = target_db
	var restore_db: float = float(BGM_GAIN_DB.get(current_bgm_mode, -9.0))
	_duck_tween = create_tween()
	_duck_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_duck_tween.tween_interval(maxf(0.15, duration * 0.45))
	_duck_tween.tween_property(active, "volume_db", restore_db, maxf(0.25, duration * 0.55))


func _load_bank(paths: Array) -> Array[AudioStream]:
	var arr: Array[AudioStream] = []
	for p in paths:
		var path_str := str(p)
		if ResourceLoader.exists(path_str):
			var st := load(path_str) as AudioStream
			if st != null:
				arr.append(st)
	return arr


func _load_audio_libraries() -> void:
	var impact := "res://assets_new/audio/sfx_impact/"
	var iface := "res://assets_new/audio/sfx_interface/"
	var digi := "res://assets_new/audio/sfx_digital/"
	var comb := "res://assets_new/audio/sfx_combat/"

	sfx_banks["hit_light"] = _load_bank([
		impact + "impactPunch_medium_000.ogg",
		impact + "impactPunch_medium_001.ogg",
		impact + "impactPunch_medium_002.ogg",
		impact + "impactGeneric_light_000.ogg",
		impact + "impactGeneric_light_002.ogg",
	])
	sfx_banks["hit_heavy"] = _load_bank([
		impact + "impactPunch_heavy_000.ogg",
		impact + "impactPunch_heavy_001.ogg",
		impact + "impactPunch_heavy_002.ogg",
		comb + "oga_punch_montage.ogg",
		comb + "oga_hit.ogg",
	])
	sfx_banks["block"] = _load_bank([
		impact + "impactPlate_light_000.ogg",
		impact + "impactPlate_light_001.ogg",
		impact + "impactMetal_light_000.ogg",
		impact + "impactMetal_light_001.ogg",
	])
	sfx_banks["guard_break"] = _load_bank([
		impact + "impactGlass_heavy_000.ogg",
		impact + "impactGlass_heavy_001.ogg",
		impact + "impactGlass_heavy_002.ogg",
	])
	sfx_banks["parry"] = _load_bank([
		impact + "impactBell_heavy_000.ogg",
		impact + "impactBell_heavy_001.ogg",
	])
	sfx_banks["beam"] = _load_bank([
		digi + "laser1.ogg",
		digi + "laser2.ogg",
		digi + "laser3.ogg",
		digi + "laser5.ogg",
	])
	sfx_banks["bomb"] = _load_bank([
		digi + "lowRandom.ogg",
		impact + "impactSoft_heavy_000.ogg",
	])
	sfx_banks["ulti_beat"] = _load_bank([
		digi + "twoTone1.ogg",
		digi + "tone1.ogg",
	])
	sfx_banks["ulti_parry"] = _load_bank([
		digi + "powerUp6.ogg",
		digi + "threeTone2.ogg",
	])
	sfx_banks["round_bell"] = _load_bank([
		impact + "impactBell_heavy_002.ogg",
		impact + "impactBell_heavy_003.ogg",
	])
	sfx_banks["fight_horn"] = _load_bank([
		digi + "powerUp8.ogg",
		digi + "pepSound1.ogg",
	])
	sfx_banks["jump"] = _load_bank([
		digi + "phaseJump1.ogg",
		digi + "phaseJump2.ogg",
	])
	sfx_banks["duck"] = _load_bank([
		digi + "phaserDown1.ogg",
		digi + "lowDown.ogg",
	])
	sfx_banks["footstep"] = _load_bank([
		impact + "footstep_concrete_000.ogg",
		impact + "footstep_concrete_001.ogg",
		impact + "footstep_concrete_002.ogg",
		impact + "footstep_concrete_003.ogg",
		impact + "footstep_concrete_004.ogg",
	])
	sfx_banks["land"] = _load_bank([
		impact + "footstep_concrete_002.ogg",
		impact + "footstep_concrete_004.ogg",
	])
	sfx_banks["ui_click"] = _load_bank([
		iface + "click_001.ogg",
		iface + "click_002.ogg",
		iface + "click_003.ogg",
	])
	sfx_banks["ui_confirm"] = _load_bank([
		iface + "confirmation_001.ogg",
		iface + "confirmation_002.ogg",
	])
	sfx_banks["ui_back"] = _load_bank([
		iface + "back_001.ogg",
		iface + "back_002.ogg",
	])

	sfx_banks["ui_hover"] = _load_bank([
		iface + "tick_001.ogg",
		iface + "tick_002.ogg",
		iface + "click_004.ogg",
	])
	sfx_banks["windup_charge"] = _load_bank([
		digi + "tone1.ogg",
		digi + "twoTone1.ogg",
	])
	sfx_banks["victory_fanfare"] = _load_bank([
		digi + "powerUp8.ogg",
		digi + "threeTone2.ogg",
	])
	sfx_banks["defeat_stinger"] = _load_bank([
		digi + "phaserDown1.ogg",
		digi + "lowDown.ogg",
	])

	sfx_banks["whoosh"] = [_synth_whoosh(0.12)]
	sfx_banks["ko"] = [_synth_explosion(0.62)]
	sfx_banks["crowd_cheer"] = [_synth_crowd_cheer(0.90)]
	sfx_banks["cyber_ambience"] = [_synth_cyber_ambience(3.0)]
	if (sfx_banks["bomb"] as Array).is_empty():
		sfx_banks["bomb"] = [_synth_explosion(0.45)]
	if (sfx_banks["footstep"] as Array).is_empty():
		sfx_banks["footstep"] = sfx_banks["whoosh"]
	if (sfx_banks["land"] as Array).is_empty():
		sfx_banks["land"] = sfx_banks["hit_light"]

	var bgm_paths := {
		"menu": "res://assets_new/audio/bgm/Cyberpunk_Moonlight_Sonata_v2.ogg",
		"combat": "res://assets_new/audio/bgm/Battle_Theme_A.ogg",
		"boss": "res://assets_new/audio/bgm/Epic_Boss_Battle.ogg",
	}
	for mode in bgm_paths.keys():
		var path_str: String = str(bgm_paths[mode])
		if ResourceLoader.exists(path_str):
			var st := load(path_str) as AudioStream
			if st != null:
				if st is AudioStreamOggVorbis:
					(st as AudioStreamOggVorbis).loop = true
				bgm_tracks[mode] = st


func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var n := samples.size()
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var s := clampf(samples[i], -0.98, 0.98)
		data.encode_s16(i * 2, int(roundf(s * 32767.0)))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav


func _synth_whoosh(dur: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var prev := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / dur
		var env := sin(u * PI)
		var raw := randf_range(-1.0, 1.0)
		prev = lerpf(prev, raw, clampf(0.10 + u * 0.35, 0.05, 0.5))
		buf[i] = (raw - prev) * 0.55 * env
	return _make_wav(buf)


func _synth_explosion(dur: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / dur
		phase += TAU * lerpf(115.0, 26.0, u) / float(SAMPLE_RATE)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.14)
		buf[i] = clampf((sin(phase) * 0.70 + lp * 0.85) * exp(-5.0 * t), -0.95, 0.95)
	return _make_wav(buf)


func _synth_crowd_cheer(dur: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var prev_lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / dur
		var env := sin(clampf(u, 0.0, 1.0) * PI)
		var swell := 0.72 + 0.28 * sin(t * 22.0)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.22)
		var hp := lp - prev_lp
		prev_lp = lerpf(prev_lp, lp, 0.18)
		var chord := 0.12 * sin(TAU * 330.0 * t) + 0.08 * sin(TAU * 440.0 * t)
		buf[i] = clampf((hp * 1.15 + chord) * env * swell * 0.65, -0.92, 0.92)
	return _make_wav(buf)


func _synth_cyber_ambience(dur: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.06)
		var hum := 0.14 * sin(TAU * 55.0 * t) + 0.08 * sin(TAU * 110.0 * t)
		buf[i] = clampf((lp * 0.42 + hum) * 0.45, -0.85, 0.85)
	var wav := _make_wav(buf)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	return wav


func play_sfx(key: String, vol_db: float = -3.0, pitch: float = 1.0) -> void:
	if not sfx_banks.has(key) or sfx_players.is_empty():
		return
	var bank: Array = sfx_banks[key]
	if bank.is_empty():
		return
	var st: AudioStream = bank[randi() % bank.size()]
	if st == null:
		return
	var p := sfx_players[sfx_idx]
	sfx_idx = (sfx_idx + 1) % sfx_players.size()
	p.stream = st
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.play()


func play_bgm(mode: String, fade_sec: float = 0.65) -> void:
	var key := mode if bgm_tracks.has(mode) else ("combat" if mode == "boss" and bgm_tracks.has("combat") else "menu")
	var current_player := _get_active_bgm_player()
	if current_bgm_mode == key and current_player != null and current_player.playing:
		return
	if not bgm_tracks.has(key):
		return

	var target_db: float = float(BGM_GAIN_DB.get(key, -9.0))
	var had_playing := current_player != null and current_player.playing
	current_bgm_mode = key

	if _bgm_fade_tween != null and is_instance_valid(_bgm_fade_tween):
		_bgm_fade_tween.kill()

	if not had_playing or fade_sec <= 0.05:
		if current_player != null:
			current_player.stream = bgm_tracks[key]
			current_player.volume_db = target_db
			current_player.play()
		return

	var old_player := current_player
	var new_player := _get_inactive_bgm_player()
	if new_player != null and is_instance_valid(new_player):
		new_player.stop()
		new_player.stream = null
	_active_bgm_slot = 1 - _active_bgm_slot

	new_player.stream = bgm_tracks[key]
	new_player.volume_db = -32.0
	new_player.play()

	_bgm_fade_tween = create_tween()
	_bgm_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_bgm_fade_tween.set_parallel(true)
	_bgm_fade_tween.tween_property(new_player, "volume_db", target_db, fade_sec)
	_bgm_fade_tween.tween_property(old_player, "volume_db", -40.0, fade_sec)
	_bgm_fade_tween.chain().tween_callback(func():
		if is_instance_valid(old_player):
			old_player.stop()
			old_player.stream = null
	)


func play_hit_light() -> void:
	play_sfx("hit_light", -2.5, randf_range(0.92, 1.09))


func play_hit_heavy() -> void:
	play_sfx("hit_heavy", -1.0, randf_range(0.92, 1.06))


func play_block() -> void:
	play_sfx("block", -3.0, randf_range(0.94, 1.08))


func play_parry() -> void:
	play_sfx("parry", -0.5, randf_range(0.98, 1.05))


func play_guard_break() -> void:
	play_sfx("guard_break", 0.0, randf_range(0.95, 1.04))


func play_whoosh() -> void:
	play_sfx("whoosh", -9.0, randf_range(0.90, 1.14))


func play_beam() -> void:
	play_sfx("beam", -2.0, randf_range(0.96, 1.05))


func play_bomb_explode() -> void:
	play_sfx("bomb", -0.5, randf_range(0.90, 1.04))


func play_ulti_beat() -> void:
	play_sfx("ulti_beat", -4.0, 1.0)


func play_ulti_parry() -> void:
	play_sfx("ulti_parry", -0.5, 1.0)


func play_round_bell() -> void:
	play_sfx("round_bell", -1.5, 1.0)


func play_fight_horn() -> void:
	play_sfx("fight_horn", -1.5, 1.0)


func play_ko() -> void:
	play_sfx("ko", 0.5, 0.90)


func play_jump() -> void:
	play_sfx("jump", -6.5, randf_range(0.95, 1.08))


func play_duck() -> void:
	play_sfx("duck", -7.0, randf_range(0.95, 1.06))


func play_footstep() -> void:
	play_sfx("footstep", -13.0, randf_range(0.90, 1.12))


func play_land() -> void:
	play_sfx("land", -8.5, randf_range(0.84, 0.96))


func play_crowd_cheer(intensity: float = 1.0) -> void:
	if not sfx_banks.has("crowd_cheer"):
		return
	var bank: Array = sfx_banks["crowd_cheer"]
	if bank.is_empty():
		return
	ambience_player.stream = bank[0]
	ambience_player.volume_db = clampf(-7.5 + intensity * 2.8, -8.5, -1.5)
	ambience_player.pitch_scale = randf_range(0.95, 1.06)
	ambience_player.play()


func play_ui_click() -> void:
	play_sfx("ui_click", -5.5, randf_range(0.96, 1.05))


func play_ui_confirm() -> void:
	play_sfx("ui_confirm", -4.0, 1.0)


func play_ui_hover() -> void:
	var now := Time.get_ticks_msec()
	if now - _hover_last_msec < 40:
		return
	_hover_last_msec = now
	play_sfx("ui_hover", -12.0, 1.18)


func play_windup_charge(beat_idx: int, _total_beats: int = 4) -> void:
	play_sfx("windup_charge", -9.5, clampf(0.85 + 0.14 * float(beat_idx), 0.85, 1.50))


func play_victory_fanfare() -> void:
	duck_music(1.2)
	play_sfx("victory_fanfare", -1.5, 1.0)


func play_defeat_stinger() -> void:
	duck_music(1.2)
	play_sfx("defeat_stinger", -2.0, 0.92)


func play_ui_back() -> void:
	play_sfx("ui_back", -5.0, 1.0)


func shutdown_audio() -> void:
	var had_active := false
	current_bgm_mode = ""
	if _duck_tween != null and is_instance_valid(_duck_tween):
		_duck_tween.kill()
	_duck_tween = null
	if _bgm_fade_tween != null and is_instance_valid(_bgm_fade_tween):
		_bgm_fade_tween.kill()
	_bgm_fade_tween = null
	for p in [bgm_player, bgm_player_b, ambience_player, ambience_bed_player]:
		if p != null and is_instance_valid(p):
			if p.playing:
				had_active = true
			p.stop()
			p.stream = null
	for p in sfx_players:
		if p != null and is_instance_valid(p):
			if p.playing:
				had_active = true
			p.stop()
			p.stream = null
	bgm_tracks.clear()
	sfx_banks.clear()
	if had_active:
		OS.delay_msec(45)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		shutdown_audio()


func _exit_tree() -> void:
	shutdown_audio()
