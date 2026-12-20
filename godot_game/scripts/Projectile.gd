extends Node3D
class_name EnergyProjectile

## Ultraman Spacium Beam (Tia Điện Quang) 3D horizontal energy ray!
## Shoots a blazing white-cyan plasma beam + crackling rings along X axis.
## Can be JUMPED over, DUCKED under, BLOCKED, or CLASHED with an enemy beam!

var owner_fighter: Fighter = null
var target_fighter: Fighter = null
var dir_x: float = 1.0
var speed: float = 13.5
var damage: float = 46.0
var armor_pierce: bool = false
var life: float = 1.4
var color: Color = Color(0.25, 0.90, 1.0)
var beam_core: MeshInstance3D
var beam_glow: MeshInstance3D
var ring_node: MeshInstance3D


func setup(p_owner: Fighter, p_target: Fighter, p_dir_x: float, p_damage: float, p_color: Color, p_pierce: bool = false) -> void:
	owner_fighter = p_owner
	target_fighter = p_target
	dir_x = signf(p_dir_x)
	if dir_x == 0.0:
		dir_x = 1.0
	damage = p_damage
	armor_pierce = p_pierce
	color = p_color
	add_to_group("projectiles")

	# Elongated Ultraman Spacium Laser Core (horizontal cylinder along X)
	beam_core = MeshInstance3D.new()
	var core_cyl := CylinderMesh.new()
	core_cyl.top_radius = 0.16
	core_cyl.bottom_radius = 0.16
	core_cyl.height = 2.4
	beam_core.mesh = core_cyl
	beam_core.rotation_degrees = Vector3(0, 0, 90)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.95, 0.99, 1.0)
	cmat.emission_enabled = true
	cmat.emission = Color(0.85, 0.98, 1.0)
	cmat.emission_energy_multiplier = 7.0
	beam_core.material_override = cmat
	add_child(beam_core)

	# Outer colored electric aura sheath
	beam_glow = MeshInstance3D.new()
	var glow_cyl := CylinderMesh.new()
	glow_cyl.top_radius = 0.34
	glow_cyl.bottom_radius = 0.34
	glow_cyl.height = 2.7
	beam_glow.mesh = glow_cyl
	beam_glow.rotation_degrees = Vector3(0, 0, 90)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(color.r, color.g, color.b, 0.45)
	gmat.emission_enabled = true
	gmat.emission = color
	gmat.emission_energy_multiplier = 5.0
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_glow.material_override = gmat
	add_child(beam_glow)

	# Front crackling plasma ring
	ring_node = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.36
	torus.outer_radius = 0.48
	ring_node.mesh = torus
	ring_node.rotation_degrees = Vector3(0, 0, 90)
	ring_node.position = Vector3(dir_x * 1.1, 0, 0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = color
	rmat.emission_enabled = true
	rmat.emission = color
	rmat.emission_energy_multiplier = 5.5
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_node.material_override = rmat
	add_child(ring_node)

	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 6.0
	light.omni_range = 7.0
	add_child(light)


func _process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return

	global_position.x += dir_x * speed * delta
	ring_node.rotation.x += delta * 20.0
	var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.045) * 0.18
	beam_glow.scale = Vector3(pulse, 1.0, pulse)

	# Clash with opposing Spacium Beam!
	for node in get_tree().get_nodes_in_group("projectiles"):
		if node == self or not is_instance_valid(node):
			continue
		var other := node as EnergyProjectile
		if other != null and other.owner_fighter != owner_fighter:
			if absf(global_position.x - other.global_position.x) < 1.3:
				if owner_fighter != null and is_instance_valid(owner_fighter):
					owner_fighter.spawn_burst_vfx(Color(1.0, 0.96, 0.55), 1.9)
				other.queue_free()
				queue_free()
				return

	# Check hit on opponent (jumping high OR ducking cleanly dodges the Spacium Beam!)
	# IMPORTANT BOSS RULE: If an AI opponent is still CALM (Tỉnh -> can_block() == true),
	# they can react & auto-block the full-map Spacium Beam (draining their Stress bar instead of full HP!).
	# Once their Stress bar is empty (stress_broken == true), they CANNOT block -> FULL DAMAGE!
	if target_fighter != null and is_instance_valid(target_fighter) and target_fighter.is_alive:
		var dx := absf(target_fighter.global_position.x - global_position.x)
		var jumped_over := target_fighter.global_position.y > 1.05
		if dx < 1.15 and not jumped_over:
			if not armor_pierce and target_fighter is EnemyAI and target_fighter.can_block() and target_fighter.action_lock_timer <= 0.15:
				target_fighter.is_blocking = true
				target_fighter.block_start_sec = -10.0 # Normal guard, not perfect parry
				target_fighter.animator.play("BLOCK", 0.40)

			var res := target_fighter.receive_hit(
				owner_fighter,
				damage,
				"SPECIAL_BEAM",
				9.2,
				armor_pierce,
				true, # high beam -> DUCK dodges cleanly!
				armor_pierce,
				0.0,
				32.0  # Heavy Stress drain on blocked beam!
			)
			if res["dodged"]:
				return
			if res["hit"] and owner_fighter != null:
				if owner_fighter.team == "p1":
					TelemetryLogger.record_damage_dealt(res["damage"])
				elif target_fighter.team == "p1":
					TelemetryLogger.record_damage_taken(res["damage"])
				owner_fighter.hit_landed.emit(owner_fighter, target_fighter, res["damage"], "SPECIAL_BEAM", true, res["guard_broken"])
			queue_free()
