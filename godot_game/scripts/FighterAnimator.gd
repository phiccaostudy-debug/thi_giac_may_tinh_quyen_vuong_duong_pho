extends Node
class_name FighterAnimator

## Dual-Mode Skeleton3D Animator:
##   1. Uses real Quaternius GLB animations (native on Cyber_Fighter / Cyber_Mech_Enemy,
##      and kinematically retargeted at load time from Cyber_Fighter.glb onto Hero_Punk_Male,
##      all 4 Bosses, and Crowd NPCs — eliminating robotic/stiff poses).
##   2. Smoothly crossfades back to procedural combat stances ONLY for gameplay-specific poses
##      not in the GLB library (BLOCK, DUCK, SPECIAL_BEAM, JUMP, WINDUP*).

const SOURCE_GLB_PATH := "res://assets_new/models/characters/Cyber_Fighter.glb"
const RETARGET_CLIPS := [
	"CharacterArmature|Idle_Neutral",
	"CharacterArmature|Run",
	"CharacterArmature|Punch_Left",
	"CharacterArmature|Punch_Right",
	"CharacterArmature|Kick_Left",
	"CharacterArmature|Kick_Right",
	"CharacterArmature|Sword_Slash",
	"CharacterArmature|HitRecieve",
	"CharacterArmature|HitRecieve_2",
	"CharacterArmature|Death",
	"CharacterArmature|Wave",
]
const LOOP_CLIPS := {
	"CharacterArmature|Idle_Neutral": true,
	"CharacterArmature|Run": true,
	"CharacterArmature|Wave": true,
	"CharacterArmature|Idle": true,
	"CharacterArmature|Walk": true,
}

const HUMANOID_CLIP_MAP := {
	"IDLE": ["CharacterArmature|Idle_Neutral", 1.05],
	"WALK": ["CharacterArmature|Run", 1.05],
	"JAB_LEFT": ["CharacterArmature|Punch_Left", 1.85],
	"CROSS_RIGHT": ["CharacterArmature|Punch_Right", 1.75],
	"HOOK_LEFT": ["CharacterArmature|Punch_Left", 1.65],
	"UPPERCUT_RIGHT": ["CharacterArmature|Punch_Right", 1.55],
	"FRONT_KICK": ["CharacterArmature|Kick_Right", 1.65],
	"ROUNDHOUSE_KICK": ["CharacterArmature|Kick_Left", 1.60],
	"AIR_KICK": ["CharacterArmature|Kick_Left", 1.60],
	"WHIP_LOW": ["CharacterArmature|Sword_Slash", 1.55],
	"WHIP_HIGH": ["CharacterArmature|Sword_Slash", 1.55],
	"HIT": ["CharacterArmature|HitRecieve", 1.35],
	"STUNNED": ["CharacterArmature|HitRecieve_2", 0.65],
	"KO": ["CharacterArmature|Death", 1.20],
	"VICTORY": ["CharacterArmature|Wave", 1.35],
	"CROWD_HYPE": ["CharacterArmature|Wave", 1.35],
	"CROWD_IDLE": ["CharacterArmature|Idle_Neutral", 0.90],
}

const MECH_CLIP_MAP := {
	"IDLE": ["CharacterArmature|Idle", 1.00],
	"WALK": ["CharacterArmature|Walk", 1.15],
	"JUMP": ["CharacterArmature|Jump", 1.00],
	"JAB_LEFT": ["CharacterArmature|Attack", 1.50],
	"CROSS_RIGHT": ["CharacterArmature|Attack", 1.50],
	"HOOK_LEFT": ["CharacterArmature|Attack", 1.50],
	"UPPERCUT_RIGHT": ["CharacterArmature|Attack", 1.50],
	"FRONT_KICK": ["CharacterArmature|Attack", 1.50],
	"ROUNDHOUSE_KICK": ["CharacterArmature|Attack", 1.50],
	"AIR_KICK": ["CharacterArmature|Attack", 1.50],
	"WHIP_LOW": ["CharacterArmature|Attack", 1.50],
	"WHIP_HIGH": ["CharacterArmature|Attack", 1.50],
	"SPECIAL_BEAM": ["CharacterArmature|Shoot", 1.30],
	"KO": ["CharacterArmature|Death", 1.10],
	"VICTORY": ["CharacterArmature|Idle", 1.20],
}

