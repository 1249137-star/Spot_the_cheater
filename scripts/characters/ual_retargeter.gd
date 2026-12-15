class_name UalRetargeter
extends RefCounted

## Ретаргетер скелетных анимаций из библиотек UAL1_Standard.glb и UAL2_Standard.glb
## на 17-костный сидячий риг моделей учеников (hips..foot.R) с кэшированием по пути модели.

const UAL1_PATH := "res://assets/animations/UAL1_Standard.glb"
const UAL2_PATH := "res://assets/animations/UAL2_Standard.glb"

# Целевая кость ученика -> исходная кость манекена Quaternius
const BONE_MAP := {
	"hips": "pelvis",
	"spine": "spine_01",
	"chest": "spine_03",
	"neck": "neck_01",
	"head": "Head",
	"thigh.L": "thigh_l",
	"shin.L": "calf_l",
	"foot.L": "foot_l",
	"thigh.R": "thigh_r",
	"shin.R": "calf_r",
	"foot.R": "foot_r",
	"upper_arm.L": "upperarm_l",
	"forearm.L": "lowerarm_l",
	"hand.L": "hand_l",
	"upper_arm.R": "upperarm_r",
	"forearm.R": "lowerarm_r",
	"hand.R": "hand_r",
}

const BONE_ORDER: Array[String] = [
	"hips",
	"spine", "chest", "neck", "head",
	"thigh.L", "shin.L", "foot.L",
	"thigh.R", "shin.R", "foot.R",
	"upper_arm.L", "forearm.L", "hand.L",
	"upper_arm.R", "forearm.R", "hand.R",
]

const PARENT_OF := {
	"hips": "",
	"spine": "hips",
	"chest": "spine",
	"neck": "chest",
	"head": "neck",
	"thigh.L": "hips",
	"shin.L": "thigh.L",
	"foot.L": "shin.L",
	"thigh.R": "hips",
	"shin.R": "thigh.R",
	"foot.R": "shin.R",
	"upper_arm.L": "chest",
	"forearm.L": "upper_arm.L",
	"hand.L": "forearm.L",
	"upper_arm.R": "chest",
	"forearm.R": "upper_arm.R",
	"hand.R": "forearm.R",
}

const CLIPS_SPEC := [
	{"name": "Walk", "src": 1, "loop": true, "standing": true, "fps": 24.0},
	{"name": "Walk_Formal", "src": 1, "loop": true, "standing": true, "fps": 24.0},
	{"name": "Idle", "src": 1, "loop": true, "standing": true, "fps": 15.0},
	{"name": "Sitting_Idle", "src": 1, "loop": true, "standing": false, "fps": 15.0},
	{"name": "Sitting_Talking", "src": 1, "loop": true, "standing": false, "fps": 18.0},
	{"name": "Interact", "src": 1, "loop": false, "standing": true, "fps": 20.0},
	{"name": "Yes", "src": 2, "loop": false, "standing": true, "fps": 20.0},
	{"name": "Idle_No", "src": 2, "loop": true, "standing": true, "fps": 16.0},
	{"name": "Idle_TalkingPhone", "src": 2, "loop": true, "standing": false, "fps": 16.0},
]

# Кэш эталонных мировых сэмплов из UAL1/UAL2 и готовых AnimationLibrary по скелету
static var _source_loaded: bool = false
static var _src_tpose_global: Dictionary = {}
static var _src_idle_global: Dictionary = {}
static var _src_idle_pelvis_y: float = 0.916
static var _src_clips: Dictionary = {}
static var _lib_cache: Dictionary = {}


static func ensure_library_on_player(anim_player: AnimationPlayer, skeleton: Skeleton3D, cache_key: String) -> StringName:
	## Генерирует или достаёт из кэша AnimationLibrary "ual" и подключает к AnimationPlayer.
	if anim_player == null or skeleton == null:
		return &""
	var lib_name := &"ual"
	if anim_player.has_animation_library(lib_name):
		return lib_name

	var key := "%s|%s" % [_relative_skel_name(skeleton, anim_player), cache_key if not cache_key.is_empty() else _skeleton_signature(skeleton)]

	if not _lib_cache.has(key):
		_ensure_source_sampled()
		if _src_clips.is_empty():
			return &""
		_lib_cache[key] = _build_library_for_skeleton(skeleton, anim_player)

	var lib: AnimationLibrary = _lib_cache.get(key) as AnimationLibrary
	if lib != null:
		anim_player.add_animation_library(lib_name, lib)
		return lib_name
	return &""


