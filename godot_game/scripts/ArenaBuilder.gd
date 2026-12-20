extends Node3D
class_name ArenaBuilder

## Cyberpunk & Street Fighting 2.5D/3D Arenas (Fighting lane: X in [-7.0, 7.0], Z = 0).
## Rebuilt with CC0 Quaternius Street, Building, Cyberpunk & Sci-Fi Lab GLBs,
## spatial boundary & wet-asphalt shaders, footsies sightlines, seeded pure-data generation,
## deterministic decorative wear, and animated CC0 cheering crowd NPCs.

const STAGE_GEN_VERSION := 1
const FIGHT_LANE_MIN_X := -7.0
const FIGHT_LANE_MAX_X := 7.0
const BOUNDARY_WALL_X := 7.35
const FIGHT_LANE_CLEAR_Z_MIN := -1.85
const FIGHT_LANE_CLEAR_Z_MAX := 1.65
const CROWD_CLEAR_RADIUS := 0.95
const MAX_WEAR_PATCHES := 18

const THEME_SEEDS := {
	"harbor_night": 101,
	"industrial_crossroads": 202,
	"underground_clinic": 303,
	"grand_boulevard": 404,
}

const VALID_WEAR_CAUSES := ["combat_scuff", "drainage_stain", "maintenance_patch"]
const CROWD_SHOUTS := ["WOO!", "ĐẸP QUÁ!", "CỐ LÊN!", "ĐỈNH!", "QUẨY LÊN!"]
const CROWD_MODELS := ["NPC_Casual_Male", "NPC_Casual_Female", "NPC_Casual2_Male", "Cyber_Fighter"]
const SHOUT_COLORS := [
	Color(0.20, 0.92, 1.0), Color(1.0, 0.78, 0.20), Color(0.98, 0.34, 0.74),
	Color(0.36, 0.96, 0.58), Color(1.0, 0.48, 0.20), Color(0.55, 0.88, 1.0),
]

var enable_environment_wear: bool = true
var last_stage_plan: Dictionary = {}

var current_arena_root: Node3D = null
var crowd_members: Array[Dictionary] = []
var crowd_hype_timer: float = 0.0
var crowd_look_x: float = 0.0
var crowd_anim_t: float = 0.0

var _scene_cache: Dictionary = {}
var _wear_materials: Dictionary = {}
var _shader_barrier: Shader = null
var _shader_asphalt: Shader = null
var _env_res: Environment = null
var _rim_light: DirectionalLight3D = null
var _base_fog_color: Color = Color(0.14, 0.22, 0.38)
var _base_rim_color: Color = Color(0.28, 0.70, 1.0)
var _barrier_mats: Array[ShaderMaterial] = []


func build_stage(theme: String, stage_seed: int = -1) -> Dictionary:
	if current_arena_root != null:
		current_arena_root.queue_free()
	crowd_members.clear()
	crowd_hype_timer = 0.0
	_barrier_mats.clear()
	_env_res = null
	_rim_light = null

	var plan := generate_stage_plan(theme, stage_seed)
	last_stage_plan = plan

	current_arena_root = Node3D.new()
	current_arena_root.name = "StageArena"
	add_child(current_arena_root)

	var physics_root := _make_group("PhysicsBounds")
	var env_root := _make_group("EnvironmentLighting")
	var geo_root := _make_group("ArenaGeometry")
	var bg_root := _make_group("BackgroundArchitecture")
	var wear_root := _make_group("DecorativeWear")
	var vfx_root := _make_group("AtmosphericVFX")
	var crowd_root := _make_group("CheeringCrowd")

	_add_physics_bounds(physics_root)

	match theme:
		"harbor_night":
			_setup_environment(env_root, Color(0.04, 0.06, 0.14), Color(0.14, 0.22, 0.38), Color(0.70, 0.84, 1.0), 0.90)
			_build_harbor_night(geo_root, bg_root, env_root, plan)
			_build_ambient_particles(vfx_root, theme, Color(0.28, 0.88, 1.0, 0.72))
		"industrial_crossroads":
			_setup_environment(env_root, Color(0.16, 0.06, 0.06), Color(0.55, 0.22, 0.12), Color(1.0, 0.76, 0.50), 1.15)
			_build_industrial_crossroads(geo_root, bg_root, env_root, plan)
			_build_ambient_particles(vfx_root, theme, Color(1.0, 0.52, 0.18, 0.75))
		"underground_clinic":
			_setup_environment(env_root, Color(0.03, 0.08, 0.10), Color(0.10, 0.26, 0.28), Color(0.78, 1.0, 0.94), 0.92)
			_build_underground_clinic(geo_root, bg_root, env_root, plan)
			_build_ambient_particles(vfx_root, theme, Color(0.32, 1.0, 0.80, 0.65))
		_:
			_setup_environment(env_root, Color(0.15, 0.06, 0.22), Color(0.70, 0.30, 0.24), Color(1.0, 0.80, 0.54), 1.20)
			_build_grand_boulevard(geo_root, bg_root, env_root, plan)
			_build_ambient_particles(vfx_root, theme, Color(1.0, 0.76, 0.26, 0.72))

	_build_seeded_side_props(bg_root, plan)
	if enable_environment_wear:
		_build_decorative_wear(wear_root, plan)
	_build_cheering_crowd(crowd_root, plan)

	return plan


func _make_group(group_name: String) -> Node3D:
	var g := Node3D.new()
	g.name = group_name
	current_arena_root.add_child(g)
	return g


func _stable_seed(theme: String, stage_seed: int, domain: String) -> int:
	var raw := ("v%d|%s|%d|%s" % [STAGE_GEN_VERSION, theme, stage_seed, domain]).sha256_buffer()
	var val: int = 0
	for i in range(7):
		val = (val << 8) | int(raw[i])
	return val if val != 0 else 1


