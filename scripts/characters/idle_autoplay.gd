extends Node3D
## Запускает встроенную Idle-анимацию сидящего студента и поверх неё:
## - при CHEAT_PHONE опускает голову и правую руку с телефоном под парту (левая на клавиатуре);
## - при SLEEP опускает корпус и голову на парту (ученик спит).

const StudentStateScript = preload("res://scripts/students/student_state.gd")

@export var animation_name: String = "Idle"
@export var speed_min: float = 0.94
@export var speed_max: float = 1.06

var _place: String = ""
var _skeleton: Skeleton3D = null
var _manager: Node = null
var _phone_node: Node3D = null
var _phone_blend: float = 0.0
var _sleep_blend: float = 0.0

var _idx_spine: int = -1
var _idx_chest: int = -1
var _idx_neck: int = -1
var _idx_head: int = -1
var _idx_ua_r: int = -1
var _idx_fa_r: int = -1

var _rest_spine: Quaternion = Quaternion.IDENTITY
var _rest_chest: Quaternion = Quaternion.IDENTITY
var _rest_neck: Quaternion = Quaternion.IDENTITY
var _rest_head: Quaternion = Quaternion.IDENTITY
var _rest_ua_r: Quaternion = Quaternion.IDENTITY
var _rest_fa_r: Quaternion = Quaternion.IDENTITY
var _phone_ua_r: Quaternion = Quaternion.IDENTITY


func _ready() -> void:
	process_priority = 5
	var parts: PackedStringArray = str(name).split("_")
	if parts.size() >= 2 and parts[0] == "Student":
		_place = parts[1]

	var player := _find_animation_player(self)
	if player != null:
		var anim_name := animation_name
		var names := player.get_animation_list()
		if not names.is_empty():
			if not player.has_animation(anim_name):
				anim_name = names[0]
			var anim := player.get_animation(anim_name)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR
				player.speed_scale = randf_range(speed_min, speed_max)
				player.play(anim_name)
				if anim.length > 0.0:
					player.seek(randf() * anim.length, true)

	_setup_skeleton_rig()


func _process(delta: float) -> void:
	if _skeleton == null or _place.is_empty():
		return
	if _manager == null:
		_manager = get_tree().get_first_node_in_group("student_manager")
		if _manager == null:
			return

	var student = _manager.by_place(_place)
	var st_val: int = int(student.state) if student != null else StudentStateScript.State.WORK
	var is_phone: bool = student != null and st_val == StudentStateScript.State.CHEAT_PHONE
	var is_sleep: bool = student != null and st_val == StudentStateScript.State.SLEEP

	_phone_blend = move_toward(_phone_blend, 1.0 if is_phone else 0.0, delta * 4.0)
	_sleep_blend = move_toward(_sleep_blend, 1.0 if is_sleep else 0.0, delta * 3.0)

	if _phone_node != null:
		_phone_node.visible = _phone_blend > 0.25 and _sleep_blend < 0.2

	if _sleep_blend > 0.001:
		if _idx_spine >= 0:
			_skeleton.set_bone_pose_rotation(_idx_spine, _rest_spine * Quaternion(Vector3.RIGHT, deg_to_rad(24.0) * _sleep_blend))
		if _idx_chest >= 0:
			_skeleton.set_bone_pose_rotation(_idx_chest, _rest_chest * Quaternion(Vector3.RIGHT, deg_to_rad(18.0) * _sleep_blend))
		if _idx_neck >= 0:
			_skeleton.set_bone_pose_rotation(_idx_neck, _rest_neck * Quaternion(Vector3.RIGHT, deg_to_rad(18.0) * _sleep_blend))
		if _idx_head >= 0:
			var sleep_head := Quaternion(Vector3.RIGHT, deg_to_rad(22.0) * _sleep_blend) * Quaternion(Vector3.FORWARD, deg_to_rad(16.0) * _sleep_blend)
			_skeleton.set_bone_pose_rotation(_idx_head, _rest_head * sleep_head)
		return

	if _phone_blend <= 0.001:
		return

	if _idx_neck >= 0:
		_skeleton.set_bone_pose_rotation(_idx_neck, _rest_neck * Quaternion(Vector3.RIGHT, deg_to_rad(18.0) * _phone_blend))
	if _idx_head >= 0:
		_skeleton.set_bone_pose_rotation(_idx_head, _rest_head * Quaternion(Vector3.RIGHT, deg_to_rad(28.0) * _phone_blend))
	if _idx_ua_r >= 0:
		_skeleton.set_bone_pose_rotation(_idx_ua_r, _rest_ua_r.slerp(_phone_ua_r, _phone_blend))
	if _idx_fa_r >= 0:
		var target_fa: Quaternion = _rest_fa_r * Quaternion(Vector3.RIGHT, deg_to_rad(10.0))
		_skeleton.set_bone_pose_rotation(_idx_fa_r, _rest_fa_r.slerp(target_fa, _phone_blend))


func _setup_skeleton_rig() -> void:
	_skeleton = _find_skeleton(self)
	if _skeleton == null:
		return

	_idx_spine = _skeleton.find_bone("spine")
	_idx_chest = _skeleton.find_bone("chest")
	_idx_neck = _skeleton.find_bone("neck")
	_idx_head = _skeleton.find_bone("head")
	_idx_ua_r = _skeleton.find_bone("upper_arm.R")
	_idx_fa_r = _skeleton.find_bone("forearm.R")

	if _idx_spine >= 0:
		_rest_spine = _skeleton.get_bone_rest(_idx_spine).basis.get_rotation_quaternion()
	if _idx_chest >= 0:
		_rest_chest = _skeleton.get_bone_rest(_idx_chest).basis.get_rotation_quaternion()
	if _idx_neck >= 0:
		_rest_neck = _skeleton.get_bone_rest(_idx_neck).basis.get_rotation_quaternion()
	if _idx_head >= 0:
		_rest_head = _skeleton.get_bone_rest(_idx_head).basis.get_rotation_quaternion()
	if _idx_ua_r >= 0:
		_rest_ua_r = _skeleton.get_bone_rest(_idx_ua_r).basis.get_rotation_quaternion()
		var from_dir: Vector3 = (_rest_ua_r * Vector3.UP).normalized()
		var to_dir: Vector3 = Vector3(-0.14, -0.84, 0.52).normalized()
		_phone_ua_r = Quaternion(from_dir, to_dir) * _rest_ua_r
	if _idx_fa_r >= 0:
		_rest_fa_r = _skeleton.get_bone_rest(_idx_fa_r).basis.get_rotation_quaternion()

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