static func _skeleton_signature(skeleton: Skeleton3D) -> String:
	var parts: PackedStringArray = []
	for bname in ["hips", "upper_arm.L", "thigh.L", "shin.L"]:
		var idx: int = skeleton.find_bone(bname)
		if idx >= 0:
			var tr := skeleton.get_bone_rest(idx)
			parts.append("%s:%.3f,%.3f" % [bname, tr.origin.y, tr.basis.get_rotation_quaternion().x])
	return "|".join(parts)


static func _ensure_source_sampled() -> void:
	if _source_loaded:
		return
	_source_loaded = true

	var pack1 := ResourceLoader.load(UAL1_PATH) as PackedScene
	var pack2 := ResourceLoader.load(UAL2_PATH) as PackedScene
	if pack1 == null:
		push_warning("UalRetargeter: не найден %s" % UAL1_PATH)
		return

	var inst1 := pack1.instantiate()
	var sk1 := _find_skeleton(inst1)
	var ap1 := _find_animation_player(inst1)
	if sk1 == null or ap1 == null:
		inst1.free()
		return

	# Считываем эталонную A_TPose напрямую из треков анимации (без зависимости от SceneTree)
	if ap1.has_animation("A_TPose"):
		_apply_anim_to_skeleton(sk1, ap1.get_animation("A_TPose"), 0.0)
	var tp_g: Array[Transform3D] = _compute_skeleton_globals(sk1)
	_src_tpose_global = _capture_src_global_rotations(sk1, tp_g)

	# Узнаём базовую высоту таза и ориентацию стоп в Idle стоя
	if ap1.has_animation("Idle"):
		_apply_anim_to_skeleton(sk1, ap1.get_animation("Idle"), 0.0)
		var idle_g: Array[Transform3D] = _compute_skeleton_globals(sk1)
		_src_idle_global = _capture_src_global_rotations(sk1, idle_g)
		var pel_idx := sk1.find_bone("pelvis")
		if pel_idx >= 0:
			_src_idle_pelvis_y = idle_g[pel_idx].origin.y

	for spec in CLIPS_SPEC:
		if int(spec["src"]) == 1:
			_sample_clip(sk1, ap1, spec)
	inst1.free()

	if pack2 != null:
		var inst2 := pack2.instantiate()
		var sk2 := _find_skeleton(inst2)
		var ap2 := _find_animation_player(inst2)
		if sk2 != null and ap2 != null:
			for spec in CLIPS_SPEC:
				if int(spec["src"]) == 2:
					_sample_clip(sk2, ap2, spec)
		inst2.free()


static func _compute_skeleton_globals(sk: Skeleton3D) -> Array[Transform3D]:
	var n: int = sk.get_bone_count()
	var out: Array[Transform3D] = []
	var done: Array[bool] = []
	out.resize(n)
	done.resize(n)
	for i in range(n):
		done[i] = false
	for i in range(n):
		_resolve_bone_global(sk, i, out, done)
	return out


static func _resolve_bone_global(sk: Skeleton3D, idx: int, out: Array[Transform3D], done: Array[bool]) -> Transform3D:
	if done[idx]:
		return out[idx]
	var p: int = sk.get_bone_parent(idx)
	var loc: Transform3D = sk.get_bone_pose(idx)
	var res: Transform3D = (_resolve_bone_global(sk, p, out, done) * loc) if p >= 0 else loc
	out[idx] = res
	done[idx] = true
	return res


