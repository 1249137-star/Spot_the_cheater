class_name SaveService
extends RefCounted

## Сохранение и загрузка настроек и прогресса игрока в JSON с резервной копией.
## При повреждении файла не падает, а пробует .bak или сбрасывает на значения по умолчанию.

const DEFAULT_PATH := "user://save.json"

const DEFAULT_DATA := {
	"version": 1,
	"settings": {
		"tutorial_enabled": true,
		"difficulty_preset": "normal",
		"sound_volume": 1.0,
		"fullscreen": true,
		"ui_scale": 1.0,
	},
}


static func load_data(path: String = DEFAULT_PATH) -> Dictionary:
	var loaded := _try_read_json(path)
	if loaded.is_empty():
		var bak_path := path + ".bak"
		loaded = _try_read_json(bak_path)
		if not loaded.is_empty():
			push_warning("SaveService: основной файл повреждён, восстановлено из %s" % bak_path)

	return _merge_defaults(loaded)


static func save_data(data: Dictionary, path: String = DEFAULT_PATH) -> bool:
	var merged := _merge_defaults(data)

	if FileAccess.file_exists(path):
		var old_valid := _try_read_json(path)
		if not old_valid.is_empty():
			var bak_file := FileAccess.open(path + ".bak", FileAccess.WRITE)
			if bak_file != null:
				bak_file.store_string(JSON.stringify(old_valid, "\t"))
				bak_file.close()

	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("SaveService: не удалось открыть файл для записи: %s" % path)
		return false

	file.store_string(JSON.stringify(merged, "\t"))
	file.close()
	return true


static func get_setting(data: Dictionary, key: String, fallback: Variant = null) -> Variant:
	var settings: Dictionary = data.get("settings", {})
	if settings.has(key):
		return settings[key]
	var default_settings: Dictionary = DEFAULT_DATA["settings"]
	if default_settings.has(key):
		return default_settings[key]
	return fallback


static func set_setting(data: Dictionary, key: String, value: Variant, bus: Node = null) -> Dictionary:
	var updated := _merge_defaults(data)
	var settings: Dictionary = updated["settings"]
	var changed: bool = (not settings.has(key)) or (settings[key] != value)
	settings[key] = value
	updated["settings"] = settings

	if changed and bus != null:
		bus.emit_signal("setting_changed", key, value)
	return updated


static func _try_read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var text := FileAccess.get_file_as_string(path)
	if text.strip_edges().is_empty():
		return {}
	var json := JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	return json.data as Dictionary


static func _merge_defaults(loaded: Dictionary) -> Dictionary:
	var result: Dictionary = DEFAULT_DATA.duplicate(true)
	if loaded.is_empty():
		return result

	if loaded.has("version"):
		result["version"] = int(loaded["version"])

	if loaded.has("settings") and typeof(loaded["settings"]) == TYPE_DICTIONARY:
		var loaded_settings: Dictionary = loaded["settings"]
		var target_settings: Dictionary = result["settings"]
		for key in loaded_settings:
			target_settings[key] = loaded_settings[key]
		result["settings"] = target_settings

	return result
