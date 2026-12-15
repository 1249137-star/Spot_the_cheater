extends Node3D

## Контроллер анимаций сидящего ученика за партой:
## - встроенная анимация печати в IDE включается ТОЛЬКО когда студент реально работает в IDE;
## - при выключенном ПК / загрузке Windows / ожидании руки спокойно лежат без дёргания;
## - при CHEAT_PHONE правая рука с телефоном под партой, левая на столе, голова опущена;
## - при SLEEP корпус и голова спокойно лежат на сложенных руках на парте.

const StudentStateScript = preload("res://scripts/students/student_state.gd")
const UalRetargeterScript = preload("res://scripts/characters/ual_retargeter.gd")
const NpcWalkerScript = preload("res://scripts/characters/npc_walker.gd")

const DEFAULT_SIT_PROFILE := {
	"arm_x_scale": 0.86,
	"arm_y_off": -0.014,
	"wait_arm_dir": Vector3(-0.15, -0.77, 0.62),
	"wait_fa_dir": Vector3(-0.15, -0.18, 0.97),
	"phone_arm_l": Vector3(-0.14, -0.80, 0.58),
	"phone_arm_r": Vector3(0.10, -0.90, 0.42),
}

const SIT_PROFILES := {
	"student_sitting_anim.glb": {
		"arm_x_scale": 0.86,
		"arm_y_off": -0.012,
		"wait_arm_dir": Vector3(-0.16, -0.78, 0.60),
		"wait_fa_dir": Vector3(-0.14, -0.18, 0.97),
		"phone_arm_l": Vector3(-0.14, -0.80, 0.58),
		"phone_arm_r": Vector3(0.10, -0.90, 0.42),
	},
	"student_ulyana_anim.glb": {
		"arm_x_scale": 0.78,
		"arm_y_off": -0.016,
		"wait_arm_dir": Vector3(-0.12, -0.78, 0.61),
		"wait_fa_dir": Vector3(-0.12, -0.18, 0.98),
		"phone_arm_l": Vector3(-0.10, -0.80, 0.58),
		"phone_arm_r": Vector3(0.08, -0.90, 0.42),
	},
	"student_arseny_anim.glb": {
		"arm_x_scale": 0.86,
		"arm_y_off": -0.014,
		"wait_arm_dir": Vector3(-0.16, -0.77, 0.62),
		"wait_fa_dir": Vector3(-0.16, -0.18, 0.97),
		"phone_arm_l": Vector3(-0.14, -0.80, 0.58),
		"phone_arm_r": Vector3(0.11, -0.90, 0.42),
	},
	"student_ilya_anim.glb": {
		"arm_x_scale": 0.84,
		"arm_y_off": -0.016,
		"wait_arm_dir": Vector3(-0.14, -0.77, 0.62),
		"wait_fa_dir": Vector3(-0.15, -0.18, 0.97),
		"phone_arm_l": Vector3(-0.12, -0.80, 0.58),
		"phone_arm_r": Vector3(0.10, -0.90, 0.42),
	},
	"student_pashkevich_anim.glb": {
		"arm_x_scale": 0.80,
		"arm_y_off": -0.018,
		"wait_arm_dir": Vector3(-0.13, -0.78, 0.61),
		"wait_fa_dir": Vector3(-0.14, -0.18, 0.97),
		"phone_arm_l": Vector3(-0.11, -0.80, 0.58),
		"phone_arm_r": Vector3(0.09, -0.90, 0.42),
	},
	"student_vlad_anim.glb": {
		"arm_x_scale": 0.88,
		"arm_y_off": -0.014,
		"wait_arm_dir": Vector3(-0.16, -0.77, 0.62),
		"wait_fa_dir": Vector3(-0.16, -0.18, 0.97),
		"phone_arm_l": Vector3(-0.14, -0.80, 0.58),
		"phone_arm_r": Vector3(0.11, -0.90, 0.42),
	},
	"student_chizhik_anim.glb": {
		"arm_x_scale": 0.90,
		"arm_y_off": -0.010,
		"wait_arm_dir": Vector3(-0.18, -0.77, 0.61),
		"wait_fa_dir": Vector3(-0.18, -0.18, 0.97),
		"phone_arm_l": Vector3(-0.15, -0.80, 0.58),
		"phone_arm_r": Vector3(0.13, -0.90, 0.42),
	},
	"student_rakhlin_anim.glb": {
		"arm_x_scale": 0.76,
		"arm_y_off": -0.022,
		"wait_arm_dir": Vector3(-0.14, -0.82, 0.55),
		"wait_fa_dir": Vector3(-0.14, -0.18, 0.97),
		"phone_arm_l": Vector3(-0.14, -0.82, 0.54),
		"phone_arm_r": Vector3(0.10, -0.90, 0.42),
		"pull_typing_inward": 0.42,
	},
	"student_revenko_anim.glb": {
		"arm_x_scale": 0.90,
		"arm_y_off": -0.010,
		"wait_arm_dir": Vector3(-0.18, -0.77, 0.61),
		"wait_fa_dir": Vector3(-0.18, -0.18, 0.97),
		"phone_arm_l": Vector3(-0.15, -0.80, 0.58),
		"phone_arm_r": Vector3(0.13, -0.90, 0.42),
	},
}