func _make_domain_rng(theme: String, stage_seed: int, domain: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = _stable_seed(theme, stage_seed, domain)
	return rng


func generate_stage_plan(theme: String, stage_seed: int = -1) -> Dictionary:
	var resolved_seed := stage_seed if stage_seed >= 0 else int(THEME_SEEDS.get(theme, 404))

	var sky_rng := _make_domain_rng(theme, resolved_seed, "skyline")
	var prop_rng := _make_domain_rng(theme, resolved_seed, "props")
	var wear_rng := _make_domain_rng(theme, resolved_seed, "wear")
	var crowd_rng := _make_domain_rng(theme, resolved_seed, "crowd")

	# 1. Skyline layout (deterministic heights & lit window rows)
	var base_bldgs := [
		[-11.5, 8.2, 3.6], [-7.5, 10.6, 3.2], [-3.8, 8.4, 3.4],
		[0.0, 12.2, 3.6], [3.9, 8.8, 3.3], [7.6, 10.8, 3.2], [11.5, 7.6, 3.6],
	]
	var skyline: Array = []
	for i in range(base_bldgs.size()):
		var bx: float = float(base_bldgs[i][0])
		var bh: float = snappedf(float(base_bldgs[i][1]) + sky_rng.randf_range(-0.9, 1.3), 0.05)
		var bw: float = float(base_bldgs[i][2])
		var rows := int(bh / 1.4)
		var lit_rows: Array = []
		for r in range(1, rows):
			if sky_rng.randf() < 0.62:
				lit_rows.append(r)
		skyline.append({
			"x": bx,
			"h": bh,
			"w": bw,
			"col_parity": i % 2,
			"lit_rows": lit_rows,
		})

	# 2. Crowd plan (deterministic slots, model selection, scales & phases)
	var slots := [
		Vector3(-5.8, 0.0, -2.65),
		Vector3(-4.0, 0.0, -2.45),
		Vector3(-2.1, 0.0, -2.85),
		Vector3(0.0,  0.0, -2.55),
		Vector3(2.0,  0.0, -2.85),
		Vector3(4.0,  0.0, -2.45),
		Vector3(5.8,  0.0, -2.65),
	]
	if theme == "underground_clinic":
		slots = [
			Vector3(-5.2, 0.0, -2.45),
			Vector3(-3.8, 0.0, -2.65),
			Vector3(-1.1, 0.0, -2.50),
			Vector3(1.1,  0.0, -2.50),
			Vector3(3.8,  0.0, -2.65),
			Vector3(5.2,  0.0, -2.45),
		]

	var model_offset := crowd_rng.randi_range(0, CROWD_MODELS.size() - 1)
	var crowd_plan: Array = []
	for i in range(slots.size()):
		var pos: Vector3 = slots[i]
		crowd_plan.append({
			"x": pos.x,
			"y": pos.y,
			"z": pos.z,
			"scale": snappedf(crowd_rng.randf_range(0.86, 0.94), 0.001),
			"phase": snappedf(float(i) * 0.85 + crowd_rng.randf_range(0.0, 0.35), 0.001),
			"model": str(CROWD_MODELS[(i + model_offset) % CROWD_MODELS.size()]),
			"color_idx": i % SHOUT_COLORS.size(),
			"has_label": (i % 2 == 0),
		})

	# 3. Seeded side/background props filtered strictly against lane & crowd slots
	var prop_pool := _get_theme_prop_pool(theme)
	var candidate_spots := _get_theme_prop_spots(theme)
	var side_props: Array = []
	var desired_count := mini(candidate_spots.size(), prop_rng.randi_range(3, 5))
	var shuffled_indices: Array = []
	for idx in range(candidate_spots.size()):
		shuffled_indices.append(idx)
	for i in range(shuffled_indices.size() - 1, 0, -1):
		var j := prop_rng.randi_range(0, i)
		var tmp = shuffled_indices[i]
		shuffled_indices[i] = shuffled_indices[j]
		shuffled_indices[j] = tmp

	for idx in shuffled_indices:
		if side_props.size() >= desired_count:
			break
		var spot: Dictionary = candidate_spots[int(idx)]
		var px: float = float(spot["x"])
		var pz: float = float(spot["z"])
		if not _is_prop_clear(px, pz, crowd_plan):
			continue
		var asset_path: String = str(prop_pool[prop_rng.randi_range(0, prop_pool.size() - 1)])
		var yaw: float = snappedf(float(spot["rot_y"]) + prop_rng.randf_range(-14.0, 14.0), 0.1)
		var sc: float = snappedf(prop_rng.randf_range(1.05, 1.32), 0.01)
		side_props.append({
			"path": asset_path,
			"x": px,
			"y": 0.0,
			"z": pz,
			"rot_y": yaw,
			"scale": sc,
		})

	# 4. Deterministic Decorative Wear patches (bounded <= MAX_WEAR_PATCHES)
	var wear_patches: Array = []
	var wear_target := wear_rng.randi_range(10, 14)
	for i in range(wear_target):
		if wear_patches.size() >= MAX_WEAR_PATCHES:
			break
		var roll := i % 3
		if roll == 0:
			wear_patches.append({
				"cause": "combat_scuff",
				"x": snappedf(wear_rng.randf_range(-5.8, 5.8), 0.01),
				"y": 0.009,
				"z": snappedf(wear_rng.randf_range(-1.20, 1.00), 0.01),
				"w": snappedf(wear_rng.randf_range(0.55, 1.25), 0.01),
				"d": snappedf(wear_rng.randf_range(0.14, 0.30), 0.01),
				"rot_y": snappedf(wear_rng.randf_range(-28.0, 28.0), 0.1),
			})
		elif roll == 1:
			var curb_z := wear_rng.randf_range(-2.15, -1.65) if (i % 2 == 0) else wear_rng.randf_range(1.40, 1.85)
			wear_patches.append({
				"cause": "drainage_stain",
				"x": snappedf(wear_rng.randf_range(-6.6, 6.6), 0.01),
				"y": 0.008,
				"z": snappedf(curb_z, 0.01),
				"w": snappedf(wear_rng.randf_range(0.70, 1.50), 0.01),
				"d": snappedf(wear_rng.randf_range(0.45, 0.90), 0.01),
				"rot_y": snappedf(wear_rng.randf_range(-15.0, 15.0), 0.1),
			})
		else:
			wear_patches.append({
				"cause": "maintenance_patch",
				"x": snappedf(wear_rng.randf_range(-6.2, 6.2), 0.01),
				"y": 0.010,
				"z": snappedf(wear_rng.randf_range(-3.2, 2.0), 0.01),
				"w": snappedf(wear_rng.randf_range(0.85, 1.60), 0.01),
				"d": snappedf(wear_rng.randf_range(0.65, 1.20), 0.01),
				"rot_y": 0.0 if (wear_rng.randi_range(0, 1) == 0) else 90.0,
			})

	return {
		"version": STAGE_GEN_VERSION,
		"theme": theme,
		"seed": resolved_seed,
		"skyline": skyline,
		"side_props": side_props,
		"wear_patches": wear_patches,
		"crowd_plan": crowd_plan,
	}


func validate_stage_plan(plan: Dictionary) -> PackedStringArray:
	var errors := PackedStringArray()
	for required_key in ["version", "theme", "seed", "skyline", "side_props", "wear_patches", "crowd_plan"]:
		if not plan.has(required_key):
			errors.append("Missing plan key: %s" % required_key)
	if not errors.is_empty():
		return errors

	var crowd_plan: Array = plan["crowd_plan"]
	var side_props: Array = plan["side_props"]
	for i in range(side_props.size()):
		var prop: Dictionary = side_props[i]
		var px := float(prop.get("x", 0.0))
		var pz := float(prop.get("z", 0.0))
		var outside_lane := (
			pz <= FIGHT_LANE_CLEAR_Z_MIN
			or pz >= FIGHT_LANE_CLEAR_Z_MAX
			or absf(px) >= BOUNDARY_WALL_X + 0.55
		)
		if not outside_lane:
			errors.append("side_props[%d] overlaps fighting lane at (%.2f, %.2f)" % [i, px, pz])
		for c in range(crowd_plan.size()):
			var slot: Dictionary = crowd_plan[c]
			var dist := Vector2(px - float(slot["x"]), pz - float(slot["z"])).length()
			if dist < CROWD_CLEAR_RADIUS:
				errors.append("side_props[%d] too close to crowd[%d]: %.2fm" % [i, c, dist])

	var wear_patches: Array = plan["wear_patches"]
	if wear_patches.size() > MAX_WEAR_PATCHES:
		errors.append("wear_patches exceeds cap %d (%d)" % [MAX_WEAR_PATCHES, wear_patches.size()])
	for i in range(wear_patches.size()):
		var wp: Dictionary = wear_patches[i]
		var cause := str(wp.get("cause", ""))
		if not (cause in VALID_WEAR_CAUSES):
			errors.append("wear_patches[%d] invalid cause: %s" % [i, cause])
		var wx := float(wp.get("x", 99.0))
		var wz := float(wp.get("z", 99.0))
		if wx < -7.2 or wx > 7.2 or wz < -4.5 or wz > 2.8:
			errors.append("wear_patches[%d] out of surface bounds (%.2f, %.2f)" % [i, wx, wz])
		if float(wp.get("w", 0.0)) <= 0.0 or float(wp.get("d", 0.0)) <= 0.0:
			errors.append("wear_patches[%d] non-positive dimensions" % i)

	return errors


func get_plan_fingerprint(plan: Dictionary) -> String:
	return JSON.stringify(plan, "", true).sha256_text()


func _is_prop_clear(px: float, pz: float, crowd_plan: Array) -> bool:
	var outside_lane := (
		pz <= FIGHT_LANE_CLEAR_Z_MIN
		or pz >= FIGHT_LANE_CLEAR_Z_MAX
		or absf(px) >= BOUNDARY_WALL_X + 0.55
	)
	if not outside_lane:
		return false
	for slot in crowd_plan:
		var d := Vector2(px - float(slot["x"]), pz - float(slot["z"])).length()
		if d < CROWD_CLEAR_RADIUS + 0.05:
			return false
	return true


func _get_theme_prop_pool(theme: String) -> Array:
	match theme:
		"underground_clinic":
			return [
				"res://assets_new/models/scifi_lab/Props_ContainerFull.glb",
				"res://assets_new/models/scifi_lab/Props_Crate.glb",
				"res://assets_new/models/scifi_lab/Props_Computer.glb",
			]
		"industrial_crossroads":
			return [
				"res://assets_new/models/props/Cyber_AC_Stacked.glb",
				"res://assets_new/models/props/Cyber_Terminal.glb",
				"res://assets_new/models/environment/Sign_Stop.glb",
				"res://assets_new/models/environment/Sign_NoParking.glb",
			]
		_:
			return [
				"res://assets_new/models/props/Cyber_AC_Stacked.glb",
				"res://assets_new/models/props/Cyber_Terminal.glb",
				"res://assets_new/models/props/Cyber_Antenna.glb",
			]


func _get_theme_prop_spots(theme: String) -> Array:
	if theme == "underground_clinic":
		return [
			{"x": -8.3, "z": 0.4,  "rot_y": 80.0},
			{"x": 8.3,  "z": 0.4,  "rot_y": -80.0},
			{"x": -6.3, "z": -3.5, "rot_y": 20.0},
			{"x": 6.3,  "z": -3.5, "rot_y": -20.0},
			{"x": 0.0,  "z": -3.5, "rot_y": 0.0},
		]
	return [
		{"x": -8.4, "z": -0.6, "rot_y": 65.0},
		{"x": 8.4,  "z": -0.6, "rot_y": -65.0},
		{"x": -8.2, "z": -2.4, "rot_y": 35.0},
		{"x": 8.2,  "z": -2.4, "rot_y": -35.0},
		{"x": -2.6, "z": -4.6, "rot_y": 10.0},
		{"x": 2.6,  "z": -4.6, "rot_y": -10.0},
	]


func _get_cached_scene(res_path: String) -> PackedScene:
	if _scene_cache.has(res_path):
		return _scene_cache[res_path] as PackedScene
	if not ResourceLoader.exists(res_path):
		return null
	var packed := load(res_path) as PackedScene
	if packed != null:
		_scene_cache[res_path] = packed
	return packed


func _get_shader_barrier() -> Shader:
	if _shader_barrier == null and ResourceLoader.exists("res://shaders/arena_boundary_barrier.gdshader"):
		_shader_barrier = load("res://shaders/arena_boundary_barrier.gdshader") as Shader
	return _shader_barrier


func _get_shader_asphalt() -> Shader:
	if _shader_asphalt == null and ResourceLoader.exists("res://shaders/wet_cyber_asphalt.gdshader"):
		_shader_asphalt = load("res://shaders/wet_cyber_asphalt.gdshader") as Shader
	return _shader_asphalt


func _get_wear_material(cause: String) -> StandardMaterial3D:
	if _wear_materials.has(cause):
		return _wear_materials[cause] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	match cause:
		"combat_scuff":
			mat.albedo_color = Color(0.11, 0.12, 0.15)
			mat.roughness = 0.88
		"drainage_stain":
			mat.albedo_color = Color(0.04, 0.06, 0.08)
			mat.roughness = 0.24
			mat.metallic = 0.18
		_:
			mat.albedo_color = Color(0.14, 0.15, 0.19)
			mat.roughness = 0.76
	_wear_materials[cause] = mat
	return mat


func _add_physics_bounds(parent: Node3D) -> void:
	var floor_body := StaticBody3D.new()
	floor_body.name = "FloorBody"
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40.0, 1.0, 20.0)
	col.shape = box
	col.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(col)
	parent.add_child(floor_body)

	for side in [
		{"name": "LeftBoundaryWall", "x": -(BOUNDARY_WALL_X + 0.13)},
		{"name": "RightBoundaryWall", "x": BOUNDARY_WALL_X + 0.13},
	]:
		var wall_body := StaticBody3D.new()
		wall_body.name = str(side["name"])
		wall_body.collision_layer = 1
		wall_body.collision_mask = 0
		var wcol := CollisionShape3D.new()
		var wbox := BoxShape3D.new()
		wbox.size = Vector3(0.3, 6.0, 6.0)
		wcol.shape = wbox
		wcol.position = Vector3(float(side["x"]), 3.0, 0.0)
		wall_body.add_child(wcol)
		parent.add_child(wall_body)


