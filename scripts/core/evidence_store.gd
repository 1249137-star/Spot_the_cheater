class_name EvidenceStore
extends Node

## Хранилище улик, собранных преподавателем.

signal evidence_added(entry: Dictionary)

var entries: Array[Dictionary] = []


func _ready() -> void:
	add_to_group("evidence_store")


func add(student_id: String, method: String, time_left: float, texture: Texture2D = null, note: String = "", source: String = "screenshot") -> Dictionary:
	var entry := {
		"student_id": student_id,
		"method": method,
		"time_left": time_left,
		"source": source,
		"note": note,
		"texture": texture,
	}
	entries.append(entry)
	evidence_added.emit(entry)
	var bus := get_node_or_null("/root/Bus")
	if bus != null:
		bus.emit_signal("evidence_added", entry)
	print("[Улика] %s · %s · осталось %.0f с" % [student_id, method, time_left])
	return entry


func count_for(student_id: String) -> int:
	var result := 0
	for entry in entries:
		if entry["student_id"] == student_id:
			result += 1
	return result


func all() -> Array[Dictionary]:
	return entries


func clear() -> void:
	entries.clear()