static func _apply_anim_to_skeleton(sk: Skeleton3D, anim: Animation, t: float) -> void:
	if sk == null or anim == null:
		return
	sk.reset_bone_poses()
	var tr_count: int = anim.get_track_count()
	for i in range(tr_count):
		var np: NodePath = anim.track_get_path(i)
		if np.get_subname_count() == 0:
			continue
		var bone_name: String = str(np.get_subname(0))
		var b_idx: int = sk.find_bone(bone_name)
		if b_idx < 0:
			continue
		var ttype := anim.track_get_type(i)
		if ttype == Animation.TYPE_ROTATION_3D:
			var q: Quaternion = anim.rotation_track_interpolate(i, t).normalized()
			sk.set_bone_pose_rotation(b_idx, q)
		elif ttype == Animation.TYPE_POSITION_3D:
			var p: Vector3 = anim.position_track_interpolate(i, t)
			sk.set_bone_pose_position(b_idx, p)
		elif ttype == Animation.TYPE_SCALE_3D:
			var s: Vector3 = anim.scale_track_interpolate(i, t)
			sk.set_bone_pose_scale(b_idx, s)


static func _capture_src_global_rotations(sk: Skeleton3D, globals: Array[Transform3D]) -> Dictionary:
	var out: Dictionary = {}
	for tgt_bone in BONE_ORDER:
		var src_bone: String = BONE_MAP[tgt_bone]
		var idx: int = sk.find_bone(src_bone)
		if idx >= 0 and idx < globals.size():
			out[tgt_bone] = globals[idx].basis.get_rotation_quaternion().normalized()
	return out


static func _sample_clip(sk: Skeleton3D, ap: AnimationPlayer, spec: Dictionary) -> void:
	var cname: String = str(spec["name"])
	if not ap.has_animation(cname):
		return
	var anim: Animation = ap.get_animation(cname)
	if anim == null or anim.length <= 0.01:
		return

	var fps: float = float(spec.get("fps", 20.0))
	var steps: int = maxi(int(round(anim.length * fps)), 4)
	var frames: Array[Dictionary] = []
	var pel_idx: int = sk.find_bone("pelvis")

	for i in range(steps + 1):
		var t: float = clampf((float(i) / float(steps)) * anim.length, 0.0, anim.length - 0.0001)
		_apply_anim_to_skeleton(sk, anim, t)
		var g_arr: Array[Transform3D] = _compute_skeleton_globals(sk)
		var rots: Dictionary = _capture_src_global_rotations(sk, g_arr)
		var pel_y: float = g_arr[pel_idx].origin.y if (pel_idx >= 0 and pel_idx < g_arr.size()) else _src_idle_pelvis_y
		frames.append({
			"t": (float(i) / float(steps)) * anim.length,
			"rots": rots,
			"pelvis_y": pel_y,
		})

	_src_clips[cname] = {
		"length": anim.length,
		"loop": bool(spec.get("loop", true)),
		"standing": bool(spec.get("standing", true)),
		"frames": frames,
	}


