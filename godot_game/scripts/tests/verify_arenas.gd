extends SceneTree

const ArenaBuilderScript = preload("res://scripts/ArenaBuilder.gd")
const THEMES := [
	"harbor_night",
	"industrial_crossroads",
	"underground_clinic",
	"grand_boulevard",
]


func _initialize() -> void:
	await _run_checks()


func _run_checks() -> void:
	var builder = ArenaBuilderScript.new()
	root.add_child(builder)

	var total_plans := 0
	for theme in THEMES:
		# 1. Determinism & seed variation checks
		var p1: Dictionary = builder.generate_stage_plan(theme, 1009)
		var p2: Dictionary = builder.generate_stage_plan(theme, 1009)
		var fp1: String = builder.get_plan_fingerprint(p1)
		var fp2: String = builder.get_plan_fingerprint(p2)
		if fp1 != fp2:
			printerr("FAIL [%s]: non-deterministic plan for seed 1009" % theme)
			quit(1)
			return

		var p_alt: Dictionary = builder.generate_stage_plan(theme, 2018)
		var fp_alt: String = builder.get_plan_fingerprint(p_alt)
		if fp1 == fp_alt:
			printerr("FAIL [%s]: seed 1009 and 2018 produced identical plans" % theme)
			quit(1)
			return

		# 2. Seed sweep across 12 seeds per theme
		for i in range(12):
			var s := (i + 1) * 1009
			var plan: Dictionary = builder.generate_stage_plan(theme, s)
			var errs: PackedStringArray = builder.validate_stage_plan(plan)
			if not errs.is_empty():
				printerr("FAIL [%s seed=%d]: %s" % [theme, s, ", ".join(errs)])
				quit(1)
				return
			total_plans += 1

		# 3. Decorative wear invariant check (wear ON vs wear OFF)
		builder.enable_environment_wear = true
		builder.build_stage(theme, 1009)
		await process_frame
		builder.set_drama_mood(1)
		builder.set_drama_mood(2)
		builder.set_drama_mood(0)
		var stats_on := _collect_arena_stats(builder.current_arena_root)

		builder.enable_environment_wear = false
		builder.build_stage(theme, 1009)
		await process_frame
		var stats_off := _collect_arena_stats(builder.current_arena_root)

		if stats_on["colliders"] != stats_off["colliders"]:
			printerr("FAIL [%s]: collider count changed with wear (%d vs %d)" % [theme, stats_on["colliders"], stats_off["colliders"]])
			quit(1)
			return
		if stats_on["lights"] != stats_off["lights"]:
			printerr("FAIL [%s]: light count changed with wear (%d vs %d)" % [theme, stats_on["lights"], stats_off["lights"]])
			quit(1)
			return
		if stats_on["crowd"] != stats_off["crowd"]:
			printerr("FAIL [%s]: crowd NPC count changed with wear (%d vs %d)" % [theme, stats_on["crowd"], stats_off["crowd"]])
			quit(1)
			return
		if stats_on["wear"] <= 0 or stats_off["wear"] != 0:
			printerr("FAIL [%s]: unexpected wear count (on=%d, off=%d)" % [theme, stats_on["wear"], stats_off["wear"]])
			quit(1)
			return
		if stats_on["colliders"] < 3:
			printerr("FAIL [%s]: missing floor or boundary wall colliders (%d)" % [theme, stats_on["colliders"]])
			quit(1)
			return

		print("PASS [%s]: 12 seeds valid, wear invariant OK (colliders=%d, lights=%d, crowd=%d, wear=%d)" % [
			theme, stats_on["colliders"], stats_on["lights"], stats_on["crowd"], stats_on["wear"]
		])

	builder.free()
	await process_frame
	print("ALL ARENA CHECKS PASSED (%d plans verified across %d themes)" % [total_plans, THEMES.size()])
	quit(0)


func _collect_arena_stats(arena_root: Node3D) -> Dictionary:
	var counts := {"colliders": 0, "lights": 0, "crowd": 0, "wear": 0}
	if arena_root == null:
		return counts
	var crowd_node := arena_root.get_node_or_null("CheeringCrowd")
	if crowd_node != null:
		counts["crowd"] = crowd_node.get_child_count()
	var wear_node := arena_root.get_node_or_null("DecorativeWear")
	if wear_node != null:
		counts["wear"] = wear_node.get_child_count()
	_walk_counts(arena_root, counts)
	return counts


func _walk_counts(node: Node, counts: Dictionary) -> void:
	if node is CollisionShape3D:
		counts["colliders"] = int(counts["colliders"]) + 1
	elif node is Light3D:
		counts["lights"] = int(counts["lights"]) + 1
	for ch in node.get_children():
		_walk_counts(ch, counts)