func _setup_environment(parent: Node3D, bg: Color, horizon: Color, sun_color: Color, sun_energy: float) -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = bg
	sky_mat.sky_horizon_color = horizon
	sky_mat.ground_bottom_color = bg.darkened(0.5)
	sky_mat.ground_horizon_color = horizon.darkened(0.4)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.glow_enabled = true
	env.glow_intensity = 0.65
	env.glow_bloom = 0.18
	env.ssao_enabled = true
	env.ssao_radius = 0.85
	env.ssao_intensity = 1.15
	env.fog_enabled = true
	env.fog_light_color = horizon.darkened(0.28)
	env.fog_density = 0.015
	env_node.environment = env
	_env_res = env
	_base_fog_color = env.fog_light_color
	parent.add_child(env_node)

	var probe := ReflectionProbe.new()
	probe.name = "ArenaReflectionProbe"
	probe.size = Vector3(26.0, 10.0, 18.0)
	probe.position = Vector3(0.0, 3.2, -1.5)
	probe.box_projection = true
	probe.intensity = 0.65
	parent.add_child(probe)

	var sun := DirectionalLight3D.new()
	sun.light_color = sun_color
	sun.light_energy = sun_energy
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-42, 24, 0)
	parent.add_child(sun)

	var rim_light := DirectionalLight3D.new()
	rim_light.light_color = horizon.lightened(0.25)
	rim_light.light_energy = 0.32
	rim_light.shadow_enabled = false
	rim_light.rotation_degrees = Vector3(18, 152, 0)
	_rim_light = rim_light
	_base_rim_color = rim_light.light_color
	parent.add_child(rim_light)