var skeleton: Skeleton3D = null
var anim_player: AnimationPlayer = null
var is_mech_rig: bool = false
var using_clip: bool = false

var bone_idx: Dictionary = {}
var rest_rot: Dictionary = {}
var current_rot: Dictionary = {}
var rest_pelvis_pos: Vector3 = Vector3.ZERO
var pelvis_pos_scale: float = 1.0
var is_quaternius_rig: bool = false
var bone_global_rest: Array[Basis] = []
var bone_parent_idx: Array[int] = []
var bone_names_list: Array[String] = []

var state: String = "IDLE"
var state_time: float = 0.0
var state_duration: float = 0.4
var blend_speed: float = 20.0


func has_real_clips() -> bool:
	return anim_player != null and anim_player.get_animation_list().size() > 0


func bind_to_model(model_root: Node) -> void:
	skeleton = _find_skeleton(model_root)
	if skeleton == null:
		return

	bone_idx.clear()
	rest_rot.clear()
	current_rot.clear()
	bone_global_rest.clear()
	bone_parent_idx.clear()
	bone_names_list.clear()

	var n_bones := skeleton.get_bone_count()
	for i in range(n_bones):
		var bname := skeleton.get_bone_name(i)
		bone_names_list.append(bname)
		bone_idx[bname] = i
		var q := skeleton.get_bone_rest(i).basis.get_rotation_quaternion()
		rest_rot[bname] = q
		current_rot[bname] = q
		bone_global_rest.append(skeleton.get_bone_global_rest(i).basis)
		bone_parent_idx.append(skeleton.get_bone_parent(i))

	is_quaternius_rig = bone_idx.has("Hips") and not bone_idx.has("pelvis")
	var pel_name := "Hips" if is_quaternius_rig else "pelvis"
	if bone_idx.has(pel_name):
		rest_pelvis_pos = skeleton.get_bone_rest(bone_idx[pel_name]).origin
		pelvis_pos_scale = 0.01 if is_quaternius_rig or rest_pelvis_pos.length() < 0.05 else 1.0
	else:
		pelvis_pos_scale = 1.0

	anim_player = _find_anim_player(model_root)
	if anim_player != null and anim_player.get_animation_list().size() > 0:
		is_mech_rig = anim_player.has_animation("CharacterArmature|Attack") and not anim_player.has_animation("CharacterArmature|Idle_Neutral")
		_configure_clip_loops(anim_player)
	elif is_quaternius_rig:
		is_mech_rig = false
		anim_player = _build_retargeted_anim_player(model_root, skeleton)

	play(state, state_duration)


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for ch in node.get_children():
		var found := _find_skeleton(ch)
		if found != null:
			return found
	return null


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for ch in node.get_children():
		var found := _find_anim_player(ch)
		if found != null:
			return found
	return null


func _configure_clip_loops(ap: AnimationPlayer) -> void:
	for anim_name in ap.get_animation_list():
		var anim := ap.get_animation(anim_name)
		if anim != null:
			anim.loop_mode = Animation.LOOP_LINEAR if LOOP_CLIPS.has(String(anim_name)) else Animation.LOOP_NONE


