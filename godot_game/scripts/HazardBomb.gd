extends Node3D
class_name HazardBomb

## Boss/Enemy thrown arena bomb!
## Lands on the fighting lane with a glowing red blast-radius warning ring.
## Forces the player to space forward/back (MOVE_FORWARD/MOVE_BACK) or JUMP out before detonation!

var owner_fighter: Fighter = null
var target_fighter: Fighter = null
var target_x: float = 0.0
var start_pos: Vector3 = Vector3.ZERO
var flight_time: float = 0.42
var elapsed: float = 0.0
var fuse_time: float = 1.15
var blast_radius: float = 1.65
var damage: float = 24.0
var stress_dmg: float = 30.0
var landed: bool = false

var bomb_visual: Node3D
var warn_ring: MeshInstance3D
var warn_mat: StandardMaterial3D


func setup(p_owner: Fighter, p_target: Fighter, p_start: Vector3, p_target_x: float, p_damage: float = 24.0) -> void:
	owner_fighter = p_owner
	target_fighter = p_target
	start_pos = p_start
	target_x = clampf(p_target_x, Fighter.STAGE_MIN_X + 0.6, Fighter.STAGE_MAX_X - 0.6)
	damage = p_damage
	global_position = start_pos
	add_to_group("hazards")

	# Spinning Cyberpunk Gear Bomb (CC0 Hazard_Gear_Core.glb + orange core light)
	bomb_visual = null
	var glb_path := "res://assets_new/models/props/Hazard_Gear_Core.glb"
	if ResourceLoader.exists(glb_path):
		var packed := load(glb_path) as PackedScene
		if packed != null:
			bomb_visual = packed.instantiate() as Node3D
			bomb_visual.scale = Vector3.ONE * 1.45
			add_child(bomb_visual)
	if bomb_visual == null:
		var mi := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.24
		sph.height = 0.48
		mi.mesh = sph
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.14, 0.06, 0.08)
		bmat.emission_enabled = true
		bmat.emission = Color(1.0, 0.28, 0.08)
		bmat.emission_energy_multiplier = 3.2
		mi.material_override = bmat
		add_child(mi)
		bomb_visual = mi

	var core_light := OmniLight3D.new()
	core_light.light_color = Color(1.0, 0.42, 0.10)
	core_light.light_energy = 2.6
	core_light.omni_range = 3.2
	bomb_visual.add_child(core_light)

	# Ground blast-zone warning ring placed at target_x
	warn_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = blast_radius - 0.14
	torus.outer_radius = blast_radius
	warn_ring.mesh = torus
	warn_mat = StandardMaterial3D.new()
	warn_mat.albedo_color = Color(1.0, 0.30, 0.12, 0.22)
	warn_mat.emission_enabled = true
	warn_mat.emission = Color(1.0, 0.22, 0.08)
	warn_mat.emission_energy_multiplier = 1.2
	warn_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	warn_ring.material_override = warn_mat
	add_child(warn_ring)
	warn_ring.top_level = true
	warn_ring.global_position = Vector3(target_x, 0.05, 0.0)


func _process(delta: float) -> void:
	elapsed += delta
	if not landed:
		var t := clampf(elapsed / flight_time, 0.0, 1.0)
		var x := lerpf(start_pos.x, target_x, t)
		var y := lerpf(start_pos.y, 0.24, t) + sin(t * PI) * 2.4
		global_position = Vector3(x, y, 0.0)
		if t >= 1.0:
			landed = true
			elapsed = 0.0
	else:
		# Softly blink faster as detonation approaches
		var frac := clampf(elapsed / fuse_time, 0.0, 1.0)
		var pulse := 1.0 + sin(elapsed * (12.0 + frac * 35.0)) * 0.22
		bomb_visual.scale = Vector3.ONE * (1.45 * pulse)
		bomb_visual.rotation.y += delta * (4.0 + frac * 12.0)
		bomb_visual.rotation.z += delta * 2.5
		warn_mat.albedo_color.a = 0.20 + 0.26 * absf(sin(elapsed * (10.0 + frac * 28.0)))
		if elapsed >= fuse_time:
			_detonate()


func _detonate() -> void:
	SoundManager.play_bomb_explode()
	if is_instance_valid(warn_ring):
		warn_ring.queue_free()

	# Explosion visual burst
	if get_parent() != null:
		var blast := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = blast_radius * 0.65
		sph.height = blast_radius * 1.3
		blast.mesh = sph
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.55, 0.15, 0.9)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.35, 0.08)
		mat.emission_energy_multiplier = 6.5
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		blast.material_override = mat
		get_parent().add_child(blast)
		blast.global_position = Vector3(target_x, 0.65, 0.0)
		var tw := blast.create_tween()
		tw.set_parallel(true)
		tw.tween_property(blast, "scale", Vector3.ONE * 1.9, 0.28)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.28)
		tw.chain().tween_callback(blast.queue_free)

	# Hit check — jumping high (> 1.25m) or stepping outside blast_radius completely avoids the bomb!
	if target_fighter != null and is_instance_valid(target_fighter) and target_fighter.is_alive:
		var dx := absf(target_fighter.global_position.x - target_x)
		var high_jump := target_fighter.global_position.y > 1.25
		if dx <= blast_radius and not high_jump:
			var res := target_fighter.receive_hit(
				owner_fighter if owner_fighter != null else target_fighter,
				damage,
				"BOMB_BLAST",
				7.5,
				false, # blockable if still Calm (Tỉnh), but hurts Stress heavily!
				false,
				false,
				3.2,
				stress_dmg
			)
			if res["hit"] and target_fighter.team == "p1":
				TelemetryLogger.record_damage_taken(res["damage"])
	queue_free()


func _exit_tree() -> void:
	if is_instance_valid(warn_ring):
		warn_ring.queue_free()
