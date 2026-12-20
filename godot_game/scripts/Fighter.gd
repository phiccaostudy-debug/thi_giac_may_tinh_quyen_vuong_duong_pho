extends CharacterBody3D
class_name Fighter

## 2.5D Street Fighter 1v1 Combatant with:
##   - STRESS / COMPOSURE SYSTEM (Thanh Stress cho cả Boss/Quái và Người Chơi!):
##       * Khi còn thanh Stress (TỈNH / stress_hp > 0): có thể vừa ĐÁNH vừa THỦ (và Boss tỉnh có thể thủ cả Tia Điện Quang toàn map!).
##       * Khi hết thanh Stress (VỠ STRESS / stress_broken = true): VẪN CÓ THỂ TẤN CÔNG nhưng KHÔNG THỂ THỦ trong 6.5 giây!
##   - Spacing-first hitboxes & visible attack reach strips on the arena floor!
##   - Full 3D BoneAttachment3D martial-arts outfits, Hit-Stop, Perfect Parry, Jump & Ultraman Beam.

signal hp_changed(current_hp: float, max_hp: float)
signal energy_changed(current_energy: float, max_energy: float)
signal stress_changed(current_stress: float, max_stress: float, is_broken: bool)
signal stamina_changed(current_stamina: float, max_stamina: float)
signal died(fighter: Fighter)
signal hit_landed(attacker: Fighter, target: Fighter, damage: float, attack_code: String, is_crit: bool, guard_broken: bool)
signal parried_attack(defender: Fighter, attacker: Fighter)
signal callout_triggered(text: String, color: Color)
signal hitstop_requested(duration: float)

const GRAVITY := 28.0
const STAGE_MIN_X := -7.0
const STAGE_MAX_X := 7.0
const MIN_FIGHTER_SEP := 1.25
const STRESS_BROKEN_DURATION := 6.5

var fighter_name: String = "Fighter"
var fighter_title: String = ""
var team: String = "p1" # "p1" or "p2"
var opponent: Fighter = null
var facing_dir: float = 1.0 # +1 faces right (+X), -1 faces left (-X)

var max_hp: float = 180.0
var hp: float = 180.0
var max_energy: float = 100.0
var energy: float = 40.0

# STAMINA SYSTEM (Moving is FREE normally; when DEBUFFED by Boss 3/4, moving ALSO costs Stamina!)
var max_stamina: float = 100.0
var stamina: float = 100.0
var stamina_regen_delay: float = 0.0
var move_stamina_debuff_timer: float = 0.0

# STRESS / COMPOSURE SYSTEM
var max_stress: float = 100.0
var stress_hp: float = 100.0        # 100 = hoàn toàn tỉnh; 0 = vỡ stress!
var stress_broken: bool = false     # true = KHÔNG THỂ THỦ, nhưng VẪN TẤN CÔNG ĐƯỢC!
var stress_broken_timer: float = 0.0

var base_atk: float = 1.0
var move_speed: float = 5.4
var projectile_color: Color = Color(0.25, 0.90, 1.0)

var is_alive: bool = true
var is_blocking: bool = false
var is_ducking: bool = false
var block_start_sec: float = -10.0
var invuln_timer: float = 0.0
var action_lock_timer: float = 0.0
var stun_timer: float = 0.0
var stress_regen_delay: float = 0.0
var input_enabled: bool = false

var model_holder: Node3D
var model_scale: float = 1.0
var model_instance: Node3D
var _squash_tween: Tween = null
var was_on_floor: bool = true
var _step_sfx_timer: float = 0.0
var animator: FighterAnimator
var shield_mesh: MeshInstance3D
var broken_aura_mesh: MeshInstance3D
var debuff_aura_mesh: MeshInstance3D
var telegraph_ring: MeshInstance3D
var telegraph_mat: StandardMaterial3D
var range_preview_mesh: MeshInstance3D
var range_preview_mat: StandardMaterial3D
var contact_shadow: MeshInstance3D
var _contact_shadow_mat: StandardMaterial3D
var intent_label_3d: Label3D