func _build_retargeted_anim_player(model_root: Node, tgt_skel: Skeleton3D) -> AnimationPlayer:
	if not ResourceLoader.exists(SOURCE_GLB_PATH):
		return null
	var src_packed := load(SOURCE_GLB_PATH) as PackedScene
	if src_packed == null:
		return null
	var src_inst := src_packed.instantiate() as Node3D
	if src_inst == null:
		return null
	src_inst.visible = false
	model_root.add_child(src_inst)

	var src_ap := _find_anim_player(src_inst)
	var src_skel := _find_skeleton(src_inst)
	if src_ap == null or src_skel == null:
		src_inst.free()
		return null

	var lib := AnimationLibrary.new()
	var skel_rel := String(model_root.get_path_to(tgt_skel))
	var tgt_rest := _skel_rest_globals(tgt_skel)
	var src_rest := _skel_rest_globals(src_skel)

	for clip_name in RETARGET_CLIPS:
		if not src_ap.has_animation(clip_name):
			continue
		var src_anim := src_ap.get_animation(clip_name)
		if src_anim == null:
			continue
		var retargeted := _retarget_single_clip(src_ap, src_skel, src_rest, src_anim, clip_name, tgt_skel, tgt_rest, skel_rel)
		lib.add_animation(clip_name, retargeted)

	src_inst.free()

	var ap := AnimationPlayer.new()
	ap.name = "RetargetedAnimPlayer"
	model_root.add_child(ap)
	ap.root_node = NodePath("..")
	ap.add_animation_library("", lib)
	return ap


func _retarget_single_clip(
	src_ap: AnimationPlayer,
	src_skel: Skeleton3D,
	src_rest: Array[Transform3D],
	src_anim: Animation,
	clip_name: String,
	tgt_skel: Skeleton3D,
	tgt_rest: Array[Transform3D],
	skel_rel: String
) -> Animation:
	var out := Animation.new()
	out.length = src_anim.length
	out.step = 1.0 / 24.0
	out.loop_mode = Animation.LOOP_LINEAR if LOOP_CLIPS.has(clip_name) else Animation.LOOP_NONE

	var tracked_bones := [
		"Hips", "Abdomen", "Torso", "Chest", "Neck", "Head",
		"Shoulder.L", "UpperArm.L", "LowerArm.L", "Hand.L",
		"Shoulder.R", "UpperArm.R", "LowerArm.R", "Hand.R",
		"UpperLeg.L", "LowerLeg.L", "Foot.L",
		"UpperLeg.R", "LowerLeg.R", "Foot.R",
	]
	var rot_tracks := {}
	for bname in tracked_bones:
		var bi := tgt_skel.find_bone(bname)
		if bi == -1:
			continue
		var tr := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(tr, NodePath("%s:%s" % [skel_rel, bname]))
		out.track_set_interpolation_type(tr, Animation.INTERPOLATION_LINEAR)
		rot_tracks[bi] = tr

	var hips_idx := tgt_skel.find_bone("Hips")
	var src_hips_idx := src_skel.find_bone("Hips")
	var hips_pos_track := -1
	if hips_idx != -1 and src_hips_idx != -1:
		hips_pos_track = out.add_track(Animation.TYPE_POSITION_3D)
		out.track_set_path(hips_pos_track, NodePath("%s:Hips" % skel_rel))
		out.track_set_interpolation_type(hips_pos_track, Animation.INTERPOLATION_LINEAR)

	var sample_dt := 1.0 / 24.0
	var steps := maxi(2, int(ceilf(src_anim.length / sample_dt)))
	var src_bone_count := src_skel.get_bone_count()
	var src_g: Array[Transform3D] = []
	src_g.resize(src_bone_count)
	var src_hips_rest_z := maxf(absf(src_rest[src_hips_idx].origin.z), 0.001) if src_hips_idx != -1 else 1.0
	var tgt_hips_rest_origin := tgt_skel.get_bone_rest(hips_idx).origin if hips_idx != -1 else Vector3.ZERO
	var height_ratio := absf(tgt_rest[hips_idx].origin.z) / src_hips_rest_z if hips_idx != -1 else 1.0

	src_ap.play(clip_name)
	for s in range(steps + 1):
		var t := minf(float(s) * sample_dt, src_anim.length)
		src_ap.seek(t, true)
		src_ap.advance(0.0)
		src_skel.force_update_all_bone_transforms()
		for i in range(src_bone_count):
			src_g[i] = src_skel.get_bone_global_pose(i)

		var local_q := _retarget_frame_quats(src_skel, src_g, tgt_skel, tgt_rest)
		for bi in rot_tracks.keys():
			out.rotation_track_insert_key(int(rot_tracks[bi]), t, local_q[bi])

		if hips_pos_track != -1:
			var dy_skel := (src_g[src_hips_idx].origin.z - src_rest[src_hips_idx].origin.z) * height_ratio
			var pos_val := tgt_hips_rest_origin + Vector3(0.0, 0.0, dy_skel)
			out.position_track_insert_key(hips_pos_track, t, pos_val)

	src_ap.stop()
	return out


