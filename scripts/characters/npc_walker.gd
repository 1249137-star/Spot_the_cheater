class_name NpcWalker
extends Node3D

## Процедурный контроллер скелетной ходьбы для 3D-моделей учеников.
## Индивидуально калибруется по rest-позе каждой модели (ноги, колени, стопы, плечи, руки),
## без выкручивания суставов и без искусственного сдвига костей плеча.

const UalRetargeterScript = preload("res://scripts/characters/ual_retargeter.gd")

const STAND_HIPS_Y: float = 0.80

const FEMALE_PLACES: PackedStringArray = ["T1", "C4", "C5"]

const EXACT_MODELS := {
	"T1": "res://assets/models/student_ulyana_anim.glb",
	"L1": "res://assets/models/student_arseny_anim.glb",
	"L2": "res://assets/models/student_sitting_anim.glb",
	"L3": "res://assets/models/student_ilya_anim.glb",
	"L4": "res://assets/models/student_ilya_anim.glb",
	"R1": "res://assets/models/student_vlad_anim.glb",
	"R2": "res://assets/models/student_chizhik_anim.glb",
	"R3": "res://assets/models/student_vlad_anim.glb",
	"R4": "res://assets/models/student_pashkevich_anim.glb",
	"C1": "res://assets/models/student_chizhik_anim.glb",
	"C2": "res://assets/models/student_arseny_anim.glb",
	"C3": "res://assets/models/student_rakhlin_anim.glb",
	"C4": "res://assets/models/student_ulyana_anim.glb",
	"C5": "res://assets/models/student_ulyana_anim.glb",
	"T3": "res://assets/models/student_revenko_anim.glb",
}

const FEMALE_POOL: PackedStringArray = [
	"res://assets/models/student_ulyana_anim.glb",
]

const MALE_POOL: PackedStringArray = [
	"res://assets/models/student_arseny_anim.glb",
	"res://assets/models/student_ilya_anim.glb",
	"res://assets/models/student_pashkevich_anim.glb",
	"res://assets/models/student_vlad_anim.glb",
	"res://assets/models/student_chizhik_anim.glb",
	"res://assets/models/student_rakhlin_anim.glb",
	"res://assets/models/student_revenko_anim.glb",
]

# Индивидуальные профили калибровки суставов под геометрию и скиннинг каждой из 9 моделей.
const DEFAULT_PROFILE := {
	"arm_x_scale": 0.86,
	"arm_y_off": -0.014,
	"arm_dir": Vector3(-0.18, -0.98, 0.06),
	"fa_dir": Vector3(-0.03, -0.97, 0.18),
	"thigh_dir": Vector3(-0.03, -1.0, 0.0),
	"hips_y_bias": 0.0,
}

const MODEL_PROFILES := {
	"student_sitting_anim.glb": {
		"arm_x_scale": 0.86,
		"arm_y_off": -0.012,
		"arm_dir": Vector3(-0.20, -0.98, 0.05),
		"fa_dir": Vector3(-0.04, -0.98, 0.16),
		"thigh_dir": Vector3(-0.02, -1.0, 0.0),
		"hips_y_bias": -0.012,
	},
	"student_ulyana_anim.glb": {
		"arm_x_scale": 0.78,
		"arm_y_off": -0.016,
		"arm_dir": Vector3(-0.12, -0.99, 0.05),
		"fa_dir": Vector3(0.02, -0.98, 0.17),
		"thigh_dir": Vector3(-0.03, -1.0, 0.0),
		"hips_y_bias": 0.0,
	},
	"student_arseny_anim.glb": {
		"arm_x_scale": 0.86,
		"arm_y_off": -0.014,
		"arm_dir": Vector3(-0.18, -0.98, 0.06),
		"fa_dir": Vector3(-0.03, -0.97, 0.19),
		"thigh_dir": Vector3(-0.04, -1.0, 0.0),
		"hips_y_bias": 0.005,
	},
	"student_ilya_anim.glb": {
		"arm_x_scale": 0.84,
		"arm_y_off": -0.016,
		"arm_dir": Vector3(-0.16, -0.98, 0.06),
		"fa_dir": Vector3(-0.02, -0.97, 0.18),
		"thigh_dir": Vector3(-0.04, -1.0, 0.0),
		"hips_y_bias": 0.0,
	},
	"student_pashkevich_anim.glb": {
		"arm_x_scale": 0.80,
		"arm_y_off": -0.018,
		"arm_dir": Vector3(-0.14, -0.99, 0.05),
		"fa_dir": Vector3(-0.02, -0.98, 0.17),
		"thigh_dir": Vector3(-0.03, -1.0, 0.0),
		"hips_y_bias": 0.0,
	},
	"student_vlad_anim.glb": {
		"arm_x_scale": 0.88,
		"arm_y_off": -0.014,
		"arm_dir": Vector3(-0.17, -0.98, 0.06),
		"fa_dir": Vector3(-0.02, -0.97, 0.18),
		"thigh_dir": Vector3(-0.04, -1.0, 0.0),
		"hips_y_bias": 0.0,
	},
	"student_chizhik_anim.glb": {
		"arm_x_scale": 0.90,
		"arm_y_off": -0.010,
		"arm_dir": Vector3(-0.20, -0.98, 0.05),
		"fa_dir": Vector3(-0.04, -0.97, 0.18),
		"thigh_dir": Vector3(-0.03, -1.0, 0.0),
		"hips_y_bias": 0.0,
	},
	"student_rakhlin_anim.glb": {
		"arm_x_scale": 0.76,
		"arm_y_off": -0.022,
		"arm_dir": Vector3(-0.14, -0.99, 0.05),
		"fa_dir": Vector3(-0.02, -0.97, 0.18),
		"thigh_dir": Vector3(-0.03, -1.0, 0.0),
		"hips_y_bias": 0.0,
	},
	"student_revenko_anim.glb": {
		"arm_x_scale": 0.90,
		"arm_y_off": -0.010,
		"arm_dir": Vector3(-0.20, -0.98, 0.05),
		"fa_dir": Vector3(-0.04, -0.97, 0.18),
		"thigh_dir": Vector3(-0.03, -1.0, 0.0),
		"hips_y_bias": 0.0,
	},
}