func setup_fighter(
	p_name: String,
	p_title: String,
	p_team: String,
	model_name: String,
	p_max_hp: float,
	p_atk: float,
	p_scale: float = 1.0,
	outfit_palette: Dictionary = {},
	p_max_stress: float = 100.0
) -> void:
	fighter_name = p_name
	fighter_title = p_title
	team = p_team
	max_hp = p_max_hp
	hp = p_max_hp
	max_stress = p_max_stress
	stress_hp = p_max_stress
	stress_broken = false
	stress_broken_timer = 0.0
	base_atk = p_atk
	is_alive = true
	collision_layer = 2
	collision_mask = 1
	projectile_color = outfit_palette.get("accent", Color(0.25, 0.90, 1.0))

	# Collision capsule
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.40 * p_scale
	cap.height = 1.80 * p_scale
	col.shape = cap
	col.position = Vector3(0, 0.90 * p_scale, 0)
	add_child(col)

	# Visual model + full martial-arts outfit
	model_scale = p_scale
	model_holder = Node3D.new()
	model_holder.scale = Vector3.ONE * p_scale
	add_child(model_holder)

	var glb_path := "res://assets_new/models/characters/%s.glb" % model_name
	if ResourceLoader.exists(glb_path):
		var packed := load(glb_path) as PackedScene
		if packed != null:
			model_instance = packed.instantiate()
			model_holder.add_child(model_instance)

	animator = FighterAnimator.new()
	add_child(animator)
	if model_instance != null:
		animator.bind_to_model(model_instance)
	animator.play("IDLE")

	# Guard shield VFX bubble (cyan when calm & blocking)
	shield_mesh = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.96 * p_scale
	sph.height = 1.92 * p_scale
	shield_mesh.mesh = sph
	var smat := StandardMaterial3D.new()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color(0.18, 0.78, 1.0, 0.30)
	smat.emission_enabled = true
	smat.emission = Color(0.22, 0.85, 1.0)
	smat.emission_energy_multiplier = 1.8
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	shield_mesh.material_override = smat
	shield_mesh.position = Vector3(0, 1.05 * p_scale, 0)
	shield_mesh.visible = false
	add_child(shield_mesh)

	# Stress-Broken floor aura (pulsing crimson-purple ring: CANNOT BLOCK!)
	broken_aura_mesh = MeshInstance3D.new()
	var btorus := TorusMesh.new()
	btorus.inner_radius = 0.62 * p_scale
	btorus.outer_radius = 0.82 * p_scale
	broken_aura_mesh.mesh = btorus
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(1.0, 0.15, 0.55, 0.75)
	bmat.emission_enabled = true
	bmat.emission = Color(1.0, 0.12, 0.52)
	bmat.emission_energy_multiplier = 3.5
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	broken_aura_mesh.material_override = bmat
	broken_aura_mesh.position = Vector3(0, 0.08, 0)
	broken_aura_mesh.visible = false
	add_child(broken_aura_mesh)

	# Toxic Stamina-Drain Debuff aura (pulsing violet-green ring when moving costs stamina!)
	debuff_aura_mesh = MeshInstance3D.new()
	var dtorus := TorusMesh.new()
	dtorus.inner_radius = 0.45 * p_scale
	dtorus.outer_radius = 0.60 * p_scale
	debuff_aura_mesh.mesh = dtorus
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.68, 0.18, 1.0, 0.80)
	dmat.emission_enabled = true
	dmat.emission = Color(0.62, 0.15, 1.0)
	dmat.emission_energy_multiplier = 3.8
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	debuff_aura_mesh.material_override = dmat
	debuff_aura_mesh.position = Vector3(0, 0.14, 0)
	debuff_aura_mesh.visible = false
	add_child(debuff_aura_mesh)

	# Windup / Feint / Real-strike telegraph ring on floor
	telegraph_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.72 * p_scale
	torus.outer_radius = 0.94 * p_scale
	telegraph_ring.mesh = torus
	telegraph_mat = StandardMaterial3D.new()
	telegraph_mat.albedo_color = Color(1.0, 0.18, 0.12, 0.88)
	telegraph_mat.emission_enabled = true
	telegraph_mat.emission = Color(1.0, 0.22, 0.10)
	telegraph_mat.emission_energy_multiplier = 3.5
	telegraph_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	telegraph_ring.material_override = telegraph_mat
	telegraph_ring.position = Vector3(0, 0.06, 0)
	telegraph_ring.visible = false
	add_child(telegraph_ring)

	# Attack reach indicator strip on ground (teaches player exact spacing!)
	range_preview_mesh = MeshInstance3D.new()
	var rbox := BoxMesh.new()
	rbox.size = Vector3(1.0, 0.04, 0.85)
	range_preview_mesh.mesh = rbox
	range_preview_mat = StandardMaterial3D.new()
	range_preview_mat.albedo_color = Color(1.0, 0.25, 0.15, 0.55)
	range_preview_mat.emission_enabled = true
	range_preview_mat.emission = Color(1.0, 0.25, 0.12)
	range_preview_mat.emission_energy_multiplier = 3.2
	range_preview_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	range_preview_mesh.material_override = range_preview_mat
	range_preview_mesh.visible = false
	add_child(range_preview_mesh)
	range_preview_mesh.top_level = true

	# Crisp grounded contact shadow disc (scales dynamically with jump height)
	contact_shadow = MeshInstance3D.new()
	var cdisc := CylinderMesh.new()
	cdisc.top_radius = 0.54 * p_scale
	cdisc.bottom_radius = 0.56 * p_scale
	cdisc.height = 0.004
	cdisc.radial_segments = 20
	contact_shadow.mesh = cdisc
	contact_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_contact_shadow_mat = StandardMaterial3D.new()
	_contact_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_contact_shadow_mat.albedo_color = Color(0.01, 0.015, 0.03, 0.52)
	_contact_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	contact_shadow.material_override = _contact_shadow_mat
	add_child(contact_shadow)
	contact_shadow.top_level = true
	contact_shadow.global_position = Vector3(global_position.x, 0.016, 0.0)

	# Clean 3D overhead Intent & Windup Beat Placeholder (floating above Boss's head, 1..4 beats max!)
	intent_label_3d = Label3D.new()
	intent_label_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	intent_label_3d.no_depth_test = true
	intent_label_3d.font_size = 42
	intent_label_3d.outline_size = 10
	intent_label_3d.outline_modulate = Color(0.04, 0.05, 0.08, 0.95)
	intent_label_3d.pixel_size = 0.0068
	intent_label_3d.position = Vector3(0, 2.48 * p_scale, 0)
	intent_label_3d.visible = false
	add_child(intent_label_3d)


