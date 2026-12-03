class_name StudentManager
extends Node

## Создаёт и хранит состояния всех учеников из единого реестра.

const StudentRegistry = preload("res://scripts/students/student_registry.gd")
const StudentStateScript = preload("res://scripts/students/student_state.gd")

var students: Array = []


func _ready() -> void:
	add_to_group("student_manager")
	if students.is_empty():
		setup()


func setup() -> void:
	students.clear()
	for data in StudentRegistry.all():
		students.append(StudentStateScript.new(data))


func tick(delta: float, context: Dictionary = {}) -> void:
	for student in students:
		student.tick(delta, context)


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