var _model_key: String = ""
var _skeleton: Skeleton3D = null
var _visual: Node3D = null
var _anim_player: AnimationPlayer = null
var _has_ual_anims: bool = false
var _ual_walk_clip: String = "ual/Walk"
var _cur_ual_clip: String = ""
var _bones: Dictionary = {}
var _rest_rot: Dictionary = {}
var _rest_hips_pos: Vector3 = Vector3(0.0, 0.5, 0.0)
var _stand_hips_y: float = STAND_HIPS_Y

# Откалиброванные стоячие позы в пространстве родительских костей (zero-twist shortest-arc)
var _spine_stand: Quaternion = Quaternion.IDENTITY
var _chest_stand: Quaternion = Quaternion.IDENTITY
var _chest_in_hips: Quaternion = Quaternion.IDENTITY
var _chest_right_axis: Vector3 = Vector3.RIGHT

var _thigh_stand_l: Quaternion = Quaternion.IDENTITY
var _thigh_stand_r: Quaternion = Quaternion.IDENTITY
var _shin_stand_l: Quaternion = Quaternion.IDENTITY
var _shin_stand_r: Quaternion = Quaternion.IDENTITY
var _arm_stand_l: Quaternion = Quaternion.IDENTITY
var _arm_stand_r: Quaternion = Quaternion.IDENTITY
var _forearm_stand_l: Quaternion = Quaternion.IDENTITY
var _forearm_stand_r: Quaternion = Quaternion.IDENTITY
var _arm_parent_world_l: Quaternion = Quaternion.IDENTITY
var _arm_parent_world_r: Quaternion = Quaternion.IDENTITY
var _arm_pos_l: Vector3 = Vector3(0.15, 0.044, 0.0)
var _arm_pos_r: Vector3 = Vector3(-0.15, 0.044, 0.0)

var _phase: float = 0.0
var _idle_time: float = 0.0
var _move_blend: float = 0.0
var _nod_timer: float = 0.0
var _put_phone_timer: float = 0.0
var _hand_phone_mesh: MeshInstance3D = null
var _cancelled: bool = false
var move_dir: Vector3 = Vector3.ZERO


func setup_model(model_path: String, label_text: String = "") -> void:
	_model_key = model_path.get_file()
	var packed := load(model_path) as PackedScene
	if packed != null:
		var inst := packed.instantiate()
		if inst is Node3D:
			_visual = inst as Node3D
			_visual.name = "Visual"
			_visual.rotation.y = PI
			# Естественные пропорции 1:1 без деформации плеч и бедёр
			_visual.scale = Vector3.ONE
			add_child(_visual)
			_stop_embedded_anims(_visual)
			apply_model_mesh_fix(_visual, _model_key)
			_cache_skeleton(_visual)
			_setup_ual_animations(model_path, label_text)

	add_to_group("npc_walkers")
	var collider_body := StaticBody3D.new()
	collider_body.name = "WalkerCollider"
	collider_body.collision_layer = 1
	collider_body.collision_mask = 0
	var collider_shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.24
	cap.height = 1.65
	collider_shape.shape = cap
	collider_shape.position = Vector3(0.0, 0.82, 0.0)
	collider_body.add_child(collider_shape)
	add_child(collider_body)

	if not label_text.is_empty():
		var tag := Label3D.new()
		tag.name = "NameTag"
		tag.position = Vector3(0.0, 2.02, 0.0)
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.text = label_text
		tag.font_size = 24
		tag.outline_size = 6
		tag.modulate = Color(0.96, 0.98, 1.0)
		tag.outline_modulate = Color(0.05, 0.07, 0.1)
		add_child(tag)

	update_walk(0.0, false)


func play_nod() -> void:
	_nod_timer = 0.55
	if _has_ual_anims and _anim_player != null and _anim_player.has_animation("ual/Yes"):
		_cur_ual_clip = "ual/Yes"
		_anim_player.play("ual/Yes", 0.14)