func set_drama_mood(level: int) -> void:
	if _env_res != null and is_instance_valid(_env_res):
		match level:
			1:
				_env_res.glow_intensity = 0.85
				_env_res.fog_light_color = _base_fog_color.lerp(Color(0.55, 0.10, 0.32), 0.45)
				_env_res.fog_density = 0.020
			2:
				_env_res.glow_intensity = 1.05
				_env_res.fog_light_color = Color(0.45, 0.06, 0.14)
				_env_res.fog_density = 0.026
			_:
				_env_res.glow_intensity = 0.65
				_env_res.fog_light_color = _base_fog_color
				_env_res.fog_density = 0.015

	if _rim_light != null and is_instance_valid(_rim_light):
		match level:
			1:
				_rim_light.light_color = Color(1.0, 0.32, 0.62)
				_rim_light.light_energy = 0.58
			2:
				_rim_light.light_color = Color(1.0, 0.16, 0.24)
				_rim_light.light_energy = 0.82
			_:
				_rim_light.light_color = _base_rim_color
				_rim_light.light_energy = 0.32

	for smat in _barrier_mats:
		if smat != null and is_instance_valid(smat):
			smat.set_shader_parameter("scroll_speed", 1.5 if level >= 2 else (0.95 if level == 1 else 0.5))
			smat.set_shader_parameter("opacity", 0.68 if level >= 2 else (0.58 if level == 1 else 0.48))


func _place_glb(parent: Node3D, res_path: String, pos: Vector3, rot_y_deg: float = 0.0, scale_v: Vector3 = Vector3.ONE) -> Node3D:
	var packed := _get_cached_scene(res_path)
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees = Vector3(0, rot_y_deg, 0)
	inst.scale = scale_v
	parent.add_child(inst)
	return inst


func _place_light(parent: Node3D, pos: Vector3, color: Color, energy: float = 4.5, dist: float = 14.0) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = dist
	parent.add_child(light)


func _place_box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, emit: Color = Color.BLACK, emit_str: float = 2.5, rough: float = 0.7) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	if emit != Color.BLACK:
		mat.emission_enabled = true
		mat.emission = emit
		mat.emission_energy_multiplier = emit_str
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _add_city_skyline(parent: Node3D, z_depth: float, base_col: Color, window_col_a: Color, window_col_b: Color, skyline_plan: Array) -> void:
	for i in range(skyline_plan.size()):
		var b: Dictionary = skyline_plan[i]
		var bx := float(b["x"])
		var bh := float(b["h"])
		var bw := float(b["w"])
		_place_box(parent, Vector3(bw, bh, 2.8), Vector3(bx, bh * 0.5 - 0.1, z_depth), base_col, Color.BLACK, 0.0, 0.85)
		var wcol := window_col_a if int(b["col_parity"]) == 0 else window_col_b
		var lit_rows: Array = b["lit_rows"]
		for r in lit_rows:
			_place_box(parent, Vector3(bw * 0.72, 0.22, 0.12), Vector3(bx, int(r) * 1.25, z_depth + 1.42), wcol, wcol, 2.2)
		# Glowing rooftop crown & vertical corner neon strip
		var crown_col := window_col_b if int(b["col_parity"]) == 0 else window_col_a
		_place_box(parent, Vector3(bw * 0.94, 0.14, 0.18), Vector3(bx, bh - 0.12, z_depth + 1.38), crown_col, crown_col, 2.8)
		_place_box(parent, Vector3(0.10, bh * 0.78, 0.12), Vector3(bx - bw * 0.44, bh * 0.42, z_depth + 1.40), wcol, wcol, 2.1)