func _make_frame_basis(left_pos: Vector3, right_pos: Vector3, up_base: Vector3, up_tip: Vector3) -> Basis:
	var x_axis := (left_pos - right_pos).normalized()
	var y_raw := (up_tip - up_base).normalized()
	var z_axis := x_axis.cross(y_raw).normalized()
	if z_axis.length_squared() < 0.0001:
		return Basis.IDENTITY
	var y_axis := z_axis.cross(x_axis).normalized()
	return Basis(x_axis, y_axis, z_axis).orthonormalized()


func _retarget_frame_quats(
	skel_src: Skeleton3D,
	src_g: Array[Transform3D],
	skel_tgt: Skeleton3D,
	tgt_rest: Array[Transform3D]
) -> Dictionary:
	var n := skel_tgt.get_bone_count()
	var tgt_global_b: Array[Basis] = []
	tgt_global_b.resize(n)

	var src_hips_b := _make_frame_basis(
		src_g[skel_src.find_bone("UpperLeg.L")].origin,
		src_g[skel_src.find_bone("UpperLeg.R")].origin,
		src_g[skel_src.find_bone("Hips")].origin,
		src_g[skel_src.find_bone("Torso")].origin
	)
	var tgt_hips_rest_b := _make_frame_basis(
		tgt_rest[skel_tgt.find_bone("UpperLeg.L")].origin,
		tgt_rest[skel_tgt.find_bone("UpperLeg.R")].origin,
		tgt_rest[skel_tgt.find_bone("Hips")].origin,
		tgt_rest[skel_tgt.find_bone("Torso")].origin
	)
	var hips_delta := src_hips_b * tgt_hips_rest_b.inverse()

	var src_chest_b := _make_frame_basis(
		src_g[skel_src.find_bone("UpperArm.L")].origin,
		src_g[skel_src.find_bone("UpperArm.R")].origin,
		src_g[skel_src.find_bone("Torso")].origin,
		src_g[skel_src.find_bone("Neck")].origin
	)
	var tgt_chest_rest_b := _make_frame_basis(
		tgt_rest[skel_tgt.find_bone("UpperArm.L")].origin,
		tgt_rest[skel_tgt.find_bone("UpperArm.R")].origin,
		tgt_rest[skel_tgt.find_bone("Torso")].origin,
		tgt_rest[skel_tgt.find_bone("Neck")].origin
	)
	var chest_delta := src_chest_b * tgt_chest_rest_b.inverse()

	var chain_child := {
		"UpperArm.L": "LowerArm.L",
		"LowerArm.L": "Hand.L",
		"UpperArm.R": "LowerArm.R",
		"LowerArm.R": "Hand.R",
		"UpperLeg.L": "LowerLeg.L",
		"LowerLeg.L": "Foot.L",
		"UpperLeg.R": "LowerLeg.R",
		"LowerLeg.R": "Foot.R",
		"Neck": "Head",
	}

	var out_q := {}
	for i in range(n):
		var bname := skel_tgt.get_bone_name(i)
		var pidx := skel_tgt.get_bone_parent(i)
		var p_g := Basis.IDENTITY if pidx == -1 else tgt_global_b[pidx]
		var desired_g := p_g * skel_tgt.get_bone_rest(i).basis

		if bname == "Hips" or bname == "Abdomen":
			desired_g = (hips_delta * tgt_rest[i].basis).orthonormalized()
		elif bname == "Torso" or bname == "Chest" or bname == "Shoulder.L" or bname == "Shoulder.R":
			desired_g = (chest_delta * tgt_rest[i].basis).orthonormalized()
		elif chain_child.has(bname):
			var cname := str(chain_child[bname])
			var si := skel_src.find_bone(bname)
			var sci := skel_src.find_bone(cname)
			var tci := skel_tgt.find_bone(cname)
			if si != -1 and sci != -1 and tci != -1:
				var src_dir := (src_g[sci].origin - src_g[si].origin).normalized()
				var tgt_dir := (tgt_rest[tci].origin - tgt_rest[i].origin).normalized()
				if src_dir.length_squared() > 0.001 and tgt_dir.length_squared() > 0.001:
					var rot_q := Quaternion(tgt_dir, src_dir)
					desired_g = (Basis(rot_q) * tgt_rest[i].basis).orthonormalized()

		tgt_global_b[i] = desired_g
		out_q[i] = (p_g.inverse() * desired_g).get_rotation_quaternion().normalized()

	return out_q