func play_put_phone() -> void:
	_put_phone_timer = 0.65
	_nod_timer = 0.45
	_ensure_hand_phone_mesh()
	if _hand_phone_mesh != null:
		_hand_phone_mesh.visible = true


func _ensure_hand_phone_mesh() -> void:
	if _hand_phone_mesh != null or _skeleton == null or not _bones.has("hand.R"):
		return
	var att := BoneAttachment3D.new()
	att.bone_name = str(_skeleton.get_bone_name(int(_bones["hand.R"])))
	_skeleton.add_child(att)
	var pm := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(0.068, 0.135, 0.008)
	pm.mesh = bx
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.10, 0.11, 0.14)
	mat.metallic = 0.4
	mat.roughness = 0.25
	pm.material_override = mat
	pm.position = Vector3(0.0, 0.05, 0.025)
	att.add_child(pm)
	_hand_phone_mesh = pm


func cancel_walk() -> void:
	_cancelled = true


func _setup_ual_animations(_model_path: String, _label_text: String) -> void:
	# UAL-анимации рассчитаны на другой скелет (с ключицами и иным roll костей),
	# поэтому используем точную zero-twist калибровку родного 17-костного рига.
	_has_ual_anims = false
	_cur_ual_clip = ""


func _find_animation_player(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root as AnimationPlayer
	for child in root.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


func update_walk(delta: float, is_moving: bool) -> void:
	if _skeleton == null:
		return

	if _has_ual_anims and _anim_player != null:
		if _nod_timer > 0.0:
			_nod_timer = maxf(_nod_timer - delta, 0.0)
			if _cur_ual_clip == "ual/Yes" and _anim_player.is_playing():
				return
		var want_clip: String = _ual_walk_clip if is_moving else "ual/Idle"
		if _cur_ual_clip != want_clip or not _anim_player.is_playing():
			_cur_ual_clip = want_clip
			_anim_player.speed_scale = 1.12 if is_moving else 1.0
			_anim_player.play(want_clip, 0.22)
		return

	var target_blend: float = 1.0 if is_moving else 0.0
	if delta > 0.0:
		_idle_time += delta
		_move_blend = move_toward(_move_blend, target_blend, delta * 7.0)
		if is_moving or _move_blend > 0.05:
			_phase += delta * 6.8
		if _nod_timer > 0.0:
			_nod_timer = maxf(_nod_timer - delta, 0.0)
		if _put_phone_timer > 0.0:
			_put_phone_timer = maxf(_put_phone_timer - delta, 0.0)
			if _hand_phone_mesh != null and _put_phone_timer <= 0.30:
				_hand_phone_mesh.visible = false
	else:
		_move_blend = target_blend

	var amp: float = _move_blend
	var s: float = sin(_phase)
	var c: float = cos(_phase)
	# Таз выше на середине опоры (cos) и мягко опускается при переносе веса
	var bob: float = absf(c) * 0.024 * amp
	var breath: float = sin(_idle_time * 1.9) * 0.016

	var hips_rot: Quaternion = _rest_rot.get("hips", Quaternion.IDENTITY)
	if _bones.has("hips"):
		var hips_idx: int = int(_bones["hips"])
		var hp: Vector3 = _rest_hips_pos
		hp.y = _stand_hips_y + bob
		_skeleton.set_bone_pose_position(hips_idx, hp)
		var yaw_h := Quaternion(Vector3.UP, s * 0.055 * amp)
		var roll_h := Quaternion(Vector3.FORWARD, s * 0.025 * amp)
		_skeleton.set_bone_pose_rotation(hips_idx, yaw_h * roll_h * hips_rot)

	if _bones.has("spine"):
		var sp_breath := Quaternion(Vector3.RIGHT, (0.04 * amp) - breath * 0.5)
		_skeleton.set_bone_pose_rotation(int(_bones["spine"]), sp_breath * _spine_stand)
	if _bones.has("chest"):
		var ch_twist := Quaternion(Vector3.UP, -s * 0.075 * amp)
		var ch_breath := Quaternion(Vector3.RIGHT, breath)
		_skeleton.set_bone_pose_rotation(int(_bones["chest"]), ch_twist * ch_breath * _chest_stand)

	# Ноги: отрицательный поворот вокруг X двигает бедро ВПЕРЁД (+Z), положительный сгибает колено НАЗАД (-Z)
	var thigh_l_ang: float = -s * 0.38 * amp
	var thigh_r_ang: float = s * 0.38 * amp
	var thigh_pose_l: Quaternion = Quaternion(Vector3.RIGHT, thigh_l_ang) * _thigh_stand_l
	var thigh_pose_r: Quaternion = Quaternion(Vector3.RIGHT, thigh_r_ang) * _thigh_stand_r
	if _bones.has("thigh.L"):
		_skeleton.set_bone_pose_rotation(int(_bones["thigh.L"]), thigh_pose_l)
	if _bones.has("thigh.R"):
		_skeleton.set_bone_pose_rotation(int(_bones["thigh.R"]), thigh_pose_r)

	# Колено согнуто при проносе ноги вперёд и слегка согнуто при опоре
	var knee_l_bend: float = (maxf(0.0, c) * 0.52 + maxf(0.0, s) * 0.14 + 0.04) * amp
	var knee_r_bend: float = (maxf(0.0, -c) * 0.52 + maxf(0.0, -s) * 0.14 + 0.04) * amp
	var shin_pose_l: Quaternion = Quaternion(_get_local_right(thigh_pose_l), knee_l_bend) * _shin_stand_l
	var shin_pose_r: Quaternion = Quaternion(_get_local_right(thigh_pose_r), knee_r_bend) * _shin_stand_r
	if _bones.has("shin.L"):
		_skeleton.set_bone_pose_rotation(int(_bones["shin.L"]), shin_pose_l)
	if _bones.has("shin.R"):
		_skeleton.set_bone_pose_rotation(int(_bones["shin.R"]), shin_pose_r)

	# Стопа: держим горизонтально полу с лёгким перекатом от пятки к носку
	_apply_foot_pose("foot.L", thigh_pose_l * shin_pose_l, s * 0.18 * amp)
	_apply_foot_pose("foot.R", thigh_pose_r * shin_pose_r, -s * 0.18 * amp)

	# Руки в противофазе к ногам с умеренным размахом, чтобы не рвать скиннинг рукава
	var arm_l_ang: float = s * 0.16 * amp
	var arm_r_ang: float = -s * 0.16 * amp
	var put_raise: float = sin(clampf(_put_phone_timer / 0.65, 0.0, 1.0) * PI) if _put_phone_timer > 0.0 else 0.0
	arm_r_ang -= put_raise * 0.95
	var arm_pose_l: Quaternion = Quaternion(_get_local_right(_arm_parent_world_l), arm_l_ang) * _arm_stand_l
	var arm_pose_r: Quaternion = Quaternion(_get_local_right(_arm_parent_world_r), arm_r_ang) * _arm_stand_r
	if _bones.has("upper_arm.L"):
		var ua_l_idx: int = int(_bones["upper_arm.L"])
		_skeleton.set_bone_pose_position(ua_l_idx, _arm_pos_l)
		_skeleton.set_bone_pose_rotation(ua_l_idx, arm_pose_l)
	if _bones.has("upper_arm.R"):
		var ua_r_idx: int = int(_bones["upper_arm.R"])
		_skeleton.set_bone_pose_position(ua_r_idx, _arm_pos_r)
		_skeleton.set_bone_pose_rotation(ua_r_idx, arm_pose_r)

	# Локоть чуть досгибается вперёд, а кисти остаются в ровном rest-положении
	var fa_bend_l: float = -maxf(0.0, -s) * 0.16 * amp
	var fa_bend_r: float = -maxf(0.0, s) * 0.16 * amp - put_raise * 0.42
	var ua_world_l: Quaternion = _arm_parent_world_l * arm_pose_l
	var ua_world_r: Quaternion = _arm_parent_world_r * arm_pose_r
	if _bones.has("forearm.L"):
		_skeleton.set_bone_pose_rotation(int(_bones["forearm.L"]), Quaternion(_get_local_right(ua_world_l), fa_bend_l) * _forearm_stand_l)
	if _bones.has("forearm.R"):
		_skeleton.set_bone_pose_rotation(int(_bones["forearm.R"]), Quaternion(_get_local_right(ua_world_r), fa_bend_r) * _forearm_stand_r)
	if _bones.has("hand.L"):
		_skeleton.set_bone_pose_rotation(int(_bones["hand.L"]), _rest_rot.get("hand.L", Quaternion.IDENTITY))
	if _bones.has("hand.R"):
		_skeleton.set_bone_pose_rotation(int(_bones["hand.R"]), _rest_rot.get("hand.R", Quaternion.IDENTITY))

	var nod_angle: float = 0.0
	if _nod_timer > 0.0:
		nod_angle = sin((_nod_timer / 0.36) * PI) * deg_to_rad(18.0)
	if _bones.has("neck"):
		var r_neck: Quaternion = _rest_rot["neck"]
		_skeleton.set_bone_pose_rotation(int(_bones["neck"]), Quaternion(Vector3.RIGHT, nod_angle * 0.45) * r_neck)
	if _bones.has("head"):
		var r_head: Quaternion = _rest_rot["head"]
		_skeleton.set_bone_pose_rotation(int(_bones["head"]), Quaternion(Vector3.RIGHT, nod_angle * 0.55) * r_head)


func _get_local_right(parent_to_hips: Quaternion) -> Vector3:
	return (parent_to_hips.inverse() * Vector3.RIGHT).normalized()


func _apply_foot_pose(bname: String, leg_to_hips: Quaternion, pitch_rad: float) -> void:
	if not _bones.has(bname):
		return
	var r_ft: Quaternion = _rest_rot[bname]
	var target_hips: Vector3 = Vector3(0.0, sin(pitch_rad), cos(pitch_rad)).normalized()
	var target_in_shin: Vector3 = (leg_to_hips.inverse() * target_hips).normalized()
	var rest_dir: Vector3 = (r_ft * Vector3.UP).normalized()
	_skeleton.set_bone_pose_rotation(int(_bones[bname]), Quaternion(rest_dir, target_in_shin) * r_ft)


func walk_route(route: Array[Vector3], speed: float = 1.9, on_waypoint: Callable = Callable()) -> void:
	_cancelled = false
	if route.is_empty():
		return

	# Смещаем промежуточные точки вправо по ходу движения (двухполосный разъезд в проходах)
	var lane_route: Array[Vector3] = []
	for i in range(route.size()):
		var pt: Vector3 = route[i]
		if i > 0 and i < route.size() - 1:
			var seg_vec: Vector3 = Vector3(pt.x - route[i - 1].x, 0.0, pt.z - route[i - 1].z)
			if seg_vec.length_squared() < 0.0025:
				seg_vec = Vector3(route[i + 1].x - pt.x, 0.0, route[i + 1].z - pt.z)
			if seg_vec.length_squared() >= 0.0025:
				var seg_dir: Vector3 = seg_vec.normalized()
				var right_off := Vector3(-seg_dir.z, 0.0, seg_dir.x) * 0.26
				pt = Vector3(pt.x + right_off.x, 0.0, pt.z + right_off.z)
		lane_route.append(pt)

	global_position = lane_route[0]
	for seg_idx in range(lane_route.size()):
		if _cancelled or not is_inside_tree():
			move_dir = Vector3.ZERO
			return
		var target: Vector3 = lane_route[seg_idx]
		var reach_r: float = 0.16 if seg_idx < lane_route.size() - 1 else 0.12
		while not _cancelled and is_inside_tree():
			var pos: Vector3 = global_position
			var diff: Vector3 = Vector3(target.x - pos.x, 0.0, target.z - pos.z)
			var dist: float = diff.length()
			if dist <= reach_r:
				global_position = Vector3(target.x, 0.0, target.z)
				break
			var dt: float = get_process_delta_time()
			var step_dir: Vector3 = diff / dist
			move_dir = step_dir

			# Мягкий боковой разъезд без остановки встречных и с лёгкой дистанцией для попутных
			var sep := Vector3.ZERO
			var forward_factor: float = 1.0
			var tree := get_tree()
			if tree != null:
				for other in tree.get_nodes_in_group("npc_walkers"):
					if other == self or not is_instance_valid(other) or not (other is Node3D):
						continue
					var onode := other as Node3D
					if not onode.is_inside_tree():
						continue
					var to_other := Vector3(onode.global_position.x - pos.x, 0.0, onode.global_position.z - pos.z)
					var d_other: float = to_other.length()
					if d_other < 0.55:
						var away := Vector3(-to_other.x, 0.0, -to_other.z)
						if d_other > 0.001:
							away /= d_other
						else:
							away = Vector3(step_dir.z, 0.0, -step_dir.x)
						var strength: float = (0.55 - d_other) / 0.55
						var right_vec := Vector3(-step_dir.z, 0.0, step_dir.x)
						sep += (away * 0.45 + right_vec * 0.65) * strength
						if d_other < 0.52 and d_other > 0.001:
							var o_dir_v = onode.get("move_dir")
							var o_dir: Vector3 = o_dir_v if o_dir_v is Vector3 else Vector3.ZERO
							var same_dir: bool = o_dir.length_squared() > 0.01 and step_dir.dot(o_dir) > 0.55
							if same_dir:
								var ahead: float = (to_other / d_other).dot(step_dir)
								if ahead > 0.65:
									forward_factor = minf(forward_factor, 0.72)

			var desired_dir := step_dir * forward_factor + sep * 0.65
			desired_dir.y = 0.0
			if desired_dir.length_squared() < 0.0001:
				desired_dir = step_dir
			else:
				desired_dir = desired_dir.normalized()
			var move_dist: float = minf(speed * forward_factor * dt, dist)
			var next_pos: Vector3 = Vector3(pos.x + desired_dir.x * move_dist, 0.0, pos.z + desired_dir.z * move_dist)
			global_position = next_pos
			var look_target := Vector3(next_pos.x + desired_dir.x, next_pos.y, next_pos.z + desired_dir.z)
			if look_target.distance_squared_to(next_pos) > 0.0001:
				look_at(look_target, Vector3.UP)
			update_walk(dt, true)
			await get_tree().process_frame

		if _cancelled or not is_inside_tree():
			move_dir = Vector3.ZERO
			return
		if on_waypoint.is_valid():
			on_waypoint.call(seg_idx)

	move_dir = Vector3.ZERO
	update_walk(0.0, false)


func _stop_embedded_anims(root: Node) -> void:
	for child in root.get_children():
		if child is AnimationPlayer:
			var ap := child as AnimationPlayer
			ap.stop()
			ap.process_mode = Node.PROCESS_MODE_DISABLED
		_stop_embedded_anims(child)


func _cache_skeleton(root: Node) -> void:
	_skeleton = _find_skeleton(root)
	if _skeleton == null:
		return

	var needed: PackedStringArray = [
		"hips", "spine", "chest", "neck", "head",
		"thigh.L", "thigh.R", "shin.L", "shin.R", "foot.L", "foot.R",
		"upper_arm.L", "upper_arm.R", "forearm.L", "forearm.R", "hand.L", "hand.R",
	]
	for bname in needed:
		var idx: int = _skeleton.find_bone(bname)
		if idx >= 0:
			_bones[bname] = idx
			_rest_rot[bname] = _skeleton.get_bone_rest(idx).basis.get_rotation_quaternion()
			_skeleton.set_bone_pose_scale(idx, Vector3.ONE)

	if _bones.has("hips"):
		_rest_hips_pos = _skeleton.get_bone_rest(int(_bones["hips"])).origin

	var prof: Dictionary = MODEL_PROFILES.get(_model_key, DEFAULT_PROFILE)
	var hips_bias: float = float(prof.get("hips_y_bias", 0.0))

	# Точный расчёт высоты таза стоя из реальных длин бедра и голени модели
	if _bones.has("thigh.L") and _bones.has("shin.L") and _bones.has("foot.L"):
		var hip_off_y: float = _skeleton.get_bone_rest(int(_bones["thigh.L"])).origin.y
		var len_thigh: float = _skeleton.get_bone_rest(int(_bones["shin.L"])).origin.length()
		var len_shin: float = _skeleton.get_bone_rest(int(_bones["foot.L"])).origin.length()
		_stand_hips_y = clampf((len_thigh + len_shin + 0.065) - hip_off_y + hips_bias, 0.70, 0.96)

	var r_sp: Quaternion = _rest_rot.get("spine", Quaternion.IDENTITY)
	_spine_stand = Quaternion(Vector3.RIGHT, deg_to_rad(-5.0)) * r_sp
	_chest_stand = _rest_rot.get("chest", Quaternion.IDENTITY)
	var hips_rest: Quaternion = _rest_rot.get("hips", Quaternion.IDENTITY)
	_chest_in_hips = hips_rest * _spine_stand * _chest_stand
	_chest_right_axis = _get_local_right(_chest_in_hips)

	# Ноги: точное выпрямление в пространстве скелета с индивидуальным углом бедра для каждой модели
	var leg_ov := {"spine": _spine_stand, "chest": _chest_stand}
	var thigh_dir_l: Vector3 = (prof.get("thigh_dir", Vector3(-0.03, -1.0, 0.0)) as Vector3).normalized()
	var thigh_dir_r: Vector3 = Vector3(-thigh_dir_l.x, thigh_dir_l.y, thigh_dir_l.z).normalized()
	_thigh_stand_l = _align_limb_bone("thigh.L", "shin.L", leg_ov, thigh_dir_l)
	_thigh_stand_r = _align_limb_bone("thigh.R", "shin.R", leg_ov, thigh_dir_r)

	var shin_ov_l := {"thigh.L": _thigh_stand_l}
	var shin_ov_r := {"thigh.R": _thigh_stand_r}
	_shin_stand_l = _align_limb_bone("shin.L", "foot.L", shin_ov_l, Vector3(0.0, -1.0, 0.02))
	_shin_stand_r = _align_limb_bone("shin.R", "foot.R", shin_ov_r, Vector3(0.0, -1.0, 0.02))

	# Руки: индивидуальная настройка сдвига плеча и угла предплечья под скиннинг рукавов каждой модели
	var arm_x_scale: float = float(prof.get("arm_x_scale", 0.86))
	var arm_y_off: float = float(prof.get("arm_y_off", -0.014))
	if _bones.has("upper_arm.L"):
		var ua_rest_l: Vector3 = _skeleton.get_bone_rest(int(_bones["upper_arm.L"])).origin
		_arm_pos_l = Vector3(ua_rest_l.x * arm_x_scale, ua_rest_l.y + arm_y_off, ua_rest_l.z)
	if _bones.has("upper_arm.R"):
		var ua_rest_r: Vector3 = _skeleton.get_bone_rest(int(_bones["upper_arm.R"])).origin
		_arm_pos_r = Vector3(ua_rest_r.x * arm_x_scale, ua_rest_r.y + arm_y_off, ua_rest_r.z)

	var stand_ov := {"spine": _spine_stand, "chest": _chest_stand}
	_arm_parent_world_l = _compute_bone_parent_global("upper_arm.L", stand_ov)
	_arm_parent_world_r = _compute_bone_parent_global("upper_arm.R", stand_ov)
	var arm_dir_l: Vector3 = (prof.get("arm_dir", Vector3(-0.18, -0.98, 0.06)) as Vector3).normalized()
	var arm_dir_r: Vector3 = Vector3(-arm_dir_l.x, arm_dir_l.y, arm_dir_l.z).normalized()
	_arm_stand_l = _align_limb_bone("upper_arm.L", "forearm.L", stand_ov, arm_dir_l)
	_arm_stand_r = _align_limb_bone("upper_arm.R", "forearm.R", stand_ov, arm_dir_r)

	var fa_ov_l := {"spine": _spine_stand, "chest": _chest_stand, "upper_arm.L": _arm_stand_l}
	var fa_ov_r := {"spine": _spine_stand, "chest": _chest_stand, "upper_arm.R": _arm_stand_r}
	var fa_dir_l: Vector3 = (prof.get("fa_dir", Vector3(-0.03, -0.97, 0.18)) as Vector3).normalized()
	var fa_dir_r: Vector3 = Vector3(-fa_dir_l.x, fa_dir_l.y, fa_dir_l.z).normalized()
	_forearm_stand_l = _align_limb_bone("forearm.L", "hand.L", fa_ov_l, fa_dir_l)
	_forearm_stand_r = _align_limb_bone("forearm.R", "hand.R", fa_ov_r, fa_dir_r)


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


func _find_skeleton(root: Node) -> Skeleton3D:
	if root is Skeleton3D:
		return root as Skeleton3D
	for child in root.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


static func model_for_place(place: String) -> String:
	if EXACT_MODELS.has(place):
		return EXACT_MODELS[place]
	var pool: PackedStringArray = FEMALE_POOL if is_female_place(place) else MALE_POOL
	var idx: int = absi(place.hash()) % pool.size()
	return pool[idx]


static func is_female_place(place: String) -> bool:
	return place in FEMALE_PLACES


static func get_desk_pos(classroom: Node3D, place: String) -> Vector3:
	if classroom != null:
		var desk := classroom.find_child("DeskTop_" + place, true, false) as Node3D
		if desk != null:
			return Vector3(desk.global_position.x, 0.0, desk.global_position.z)
	return Vector3.ZERO


static func get_seat_pos(classroom: Node3D, place: String) -> Vector3:
	# Останавливаемся сбоку от стула с учётом суженной ширины кабинета
	var desk_pos := get_desk_pos(classroom, place)
	if place.begins_with("L"):
		return Vector3(desk_pos.x + 1.05, 0.0, desk_pos.z)
	if place.begins_with("R"):
		return Vector3(desk_pos.x - 1.05, 0.0, desk_pos.z)
	if place.begins_with("T"):
		return Vector3(desk_pos.x, 0.0, desk_pos.z + 1.18)
	if desk_pos.x > 0.0:
		return Vector3(desk_pos.x + 1.20, 0.0, desk_pos.z)
	return Vector3(desk_pos.x - 1.20, 0.0, desk_pos.z)


static func build_entry_route(classroom: Node3D, place: String, door_pos: Vector3, greet_pos: Vector3) -> Array[Vector3]:
	var desk_pos := get_desk_pos(classroom, place)
	var seat_pos := get_seat_pos(classroom, place)
	var route: Array[Vector3] = [door_pos, greet_pos]

	if place.begins_with("L"):
		route.append(Vector3(-1.72, 0.0, desk_pos.z))
	elif place.begins_with("R"):
		route.append(Vector3(-1.72, 0.0, 3.45))
		route.append(Vector3(1.72, 0.0, 3.45))
		route.append(Vector3(1.72, 0.0, desk_pos.z))
	elif place.begins_with("T"):
		if desk_pos.x < 0.0:
			route.append(Vector3(-1.72, 0.0, -3.85))
			route.append(Vector3(desk_pos.x, 0.0, -3.85))
		else:
			route.append(Vector3(-1.72, 0.0, 3.45))
			route.append(Vector3(1.72, 0.0, 3.45))
			route.append(Vector3(1.72, 0.0, -3.85))
			route.append(Vector3(desk_pos.x, 0.0, -3.85))
	elif desk_pos.x > 0.0:
		route.append(Vector3(-1.72, 0.0, 3.45))
		route.append(Vector3(1.72, 0.0, 3.45))
		route.append(Vector3(1.72, 0.0, desk_pos.z))
	else:
		route.append(Vector3(-1.72, 0.0, desk_pos.z))

	route.append(seat_pos)
	return route


static func build_desk_to_point_route(classroom: Node3D, place: String, target_pos: Vector3) -> Array[Vector3]:
	var desk_pos := get_desk_pos(classroom, place)
	var seat_pos := get_seat_pos(classroom, place)
	var route: Array[Vector3] = [seat_pos]

	var start_aisle: float = -1.72
	var start_z: float = desk_pos.z
	if place.begins_with("R"):
		start_aisle = 1.72
	elif place.begins_with("T"):
		start_aisle = -1.72 if desk_pos.x < 0.0 else 1.72
		start_z = -3.85
		route.append(Vector3(desk_pos.x, 0.0, -3.85))
	elif not place.begins_with("L"):
		start_aisle = 1.72 if desk_pos.x > 0.0 else -1.72

	route.append(Vector3(start_aisle, 0.0, start_z))

	var target_aisle: float = 1.72 if target_pos.x >= 0.0 else -1.72
	if absf(start_aisle - target_aisle) > 0.5:
		var cross_z: float = -3.85 if start_z < -1.0 else 3.35
		route.append(Vector3(start_aisle, 0.0, cross_z))
		route.append(Vector3(target_aisle, 0.0, cross_z))

	route.append(Vector3(target_aisle, 0.0, target_pos.z))
	route.append(Vector3(target_pos.x, 0.0, target_pos.z))
	return route


static func reverse_route(route: Array[Vector3]) -> Array[Vector3]:
	var res: Array[Vector3] = []
	for i in range(route.size() - 1, -1, -1):
		res.append(route[i])
	return res


static func set_seated_student_visible(classroom: Node3D, place: String, is_vis: bool) -> void:
	if classroom == null:
		return
	var desks := classroom.get_node_or_null("Desks")
	if desks == null:
		return
	for child in desks.get_children():
		if str(child.name) == "Student_" + place or str(child.name).begins_with("Student_" + place + "_"):
			child.visible = is_vis
			var col_body := child.get_node_or_null("StudentCollider")
			if col_body != null:
				for sub in col_body.get_children():
					if sub is CollisionShape3D:
						(sub as CollisionShape3D).disabled = not is_vis


static func apply_model_mesh_fix(root: Node, model_key: String) -> void:
	## Исправляет скиннинг и геометрию надутых рукавов у моделей с утечкой весов на head/neck.
	if root == null or model_key != "student_rakhlin_anim.glb":
		return
	var sk := _find_skeleton_static(root)
	if sk == null:
		return
	var chest_i: int = sk.find_bone("chest")
	var ual_i: int = sk.find_bone("upper_arm.L")
	var uar_i: int = sk.find_bone("upper_arm.R")
	var fal_i: int = sk.find_bone("forearm.L")
	var far_i: int = sk.find_bone("forearm.R")
	if chest_i < 0 or ual_i < 0 or uar_i < 0:
		return

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes_static(root, meshes)
	for mi in meshes:
		if mi.mesh == null or mi.has_meta("rig_mesh_fixed"):
			continue
		if mi.mesh.get_blend_shape_count() > 0:
			continue
		var src_mesh: Mesh = mi.mesh
		var fixed_mesh := ArrayMesh.new()
		var ok_all := true
		for s in range(src_mesh.get_surface_count()):
			var arr: Array = src_mesh.surface_get_arrays(s)
			if arr.size() <= Mesh.ARRAY_WEIGHTS:
				ok_all = false
				break
			var verts := arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
			var bones := arr[Mesh.ARRAY_BONES] as PackedInt32Array
			var weights := arr[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array
			if verts.is_empty() or bones.is_empty() or weights.is_empty():
				fixed_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				var mat0 := src_mesh.surface_get_material(s)
				if mat0 != null:
					fixed_mesh.surface_set_material(s, mat0)
				continue
			var stride: int = bones.size() / verts.size()
			if stride < 4:
				ok_all = false
				break

			for i in range(verts.size()):
				var v: Vector3 = verts[i]
				var ax: float = absf(v.x)
				if ax > 0.140 and v.y >= 0.72 and v.y <= 1.025:
					var t_raw: float = clampf((ax - 0.140) / (0.212 - 0.140), 0.0, 1.0)
					var arm_t: float = t_raw * t_raw * (3.0 - 2.0 * t_raw)
					var ext_x: float = ax - 0.140
					var new_ax: float = 0.140 + ext_x * lerpf(1.0, 0.68, arm_t)
					v.x = new_ax if v.x >= 0.0 else -new_ax
					v.y -= (ext_x * 0.22 + maxf(0.0, v.y - 0.87) * 0.40) * arm_t
					verts[i] = v

					if arm_t > 0.05:
						var base_idx: int = i * stride
						var ua_i: int = ual_i if v.x >= 0.0 else uar_i
						var fa_i: int = fal_i if v.x >= 0.0 else far_i
						var fa_w: float = 0.0
						if fa_i >= 0:
							for k in range(stride):
								if bones[base_idx + k] == fa_i:
									fa_w += weights[base_idx + k]
						fa_w = clampf(fa_w, 0.0, 0.95)
						var rem_w: float = 1.0 - fa_w
						bones[base_idx] = ua_i
						weights[base_idx] = rem_w * arm_t
						bones[base_idx + 1] = chest_i
						weights[base_idx + 1] = rem_w * (1.0 - arm_t)
						if fa_i >= 0 and fa_w > 0.005:
							bones[base_idx + 2] = fa_i
							weights[base_idx + 2] = fa_w
						else:
							bones[base_idx + 2] = 0
							weights[base_idx + 2] = 0.0
						for k in range(3, stride):
							bones[base_idx + k] = 0
							weights[base_idx + k] = 0.0

			arr[Mesh.ARRAY_VERTEX] = verts
			arr[Mesh.ARRAY_BONES] = bones
			arr[Mesh.ARRAY_WEIGHTS] = weights
			fixed_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var mat := src_mesh.surface_get_material(s)
			if mat != null:
				fixed_mesh.surface_set_material(s, mat)

		if ok_all and fixed_mesh.get_surface_count() == src_mesh.get_surface_count():
			mi.mesh = fixed_mesh
			mi.set_meta("rig_mesh_fixed", true)


static func _find_skeleton_static(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var found := _find_skeleton_static(c)
		if found != null:
			return found
	return null


static func _collect_meshes_static(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D:
		out.append(n as MeshInstance3D)
	for c in n.get_children():
		_collect_meshes_static(c, out)