func _add_ring_boundaries(parent: Node3D, glow_col: Color, accent_col: Color) -> void:
	# Front/back lane edge markers
	_place_box(parent, Vector3(14.8, 0.04, 0.10), Vector3(0, 0.02, 1.35), glow_col, glow_col, 1.5)
	_place_box(parent, Vector3(14.8, 0.04, 0.10), Vector3(0, 0.02, -1.55), glow_col, glow_col, 1.5)

	# Footsies tactical distance sightlines (center emblem X=0, mid-range ±3.5m, corner warning ±6.35m / ±6.85m)
	_place_box(parent, Vector3(0.12, 0.016, 2.75), Vector3(0.0, 0.013, -0.10), glow_col, glow_col, 1.25)
	_place_box(parent, Vector3(1.10, 0.016, 0.12), Vector3(0.0, 0.014, -0.10), glow_col, glow_col, 1.25)
	var center_ring := MeshInstance3D.new()
	center_ring.name = "CenterRing_Outer"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.88
	torus.outer_radius = 1.00
	center_ring.mesh = torus
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = glow_col
	rmat.emission_enabled = true
	rmat.emission = glow_col
	rmat.emission_energy_multiplier = 1.4
	center_ring.material_override = rmat
	center_ring.position = Vector3(0.0, 0.012, -0.10)
	parent.add_child(center_ring)
	for mid_x in [-3.5, 3.5]:
		_place_box(parent, Vector3(0.07, 0.014, 2.55), Vector3(mid_x, 0.012, -0.10), glow_col, glow_col, 0.55)
	for warn_x in [-6.35, 6.35]:
		_place_box(parent, Vector3(0.08, 0.016, 2.70), Vector3(warn_x, 0.013, -0.10), accent_col, accent_col, 1.15)
	for near_edge_x in [-6.85, 6.85]:
		_place_box(parent, Vector3(0.10, 0.018, 2.80), Vector3(near_edge_x, 0.014, -0.10), accent_col, accent_col, 1.55)

	var barrier_shader := _get_shader_barrier()
	for side_x in [-BOUNDARY_WALL_X, BOUNDARY_WALL_X]:
		_place_box(parent, Vector3(0.16, 0.08, 3.0), Vector3(side_x, 0.04, -0.1), glow_col, glow_col, 2.6)
		_place_box(parent, Vector3(0.24, 2.75, 0.24), Vector3(side_x, 1.38, -1.35), Color(0.14, 0.16, 0.22), Color.BLACK, 0.0, 0.4)
		_place_box(parent, Vector3(0.24, 2.75, 0.24), Vector3(side_x, 1.38, 1.25), Color(0.14, 0.16, 0.22), Color.BLACK, 0.0, 0.4)
		_place_box(parent, Vector3(0.30, 0.18, 0.30), Vector3(side_x, 2.82, -1.35), glow_col, glow_col, 3.0)
		_place_box(parent, Vector3(0.30, 0.18, 0.30), Vector3(side_x, 2.82, 1.25), glow_col, glow_col, 3.0)

		var barrier_mesh := MeshInstance3D.new()
		barrier_mesh.name = "HologramBarrier_%s" % ("L" if side_x < 0.0 else "R")
		var qm := QuadMesh.new()
		qm.size = Vector2(2.60, 2.70)
		barrier_mesh.mesh = qm
		barrier_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		barrier_mesh.position = Vector3(side_x, 1.38, -0.05)
		barrier_mesh.rotation_degrees = Vector3(0.0, 90.0 if side_x < 0.0 else -90.0, 0.0)
		if barrier_shader != null:
			var smat := ShaderMaterial.new()
			smat.shader = barrier_shader
			smat.set_shader_parameter("barrier_color", Color(glow_col.r, glow_col.g, glow_col.b, 1.0))
			smat.set_shader_parameter("accent_color", Color(accent_col.r, accent_col.g, accent_col.b, 1.0))
			smat.set_shader_parameter("scroll_speed", 0.5)
			smat.set_shader_parameter("pulse_speed", 2.0)
			smat.set_shader_parameter("opacity", 0.48)
			barrier_mesh.material_override = smat
			_barrier_mats.append(smat)
		else:
			var fallback := StandardMaterial3D.new()
			fallback.albedo_color = Color(glow_col.r, glow_col.g, glow_col.b, 0.35)
			fallback.emission_enabled = true
			fallback.emission = glow_col
			fallback.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			barrier_mesh.material_override = fallback
		parent.add_child(barrier_mesh)


func _add_wet_asphalt_base(parent: Node3D, left_neon: Color, right_neon: Color, wetness: float) -> void:
	var asphalt := MeshInstance3D.new()
	asphalt.name = "WetCyberAsphalt"
	var bm := BoxMesh.new()
	bm.size = Vector3(52.0, 0.2, 38.0)
	asphalt.mesh = bm
	asphalt.position = Vector3(0.0, -0.12, -4.0)

	var shader := _get_shader_asphalt()
	if shader != null:
		var smat := ShaderMaterial.new()
		smat.shader = shader
		smat.set_shader_parameter("asphalt_color", Color(0.06, 0.07, 0.10, 1.0))
		smat.set_shader_parameter("puddle_tint", Color(0.09, 0.13, 0.20, 1.0))
		smat.set_shader_parameter("neon_left_color", Color(left_neon.r, left_neon.g, left_neon.b, 1.0))
		smat.set_shader_parameter("neon_right_color", Color(right_neon.r, right_neon.g, right_neon.b, 1.0))
		smat.set_shader_parameter("wetness", wetness)
		asphalt.material_override = smat

		# Foreground & background wet lane strips visible above Street_Straight.glb in gameplay camera
		for strip in [
			{"name": "WetLaneStrip_Rear", "z": -1.75},
			{"name": "WetLaneStrip_Front", "z": 1.50},
		]:
			var s_mesh := MeshInstance3D.new()
			s_mesh.name = str(strip["name"])
			var s_box := BoxMesh.new()
			s_box.size = Vector3(18.0, 0.01, 0.95)
			s_mesh.mesh = s_box
			s_mesh.position = Vector3(0.0, 0.011, float(strip["z"]))
			s_mesh.material_override = smat
			parent.add_child(s_mesh)
	else:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.07, 0.08, 0.11)
		mat.roughness = 0.55
		asphalt.material_override = mat
	parent.add_child(asphalt)

	# Sidewalk curb strips framing the street lane
	_place_box(parent, Vector3(24.0, 0.08, 0.32), Vector3(0.0, 0.02, -2.05), Color(0.14, 0.16, 0.20), Color.BLACK, 0.0, 0.72)
	_place_box(parent, Vector3(24.0, 0.08, 0.32), Vector3(0.0, 0.02, 1.85), Color(0.14, 0.16, 0.20), Color.BLACK, 0.0, 0.72)


