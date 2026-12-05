extends Node3D

## Невидимые зоны рабочих мест: по одной на каждого ученика.
## Нужны, чтобы прицел преподавателя мог определить, на кого он смотрит.

const StudentRegistry = preload("res://scripts/students/student_registry.gd")

const TARGET_LAYER := 8
const TARGET_SIZE := Vector3(0.9, 1.5, 0.8)


func _ready() -> void:
	var classroom := get_parent().get_node_or_null("Classroom") as Node3D
	if classroom == null:
		push_warning("StudentTargets: не найден Classroom")
		return

	for place in StudentRegistry.places():
		var desk := classroom.find_child("DeskTop_" + place, true, false) as Node3D
		if desk == null:
			continue

		var body := StaticBody3D.new()
		body.name = "Target_" + place
		body.collision_layer = TARGET_LAYER
		body.collision_mask = 0
		body.set_meta("student_id", place)

		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = TARGET_SIZE
		shape.shape = box
		body.add_child(shape)
		add_child(body)

		body.global_position = desk.global_position + Vector3(0.0, 0.75, 0.0)
