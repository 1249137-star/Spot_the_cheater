class_name NpcWalker
extends Node3D

## Процедурный контроллер скелетной ходьбы для 3D-моделей учеников.
## Индивидуально калибруется по rest-позе каждой модели (ноги, колени, стопы, плечи, руки),
## без выкручивания суставов и без искусственного сдвига костей плеча.

const STAND_HIPS_Y: float = 0.80

const FEMALE_PLACES: PackedStringArray = ["T1", "L1", "L3", "R1", "R3", "C1", "C5"]

const EXACT_MODELS := {
	"L2": "res://assets/models/student_sitting_anim.glb",
	"L4": "res://assets/models/student_ilya_anim.glb",
	"R2": "res://assets/models/student_chizhik_anim.glb",
	"R3": "res://assets/models/student_vlad_anim.glb",
	"R4": "res://assets/models/student_pashkevich_anim.glb",
	"C2": "res://assets/models/student_arseny_anim.glb",
	"C3": "res://assets/models/student_rakhlin_anim.glb",
	"C4": "res://assets/models/student_ulyana_anim.glb",
	"T3": "res://assets/models/student_revenko_anim.glb",
}

const FEMALE_POOL: PackedStringArray = [
	"res://assets/models/student_ulyana_anim.glb",
	"res://assets/models/student_sitting_anim.glb",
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

var _skeleton: Skeleton3D = null
var _visual: Node3D = null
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

var _phase: float = 0.0
var _idle_time: float = 0.0
var _move_blend: float = 0.0
var _nod_timer: float = 0.0
var _cancelled: bool = false


func setup_model(model_path: String, label_text: String = "") -> void:
	var packed := load(model_path) as PackedScene
	if packed != null:
		var inst := packed.instantiate()
		if inst is Node3D:
			_visual = inst as Node3D
			_visual.name = "Visual"
			_visual.rotation.y = PI
			# Мягкий почти равномерный масштаб без искажения пропорций и перекоса конечностей
			_visual.scale = Vector3(0.95, 1.0, 1.04)
			add_child(_visual)
			_stop_embedded_anims(_visual)
			_cache_skeleton(_visual)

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
	_nod_timer = 0.36


func cancel_walk() -> void:
	_cancelled = true


func update_walk(delta: float, is_moving: bool) -> void:
	if _skeleton == null:
		return

	var target_blend: float = 1.0 if is_moving else 0.0
	if delta > 0.0:
		_idle_time += delta
		_move_blend = move_toward(_move_blend, target_blend, delta * 7.0)
		if is_moving or _move_blend > 0.05:
			_phase += delta * 6.8
		if _nod_timer > 0.0:
			_nod_timer = maxf(_nod_timer - delta, 0.0)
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
	var arm_pose_l: Quaternion = Quaternion(_get_local_right(_arm_parent_world_l), arm_l_ang) * _arm_stand_l
	var arm_pose_r: Quaternion = Quaternion(_get_local_right(_arm_parent_world_r), arm_r_ang) * _arm_stand_r
	if _bones.has("upper_arm.L"):
		_skeleton.set_bone_pose_rotation(int(_bones["upper_arm.L"]), arm_pose_l)
	if _bones.has("upper_arm.R"):
		_skeleton.set_bone_pose_rotation(int(_bones["upper_arm.R"]), arm_pose_r)

	# Локоть чуть досгибается вперёд, а кисти остаются в ровном rest-положении
	var fa_bend_l: float = -maxf(0.0, -s) * 0.16 * amp
	var fa_bend_r: float = -maxf(0.0, s) * 0.16 * amp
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

	global_position = route[0]
	for seg_idx in range(route.size()):
		if _cancelled or not is_inside_tree():
			return
		var target: Vector3 = route[seg_idx]
		while not _cancelled and is_inside_tree():
			var pos: Vector3 = global_position
			var diff: Vector3 = Vector3(target.x - pos.x, 0.0, target.z - pos.z)
			var dist: float = diff.length()
			if dist <= 0.08:
				global_position = Vector3(target.x, 0.0, target.z)
				break
			var dt: float = get_process_delta_time()
			var step_dir: Vector3 = diff / dist
			var move_dist: float = minf(speed * dt, dist)
			var next_pos: Vector3 = Vector3(pos.x + step_dir.x * move_dist, 0.0, pos.z + step_dir.z * move_dist)
			global_position = next_pos
			look_at(Vector3(next_pos.x + step_dir.x, next_pos.y, next_pos.z + step_dir.z), Vector3.UP)
			update_walk(dt, true)
			await get_tree().process_frame

		if _cancelled or not is_inside_tree():
			return
		if on_waypoint.is_valid():
			on_waypoint.call(seg_idx)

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

	# Точный расчёт высоты таза стоя из реальных длин бедра и голени модели
	if _bones.has("thigh.L") and _bones.has("shin.L") and _bones.has("foot.L"):
		var hip_off_y: float = _skeleton.get_bone_rest(int(_bones["thigh.L"])).origin.y
		var len_thigh: float = _skeleton.get_bone_rest(int(_bones["shin.L"])).origin.length()
		var len_shin: float = _skeleton.get_bone_rest(int(_bones["foot.L"])).origin.length()
		_stand_hips_y = clampf((len_thigh + len_shin + 0.065) - hip_off_y, 0.70, 0.96)

	var r_sp: Quaternion = _rest_rot.get("spine", Quaternion.IDENTITY)
	_spine_stand = Quaternion(Vector3.RIGHT, deg_to_rad(-5.0)) * r_sp
	_chest_stand = _rest_rot.get("chest", Quaternion.IDENTITY)
	var hips_rest: Quaternion = _rest_rot.get("hips", Quaternion.IDENTITY)
	_chest_in_hips = hips_rest * _spine_stand * _chest_stand
	_chest_right_axis = _get_local_right(_chest_in_hips)

	# Ноги: точное выпрямление в пространстве скелета с учётом реального родителя
	var leg_ov := {"spine": _spine_stand, "chest": _chest_stand}
	_thigh_stand_l = _align_limb_bone("thigh.L", "shin.L", leg_ov, Vector3.DOWN)
	_thigh_stand_r = _align_limb_bone("thigh.R", "shin.R", leg_ov, Vector3.DOWN)

	var shin_ov_l := {"thigh.L": _thigh_stand_l}
	var shin_ov_r := {"thigh.R": _thigh_stand_r}
	_shin_stand_l = _align_limb_bone("shin.L", "foot.L", shin_ov_l, Vector3(0.0, -1.0, 0.02))
	_shin_stand_r = _align_limb_bone("shin.R", "foot.R", shin_ov_r, Vector3(0.0, -1.0, 0.02))

	# Руки: мягко опущены и чуть вынесены вперёд, без отрыва рукава и выгибания плеч
	var stand_ov := {"spine": _spine_stand, "chest": _chest_stand}
	_arm_parent_world_l = _compute_bone_parent_global("upper_arm.L", stand_ov)
	_arm_parent_world_r = _compute_bone_parent_global("upper_arm.R", stand_ov)
	_arm_stand_l = _align_limb_bone("upper_arm.L", "forearm.L", stand_ov, Vector3(0.11, -0.82, 0.56))
	_arm_stand_r = _align_limb_bone("upper_arm.R", "forearm.R", stand_ov, Vector3(-0.11, -0.82, 0.56))

	var fa_ov_l := {"spine": _spine_stand, "chest": _chest_stand, "upper_arm.L": _arm_stand_l}
	var fa_ov_r := {"spine": _spine_stand, "chest": _chest_stand, "upper_arm.R": _arm_stand_r}
	_forearm_stand_l = _align_limb_bone("forearm.L", "hand.L", fa_ov_l, Vector3(0.05, -0.92, 0.38))
	_forearm_stand_r = _align_limb_bone("forearm.R", "hand.R", fa_ov_r, Vector3(-0.05, -0.92, 0.38))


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
	var desk_pos := get_desk_pos(classroom, place)
	if place.begins_with("L"):
		return Vector3(desk_pos.x + 0.65, 0.0, desk_pos.z)
	if place.begins_with("R"):
		return Vector3(desk_pos.x - 0.65, 0.0, desk_pos.z)
	if place.begins_with("T"):
		return Vector3(desk_pos.x, 0.0, desk_pos.z + 0.65)
	if desk_pos.x > 0.0:
		return Vector3(desk_pos.x + 0.72, 0.0, desk_pos.z)
	return Vector3(desk_pos.x - 0.72, 0.0, desk_pos.z)


static func build_entry_route(classroom: Node3D, place: String, door_pos: Vector3, greet_pos: Vector3) -> Array[Vector3]:
	var desk_pos := get_desk_pos(classroom, place)
	var seat_pos := get_seat_pos(classroom, place)
	var route: Array[Vector3] = [door_pos, greet_pos]

	if place.begins_with("L"):
		route.append(Vector3(-2.45, 0.0, desk_pos.z))
	elif place.begins_with("R"):
		route.append(Vector3(-2.45, 0.0, 3.45))
		route.append(Vector3(2.45, 0.0, 3.45))
		route.append(Vector3(2.45, 0.0, desk_pos.z))
	elif place.begins_with("T"):
		if desk_pos.x < 0.0:
			route.append(Vector3(-2.45, 0.0, -3.85))
			route.append(Vector3(desk_pos.x, 0.0, -3.85))
		else:
			route.append(Vector3(-2.45, 0.0, 3.45))
			route.append(Vector3(2.45, 0.0, 3.45))
			route.append(Vector3(2.45, 0.0, -3.85))
			route.append(Vector3(desk_pos.x, 0.0, -3.85))
	elif desk_pos.x > 0.0:
		route.append(Vector3(-2.45, 0.0, 3.45))
		route.append(Vector3(2.45, 0.0, 3.45))
		route.append(Vector3(2.45, 0.0, desk_pos.z))
	else:
		route.append(Vector3(-2.45, 0.0, desk_pos.z))

	route.append(seat_pos)
	return route


static func build_desk_to_point_route(classroom: Node3D, place: String, target_pos: Vector3) -> Array[Vector3]:
	var desk_pos := get_desk_pos(classroom, place)
	var seat_pos := get_seat_pos(classroom, place)
	var route: Array[Vector3] = [seat_pos]

	var start_aisle: float = -2.45
	var start_z: float = desk_pos.z
	if place.begins_with("R"):
		start_aisle = 2.45
	elif place.begins_with("T"):
		start_aisle = -2.45 if desk_pos.x < 0.0 else 2.45
		start_z = -3.85
		route.append(Vector3(desk_pos.x, 0.0, -3.85))
	elif not place.begins_with("L"):
		start_aisle = 2.45 if desk_pos.x > 0.0 else -2.45

	route.append(Vector3(start_aisle, 0.0, start_z))

	var target_aisle: float = 2.45 if target_pos.x >= 0.0 else -2.45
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