func _tile_new_street(parent: Node3D, center_4way: bool = false) -> void:
	for ix in [-8.0, -4.0, 0.0, 4.0, 8.0]:
		var res := "res://assets_new/models/environment/Street_4Way.glb" if (center_4way and ix == 0.0) else "res://assets_new/models/environment/Street_Straight.glb"
		_place_glb(parent, res, Vector3(ix, 0.0, -0.1), 90.0, Vector3(2.2, 1.0, 2.0))


func _build_harbor_night(geo_root: Node3D, bg_root: Node3D, env_root: Node3D, plan: Dictionary) -> void:
	var cyan := Color(0.20, 0.85, 1.0)
	var magenta := Color(1.0, 0.28, 0.65)
	_add_wet_asphalt_base(geo_root, cyan, magenta, 0.72)
	_tile_new_street(geo_root, false)
	_add_ring_boundaries(geo_root, cyan, magenta)

	_add_city_skyline(bg_root, -11.2, Color(0.08, 0.10, 0.18), cyan, Color(1.0, 0.35, 0.72), plan["skyline"])
	_place_glb(bg_root, "res://assets_new/models/environment/Building1_Large.glb", Vector3(-6.2, 0.0, -7.2), 0.0, Vector3(1.0, 1.15, 1.0))
	_place_glb(bg_root, "res://assets_new/models/environment/Building2_Large.glb", Vector3(6.2, 0.0, -7.2), 0.0, Vector3(1.0, 1.15, 1.0))
	_place_glb(bg_root, "res://assets_new/models/props/Cyber_AC_Stacked.glb", Vector3(-8.4, 0.0, -3.6), 25.0, Vector3.ONE * 1.45)
	_place_glb(bg_root, "res://assets_new/models/props/Cyber_Antenna.glb", Vector3(0.0, 0.0, -6.5), 0.0, Vector3.ONE * 1.5)
	_place_glb(bg_root, "res://assets_new/models/props/Cyber_Terminal.glb", Vector3(7.9, 0.0, -3.5), -35.0, Vector3.ONE * 1.15)

	for x in [-6.0, 0.0, 6.0]:
		_place_glb(bg_root, "res://assets_new/models/environment/Streetlight_Double.glb", Vector3(x, 0.0, -4.4), 0.0, Vector3.ONE * 3.3)
		_place_light(env_root, Vector3(x, 4.4, -3.0), Color(0.28, 0.88, 1.0), 4.6, 14.0)

	_place_box(bg_root, Vector3(3.4, 1.2, 0.22), Vector3(-4.0, 3.6, -5.4), Color(0.12, 0.08, 0.20), Color(1.0, 0.22, 0.65), 3.2)
	_place_box(bg_root, Vector3(3.6, 1.3, 0.22), Vector3(4.0, 3.7, -5.4), Color(0.08, 0.14, 0.22), Color(0.18, 0.90, 1.0), 3.2)

	_place_light(env_root, Vector3(-3.0, 3.0, 3.8), Color(0.32, 0.78, 1.0), 3.3, 14.0)
	_place_light(env_root, Vector3(3.0, 3.0, 3.8), Color(1.0, 0.42, 0.65), 3.3, 14.0)


func _build_industrial_crossroads(geo_root: Node3D, bg_root: Node3D, env_root: Node3D, plan: Dictionary) -> void:
	var amber := Color(1.0, 0.48, 0.16)
	var crimson := Color(1.0, 0.20, 0.18)
	_add_wet_asphalt_base(geo_root, crimson, amber, 0.52)
	_tile_new_street(geo_root, true)
	_add_ring_boundaries(geo_root, amber, crimson)

	_add_city_skyline(bg_root, -11.4, Color(0.16, 0.10, 0.10), Color(1.0, 0.55, 0.18), Color(1.0, 0.22, 0.20), plan["skyline"])
	_place_glb(bg_root, "res://assets_new/models/environment/Building3_Big.glb", Vector3(-6.4, 0.0, -7.8), 10.0, Vector3(1.1, 1.15, 1.0))
	_place_glb(bg_root, "res://assets_new/models/environment/Building1_Large.glb", Vector3(5.8, 0.0, -7.5), -10.0, Vector3(1.0, 1.1, 1.0))
	_place_glb(bg_root, "res://assets_new/models/environment/Sign_Stop.glb", Vector3(-6.8, 0.0, -3.5), 25.0, Vector3.ONE * 1.9)
	_place_glb(bg_root, "res://assets_new/models/environment/Sign_NoParking.glb", Vector3(6.8, 0.0, -3.5), -25.0, Vector3.ONE * 1.9)
	_place_glb(bg_root, "res://assets_new/models/props/Cyber_AC_Stacked.glb", Vector3(-3.8, 0.0, -4.8), 0.0, Vector3.ONE * 1.4)
	_place_glb(bg_root, "res://assets_new/models/props/Cyber_Terminal.glb", Vector3(3.8, 0.0, -4.8), 0.0, Vector3.ONE * 1.2)
	_place_box(bg_root, Vector3(4.6, 1.1, 0.22), Vector3(0.0, 3.6, -5.8), Color(0.22, 0.08, 0.08), Color(1.0, 0.28, 0.14), 3.4)

	for x in [-4.5, 4.5]:
		_place_glb(bg_root, "res://assets_new/models/environment/Streetlight_Double.glb", Vector3(x, 0.0, -4.3), 0.0, Vector3.ONE * 3.3)
	_place_light(env_root, Vector3(-4.2, 4.4, -3.2), Color(1.0, 0.32, 0.16), 5.4, 15.0)
	_place_light(env_root, Vector3(4.2, 4.4, -3.2), Color(1.0, 0.68, 0.22), 5.4, 15.0)
	_place_light(env_root, Vector3(0.0, 3.2, 4.0), Color(1.0, 0.65, 0.35), 3.6, 15.0)