@export var animation_name: String = "Idle"
@export var speed_min: float = 0.80
@export var speed_max: float = 0.94

var _place: String = ""
var _skeleton: Skeleton3D = null
var _anim_player: AnimationPlayer = null
var _anim_name: String = ""
var _has_ual_sit: bool = false
var _cur_sit_clip: String = ""
var _manager: Node = null
var _screens_sim: Node = null
var _phone_node: Node3D = null

var _t: float = 0.0
var _phase_seed: float = 0.0
var _was_typing: bool = false
var _phone_blend: float = 0.0
var _sleep_blend: float = 0.0

var _bones: Dictionary = {}
var _rest_rot: Dictionary = {}
var _cur_pose: Dictionary = {}
var _rest_hips_pos: Vector3 = Vector3.ZERO

# Предвычисленные анатомически чистые позы (через shortest-arc в СК родителя)
var _wait_arm_l: Quaternion = Quaternion.IDENTITY
var _wait_arm_r: Quaternion = Quaternion.IDENTITY
var _wait_fa_l: Quaternion = Quaternion.IDENTITY
var _wait_fa_r: Quaternion = Quaternion.IDENTITY

var _phone_arm_l: Quaternion = Quaternion.IDENTITY
var _phone_fa_l: Quaternion = Quaternion.IDENTITY
var _phone_arm_r: Quaternion = Quaternion.IDENTITY
var _phone_fa_r: Quaternion = Quaternion.IDENTITY

var _sleep_arm_l: Quaternion = Quaternion.IDENTITY
var _sleep_arm_r: Quaternion = Quaternion.IDENTITY
var _sleep_fa_l: Quaternion = Quaternion.IDENTITY
var _sleep_fa_r: Quaternion = Quaternion.IDENTITY

var _hand_arm_r: Quaternion = Quaternion.IDENTITY
var _hand_fa_r: Quaternion = Quaternion.IDENTITY

var _chest_in_hips: Quaternion = Quaternion.IDENTITY
var _arm_pos_l: Vector3 = Vector3(0.15, 0.044, 0.0)
var _arm_pos_r: Vector3 = Vector3(-0.15, 0.044, 0.0)
var _pull_typing_inward: float = 0.0


