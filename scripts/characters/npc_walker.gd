class_name NpcWalker
extends Node3D

## Процедурный контроллер скелетной ходьбы для 3D-моделей учеников.
## Переводит сидячую rest-позу GLB-модели в естественную стоячую позу,
## анимирует шаг, махи руками и кивок головы.

const STAND_HIPS_Y: float = 0.86
const STAND_HIP_FIX_DEG: float = 68.8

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
var _arm_down_l: Quaternion = Quaternion.IDENTITY
var _arm_down_r: Quaternion = Quaternion.IDENTITY

var _phase: float = 0.0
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
			add_child(_visual)
			_stop_embedded_anims(_visual)
			_cache_skeleton(_visual)

	if not label_text.is_empty():
		var tag := Label3D.new()
		tag.name = "NameTag"
		tag.position = Vector3(0.0, 2.05, 0.0)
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
		_move_blend = move_toward(_move_blend, target_blend, delta * 8.0)
		if is_moving or _move_blend > 0.05:
			_phase += delta * 7.5
		if _nod_timer > 0.0:
			_nod_timer = maxf(_nod_timer - delta, 0.0)
	else:
		_move_blend = target_blend

	var amp: float = _move_blend
	var s: float = sin(_phase)
	var bob: float = absf(s) * 0.035 * amp

	if _bones.has("hips"):
		var hips_idx: int = int(_bones["hips"])
		var hp: Vector3 = _rest_hips_pos
		hp.y = STAND_HIPS_Y + bob
		_skeleton.set_bone_pose_position(hips_idx, hp)
		var hips_rot: Quaternion = _rest_rot["hips"]
		_skeleton.set_bone_pose_rotation(hips_idx, hips_rot * Quaternion(Vector3.UP, s * 0.06 * amp))

	if _bones.has("spine"):
		var r_sp: Quaternion = _rest_rot["spine"]
		_skeleton.set_bone_pose_rotation(int(_bones["spine"]), r_sp * Quaternion(Vector3.RIGHT, deg_to_rad(5.0) * amp))
	if _bones.has("chest"):
		var r_ch: Quaternion = _rest_rot["chest"]
		_skeleton.set_bone_pose_rotation(int(_bones["chest"]), r_ch * Quaternion(Vector3.UP, -s * 0.08 * amp))

	var fix_rad: float = deg_to_rad(STAND_HIP_FIX_DEG)
	if _bones.has("thigh.L"):
		var r_tl: Quaternion = _rest_rot["thigh.L"]
		_skeleton.set_bone_pose_rotation(int(_bones["thigh.L"]), r_tl * Quaternion(Vector3.RIGHT, fix_rad + s * 0.44 * amp))
	if _bones.has("thigh.R"):
		var r_tr: Quaternion = _rest_rot["thigh.R"]
		_skeleton.set_bone_pose_rotation(int(_bones["thigh.R"]), r_tr * Quaternion(Vector3.RIGHT, fix_rad - s * 0.44 * amp))

	if _bones.has("shin.L"):
		var r_sl: Quaternion = _rest_rot["shin.L"]
		var bend_l: float = maxf(0.0, -s) * 0.55 * amp
		_skeleton.set_bone_pose_rotation(int(_bones["shin.L"]), r_sl * Quaternion(Vector3.RIGHT, -fix_rad + bend_l))
	if _bones.has("shin.R"):
		var r_sr: Quaternion = _rest_rot["shin.R"]
		var bend_r: float = maxf(0.0, s) * 0.55 * amp
		_skeleton.set_bone_pose_rotation(int(_bones["shin.R"]), r_sr * Quaternion(Vector3.RIGHT, -fix_rad + bend_r))

	if _bones.has("foot.L"):
		var r_fl_ft: Quaternion = _rest_rot["foot.L"]
		_skeleton.set_bone_pose_rotation(int(_bones["foot.L"]), r_fl_ft * Quaternion(Vector3.RIGHT, -maxf(0.0, -s) * 0.22 * amp))
	if _bones.has("foot.R"):
		var r_fr_ft: Quaternion = _rest_rot["foot.R"]
		_skeleton.set_bone_pose_rotation(int(_bones["foot.R"]), r_fr_ft * Quaternion(Vector3.RIGHT, -maxf(0.0, s) * 0.22 * amp))

	if _bones.has("upper_arm.L"):
		var swing_l: Quaternion = Quaternion(Vector3.RIGHT, s * 0.36 * amp)
		var r_ul: Quaternion = _rest_rot["upper_arm.L"]
		_skeleton.set_bone_pose_rotation(int(_bones["upper_arm.L"]), swing_l * _arm_down_l * r_ul)
	if _bones.has("upper_arm.R"):
		var swing_r: Quaternion = Quaternion(Vector3.RIGHT, -s * 0.36 * amp)
		var r_ur: Quaternion = _rest_rot["upper_arm.R"]
		_skeleton.set_bone_pose_rotation(int(_bones["upper_arm.R"]), swing_r * _arm_down_r * r_ur)

	if _bones.has("forearm.L"):
		var r_fl: Quaternion = _rest_rot["forearm.L"]
		_skeleton.set_bone_pose_rotation(int(_bones["forearm.L"]), Quaternion.IDENTITY.slerp(r_fl, 0.28))
	if _bones.has("forearm.R"):
		var r_fr: Quaternion = _rest_rot["forearm.R"]
		_skeleton.set_bone_pose_rotation(int(_bones["forearm.R"]), Quaternion.IDENTITY.slerp(r_fr, 0.28))

	var nod_angle: float = 0.0
	if _nod_timer > 0.0:
		nod_angle = sin((_nod_timer / 0.36) * PI) * deg_to_rad(18.0)
	if _bones.has("neck"):
		var r_neck: Quaternion = _rest_rot["neck"]
		_skeleton.set_bone_pose_rotation(int(_bones["neck"]), r_neck * Quaternion(Vector3.RIGHT, nod_angle * 0.5))
	if _bones.has("head"):
		var r_head: Quaternion = _rest_rot["head"]
		_skeleton.set_bone_pose_rotation(int(_bones["head"]), r_head * Quaternion(Vector3.RIGHT, nod_angle * 0.6))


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
		"upper_arm.L", "upper_arm.R", "forearm.L", "forearm.R",
	]
	for bname in needed:
		var idx: int = _skeleton.find_bone(bname)
		if idx >= 0:
			_bones[bname] = idx
			_rest_rot[bname] = _skeleton.get_bone_rest(idx).basis.get_rotation_quaternion()

	if _bones.has("hips"):
		_rest_hips_pos = _skeleton.get_bone_rest(int(_bones["hips"])).origin

	if _rest_rot.has("upper_arm.L"):
		var r_ul: Quaternion = _rest_rot["upper_arm.L"]
		var from_l: Vector3 = (r_ul * Vector3.UP).normalized()
		var to_l: Vector3 = Vector3(0.10, -0.99, 0.05).normalized()
		_arm_down_l = Quaternion(from_l, to_l)

	if _rest_rot.has("upper_arm.R"):
		var r_ur: Quaternion = _rest_rot["upper_arm.R"]
		var from_r: Vector3 = (r_ur * Vector3.UP).normalized()
		var to_r: Vector3 = Vector3(-0.10, -0.99, 0.05).normalized()
		_arm_down_r = Quaternion(from_r, to_r)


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
		return str(EXACT_MODELS[place])
	var pool: PackedStringArray = FEMALE_POOL if place in FEMALE_PLACES else MALE_POOL
	return pool[absi(place.hash()) % pool.size()]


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

	# Определяем свободный вертикальный коридор у старта (-2.45 слева или +2.45 справа)
	var start_aisle: float = -2.45
	var start_z: float = desk_pos.z
	if place.begins_with("R"):
		start_aisle = 2.45
	elif place.begins_with("T"):
		start_aisle = -2.45 if desk_pos.x < 0.0 else 2.45
		start_z = -3.85
		route.append(Vector3(desk_pos.x, 0.0, -3.85))
	elif not place.begins_with("L"):
		# Центральные парты C1..C6 выходят к ближайшему боковому проходу
		start_aisle = 2.45 if desk_pos.x > 0.0 else -2.45

	route.append(Vector3(start_aisle, 0.0, start_z))

	# Свободный коридор у целевой точки (справа +2.45 или слева -2.45 от учительского стола)
	var target_aisle: float = 2.45 if target_pos.x >= 0.0 else -2.45
	if absf(start_aisle - target_aisle) > 0.5:
		# Переходим с одного прохода на другой через передний (-3.85) или задний (+3.35) коридор, не режа парты C и стол учителя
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
	var prefix := "Student_" + place
	for child in desks.get_children():
		var child_name := str(child.name)
		if child_name == prefix or child_name.begins_with(prefix + "_"):
			child.visible = is_vis