static func _build_library_for_skeleton(skeleton: Skeleton3D, anim_player: AnimationPlayer = null) -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	var tgt_ref: Dictionary = _compute_target_tpose_global(skeleton)
	var stand_hips_pos: Vector3 = _compute_standing_hips_pos(skeleton)
	var sit_hips_pos: Vector3 = Vector3.ZERO
	var hips_idx: int = skeleton.find_bone("hips")
	if hips_idx >= 0:
		sit_hips_pos = skeleton.get_bone_rest(hips_idx).origin

	# Коэффициент перевода высоты бёдер между ростом манекена и студента
	var height_scale: float = clampf(stand_hips_pos.y / maxf(_src_idle_pelvis_y, 0.2), 0.7, 1.25)
	var skel_rel: String = _relative_skel_name(skeleton, anim_player)

	for cname_v in _src_clips.keys():
		var cname: String = str(cname_v)
		var clip_data: Dictionary = _src_clips[cname]
		var anim := Animation.new()
		anim.length = float(clip_data["length"])
		anim.loop_mode = Animation.LOOP_LINEAR if bool(clip_data["loop"]) else Animation.LOOP_NONE
		var is_standing: bool = bool(clip_data["standing"])

		var tracks: Dictionary = {}
		var hips_pos_track: int = -1
		if hips_idx >= 0:
			hips_pos_track = anim.add_track(Animation.TYPE_POSITION_3D)
			anim.track_set_path(hips_pos_track, NodePath(skel_rel + ":hips"))

		for bname in BONE_ORDER:
			if skeleton.find_bone(bname) < 0:
				continue
			var tr_idx: int = anim.add_track(Animation.TYPE_ROTATION_3D)
			anim.track_set_path(tr_idx, NodePath("%s:%s" % [skel_rel, bname]))
			anim.track_set_interpolation_type(tr_idx, Animation.INTERPOLATION_LINEAR)
			tracks[bname] = tr_idx

		var frames: Array = clip_data["frames"]
		for f_v in frames:
			var f: Dictionary = f_v
			var t: float = float(f["t"])
			var src_rots: Dictionary = f["rots"]
			var pel_y: float = float(f["pelvis_y"])

			if hips_pos_track >= 0:
				var base_p: Vector3 = stand_hips_pos if is_standing else sit_hips_pos
				var dy: float = (pel_y - _src_idle_pelvis_y) * height_scale if is_standing else 0.0
				anim.position_track_insert_key(hips_pos_track, t, Vector3(base_p.x, base_p.y + dy, base_p.z))

			var world_poses: Dictionary = {}
			for bname in BONE_ORDER:
				if not tracks.has(bname):
					continue
				var q_src: Quaternion = src_rots.get(bname, Quaternion.IDENTITY)
				var q_src_ref: Quaternion = _src_tpose_global.get(bname, Quaternion.IDENTITY)
				var q_tgt_ref: Quaternion = tgt_ref.get(bname, Quaternion.IDENTITY)

				var q_world: Quaternion = ((q_src * q_src_ref.inverse()) * q_tgt_ref).normalized()
				world_poses[bname] = q_world

				var parent_name: String = PARENT_OF.get(bname, "")
				var q_parent: Quaternion = world_poses.get(parent_name, Quaternion.IDENTITY) if not parent_name.is_empty() else Quaternion.IDENTITY
				var q_local: Quaternion = (q_parent.inverse() * q_world).normalized()
				anim.rotation_track_insert_key(int(tracks[bname]), t, q_local)

		lib.add_animation(cname, anim)

	return lib


static func _relative_skel_name(skeleton: Skeleton3D, anim_player: AnimationPlayer = null) -> String:
	var ap_node := anim_player
	if ap_node == null:
		var p := skeleton.get_parent()
		if p != null:
			ap_node = _find_animation_player(p)
	if ap_node != null:
		var root_node: Node = ap_node.get_node_or_null(ap_node.root_node)
		if root_node != null:
			return str(root_node.get_path_to(skeleton))
		if ap_node.get_parent() != null:
			return str(ap_node.get_parent().get_path_to(skeleton))
	return str(skeleton.name)