func reset_for_round(spawn_x: float, p_facing: float, keep_energy: bool = true) -> void:
	global_position = Vector3(spawn_x, 0.0, 0.0)
	velocity = Vector3.ZERO
	facing_dir = signf(p_facing)
	rotation.y = PI * 0.5 if facing_dir > 0.0 else -PI * 0.5
	hp = max_hp
	stress_hp = max_stress
	stress_broken = false
	stress_broken_timer = 0.0
	stamina = max_stamina
	stamina_regen_delay = 0.0
	move_stamina_debuff_timer = 0.0
	if debuff_aura_mesh != null:
		debuff_aura_mesh.visible = false
	if not keep_energy:
		energy = 40.0
	is_alive = true
	is_blocking = false
	is_ducking = false
	invuln_timer = 0.0
	action_lock_timer = 0.0
	stun_timer = 0.0
	hide_telegraphs()
	if animator != null:
		animator.play("IDLE")
	hp_changed.emit(hp, max_hp)
	energy_changed.emit(energy, max_energy)
	stress_changed.emit(stress_hp, max_stress, false)
	stamina_changed.emit(stamina, max_stamina)


func spend_stamina(cost: float) -> bool:
	if stamina < cost:
		return false
	stamina = maxf(0.0, stamina - cost)
	stamina_regen_delay = 0.72
	stamina_changed.emit(stamina, max_stamina)
	return true