func _ready() -> void:
	process_priority = 5
	var parts: PackedStringArray = str(name).split("_")
	if parts.size() >= 2 and parts[0] == "Student":
		_place = parts[1]
	_phase_seed = float(absi(_place.hash()) % 100) * 0.13

	_anim_player = _find_animation_player(self)
	if _anim_player != null:
		_anim_name = animation_name
		var names := _anim_player.get_animation_list()
		if not names.is_empty():
			if not _anim_player.has_animation(_anim_name):
				_anim_name = names[0]
			var anim := _anim_player.get_animation(_anim_name)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR
				_anim_player.speed_scale = randf_range(speed_min, speed_max)
				_anim_player.play(_anim_name)
				if anim.length > 0.0:
					_anim_player.seek(randf() * anim.length, true)
				_anim_player.pause()

	_setup_skeleton_rig()
	_has_ual_sit = false


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _skeleton == null or _place.is_empty():
		return
	_t += delta

	if _manager == null:
		_manager = get_tree().get_first_node_in_group("student_manager")
	if _screens_sim == null:
		_screens_sim = get_tree().get_first_node_in_group("student_screens_sim")

	var student = _manager.by_place(_place) if _manager != null else null
	var st_val: int = int(student.state) if student != null else StudentStateScript.State.WORK
	var is_phone: bool = student != null and st_val == StudentStateScript.State.CHEAT_PHONE
	var is_sleep: bool = student != null and st_val == StudentStateScript.State.SLEEP
	var is_question: bool = student != null and st_val == StudentStateScript.State.QUESTION
	var is_pc_cheat: bool = student != null and st_val in [
		StudentStateScript.State.CHEAT_GPT,
		StudentStateScript.State.CHEAT_SEARCH,
		StudentStateScript.State.CHEAT_CLASSROOM,
	]
	var in_ide: bool = _screens_sim != null and _screens_sim.has_method("is_in_ide") and bool(_screens_sim.is_in_ide(_place))

	# В IDE и при списывании на ПК играет родная анимация печати; без IDE - спокойное ожидание
	var is_typing: bool = (in_ide or is_pc_cheat) and not is_phone and not is_sleep and not is_question

	_phone_blend = move_toward(_phone_blend, 1.0 if is_phone else 0.0, delta * 4.0)
	_sleep_blend = move_toward(_sleep_blend, 1.0 if is_sleep else 0.0, delta * 3.0)

	if _phone_node != null:
		_phone_node.visible = _phone_blend > 0.25 and _sleep_blend < 0.2

	_apply_shoulder_offset()

	if is_typing:
		if _anim_player != null and not _anim_name.is_empty() and (_cur_sit_clip != _anim_name or not _anim_player.is_playing()):
			_cur_sit_clip = _anim_name
			_anim_player.speed_scale = 1.12 if is_pc_cheat else randf_range(speed_min, speed_max)
			_anim_player.play(_anim_name, 0.25)
		elif is_pc_cheat and _anim_player != null:
			_anim_player.speed_scale = 1.12
		if _pull_typing_inward > 0.0:
			_apply_typing_arm_pull(_pull_typing_inward)
		_was_typing = true
		return

	# Для особых ручных поз (телефон под партой, сон на парте, поднятая рука) ставим клип на паузу и плавно блендим кости
	if _was_typing:
		_sync_cur_pose_from_skeleton()
		_was_typing = false
	if _anim_player != null and _anim_player.is_playing():
		_cur_sit_clip = ""
		_anim_player.pause()

	var blend_step: float = clampf(delta * 6.5, 0.0, 1.0)
	if is_sleep:
		_apply_sleep_pose(blend_step)
	elif is_phone:
		_apply_phone_pose(blend_step)
	elif is_question:
		_apply_hand_raise_pose(blend_step)
	else:
		_apply_wait_pose(blend_step)


func _sync_cur_pose_from_skeleton() -> void:
	for bname in _bones:
		var idx: int = int(_bones[bname])
		_cur_pose[bname] = _skeleton.get_bone_pose_rotation(idx)


func _blend_bone(bname: String, target: Quaternion, step: float) -> void:
	if not _bones.has(bname):
		return
	var idx: int = int(_bones[bname])
	var cur: Quaternion = _cur_pose.get(bname, _rest_rot.get(bname, Quaternion.IDENTITY))
	var next_q: Quaternion = cur.slerp(target, step)
	_cur_pose[bname] = next_q
	_skeleton.set_bone_pose_rotation(idx, next_q)


func _reset_lower_body(step: float) -> void:
	if _bones.has("hips"):
		_skeleton.set_bone_pose_position(int(_bones["hips"]), _rest_hips_pos)
	for bname in ["hips", "thigh.L", "thigh.R", "shin.L", "shin.R", "foot.L", "foot.R", "hand.L", "hand.R"]:
		if _rest_rot.has(bname):
			_blend_bone(bname, _rest_rot[bname], step)


func _apply_wait_pose(step: float) -> void:
	_reset_lower_body(step)
	var breath: float = sin(_t * 1.6 + _phase_seed) * 0.015
	var look_yaw: float = sin(_t * 0.65 + _phase_seed) * 0.12
	var look_pitch: float = sin(_t * 0.45 + _phase_seed * 1.7) * 0.05

	var r_sp: Quaternion = _rest_rot.get("spine", Quaternion.IDENTITY)
	var r_ch: Quaternion = _rest_rot.get("chest", Quaternion.IDENTITY)
	var r_nk: Quaternion = _rest_rot.get("neck", Quaternion.IDENTITY)
	var r_hd: Quaternion = _rest_rot.get("head", Quaternion.IDENTITY)

	_blend_bone("spine", Quaternion(Vector3.RIGHT, deg_to_rad(-2.0) + breath * 0.5) * r_sp, step)
	_blend_bone("chest", Quaternion(Vector3.RIGHT, breath) * r_ch, step)
	_blend_bone("neck", Quaternion(Vector3.UP, look_yaw * 0.4) * r_nk, step)
	_blend_bone("head", Quaternion(Vector3.UP, look_yaw * 0.6) * Quaternion(Vector3.RIGHT, look_pitch) * r_hd, step)

	_blend_bone("upper_arm.L", _wait_arm_l, step)
	_blend_bone("upper_arm.R", _wait_arm_r, step)
	_blend_bone("forearm.L", _wait_fa_l, step)
	_blend_bone("forearm.R", _wait_fa_r, step)


