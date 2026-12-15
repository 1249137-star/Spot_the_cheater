extends RefCounted

## Единый реестр учеников.
## Данные хранятся в data/students.json и используются симулятором экранов,
## Veyon/CCTV и Excel-журналом.

const DATA_PATH := "res://data/students.json"

static var _students: Array[Dictionary] = []
static var _by_place: Dictionary = {}
static var _loaded: bool = false


static func all() -> Array[Dictionary]:
	_ensure_loaded()
	return _students


static func by_place(place: String) -> Dictionary:
	_ensure_loaded()
	return _by_place.get(place, {})


static func places() -> PackedStringArray:
	_ensure_loaded()
	var result := PackedStringArray()
	for student in _students:
		result.append(str(student.get("place", "")))
	return result


static func names() -> Dictionary:
	_ensure_loaded()
	var result := {}
	for student in _students:
		result[str(student.get("place", ""))] = str(student.get("name", ""))
	return result


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true

	var file := FileAccess.open(DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("StudentRegistry: не найден %s" % DATA_PATH)
		return

	var parsed = JSON.parse_string(file.get_as_text())
	if not parsed is Array:
		push_error("StudentRegistry: ожидается массив в %s" % DATA_PATH)
		return

	for raw in parsed:
		if not raw is Dictionary:
			continue
		var student: Dictionary = (raw as Dictionary).duplicate(true)
		student["place"] = str(student.get("place", ""))
		student["name"] = str(student.get("name", ""))
		student["variant"] = int(student.get("variant", 0))
		student["status"] = str(student.get("status", "работает"))
		_students.append(student)
		_by_place[student["place"]] = student