func _build_underground_clinic(geo_root: Node3D, bg_root: Node3D, env_root: Node3D, _plan: Dictionary) -> void:
	var mint := Color(0.22, 1.0, 0.78)
	var violet := Color(0.76, 0.28, 1.0)
	_add_wet_asphalt_base(geo_root, mint, violet, 0.58)
	for ix in range(-4, 5):
		for iz in range(-2, 2):
			if ix == 0 and iz == 0:
				_place_glb(geo_root, "res://assets_new/models/scifi_lab/FloorTile_Double_Hallway.glb", Vector3(0.0, 0.0, 0.0), 0.0, Vector3.ONE)
			else:
				_place_glb(geo_root, "res://assets_new/models/scifi_lab/FloorTile_Basic.glb", Vector3(ix * 2.0, 0.0, iz * 2.0), 0.0, Vector3.ONE)
	_add_ring_boundaries(geo_root, mint, violet)

	for ix in [-6.0, -2.0, 2.0, 6.0]:
		var wall := "res://assets_new/models/scifi_lab/DoorDouble_Wall_SideA.glb" if ix == -2.0 else "res://assets_new/models/scifi_lab/LongWindow_Wall_SideA.glb"
		_place_glb(bg_root, wall, Vector3(ix, 0.0, -4.4), 0.0, Vector3.ONE)
		_place_glb(bg_root, "res://assets_new/models/scifi_lab/Column_1.glb", Vector3(ix - 2.0, 0.0, -4.0), 0.0, Vector3.ONE)
	_place_glb(bg_root, "res://assets_new/models/scifi_lab/Column_1.glb", Vector3(8.0, 0.0, -4.0), 0.0, Vector3.ONE)

	_place_glb(bg_root, "res://assets_new/models/scifi_lab/Props_Capsule.glb", Vector3(-7.4, 0.0, -3.1), 25.0, Vector3.ONE * 1.4)
	_place_glb(bg_root, "res://assets_new/models/scifi_lab/Props_Capsule.glb", Vector3(7.4, 0.0, -3.1), -25.0, Vector3.ONE * 1.4)
	_place_glb(bg_root, "res://assets_new/models/scifi_lab/Props_Computer.glb", Vector3(-2.6, 0.0, -3.4), 10.0, Vector3.ONE * 1.25)
	_place_glb(bg_root, "res://assets_new/models/scifi_lab/Props_Computer.glb", Vector3(2.6, 0.0, -3.4), -10.0, Vector3.ONE * 1.25)
	_place_glb(bg_root, "res://assets_new/models/scifi_lab/Props_ContainerFull.glb", Vector3(-8.4, 0.0, -1.0), 90.0, Vector3.ONE * 1.2)
	_place_glb(bg_root, "res://assets_new/models/scifi_lab/Props_Crate.glb", Vector3(8.4, 0.0, -1.0), -90.0, Vector3.ONE * 1.25)

	_place_box(bg_root, Vector3(2.4, 1.2, 0.14), Vector3(-5.8, 2.3, -3.9), Color(0.1, 0.9, 0.75), Color(0.18, 1.0, 0.80), 3.2)
	_place_box(bg_root, Vector3(2.4, 1.2, 0.14), Vector3(5.8, 2.3, -3.9), Color(0.7, 0.2, 1.0), Color(0.76, 0.28, 1.0), 3.2)

	for x in [-4.0, 0.0, 4.0]:
		_place_light(env_root, Vector3(x, 3.8, -0.6), Color(0.45, 1.0, 0.86), 4.6, 13.0)
	_place_light(env_root, Vector3(0.0, 2.8, 3.6), Color(0.60, 0.90, 1.0), 3.4, 14.0)


func _build_grand_boulevard(geo_root: Node3D, bg_root: Node3D, env_root: Node3D, plan: Dictionary) -> void:
	var gold := Color(1.0, 0.78, 0.22)
	var magenta := Color(0.95, 0.28, 0.88)
	_add_wet_asphalt_base(geo_root, gold, magenta, 0.68)
	_tile_new_street(geo_root, true)
	_add_ring_boundaries(geo_root, gold, magenta)

	_add_city_skyline(bg_root, -11.5, Color(0.12, 0.07, 0.18), Color(1.0, 0.72, 0.24), Color(0.88, 0.28, 1.0), plan["skyline"])
	_place_glb(bg_root, "res://assets_new/models/environment/Building2_Large.glb", Vector3(-6.8, 0.0, -7.8), 12.0, Vector3(1.1, 1.2, 1.0))
	_place_glb(bg_root, "res://assets_new/models/environment/Building3_Big.glb", Vector3(6.8, 0.0, -7.8), -12.0, Vector3(1.1, 1.2, 1.0))

	_place_box(bg_root, Vector3(0.38, 5.2, 0.38), Vector3(-4.2, 2.6, -5.0), Color(0.2, 0.12, 0.28), Color(0.95, 0.30, 0.90), 2.8)
	_place_box(bg_root, Vector3(0.38, 5.2, 0.38), Vector3(4.2, 2.6, -5.0), Color(0.2, 0.12, 0.28), Color(0.95, 0.30, 0.90), 2.8)
	_place_box(bg_root, Vector3(8.8, 0.48, 0.45), Vector3(0.0, 5.1, -5.0), Color(0.25, 0.18, 0.08), Color(1.0, 0.80, 0.22), 3.6)

	for x in [-6.5, -2.8, 2.8, 6.5]:
		_place_glb(bg_root, "res://assets_new/models/environment/Streetlight_Double.glb", Vector3(x, 0.0, -4.6), 0.0, Vector3.ONE * 3.4)
	_place_glb(bg_root, "res://assets_new/models/props/Cyber_Antenna.glb", Vector3(-4.2, 5.2, -5.0), 0.0, Vector3.ONE * 1.4)
	_place_glb(bg_root, "res://assets_new/models/props/Cyber_Antenna.glb", Vector3(4.2, 5.2, -5.0), 0.0, Vector3.ONE * 1.4)
	_place_glb(bg_root, "res://assets_new/models/props/Cyber_Terminal.glb", Vector3(-6.2, 0.0, -3.5), 30.0, Vector3.ONE * 1.15)
	_place_glb(bg_root, "res://assets_new/models/props/Cyber_Terminal.glb", Vector3(6.2, 0.0, -3.5), -30.0, Vector3.ONE * 1.15)

	_place_light(env_root, Vector3(-4.5, 4.6, -3.5), Color(1.0, 0.52, 0.22), 5.5, 16.0)
	_place_light(env_root, Vector3(4.5, 4.6, -3.5), Color(0.88, 0.32, 1.0), 5.5, 16.0)
	_place_light(env_root, Vector3(0.0, 3.4, 4.2), Color(1.0, 0.84, 0.50), 3.9, 16.0)