func _apply_phone_pose(step: float) -> void:
	_reset_lower_body(step)
	var breath: float = sin(_t * 1.8 + _phase_seed) * 0.014
	# Периодический украдкой взгляд вверх, не смотрит ли преподаватель
	var glance: float = maxf(0.0, sin(_t * 1.7 + _phase_seed) - 0.82) / 0.18
	var head_down: float = lerpf(0.36, 0.05, glance)

	var r_sp: Quaternion = _rest_rot.get("spine", Quaternion.IDENTITY)
	var r_ch: Quaternion = _rest_rot.get("chest", Quaternion.IDENTITY)
	var r_nk: Quaternion = _rest_rot.get("neck", Quaternion.IDENTITY)
	var r_hd: Quaternion = _rest_rot.get("head", Quaternion.IDENTITY)

	_blend_bone("spine", Quaternion(Vector3.RIGHT, deg_to_rad(6.0) + breath) * r_sp, step)
	_blend_bone("chest", Quaternion(Vector3.RIGHT, deg_to_rad(4.0) + breath) * r_ch, step)
	_blend_bone("neck", Quaternion(Vector3.RIGHT, head_down * 0.55) * r_nk, step)
	_blend_bone("head", Quaternion(Vector3.RIGHT, head_down * 0.75) * Quaternion(Vector3.UP, deg_to_rad(-8.0)) * r_hd, step)

	_blend_bone("upper_arm.L", _phone_arm_l, step)
	_blend_bone("forearm.L", _phone_fa_l, step)
	_blend_bone("upper_arm.R", _phone_arm_r, step)
	_blend_bone("forearm.R", _phone_fa_r, step)


func _apply_sleep_pose(step: float) -> void:
	_reset_lower_body(step)
	var breath: float = sin(_t * 1.05 + _phase_seed) * 0.025

	var r_sp: Quaternion = _rest_rot.get("spine", Quaternion.IDENTITY)
	var r_ch: Quaternion = _rest_rot.get("chest", Quaternion.IDENTITY)
	var r_nk: Quaternion = _rest_rot.get("neck", Quaternion.IDENTITY)
	var r_hd: Quaternion = _rest_rot.get("head", Quaternion.IDENTITY)

	_blend_bone("spine", Quaternion(Vector3.RIGHT, deg_to_rad(25.0) + breath) * r_sp, step)
	_blend_bone("chest", Quaternion(Vector3.RIGHT, deg_to_rad(18.0) + breath) * r_ch, step)
	_blend_bone("neck", Quaternion(Vector3.RIGHT, deg_to_rad(14.0)) * r_nk, step)
	_blend_bone("head", Quaternion(Vector3.RIGHT, deg_to_rad(16.0)) * Quaternion(Vector3.UP, deg_to_rad(22.0)) * Quaternion(Vector3.FORWARD, deg_to_rad(14.0)) * r_hd, step)

	_blend_bone("upper_arm.L", _sleep_arm_l, step)
	_blend_bone("upper_arm.R", _sleep_arm_r, step)
	_blend_bone("forearm.L", _sleep_fa_l, step)
	_blend_bone("forearm.R", _sleep_fa_r, step)


