class_name ConfigLoader
extends RefCounted

## Загрузчик JSON-конфигов с кэшированием и безопасным возвратом значений по умолчанию.

const BALANCE_PATH := "res://data/balance.json"
const METHODS_PATH := "res://data/methods.json"
const SANCTIONS_PATH := "res://data/sanctions.json"
const QUESTIONS_PATH := "res://data/questions.json"
const LEVELS_PATH := "res://data/levels.json"
const EVENTS_PATH := "res://data/events.json"

static var _cache: Dictionary = {}


## Читает JSON из res:// с кэшированием; при ошибке возвращает fallback.
static func load_json(path: String, fallback: Dictionary = {}) -> Dictionary:
	if _cache.has(path):
		return (_cache[path] as Dictionary).duplicate(true)

	if not FileAccess.file_exists(path):
		push_warning("ConfigLoader: файл не найден: %s" % path)
		return fallback.duplicate(true)

	var text := FileAccess.get_file_as_string(path)
	var json := JSON.new()
	var err := json.parse(text)
	if err != OK or typeof(json.data) != TYPE_DICTIONARY:
		push_warning("ConfigLoader: ошибка разбора JSON: %s" % path)
		return fallback.duplicate(true)

	var parsed: Dictionary = json.data
	_cache[path] = parsed
	return parsed.duplicate(true)


## Загружает data/balance.json (тайминги, пресеты сложности, лимиты).
static func load_balance() -> Dictionary:
	return load_json(BALANCE_PATH, {
		"session_duration_seconds": 600.0,
		"prep_duration_seconds": 90.0,
		"submit_window_seconds": 2.5,
		"min_reaction_window_seconds": 12.0,
		"hide_seconds": 2.0,
		"honest_rate_base": 0.05,
		"honest_rate_per_skill": 0.04,
		"trust_start": 7,
		"trust_min": 1,
		"trust_max": 10,
		"extra_variant_max": 10,
		"extra_variant_target_add": 100.0,
	})


## Загружает data/methods.json (способы списывания и их параметры).
static func load_methods() -> Dictionary:
	return load_json(METHODS_PATH, {})


## Загружает data/sanctions.json (санкции преподавателя).
static func load_sanctions() -> Dictionary:
	return load_json(SANCTIONS_PATH, {})


## Загружает data/questions.json (банк вопросов ученикам).
static func load_questions() -> Array:
	var data: Dictionary = load_json(QUESTIONS_PATH, {"questions": []})
	var arr: Array = data.get("questions", [])
	return arr.duplicate(true)


## Загружает data/levels.json (описание уровней).
static func load_levels() -> Array:
	var data: Dictionary = load_json(LEVELS_PATH, {"levels": []})
	var arr: Array = data.get("levels", [])
	return arr.duplicate(true)


## Загружает data/events.json (события Director).
static func load_events() -> Dictionary:
	var data: Dictionary = load_json(EVENTS_PATH, {"events": {}})
	var ev_map: Dictionary = data.get("events", {})
	return ev_map.duplicate(true)


## Сбрасывает кэш загруженных JSON-файлов.
static func clear_cache() -> void:
	_cache.clear()
