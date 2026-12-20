extends Node

const MAIN_SCENE_PATH := "res://scenes/Main.tscn"
const DesignTokens = preload("res://scripts/UIDesignTokens.gd")


func _ready() -> void:
	await _run_smoke_suite()


func _fail(msg: String) -> void:
	printerr("[HeadlessSmokeTest] FAIL: ", msg)
	get_tree().quit(1)


func _run_smoke_suite() -> void:
	if not ResourceLoader.exists(MAIN_SCENE_PATH):
		_fail("Main.tscn missing")
		return

	var packed := load(MAIN_SCENE_PATH) as PackedScene
	if packed == null:
		_fail("Failed to load Main.tscn")
		return

	var main := packed.instantiate()
	add_child(main)
	await get_tree().process_frame

	if main.arena_builder == null or main.hud == null:
		_fail("Main missing arena_builder or hud")
		return

	for match_idx in range(4):
		main._on_start_mode("STORY", match_idx, "Hero_Punk_Male", "Boss_Suit_Male", "")
		await get_tree().process_frame

		if main.p1 == null or not is_instance_valid(main.p1):
			_fail("P1 invalid on match %d" % match_idx)
			return
		if main.p2 == null or not is_instance_valid(main.p2):
			_fail("P2 invalid on match %d" % match_idx)
			return
		if main.arena_builder.current_arena_root == null:
			_fail("Arena root null on match %d" % match_idx)
			return
		if not main.p1.animator.has_real_clips() or not main.p2.animator.has_real_clips():
			_fail("Missing real GLB animation clips on match %d (p1=%s, p2=%s)" % [
				match_idx, main.p1.animator.has_real_clips(), main.p2.animator.has_real_clips()
			])
			return

		main._on_story_continue()
		main.p1.input_enabled = true
		main.p2.input_enabled = true
		main.p1.energy = 100.0

		for act in ["MOVE_FORWARD", "PUNCH", "KICK", "JUMP", "BLOCK", "SPECIAL_BEAM"]:
			main.p1.perform_action(act, false)
			for _f in range(5):
				await get_tree().physics_frame

		SoundManager.play_footstep()
		SoundManager.play_land()
		SoundManager.play_ui_hover()
		SoundManager.play_windup_charge(2, 4)
		SoundManager.duck_music(0.25)
		main.arena_builder.set_drama_mood(1)
		main.arena_builder.set_drama_mood(2)
		main.arena_builder.set_drama_mood(0)

		print("[HeadlessSmokeTest] Stage %d (%s) OK | P1 HP=%.1f | P2 HP=%.1f" % [
			match_idx + 1,
			str(main.arena_builder.last_stage_plan.get("theme", "")),
			main.p1.hp,
			main.p2.hp,
		])

	SoundManager.set_music_muffled(true)
	await get_tree().process_frame
	SoundManager.set_music_muffled(false)
	SoundManager.play_victory_fanfare()

	var dummy_summary := {
		"control_mode": "HEADLESS_CI",
		"duration_sec": 4.2,
		"max_combo": 3,
		"perfect_parries": 1,
		"guard_breaks": 1,
		"damage_dealt": 120,
		"damage_taken": 20,
		"cv_actions": 0,
		"kb_actions": 12,
		"avg_cv_latency_ms": 0.0,
		"avg_cv_fps": 0.0,
	}
	main.hud.show_upgrade(dummy_summary)
	await get_tree().process_frame
	main.hud.show_end("SMOKE TEST COMPLETE", DesignTokens.COL_GOLD, dummy_summary)
	await get_tree().process_frame
	main._on_return_menu()
	await get_tree().process_frame

	main.queue_free()
	SoundManager.shutdown_audio()
	await get_tree().create_timer(0.12).timeout
	print("[HeadlessSmokeTest] ALL CHECKS PASSED!")
	get_tree().quit(0)