func _apply_hand_raise_pose(step: float) -> void:
	_reset_lower_body(step)
	var sway: float = sin(_t * 3.0 + _phase_seed) * 0.04
	var r_sp: Quaternion = _rest_rot.get("spine", Quaternion.IDENTITY)
	var r_ch: Quaternion = _rest_rot.get("chest", Quaternion.IDENTITY)
	var r_nk: Quaternion = _rest_rot.get("neck", Quaternion.IDENTITY)
	var r_hd: Quaternion = _rest_rot.get("head", Quaternion.IDENTITY)

	_blend_bone("spine", Quaternion(Vector3.RIGHT, deg_to_rad(-3.0)) * r_sp, step)
	_blend_bone("chest", r_ch, step)
	_blend_bone("neck", Quaternion(Vector3.RIGHT, deg_to_rad(-4.0)) * r_nk, step)
	_blend_bone("head", Quaternion(Vector3.RIGHT, deg_to_rad(-6.0)) * Quaternion(Vector3.UP, sway * 2.0) * r_hd, step)

	_blend_bone("upper_arm.L", _wait_arm_l, step)
	_blend_bone("forearm.L", _wait_fa_l, step)
	_blend_bone("upper_arm.R", Quaternion(Vector3.FORWARD, sway) * _hand_arm_r, step)
	_blend_bone("forearm.R", _hand_fa_r, step)