static func _compute_target_tpose_global(skeleton: Skeleton3D) -> Dictionary:
	## Строит чистую стоячую референс-ориентацию каждой кости ученика,
	## сопоставимую с A_TPose манекена Quaternius (без выкручивания суставов).
	var rest_g: Dictionary = {}
	for bname in BONE_ORDER:
		var idx: int = skeleton.find_bone(bname)
		if idx >= 0:
			rest_g[bname] = skeleton.get_bone_global_rest(idx).basis.get_rotation_quaternion().normalized()

	var out: Dictionary = {}
	# 1. Корпус и голова смотрят вверх (+Y) и вперёд (+Z)
	out["hips"] = Quaternion.IDENTITY
	out["spine"] = Quaternion.IDENTITY
	out["chest"] = Quaternion.IDENTITY
	out["neck"] = Quaternion.IDENTITY
	out["head"] = Quaternion.IDENTITY

	# 2. Ноги в UAL1 в A_TPose: Y=(-1 по вертикали), X=(+1 вправо для сгиба колена назад), Z=(0,0,-1)
	var leg_basis := Basis(Vector3.RIGHT, Vector3.DOWN, Vector3.FORWARD)
	var leg_q := leg_basis.get_rotation_quaternion().normalized()
	out["thigh.L"] = leg_q
	out["shin.L"] = leg_q
	out["thigh.R"] = leg_q
	out["shin.R"] = leg_q

	# 3. Стопы в стоячей модели студента (rest_g) лежат горизонтально вперёд (+Z).
	# Привязываем их референс к позе стоп в Idle источника, чтобы в стоянии и при опоре подошва была ровной.
	var foot_basis := Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP)
	var foot_stand_q := foot_basis.get_rotation_quaternion().normalized()
	for side_f in ["L", "R"]:
		var fn: String = "foot." + str(side_f)
		var q_idle_src: Quaternion = _src_idle_global.get(fn, _src_tpose_global.get(fn, Quaternion.IDENTITY))
		var q_tp_src: Quaternion = _src_tpose_global.get(fn, Quaternion.IDENTITY)
		var q_delta_idle_to_tp: Quaternion = (q_tp_src * q_idle_src.inverse()).normalized()
		out[fn] = (q_delta_idle_to_tp * rest_g.get(fn, foot_stand_q)).normalized()

	# 4. Руки выравниваем от их родной rest-ориентации (или от прямого плеча вдоль +Y_src)
	# к точным направлениям рук A_TPose в UAL1 без перекручивания рукавов!
	for side in ["L", "R"]:
		var s: String = str(side)
		var u_name: String = "upper_arm." + s
		var f_name: String = "forearm." + s
		var h_name: String = "hand." + s

		var src_u_q: Quaternion = _src_tpose_global.get(u_name, Quaternion.IDENTITY)
		var src_f_q: Quaternion = _src_tpose_global.get(f_name, Quaternion.IDENTITY)
		var src_h_q: Quaternion = _src_tpose_global.get(h_name, Quaternion.IDENTITY)

		var u_rest: Quaternion = rest_g.get(u_name, Quaternion.IDENTITY)
		var f_rest: Quaternion = rest_g.get(f_name, Quaternion.IDENTITY)
		var h_rest: Quaternion = rest_g.get(h_name, Quaternion.IDENTITY)

		var q_u: Quaternion = (_align_y_axis(u_rest, src_u_q * Vector3.UP) * u_rest).normalized()
		var q_f: Quaternion = (_align_y_axis(f_rest, src_f_q * Vector3.UP) * f_rest).normalized()
		var q_h: Quaternion = (_align_y_axis(h_rest, src_h_q * Vector3.UP) * h_rest).normalized()
		out[u_name] = q_u
		out[f_name] = q_f
		out[h_name] = q_h

	return out


static func _align_y_axis(current_q: Quaternion, target_dir: Vector3) -> Quaternion:
	var cur_dir: Vector3 = (current_q * Vector3.UP).normalized()
	var tgt: Vector3 = target_dir.normalized()
	if cur_dir.dot(tgt) < -0.999:
		var ortho := cur_dir.cross(Vector3.FORWARD)
		if ortho.length() < 0.01:
			ortho = cur_dir.cross(Vector3.RIGHT)
		return Quaternion(ortho.normalized(), PI)
	return Quaternion(cur_dir, tgt).normalized()


static func _compute_standing_hips_pos(skeleton: Skeleton3D) -> Vector3:
	var hips_idx: int = skeleton.find_bone("hips")
	var thigh_idx: int = skeleton.find_bone("thigh.L")
	var shin_idx: int = skeleton.find_bone("shin.L")
	var foot_idx: int = skeleton.find_bone("foot.L")
	if hips_idx < 0 or thigh_idx < 0 or shin_idx < 0 or foot_idx < 0:
		return Vector3(0.0, 0.80, 0.0)

	var r_hips: Vector3 = skeleton.get_bone_rest(hips_idx).origin
	var g_thigh: Vector3 = skeleton.get_bone_global_rest(thigh_idx).origin
	var g_shin: Vector3 = skeleton.get_bone_global_rest(shin_idx).origin
	var g_foot: Vector3 = skeleton.get_bone_global_rest(foot_idx).origin

	var upper_len: float = g_thigh.distance_to(g_shin)
	var lower_len: float = g_shin.distance_to(g_foot)
	var ankle_h: float = maxf(g_foot.y, 0.06)
	var thigh_above_hips: float = g_thigh.y - r_hips.y
	var stand_y: float = ankle_h + upper_len + lower_len - thigh_above_hips
	return Vector3(r_hips.x, clampf(stand_y, 0.65, 1.05), r_hips.z)


static func _find_skeleton(root: Node) -> Skeleton3D:
	if root is Skeleton3D:
		return root as Skeleton3D
	for c in root.get_children():
		var s := _find_skeleton(c)
		if s != null:
			return s
	return null


static func _find_animation_player(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root as AnimationPlayer
	for c in root.get_children():
		var a := _find_animation_player(c)
		if a != null:
			return a
	return null