func apply_move_stamina_debuff(duration: float = 6.5) -> void:
	if not is_alive:
		return
	var eff_dur := duration * (GameState.get_debuff_resist_mult() if team == "p1" else 1.0)
	move_stamina_debuff_timer = maxf(move_stamina_debuff_timer, eff_dur)
	spawn_ring_vfx(Color(0.68, 0.18, 1.0), 1.35)
	stamina_changed.emit(stamina, max_stamina)


func can_block() -> bool:
	return is_alive and not stress_broken and stun_timer <= 0.0


func show_range_preview(reach_m: float, col: Color, height_y: float = 0.06) -> void:
	if range_preview_mesh == null:
		return
	range_preview_mat.albedo_color = Color(col.r, col.g, col.b, 0.20)
	range_preview_mat.emission = col
	range_preview_mat.emission_energy_multiplier = 1.15
	range_preview_mesh.scale = Vector3(reach_m, 1.0 if height_y < 0.5 else 2.6, 1.0 if height_y < 0.5 else 0.30)
	range_preview_mesh.global_position = Vector3(global_position.x + facing_dir * (reach_m * 0.5), height_y, 0.0)
	range_preview_mesh.visible = true


func show_full_map_preview(col: Color, alpha: float = 0.20) -> void:
	"""Always spans the EXACT full playable arena [-7.3, +7.3] centered at x = 0!"""
	if range_preview_mesh == null:
		return
	range_preview_mat.albedo_color = Color(col.r, col.g, col.b, alpha)
	range_preview_mat.emission = col
	range_preview_mat.emission_energy_multiplier = 1.25
	range_preview_mesh.scale = Vector3(14.6, 1.0, 2.4)
	range_preview_mesh.global_position = Vector3(0.0, 0.06, 0.0)
	range_preview_mesh.visible = true


func spawn_whip_slash_vfx(reach_m: float, height_y: float, col: Color) -> void:
	if get_parent() == null:
		return
	var whip := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.045
	cyl.bottom_radius = 0.095
	cyl.height = reach_m
	whip.mesh = cyl
	whip.rotation_degrees = Vector3(0, 0, 90)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE.lerp(col, 0.4)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 6.5
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	whip.material_override = mat
	get_parent().add_child(whip)
	whip.global_position = Vector3(global_position.x + facing_dir * (reach_m * 0.5 + 0.35), height_y, 0.0)
	var tw := whip.create_tween()
	tw.set_parallel(true)
	tw.tween_property(whip, "scale", Vector3(1.8, 1.05, 1.8), 0.22)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.24)
	tw.chain().tween_callback(whip.queue_free)


func set_telegraph_color(col: Color, visible_now: bool) -> void:
	if telegraph_ring == null:
		return
	telegraph_mat.albedo_color = Color(col.r, col.g, col.b, 0.88)
	telegraph_mat.emission = col
	telegraph_ring.visible = visible_now


func show_intent_placeholder(action_tag: String, filled_beats: int, total_beats: int, col: Color) -> void:
	if intent_label_3d == null:
		return
	var beats_clamped := clampi(total_beats, 1, 4)
	var pips: Array[String] = []
	for i in range(1, beats_clamped + 1):
		pips.append("●" if i <= filled_beats else "○")
	intent_label_3d.text = "%s\n%s" % [action_tag, " ".join(pips)]
	intent_label_3d.modulate = col
	intent_label_3d.scale = Vector3.ONE * (1.16 if filled_beats >= beats_clamped else 1.0)
	intent_label_3d.visible = true


func hide_telegraphs() -> void:
	if telegraph_ring != null:
		telegraph_ring.visible = false
	if range_preview_mesh != null:
		range_preview_mesh.visible = false
	if intent_label_3d != null:
		intent_label_3d.visible = false