func _build_seeded_side_props(parent: Node3D, plan: Dictionary) -> void:
	var side_props: Array = plan.get("side_props", [])
	for p in side_props:
		var pos := Vector3(float(p["x"]), float(p["y"]), float(p["z"]))
		var sc := Vector3.ONE * float(p["scale"])
		_place_glb(parent, str(p["path"]), pos, float(p["rot_y"]), sc)


func _build_decorative_wear(parent: Node3D, plan: Dictionary) -> void:
	var patches: Array = plan.get("wear_patches", [])
	var count := mini(patches.size(), MAX_WEAR_PATCHES)
	for i in range(count):
		var wp: Dictionary = patches[i]
		var cause := str(wp["cause"])
		var mi := MeshInstance3D.new()
		mi.name = "Wear_%s_%d" % [cause, i]
		var bm := BoxMesh.new()
		bm.size = Vector3(float(wp["w"]), 0.008, float(wp["d"]))
		mi.mesh = bm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = _get_wear_material(cause)
		mi.position = Vector3(float(wp["x"]), float(wp["y"]), float(wp["z"]))
		mi.rotation_degrees = Vector3(0.0, float(wp["rot_y"]), 0.0)
		parent.add_child(mi)


func _build_ambient_particles(parent: Node3D, theme: String, tint_color: Color) -> void:
	var particles := GPUParticles3D.new()
	particles.name = "AmbientParticles"
	particles.position = Vector3(0.0, 1.6, -2.8)
	particles.amount = 32
	particles.lifetime = 3.6
	particles.preprocess = 1.0

	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(8.5, 1.5, 1.2)
	pmat.direction = Vector3(0.1, 1.0, 0.0)
	pmat.spread = 28.0
	pmat.initial_velocity_min = 0.25
	pmat.initial_velocity_max = 0.75
	pmat.gravity = Vector3(0.0, 0.08 if theme == "industrial_crossroads" else -0.04, 0.0)
	pmat.scale_min = 0.08
	pmat.scale_max = 0.22
	pmat.color = tint_color
	particles.process_material = pmat

	var quad := QuadMesh.new()
	quad.size = Vector2(0.28, 0.28)
	var draw_mat := StandardMaterial3D.new()
	draw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	draw_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	draw_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	draw_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	draw_mat.vertex_color_use_as_albedo = true
	draw_mat.albedo_color = tint_color
	var tex_path := "res://assets_new/vfx/smoke_01.png" if theme == "underground_clinic" else "res://assets_new/vfx/spark_01.png"
	if ResourceLoader.exists(tex_path):
		draw_mat.albedo_texture = load(tex_path) as Texture2D
	quad.material = draw_mat
	particles.draw_pass_1 = quad

	parent.add_child(particles)


func set_crowd_focus_x(x: float) -> void:
	crowd_look_x = clampf(x, -7.0, 7.0)


func cheer_crowd(duration: float = 1.25, shout_override: String = "") -> void:
	crowd_hype_timer = maxf(crowd_hype_timer, duration)
	var shown := 0
	for i in range(crowd_members.size()):
		var m: Dictionary = crowd_members[i]
		var lbl := m.get("label") as Label3D
		if lbl != null and (shout_override != "" or (i % 2 == 0 and randf() < 0.7)):
			if shown >= 2:
				break
			lbl.text = shout_override if shout_override != "" else str(CROWD_SHOUTS[randi() % CROWD_SHOUTS.size()])
			lbl.visible = true
			shown += 1


func _process(delta: float) -> void:
	crowd_anim_t += delta
	if crowd_hype_timer > 0.0:
		crowd_hype_timer = maxf(0.0, crowd_hype_timer - delta)

	var is_hyped := crowd_hype_timer > 0.0
	var target_anim := "CROWD_HYPE" if is_hyped else "CROWD_IDLE"
	for m in crowd_members:
		var root := m["root"] as Node3D
		if not is_instance_valid(root):
			continue
		var phase: float = float(m["phase"])
		var base_x: float = float(m["base_x"])
		var base_y: float = float(m["base_y"])
		var base_z: float = float(m["base_z"])

		var anim := m["animator"] as FighterAnimator
		if is_instance_valid(anim) and anim.state != target_anim:
			anim.play(target_anim, 0.5)

		var hop := absf(sin(crowd_anim_t * 10.5 + phase)) * 0.14 if is_hyped else 0.0
		root.position = Vector3(base_x, base_y + hop, base_z)

		var target_yaw := clampf((crowd_look_x - base_x) * 0.10, -0.55, 0.55)
		root.rotation.y = lerpf(root.rotation.y, target_yaw, clampf(delta * 6.0, 0.0, 1.0))

		var lbl := m.get("label") as Label3D
		if lbl != null:
			lbl.visible = crowd_hype_timer > 0.12 and lbl.visible


func _build_cheering_crowd(crowd_root: Node3D, plan: Dictionary) -> void:
	var crowd_plan: Array = plan.get("crowd_plan", [])
	for i in range(crowd_plan.size()):
		var spec: Dictionary = crowd_plan[i]
		var pos := Vector3(float(spec["x"]), float(spec["y"]), float(spec["z"]))
		var npc := Node3D.new()
		npc.name = "CrowdNPC_%d" % i
		npc.position = pos
		npc.scale = Vector3.ONE * float(spec["scale"])
		crowd_root.add_child(npc)

		var model_name := str(spec["model"])
		var path := "res://assets_new/models/characters/%s.glb" % model_name
		var anim := FighterAnimator.new()
		npc.add_child(anim)
		var packed := _get_cached_scene(path)
		if packed != null:
			var model_inst := packed.instantiate()
			npc.add_child(model_inst)
			anim.bind_to_model(model_inst)
		var phase := float(spec["phase"])
		anim.play("CROWD_IDLE", 0.5)
		anim.state_time = phase

		var lbl: Label3D = null
		if bool(spec["has_label"]):
			lbl = Label3D.new()
			lbl.text = "WOO!"
			lbl.position = Vector3(0.0, 2.08, 0.0)
			lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lbl.no_depth_test = true
			lbl.font_size = 34
			lbl.outline_size = 8
			lbl.modulate = SHOUT_COLORS[int(spec["color_idx"]) % SHOUT_COLORS.size()]
			lbl.visible = false
			npc.add_child(lbl)

		crowd_members.append({
			"root": npc,
			"animator": anim,
			"label": lbl,
			"phase": phase,
			"base_x": pos.x,
			"base_y": pos.y,
			"base_z": pos.z,
		})
