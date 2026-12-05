class_name StudentManager
extends Node

## Создаёт и хранит состояния всех учеников из единого реестра,
## а также передаёт им обстановку: где преподаватель и смотрит ли он.

const StudentRegistry = preload("res://scripts/students/student_registry.gd")
const StudentStateScript = preload("res://scripts/students/student_state.gd")

var students: Array = []
var teacher: Node3D = null
var classroom: Node3D = null
var rng_service = null

var _desk_positions: Dictionary = {}


func _ready() -> void:
	add_to_group("student_manager")
	if students.is_empty():
		setup()


func setup(custom_rng_service = null) -> void:
	if custom_rng_service != null:
		rng_service = custom_rng_service
	students.clear()
	for data in StudentRegistry.all():
		var custom_rng: RandomNumberGenerator = null
		if rng_service != null:
			custom_rng = rng_service.stream("student_" + str(data.get("place", "")))
		students.append(StudentStateScript.new(data, custom_rng))


func set_teacher(teacher_node: Node3D, classroom_node: Node3D) -> void:
	teacher = teacher_node
	classroom = classroom_node
	_rebuild_desk_positions()


func tick(delta: float, context: Dictionary = {}) -> void:
	var time_left := float(context.get("time_left", 600.0))
	var teacher_info := _teacher_info()
	for student in students:
		student.tick(delta, _student_context(student, teacher_info, time_left))


func by_place(place: String):
	for student in students:
		if student.place == place:
			return student
	return null


func places() -> PackedStringArray:
	var result := PackedStringArray()
	for student in students:
		result.append(student.place)
	return result


func _rebuild_desk_positions() -> void:
	_desk_positions.clear()
	if classroom == null:
		return
	for student in students:
		var desk := classroom.find_child("DeskTop_" + student.place, true, false) as Node3D
		if desk != null:
			_desk_positions[student.place] = desk.global_position + Vector3(0.0, 0.45, 0.0)


func _teacher_info() -> Dictionary:
	var info := {
		"valid": false,
		"origin": Vector3.ZERO,
		"forward": Vector3(0.0, 0.0, -1.0),
		"at_pc": false,
	}
	if teacher == null:
		return info

	var camera := teacher.get_node_or_null("Camera3D") as Camera3D
	if camera != null:
		info["origin"] = camera.global_position
		info["forward"] = (-camera.global_transform.basis.z).normalized()
	else:
		info["origin"] = teacher.global_position + Vector3(0.0, 1.6, 0.0)
		info["forward"] = (-teacher.global_transform.basis.z).normalized()

	var overlay := get_tree().get_first_node_in_group("cctv_overlay")
	var pc_open := overlay != null and bool(overlay.get("is_open"))
	var busy := bool(teacher.get("_is_seated")) or pc_open

	info["valid"] = true
	info["at_pc"] = busy
	info["teacher_busy"] = busy
	return info


func _student_context(student, teacher_info: Dictionary, time_left: float) -> Dictionary:
	var distance := 999.0
	var looking := false

	if teacher_info["valid"]:
		var target: Vector3 = _desk_positions.get(student.place, Vector3.ZERO)
		if target != Vector3.ZERO:
			var origin: Vector3 = teacher_info["origin"]
			distance = origin.distance_to(target)
			if not teacher_info["at_pc"] and distance < 12.0 and distance > 0.01:
				var direction := (target - origin).normalized()
				looking = teacher_info["forward"].dot(direction) > cos(deg_to_rad(50.0))

	return {
		"teacher_at_pc": teacher_info["at_pc"],
		"teacher_distance": distance,
		"teacher_looking": looking,
		"time_left": time_left,
	}