func apply_stress_damage(amount: float) -> bool:
	"""Drain Guard/Stress bar. Returns true on the exact hit that empties the bar!
	- Player (p1 / PvP player): gets STUNNED (CHOÁNG!) for 2.2s when guard bar empties!
	- Boss / AI Enemy: enters STRESS-BROKEN (still attacks, CANNOT block for 6.5s!)."""
	if not is_alive or stress_broken or amount <= 0.0:
		return false
	stress_regen_delay = 1.8
	stress_hp = maxf(0.0, stress_hp - amount)
	if stress_hp <= 0.0:
		stress_broken = true
		stress_broken_timer = STRESS_BROKEN_DURATION
		is_blocking = false
		spawn_burst_vfx(Color(1.0, 0.16, 0.58), 1.55)
		hitstop_requested.emit(0.11)
		stress_changed.emit(0.0, max_stress, true)
		if self is PlayerController:
			var stun_sec := GameState.get_stun_duration() if team == "p1" else 2.2
			apply_stun(stun_sec)
			callout_triggered.emit("⚠ %s HẾT THANH THỦ — CHOÁNG!" % fighter_name, Color(1.0, 0.22, 0.32))
		else:
			callout_triggered.emit("%s VỠ STRESS! KHÔNG THỂ THỦ!" % fighter_name, Color(1.0, 0.25, 0.65))
		return true
	stress_changed.emit(stress_hp, max_stress, false)
	return false


func _physics_process(delta: float) -> void:
	if invuln_timer > 0.0:
		invuln_timer -= delta
	if action_lock_timer > 0.0:
		action_lock_timer -= delta
	if stun_timer > 0.0:
		stun_timer -= delta
		if stun_timer <= 0.0 and is_alive:
			animator.play("IDLE")

	# Stamina regeneration & Stamina-Drain Debuff timer
	if is_alive:
		if move_stamina_debuff_timer > 0.0:
			move_stamina_debuff_timer = maxf(0.0, move_stamina_debuff_timer - delta)
			if debuff_aura_mesh != null:
				debuff_aura_mesh.visible = true
				debuff_aura_mesh.rotation.y -= delta * 5.0
			if move_stamina_debuff_timer <= 0.0:
				stamina_changed.emit(stamina, max_stamina)
		elif debuff_aura_mesh != null:
			debuff_aura_mesh.visible = false

		if stamina_regen_delay > 0.0:
			stamina_regen_delay -= delta
		elif stamina < max_stamina:
			var base_regen := 18.0 if move_stamina_debuff_timer > 0.0 else 34.0
			var regen_rate := base_regen * (GameState.get_stamina_regen_mult() if team == "p1" else 1.0)
			stamina = minf(max_stamina, stamina + regen_rate * delta)
			stamina_changed.emit(stamina, max_stamina)

	# Stress recovery / Stress-broken countdown
	if is_alive:
		if stress_broken:
			is_blocking = false
			stress_broken_timer -= delta
			if broken_aura_mesh != null:
				broken_aura_mesh.visible = true
				broken_aura_mesh.rotation.y += delta * 4.0
			if stress_broken_timer <= 0.0:
				stress_broken = false
				stress_hp = max_stress * 0.70
				stress_changed.emit(stress_hp, max_stress, false)
				callout_triggered.emit("%s HỒI PHỤC BÌNH TĨNH!" % fighter_name, Color(0.35, 0.92, 1.0))
		else:
			if broken_aura_mesh != null:
				broken_aura_mesh.visible = false
			if stress_regen_delay > 0.0:
				stress_regen_delay -= delta
			elif stress_hp < max_stress:
				stress_hp = minf(max_stress, stress_hp + 8.5 * delta)
				stress_changed.emit(stress_hp, max_stress, false)

	# Fixed Left/Right Street Fighter lanes (NEVER jump over opponent's head or cross up!)
	facing_dir = 1.0 if team == "p1" else -1.0
	rotation.y = PI * 0.5 if facing_dir > 0.0 else -PI * 0.5

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	velocity.z = 0.0
	if shield_mesh != null:
		shield_mesh.visible = is_blocking and can_block() and (not (self is PlayerController) or action_lock_timer <= 0.0)

	move_and_slide()

	var now_on_floor := is_on_floor()
	if not was_on_floor and now_on_floor and is_alive:
		play_squash_stretch(Vector3(1.14, 0.86, 1.14), 0.13)
		spawn_dust_vfx()
		SoundManager.play_land()
		_step_sfx_timer = 0.18
	elif now_on_floor and is_alive and absf(velocity.x) > 1.2 and action_lock_timer <= 0.0:
		_step_sfx_timer -= delta
		if _step_sfx_timer <= 0.0:
			SoundManager.play_footstep()
			_step_sfx_timer = 0.26
	else:
		_step_sfx_timer = 0.06
	was_on_floor = now_on_floor

	global_position.z = 0.0
	global_position.x = clampf(global_position.x, STAGE_MIN_X, STAGE_MAX_X)
	if contact_shadow != null and is_instance_valid(contact_shadow):
		var h_norm := clampf(global_position.y / 3.0, 0.0, 1.0)
		var sc := lerpf(1.0, 0.45, h_norm)
		contact_shadow.global_position = Vector3(global_position.x, 0.016, 0.0)
		contact_shadow.scale = Vector3(sc, 1.0, sc)
		if _contact_shadow_mat != null:
			_contact_shadow_mat.albedo_color.a = lerpf(0.52, 0.16, h_norm)

	# Full-height invisible vertical wall between P1 (left) and P2 (right) -> NO jumping behind opponent!
	if is_alive and opponent != null and is_instance_valid(opponent) and opponent.is_alive:
		if team == "p1":
			var max_p1_x := opponent.global_position.x - MIN_FIGHTER_SEP
			if global_position.x > max_p1_x:
				global_position.x = maxf(STAGE_MIN_X, max_p1_x)
				if velocity.x > 0.0:
					velocity.x = 0.0
		else:
			var min_p2_x := opponent.global_position.x + MIN_FIGHTER_SEP
			if global_position.x < min_p2_x:
				global_position.x = minf(STAGE_MAX_X, min_p2_x)
				if velocity.x < 0.0:
					velocity.x = 0.0