func _skel_rest_globals(skel: Skeleton3D) -> Array[Transform3D]:
	var n := skel.get_bone_count()
	var arr: Array[Transform3D] = []
	arr.resize(n)
	for i in range(n):
		var p := skel.get_bone_parent(i)
		var lr := skel.get_bone_rest(i)
		arr[i] = lr if p == -1 else (arr[p] * lr)
	return arr


func play(new_state: String, duration: float = 0.40) -> void:
	if new_state == state and new_state in ["IDLE", "WALK", "BLOCK", "DUCK", "JUMP", "KO", "CROWD_IDLE", "CROWD_HYPE"]:
		return
	var was_using_clip := using_clip
	state = new_state
	state_time = 0.0
	state_duration = maxf(duration, 0.1)

	var clip_map := MECH_CLIP_MAP if is_mech_rig else HUMANOID_CLIP_MAP
	if anim_player != null and clip_map.has(new_state):
		var spec: Array = clip_map[new_state]
		var clip_name := str(spec[0])
		var clip_speed := float(spec[1])
		if anim_player.has_animation(clip_name):
			using_clip = true
			anim_player.play(clip_name, 0.12, clip_speed, false)
			if not (new_state in ["IDLE", "WALK", "CROWD_IDLE", "CROWD_HYPE"]):
				anim_player.seek(0.0, true)
			return

	using_clip = false
	if anim_player != null:
		if was_using_clip and skeleton != null:
			for i in range(bone_names_list.size()):
				current_rot[bone_names_list[i]] = skeleton.get_bone_pose_rotation(i)
		anim_player.stop()


func _skel_q_from_char_deg(deg: Vector3) -> Quaternion:
	var rx := Quaternion(Vector3(1, 0, 0), deg_to_rad(deg.x))
	var ry := Quaternion(Vector3(0, 0, 1), deg_to_rad(deg.y))   # Model +Y is Skel +Z
	var rz := Quaternion(Vector3(0, -1, 0), deg_to_rad(deg.z))  # Model +Z is Skel -Y
	return (ry * rx * rz).normalized()


func _process(delta: float) -> void:
	if skeleton == null or using_clip:
		return
	state_time += delta
	var t := clampf(state_time / state_duration, 0.0, 1.0)
	var strike_env := sin(t * PI)

	if is_quaternius_rig:
		_process_quaternius(delta, t, strike_env)
	else:
		_process_legacy(delta, t, strike_env)


