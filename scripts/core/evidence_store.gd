class_name EvidenceStore
extends Node

## Хранилище улик, собранных преподавателем.

signal evidence_added(entry: Dictionary)

var entries: Array[Dictionary] = []


func _ready() -> void:
	add_to_group("evidence_store")


## Добавляет улику, уведомляет подписчиков и Bus, пишет запись в лог.
func add(student_id: String, method: String, time_left: float, texture: Texture2D = null, note: String = "", source: String = "screenshot", valid: bool = true) -> Dictionary:
	var entry := {
		"student_id": student_id,
		"method": method,
		"time_left": time_left,
		"source": source,
		"note": note,
		"texture": texture,
		"valid": valid,
	}
	entries.append(entry)
	evidence_added.emit(entry)
	var bus := get_node_or_null("/root/Bus") if is_inside_tree() else null
	if bus != null:
		bus.emit_signal("evidence_added", entry)
	print("[Улика] %s · %s · valid=%s · осталось %.0f с" % [student_id, method, str(valid), time_left])
	return entry


## Количество улик ученика (по умолчанию только валидные).
func count_for(student_id: String, only_valid: bool = true) -> int:
	var result := 0
	for entry in entries:
		if str(entry.get("student_id", "")) != student_id:
			continue
		if only_valid and not bool(entry.get("valid", true)):
			continue
		result += 1
	return result


## Истина, если у ученика есть хотя бы одна валидная улика.
func has_proof(student_id: String) -> bool:
	return count_for(student_id, true) > 0


## Все улики в порядке добавления.
func all() -> Array[Dictionary]:
	return entries


## Очищает список улик.
func clear() -> void:
	entries.clear()