func add_energy(amount: float) -> void:
	energy = clampf(energy + amount, 0.0, max_energy)
	energy_changed.emit(energy, max_energy)


func fire_hadouken(dmg: float, armor_pierce: bool = false) -> void:
	var proj := EnergyProjectile.new()
	get_parent().add_child(proj)
	proj.global_position = Vector3(global_position.x + facing_dir * 0.95, 1.28, 0.0)
	proj.setup(self, opponent, facing_dir, dmg, projectile_color, armor_pierce)
	spawn_ring_vfx(projectile_color, 1.1)


func receive_hit(
	attacker: Fighter,
	raw_damage: float,
	attack_code: String,
	knockback: float = 5.0,
	breaks_guard: bool = false,
	is_high_attack: bool = false,
	is_crit: bool = false,
	launch_y: float = 0.0,
	stress_dmg: float = 20.0
) -> Dictionary:
	var result := {"hit": false, "parried": false, "dodged": false, "blocked": false, "guard_broken": false, "damage": 0.0}
	if not is_alive:
		return result

	if invuln_timer > 0.0:
		result["dodged"] = true
		spawn_ring_vfx(Color(0.25, 0.95, 1.0), 1.0)
		return result

	if is_ducking and is_high_attack:
		result["dodged"] = true
		spawn_ring_vfx(Color(0.35, 1.0, 0.55), 0.95)
		return result

	var now := Time.get_ticks_msec() / 1000.0
	var final_dmg := raw_damage
	var push_dir := signf(global_position.x - attacker.global_position.x)
	if push_dir == 0.0:
		push_dir = -facing_dir

	# Blocking ONLY works if NOT Stress-Broken (stress_broken == false)!
	if is_blocking and can_block():
		var parry_win := GameState.get_parry_window() if team == "p1" else 0.12
		if not breaks_guard and (now - block_start_sec) <= parry_win:
			result["parried"] = true
			add_energy(24.0)
			attacker.apply_stress_damage(26.0)
			attacker.apply_stun(1.20)
			spawn_burst_vfx(Color(1.0, 0.9, 0.25), 1.45)
			hitstop_requested.emit(0.085)
			SoundManager.play_parry()
			parried_attack.emit(self, attacker)
			return result

		var broke_now := apply_stress_damage(stress_dmg * (1.45 if breaks_guard else 1.0))
		if broke_now:
			result["guard_broken"] = true
			final_dmg = raw_damage * 0.70
			SoundManager.play_guard_break()
			apply_stun(0.95)
		else:
			result["blocked"] = true
			final_dmg = raw_damage * 0.14
			add_energy(8.0)
			velocity.x = push_dir * knockback * 0.45
			SoundManager.play_block()
			spawn_ring_vfx(Color(0.22, 0.78, 1.0), 0.9)
	else:
		# Unblocked hit ALSO builds Stress (higher when already calm!)
		var broke_now := apply_stress_damage(stress_dmg * 0.75)
		if broke_now:
			result["guard_broken"] = true
		# Stress-Broken targets take +20% extra damage!
		if stress_broken:
			final_dmg *= 1.20

	var is_counter: bool = (action_lock_timer > 0.05 and not bool(result["blocked"]))
	if is_counter:
		final_dmg *= 1.15

	hp = maxf(0.0, hp - final_dmg)
	result["hit"] = true
	result["damage"] = final_dmg
	hp_changed.emit(hp, max_hp)

	velocity.x = push_dir * knockback
	if launch_y > 0.0 and not bool(result["blocked"]):
		velocity.y = launch_y

	if not bool(result["blocked"]):
		hitstop_requested.emit(0.075 if (is_crit or attack_code == "UPPERCUT_RIGHT" or attack_code == "SPECIAL_BEAM") else 0.045)
		flash_hit()
	spawn_damage_number(final_dmg, is_crit or is_counter, bool(result["guard_broken"]), bool(result["blocked"]))
	spawn_burst_vfx(Color(1.0, 0.86, 0.22) if (is_crit or is_counter) else Color(1.0, 0.36, 0.18), 1.35 if is_crit else 0.95)

	if hp <= 0.0:
		is_alive = false
		is_blocking = false
		is_ducking = false
		hide_telegraphs()
		velocity.x = push_dir * 8.5
		velocity.y = 4.2
		animator.play("KO", 0.55)
		hitstop_requested.emit(0.16)
		died.emit(self)
	elif not bool(result["blocked"]) and stun_timer <= 0.0:
		action_lock_timer = maxf(action_lock_timer, 0.22)
		animator.play("HIT", 0.24)

	return result