func _setup_skeleton_rig() -> void:
	_skeleton = _find_skeleton(self)
	if _skeleton == null:
		return

	# Сохраняем естественные пропорции скелета без сжатия по X/Z
	_skeleton.scale = _skeleton.scale

	var needed: PackedStringArray = [
		"hips", "spine", "chest", "neck", "head",
		"thigh.L", "thigh.R", "shin.L", "shin.R", "foot.L", "foot.R",
		"upper_arm.L", "upper_arm.R", "forearm.L", "forearm.R", "hand.L", "hand.R",
	]
	for bname in needed:
		var idx: int = _skeleton.find_bone(bname)
		if idx >= 0:
			_bones[bname] = idx
			var q := _skeleton.get_bone_rest(idx).basis.get_rotation_quaternion()
			_rest_rot[bname] = q
			_cur_pose[bname] = q
			_skeleton.set_bone_pose_scale(idx, Vector3.ONE)

	if _bones.has("hips"):
		_rest_hips_pos = _skeleton.get_bone_rest(int(_bones["hips"])).origin

	var r_sp: Quaternion = _rest_rot.get("spine", Quaternion.IDENTITY)
	var r_ch: Quaternion = _rest_rot.get("chest", Quaternion.IDENTITY)
	_chest_in_hips = r_sp * r_ch

	var model_key: String = scene_file_path.get_file()
	if model_key.is_empty() and not _place.is_empty():
		model_key = NpcWalkerScript.model_for_place(_place).get_file()
	NpcWalkerScript.apply_model_mesh_fix(self, model_key)
	var sit_prof: Dictionary = SIT_PROFILES.get(model_key, DEFAULT_SIT_PROFILE)
	var arm_x_scale: float = float(sit_prof.get("arm_x_scale", 0.86))
	var arm_y_off: float = float(sit_prof.get("arm_y_off", -0.014))
	_pull_typing_inward = float(sit_prof.get("pull_typing_inward", 0.0))

	# Калибруем позы рук индивидуально под геометрию плеча каждой модели
	if _bones.has("upper_arm.L"):
		var ua_rest_l: Vector3 = _skeleton.get_bone_rest(int(_bones["upper_arm.L"])).origin
		_arm_pos_l = Vector3(ua_rest_l.x * arm_x_scale, ua_rest_l.y + arm_y_off, ua_rest_l.z)
	if _bones.has("upper_arm.R"):
		var ua_rest_r: Vector3 = _skeleton.get_bone_rest(int(_bones["upper_arm.R"])).origin
		_arm_pos_r = Vector3(ua_rest_r.x * arm_x_scale, ua_rest_r.y + arm_y_off, ua_rest_r.z)

	var wait_ov := {
		"spine": Quaternion(Vector3.RIGHT, deg_to_rad(-2.0)) * r_sp,
		"chest": r_ch,
	}
	var w_arm_l: Vector3 = (sit_prof.get("wait_arm_dir", Vector3(-0.15, -0.77, 0.62)) as Vector3).normalized()
	var w_arm_r: Vector3 = Vector3(-w_arm_l.x, w_arm_l.y, w_arm_l.z).normalized()
	var w_fa_l: Vector3 = (sit_prof.get("wait_fa_dir", Vector3(-0.15, -0.18, 0.97)) as Vector3).normalized()
	var w_fa_r: Vector3 = Vector3(-w_fa_l.x, w_fa_l.y, w_fa_l.z).normalized()
	_wait_arm_l = _align_limb_bone("upper_arm.L", "forearm.L", wait_ov, w_arm_l)
	_wait_arm_r = _align_limb_bone("upper_arm.R", "forearm.R", wait_ov, w_arm_r)
	var wait_ov_l := wait_ov.duplicate()
	wait_ov_l["upper_arm.L"] = _wait_arm_l
	var wait_ov_r := wait_ov.duplicate()
	wait_ov_r["upper_arm.R"] = _wait_arm_r
	_wait_fa_l = _align_limb_bone("forearm.L", "hand.L", wait_ov_l, w_fa_l)
	_wait_fa_r = _align_limb_bone("forearm.R", "hand.R", wait_ov_r, w_fa_r)

	var phone_ov := {
		"spine": Quaternion(Vector3.RIGHT, deg_to_rad(6.0)) * r_sp,
		"chest": Quaternion(Vector3.RIGHT, deg_to_rad(4.0)) * r_ch,
	}
	var p_arm_l: Vector3 = (sit_prof.get("phone_arm_l", Vector3(-0.14, -0.80, 0.58)) as Vector3).normalized()
	var p_arm_r: Vector3 = (sit_prof.get("phone_arm_r", Vector3(0.10, -0.90, 0.42)) as Vector3).normalized()
	_phone_arm_l = _align_limb_bone("upper_arm.L", "forearm.L", phone_ov, p_arm_l)
	_phone_arm_r = _align_limb_bone("upper_arm.R", "forearm.R", phone_ov, p_arm_r)
	var phone_ov_l := phone_ov.duplicate()
	phone_ov_l["upper_arm.L"] = _phone_arm_l
	var phone_ov_r := phone_ov.duplicate()
	phone_ov_r["upper_arm.R"] = _phone_arm_r
	_phone_fa_l = _align_limb_bone("forearm.L", "hand.L", phone_ov_l, Vector3(-0.10, -0.18, 0.98))
	_phone_fa_r = _align_limb_bone("forearm.R", "hand.R", phone_ov_r, Vector3(0.22, -0.06, 0.97))

	var sleep_ov := {
		"spine": Quaternion(Vector3.RIGHT, deg_to_rad(25.0)) * r_sp,
		"chest": Quaternion(Vector3.RIGHT, deg_to_rad(18.0)) * r_ch,
	}
	_sleep_arm_l = _align_limb_bone("upper_arm.L", "forearm.L", sleep_ov, Vector3(-0.02, -0.48, 0.88))
	_sleep_arm_r = _align_limb_bone("upper_arm.R", "forearm.R", sleep_ov, Vector3(0.02, -0.48, 0.88))
	var sleep_ov_l := sleep_ov.duplicate()
	sleep_ov_l["upper_arm.L"] = _sleep_arm_l
	var sleep_ov_r := sleep_ov.duplicate()
	sleep_ov_r["upper_arm.R"] = _sleep_arm_r
	_sleep_fa_l = _align_limb_bone("forearm.L", "hand.L", sleep_ov_l, Vector3(-0.74, -0.08, 0.66))
	_sleep_fa_r = _align_limb_bone("forearm.R", "hand.R", sleep_ov_r, Vector3(0.74, -0.08, 0.66))

	var hand_ov := {
		"spine": Quaternion(Vector3.RIGHT, deg_to_rad(-3.0)) * r_sp,
		"chest": r_ch,
	}
	_hand_arm_r = _align_limb_bone("upper_arm.R", "forearm.R", hand_ov, Vector3(-0.18, 0.72, 0.67))
	var hand_ov_r := hand_ov.duplicate()
	hand_ov_r["upper_arm.R"] = _hand_arm_r
	_hand_fa_r = _align_limb_bone("forearm.R", "hand.R", hand_ov_r, Vector3(-0.04, 0.94, 0.34))

	var hand_idx: int = _skeleton.find_bone("hand.R")
	if hand_idx >= 0:
		var attach := BoneAttachment3D.new()
		attach.name = "PhoneAttachR"
		attach.bone_name = "hand.R"
		_skeleton.add_child(attach)

		var phone := MeshInstance3D.new()
		phone.name = "HiddenPhone"
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.065, 0.125, 0.01)
		phone.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.12, 0.14, 0.18)
		mat.emission_enabled = true
		mat.emission = Color(0.45, 0.72, 0.98)
		mat.emission_energy_multiplier = 0.7
		phone.material_override = mat
		phone.position = Vector3(0.0, 0.075, 0.02)
		phone.visible = false
		attach.add_child(phone)
		_phone_node = phone

	_apply_shoulder_offset()