func _process_quaternius(delta: float, t: float, strike_env: float) -> void:
	var cr: Dictionary = {}
	var pelvis_offset := Vector3.ZERO
	var smooth_in := 1.0 - pow(1.0 - clampf(t * 2.4, 0.0, 1.0), 3.0)

	cr["Torso"] = Vector3(5, 8, 0)
	cr["UpperArm.L"] = Vector3(0, -56, -46)
	cr["LowerArm.L"] = Vector3(0, -68, 72)
	cr["UpperArm.R"] = Vector3(0, 56, 46)
	cr["LowerArm.R"] = Vector3(0, 68, -72)
	cr["UpperLeg.L"] = Vector3(-12, 0, 3)
	cr["LowerLeg.L"] = Vector3(12, 0, 0)
	cr["UpperLeg.R"] = Vector3(12, 0, -3)
	cr["LowerLeg.R"] = Vector3(14, 0, 0)

	match state:
		"IDLE":
			var bob := sin(state_time * 4.8)
			pelvis_offset = Vector3(0, bob * 0.032, 0)
			cr["Torso"] = Vector3(5 + bob * 2.2, 10, 0)
		"WALK":
			var s := sin(state_time * 10.0)
			pelvis_offset = Vector3(0, absf(cos(state_time * 10.0)) * 0.045, 0)
			cr["Torso"] = Vector3(8, s * 10.0, 0)
			cr["UpperLeg.L"] = Vector3(-s * 34.0 - 6.0, 0, 3)
			cr["LowerLeg.L"] = Vector3(maxf(0.0, s) * 38.0 + 10.0, 0, 0)
			cr["UpperLeg.R"] = Vector3(s * 34.0 - 6.0, 0, -3)
			cr["LowerLeg.R"] = Vector3(maxf(0.0, -s) * 38.0 + 10.0, 0, 0)
		"JUMP":
			pelvis_offset = Vector3(0, 0.14 * smooth_in, 0)
			cr["Torso"] = Vector3(14 * smooth_in, 0, 0)
			cr["UpperLeg.L"] = Vector3(-56, 0, 5)
			cr["LowerLeg.L"] = Vector3(36, 0, 0)
			cr["UpperLeg.R"] = Vector3(-44, 0, -5)
			cr["LowerLeg.R"] = Vector3(32, 0, 0)
			cr["UpperArm.L"] = Vector3(0, -34, -22)
			cr["UpperArm.R"] = Vector3(0, 34, 22)
		"AIR_KICK":
			var e := strike_env
			pelvis_offset = Vector3(0, 0.12, 0.14 * e)
			cr["Torso"] = Vector3(-16 * e, 16 * e, 0)
			cr["UpperLeg.R"] = Vector3(-84 * e, 0, -4)
			cr["LowerLeg.R"] = Vector3(-78 * e, 0, 0)
			cr["UpperLeg.L"] = Vector3(-48, 0, 5)
			cr["LowerLeg.L"] = Vector3(36, 0, 0)
		"SPECIAL_BEAM":
			pelvis_offset = Vector3(0, -0.12 * smooth_in, 0.16 * smooth_in)
			cr["Abdomen"] = Vector3(8 * smooth_in, -12 * smooth_in, 0)
			cr["Torso"] = Vector3(8 * smooth_in, -14 * smooth_in, 0)
			cr["UpperArm.R"] = Vector3(0, 74 * smooth_in, 24 * smooth_in)
			cr["LowerArm.R"] = Vector3(0, 74 * smooth_in, -88 * smooth_in)
			cr["UpperArm.L"] = Vector3(0, -72 * smooth_in, -16 * smooth_in)
			cr["LowerArm.L"] = Vector3(-8 * smooth_in, -10 * smooth_in, 8 * smooth_in)
			cr["UpperLeg.L"] = Vector3(-22 * smooth_in, 0, 12 * smooth_in)
			cr["UpperLeg.R"] = Vector3(18 * smooth_in, 0, -12 * smooth_in)
		"BLOCK":
			pelvis_offset = Vector3(0, -0.06, -0.04)
			cr["Torso"] = Vector3(12, 0, 0)
			cr["Head"] = Vector3(10, 0, 0)
			cr["UpperArm.L"] = Vector3(0, -68, -22)
			cr["LowerArm.L"] = Vector3(0, -35, 82)
			cr["UpperArm.R"] = Vector3(0, 68, 22)
			cr["LowerArm.R"] = Vector3(0, 35, -82)
		"DUCK":
			pelvis_offset = Vector3(0, -0.44, 0.05)
			cr["Abdomen"] = Vector3(24, 0, 0)
			cr["Torso"] = Vector3(20, 0, 0)
			cr["UpperLeg.L"] = Vector3(-68, 0, 8)
			cr["LowerLeg.L"] = Vector3(28, 0, 0)
			cr["UpperLeg.R"] = Vector3(-68, 0, -8)
			cr["LowerLeg.R"] = Vector3(28, 0, 0)
		"WINDUP":
			var pulse := sin(state_time * 16.0) * 0.5 + 0.5
			pelvis_offset = Vector3(0, -0.08, -0.10)
			cr["Torso"] = Vector3(-10, -28, 0)
			cr["UpperArm.R"] = Vector3(0, -25, 20 + pulse * 14)
			cr["LowerArm.R"] = Vector3(0, 45, -62)
		"WINDUP_LOW":
			pelvis_offset = Vector3(0, -0.38, -0.10)
			cr["Abdomen"] = Vector3(24, -18, 0)
			cr["Torso"] = Vector3(22, -20, 0)
			cr["UpperLeg.L"] = Vector3(-56, 0, 10)
			cr["LowerLeg.L"] = Vector3(26, 0, 0)
			cr["UpperLeg.R"] = Vector3(-56, 0, -10)
			cr["LowerLeg.R"] = Vector3(26, 0, 0)
			cr["UpperArm.R"] = Vector3(0, -20, 64)
			cr["LowerArm.R"] = Vector3(0, 20, 42)
		"WINDUP_HIGH":
			pelvis_offset = Vector3(0, 0.08, -0.06)
			cr["Torso"] = Vector3(-14, -22, 0)
			cr["UpperArm.R"] = Vector3(0, 18, -62)
			cr["LowerArm.R"] = Vector3(0, 18, -76)
			cr["UpperArm.L"] = Vector3(0, -24, 38)
			cr["LowerArm.L"] = Vector3(0, -24, 62)
		"WINDUP_BOMB":
			pelvis_offset = Vector3(0, 0.04, -0.14)
			cr["Torso"] = Vector3(-18, 0, 0)
			cr["UpperArm.L"] = Vector3(0, -16, 62)
			cr["LowerArm.L"] = Vector3(0, -16, 78)
			cr["UpperArm.R"] = Vector3(0, 16, -62)
			cr["LowerArm.R"] = Vector3(0, 16, -78)
		"HIT":
			var e := strike_env
			pelvis_offset = Vector3(0, -0.04 * e, -0.18 * e)
			cr["Torso"] = Vector3(-26 * e, 16 * e, 0)
			cr["Head"] = Vector3(-22 * e, 0, 0)
		"STUNNED":
			var sway := sin(state_time * 7.0)
			pelvis_offset = Vector3(sway * 0.08, -0.08, 0)
			cr["Torso"] = Vector3(16, sway * 14.0, sway * 12.0)
			cr["Head"] = Vector3(22, -sway * 18.0, 0)
		"KO":
			var fall := clampf(state_time / 0.45, 0.0, 1.0)
			pelvis_offset = Vector3(0, -0.82 * fall, -0.45 * fall)
			cr["Hips"] = Vector3(-86 * fall, 0, 10 * fall)
			cr["UpperArm.L"] = Vector3(-40 * fall, 0, -25)
			cr["UpperArm.R"] = Vector3(-40 * fall, 0, 25)

	var alpha := clampf(delta * blend_speed, 0.0, 1.0)
	var cur_g: Array[Basis] = []
	cur_g.resize(bone_names_list.size())

	for i in range(bone_names_list.size()):
		var bname := bone_names_list[i]
		var pidx := bone_parent_idx[i]
		var p_g_cur: Basis = Basis.IDENTITY if pidx == -1 else cur_g[pidx]
		var b_g_rest := bone_global_rest[i]
		var local_rest_q: Quaternion = rest_rot[bname]

		var target_q: Quaternion
		if cr.has(bname):
			var cq := Basis(_skel_q_from_char_deg(cr[bname]))
			var tgt_g := cq * b_g_rest
			cur_g[i] = tgt_g
			target_q = (p_g_cur.inverse() * tgt_g).get_rotation_quaternion()
		else:
			cur_g[i] = p_g_cur * Basis(local_rest_q)
			target_q = local_rest_q

		var cur_q: Quaternion = current_rot[bname].slerp(target_q, alpha)
		current_rot[bname] = cur_q
		skeleton.set_bone_pose_rotation(i, cur_q)

	if bone_idx.has("Hips"):
		var pidx: int = bone_idx["Hips"]
		var cur_pos := skeleton.get_bone_pose_position(pidx)
		skeleton.set_bone_pose_position(pidx, cur_pos.lerp(rest_pelvis_pos + pelvis_offset * pelvis_pos_scale, alpha))