func apply_stun(duration: float) -> void:
	if not is_alive:
		return
	stun_timer = maxf(stun_timer, duration)
	action_lock_timer = maxf(action_lock_timer, duration)
	is_blocking = false
	hide_telegraphs()
	animator.play("STUNNED", duration)


func play_squash_stretch(mult: Vector3, dur: float = 0.12) -> void:
	if model_holder == null:
		return
	if _squash_tween != null and is_instance_valid(_squash_tween):
		_squash_tween.kill()
	var base_sc := Vector3.ONE * model_scale
	model_holder.scale = Vector3(base_sc.x * mult.x, base_sc.y * mult.y, base_sc.z * mult.z)
	_squash_tween = create_tween()
	_squash_tween.set_ease(Tween.EASE_OUT)
	_squash_tween.set_trans(Tween.TRANS_QUAD)
	_squash_tween.tween_property(model_holder, "scale", base_sc, dur)


func flash_hit() -> void:
	play_squash_stretch(Vector3(1.12, 0.92, 1.12), 0.12)


func spawn_dust_vfx() -> void:
	if get_parent() == null:
		return
	var dust_path := "res://assets_new/vfx/smoke_04.png"
	if not ResourceLoader.exists(dust_path):
		return
	var sp := Sprite3D.new()
	sp.texture = load(dust_path) as Texture2D
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.no_depth_test = true
	sp.modulate = Color(0.82, 0.88, 0.98, 0.65)
	sp.pixel_size = 0.0028
	get_parent().add_child(sp)
	sp.global_position = Vector3(global_position.x, 0.16, 0.12)
	var tw := sp.create_tween()
	tw.set_parallel(true)
	tw.tween_property(sp, "scale", Vector3(1.75, 1.25, 1.0), 0.24)
	tw.tween_property(sp, "global_position:y", 0.34, 0.24)
	tw.tween_property(sp, "modulate:a", 0.0, 0.24)
	tw.chain().tween_callback(sp.queue_free)