func _apply_shoulder_offset() -> void:
	## Сдвигаем плечевые суставы ближе к корпусу и держим единичный масштаб без раздувания рукавов.
	if _skeleton == null:
		return
	for bname in ["chest", "head", "upper_arm.L", "upper_arm.R", "forearm.L", "forearm.R"]:
		if _bones.has(bname):
			_skeleton.set_bone_pose_scale(int(_bones[bname]), Vector3.ONE)
	if _bones.has("upper_arm.L"):
		_skeleton.set_bone_pose_position(int(_bones["upper_arm.L"]), _arm_pos_l)
	if _bones.has("upper_arm.R"):
		_skeleton.set_bone_pose_position(int(_bones["upper_arm.R"]), _arm_pos_r)


func _apply_typing_arm_pull(weight: float) -> void:
	if _skeleton == null or weight <= 0.0:
		return
	if _bones.has("upper_arm.L"):
		var idx := int(_bones["upper_arm.L"])
		_skeleton.set_bone_pose_rotation(idx, _skeleton.get_bone_pose_rotation(idx).slerp(_wait_arm_l, weight))
	if _bones.has("upper_arm.R"):
		var idx := int(_bones["upper_arm.R"])
		_skeleton.set_bone_pose_rotation(idx, _skeleton.get_bone_pose_rotation(idx).slerp(_wait_arm_r, weight))
	if _bones.has("forearm.L"):
		var idx := int(_bones["forearm.L"])
		_skeleton.set_bone_pose_rotation(idx, _skeleton.get_bone_pose_rotation(idx).slerp(_wait_fa_l, weight * 0.45))
	if _bones.has("forearm.R"):
		var idx := int(_bones["forearm.R"])
		_skeleton.set_bone_pose_rotation(idx, _skeleton.get_bone_pose_rotation(idx).slerp(_wait_fa_r, weight * 0.45))


func _compute_bone_parent_global(bname: String, overrides: Dictionary) -> Quaternion:
	if _skeleton == null:
		return Quaternion.IDENTITY
	var idx: int = _skeleton.find_bone(bname)
	if idx < 0:
		return Quaternion.IDENTITY
	var chain: Array[int] = []
	var p: int = _skeleton.get_bone_parent(idx)
	while p >= 0:
		chain.append(p)
		p = _skeleton.get_bone_parent(p)
	var q := Quaternion.IDENTITY
	for i in range(chain.size() - 1, -1, -1):
		var c_idx: int = chain[i]
		var cname: String = _skeleton.get_bone_name(c_idx)
		var loc_q: Quaternion = overrides[cname] if overrides.has(cname) else _skeleton.get_bone_rest(c_idx).basis.get_rotation_quaternion()
		q = (q * loc_q).normalized()
	return q


func _align_limb_bone(bname: String, child_name: String, overrides: Dictionary, target_skel_dir: Vector3) -> Quaternion:
	if _skeleton == null or not _rest_rot.has(bname):
		return Quaternion.IDENTITY
	var r_q: Quaternion = _rest_rot[bname]
	var parent_q: Quaternion = _compute_bone_parent_global(bname, overrides)
	var local_axis := Vector3.UP
	var ch_idx: int = _skeleton.find_bone(child_name)
	if ch_idx >= 0:
		var ch_orig: Vector3 = _skeleton.get_bone_rest(ch_idx).origin
		if ch_orig.length() > 0.001:
			local_axis = ch_orig.normalized()
	var want_in_parent: Vector3 = (parent_q.inverse() * target_skel_dir.normalized()).normalized()
	var cur_in_parent: Vector3 = (r_q * local_axis).normalized()
	if cur_in_parent.dot(want_in_parent) < -0.999:
		var ortho: Vector3 = cur_in_parent.cross(Vector3.FORWARD)
		if ortho.length() < 0.01:
			ortho = cur_in_parent.cross(Vector3.RIGHT)
		return (Quaternion(ortho.normalized(), PI) * r_q).normalized()
	return (Quaternion(cur_in_parent, want_in_parent) * r_q).normalized()


func _find_animation_player(root: Node) -> AnimationPlayer:
	for child in root.get_children():
		if child is AnimationPlayer:
			return child as AnimationPlayer
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


func _find_skeleton(root: Node) -> Skeleton3D:
	if root is Skeleton3D:
		return root as Skeleton3D
	for child in root.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null