func _process_legacy(delta: float, _t: float, strike_env: float) -> void:
	var offsets: Dictionary = {}
	var pelvis_offset := Vector3.ZERO
	offsets["upperarm_l"] = Vector3(14, 34, -52)
	offsets["lowerarm_l"] = Vector3(0, -8, -88)
	offsets["upperarm_r"] = Vector3(14, -34, 52)
	offsets["lowerarm_r"] = Vector3(0, 8, 88)
	offsets["spine_01"] = Vector3(5, 0, 0)

	match state:
		"IDLE":
			var bob := sin(state_time * 4.8)
			pelvis_offset = Vector3(0, bob * 0.032, 0)
			offsets["spine_02"] = Vector3(4 + bob * 2.2, 12, 0)
		"BLOCK":
			pelvis_offset = Vector3(0, -0.06, -0.04)
			offsets["spine_02"] = Vector3(12, 0, 0)
			offsets["upperarm_l"] = Vector3(44, 52, -18)
			offsets["upperarm_r"] = Vector3(44, -52, 18)
		"DUCK":
			pelvis_offset = Vector3(0, -0.44, 0.05)
			offsets["spine_01"] = Vector3(24, 0, 0)
			offsets["spine_02"] = Vector3(20, 0, 0)
		"HIT":
			var e := strike_env
			pelvis_offset = Vector3(0, -0.04 * e, -0.18 * e)
			offsets["spine_02"] = Vector3(-26 * e, 16 * e, 0)
		"STUNNED":
			var sway := sin(state_time * 7.0)
			pelvis_offset = Vector3(sway * 0.08, -0.08, 0)
			offsets["spine_02"] = Vector3(16, sway * 14.0, sway * 12.0)

	var alpha := clampf(delta * blend_speed, 0.0, 1.0)
	for bname in bone_names_list:
		var idx: int = bone_idx[bname]
		var target_q: Quaternion = rest_rot[bname]
		if offsets.has(bname):
			var d: Vector3 = offsets[bname]
			var q_off := Quaternion.from_euler(Vector3(deg_to_rad(d.x), deg_to_rad(d.y), deg_to_rad(d.z)))
			target_q = (rest_rot[bname] * q_off).normalized()
		var cur_q: Quaternion = current_rot[bname].slerp(target_q, alpha)
		current_rot[bname] = cur_q
		skeleton.set_bone_pose_rotation(idx, cur_q)

	if bone_idx.has("pelvis"):
		var pidx: int = bone_idx["pelvis"]
		var cur_pos := skeleton.get_bone_pose_position(pidx)
		skeleton.set_bone_pose_position(pidx, cur_pos.lerp(rest_pelvis_pos + pelvis_offset * pelvis_pos_scale, alpha))


func _exit_tree() -> void:
	if anim_player != null and is_instance_valid(anim_player):
		anim_player.stop()
	anim_player = null
	skeleton = null