func spawn_damage_number(dmg: float, is_crit: bool, guard_broken: bool, blocked: bool = false) -> void:
	if get_parent() == null:
		return
	var lbl := Label3D.new()
	var val := int(roundf(dmg))
	if guard_broken:
		lbl.text = "-%d VỠ THỦ!" % val
		lbl.modulate = Color(1.0, 0.26, 0.72)
		lbl.font_size = 46
	elif is_crit:
		lbl.text = "-%d CRIT!" % val
		lbl.modulate = Color(1.0, 0.86, 0.22)
		lbl.font_size = 44
	elif blocked:
		lbl.text = "-%d" % val
		lbl.modulate = Color(0.45, 0.85, 1.0, 0.85)
		lbl.font_size = 28
	else:
		lbl.text = "-%d" % val
		lbl.modulate = Color(1.0, 0.96, 0.92)
		lbl.font_size = 34
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.outline_size = 10
	get_parent().add_child(lbl)
	lbl.global_position = global_position + Vector3(randf_range(-0.28, 0.28), 1.95 * model_scale, 0.25)
	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y + 0.85, 0.55)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.55)
	tw.chain().tween_callback(lbl.queue_free)


func spawn_burst_vfx(color: Color, radius_scale: float = 1.0) -> void:
	if get_parent() == null:
		return
	var center := global_position + Vector3(0, 1.22, 0.15)
	var spark_tex_path := "res://assets_new/vfx/spark_04.png"
	var flare_tex_path := "res://assets_new/vfx/star_05.png"
	if ResourceLoader.exists(spark_tex_path):
		var sp := Sprite3D.new()
		sp.texture = load(spark_tex_path) as Texture2D
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.no_depth_test = true
		sp.modulate = color
		sp.pixel_size = 0.0042 * radius_scale
		get_parent().add_child(sp)
		sp.global_position = center
		var stw := sp.create_tween()
		stw.set_parallel(true)
		stw.tween_property(sp, "scale", Vector3.ONE * 1.95, 0.18)
		stw.tween_property(sp, "modulate:a", 0.0, 0.18)
		stw.chain().tween_callback(sp.queue_free)
	if ResourceLoader.exists(flare_tex_path):
		var fl := Sprite3D.new()
		fl.texture = load(flare_tex_path) as Texture2D
		fl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		fl.no_depth_test = true
		fl.modulate = Color.WHITE.lerp(color, 0.45)
		fl.pixel_size = 0.0030 * radius_scale
		get_parent().add_child(fl)
		fl.global_position = center
		var ftw := fl.create_tween()
		ftw.set_parallel(true)
		ftw.tween_property(fl, "scale", Vector3.ONE * 1.5, 0.14)
		ftw.tween_property(fl, "modulate:a", 0.0, 0.14)
		ftw.chain().tween_callback(fl.queue_free)

	var vfx := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.24 * radius_scale
	sph.height = 0.48 * radius_scale
	vfx.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, 0.72)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 4.2
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vfx.material_override = mat
	get_parent().add_child(vfx)
	vfx.global_position = center
	var tw := vfx.create_tween()
	tw.set_parallel(true)
	tw.tween_property(vfx, "scale", Vector3.ONE * 2.1, 0.18)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.18)
	tw.chain().tween_callback(vfx.queue_free)


func spawn_ring_vfx(color: Color, radius_scale: float = 1.0) -> void:
	if get_parent() == null:
		return
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.52 * radius_scale
	torus.outer_radius = 0.68 * radius_scale
	ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 3.2
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = mat
	get_parent().add_child(ring)
	ring.global_position = global_position + Vector3(0, 0.3, 0)
	var tw := ring.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3.ONE * 2.3, 0.25)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.25)
	tw.chain().tween_callback(ring.queue_free)


func _exit_tree() -> void:
	if is_instance_valid(range_preview_mesh):
		range_preview_mesh.queue_free()
	if is_instance_valid(contact_shadow):
		contact_shadow.queue_free()
