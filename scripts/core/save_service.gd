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
		"mouse_sensitivity": 2.0,
		"fullscreen": true,
		"ui_scale": 1.0,
		"colorblind_mode": false,
		"sound_subtitles": false,
		"highlight_tells": true,
		"new_year_mode": true,
	},
	"profile": {
		"reputation": 0,
		"upgrades": [],
		"achievements": [],
		"best_grade": "",
		"sessions_played": 0,
		"survey_ratings": [],
		"completed_difficulties": [],
		"fishing_best": 0,
		"telegram_messages": [
			{
				"id": "welcome_admin",
				"sender": "Администрация колледжа",
				"title": "Добро пожаловать на практику в каб. ИТ-23",
				"body": "Коллега, напоминаем правила проведения пар: до начала урока проверьте Магазин бонусов на рабочем столе ПК. Новые инструменты и приложения привязываются к победам на разных уровнях сложности.",
				"time": "08:25",
				"unread": false,
			}
		],
	},
}

const GRADE_ORDER := {
	"S": 4,
	"A": 3,
	"B": 2,
	"C": 1,
}


## Читает save.json, при повреждении пробует .bak и дополняет значениями по умолчанию.
static func load_data(path: String = DEFAULT_PATH) -> Dictionary:
	var loaded := _try_read_json(path)
	if loaded.is_empty():
		var bak_path := path + ".bak"
		loaded = _try_read_json(bak_path)
		if not loaded.is_empty():
			push_warning("SaveService: основной файл повреждён, восстановлено из %s" % bak_path)

	return _merge_defaults(loaded)


## Сохраняет данные, сделав .bak предыдущего валидного файла; возвращает успех записи.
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


## Возвращает настройку по ключу с fallback и значением по умолчанию из DEFAULT_DATA.
static func get_setting(data: Dictionary, key: String, fallback: Variant = null) -> Variant:
	var settings: Dictionary = data.get("settings", {})
	if settings.has(key):
		return settings[key]
	var default_settings: Dictionary = DEFAULT_DATA["settings"]
	if default_settings.has(key):
		return default_settings[key]
	return fallback


## Обновляет одну настройку в копии данных и уведомляет Bus, если значение изменилось.
static func set_setting(data: Dictionary, key: String, value: Variant, bus: Node = null) -> Dictionary:
	var updated := _merge_defaults(data)
	var settings: Dictionary = updated["settings"]
	var changed: bool = (not settings.has(key)) or (settings[key] != value)
	settings[key] = value
	updated["settings"] = settings

	if changed and bus != null:
		bus.emit_signal("setting_changed", key, value)
	return updated


## Меняет одну настройку в сохранении, пишет файл и уведомляет шину Bus.
static func update_setting(key: String, value: Variant) -> Dictionary:
	var updated := set_setting(load_data(), key, value, _get_event_bus())
	save_data(updated)
	return updated


static func _get_event_bus() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	return tree.root.get_node_or_null("Bus")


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

	if loaded.has("profile") and typeof(loaded["profile"]) == TYPE_DICTIONARY:
		var loaded_prof: Dictionary = loaded["profile"]
		var target_prof: Dictionary = result["profile"]
		for key in loaded_prof:
			var val = loaded_prof[key]
			if key == "survey_ratings" and val is Array:
				var ints: Array = []
				for rv in (val as Array):
					ints.append(int(rv))
				target_prof[key] = ints
			elif key in ["reputation", "sessions_played", "fishing_best"]:
				target_prof[key] = int(val)
			elif key == "telegram_messages" and val is Array:
				if not (val as Array).is_empty():
					target_prof[key] = (val as Array).duplicate(true)
			elif val is Array:
				target_prof[key] = (val as Array).duplicate(true)
			else:
				target_prof[key] = val
		result["profile"] = target_prof

	return result


## Возвращает копию профиля игрока (репутация, улучшения, достижения, статистика).
static func get_profile(data: Dictionary) -> Dictionary:
	var merged: Dictionary = _merge_defaults(data)
	var prof: Dictionary = merged.get("profile", {})
	return prof.duplicate(true)


## Начисляет репутацию и достижения за пару, обновляет лучшую оценку и счётчик сессий.
static func apply_session_progress(data: Dictionary, grade_info: Dictionary) -> Dictionary:
	var updated: Dictionary = _merge_defaults(data)
	var prof: Dictionary = updated["profile"]

	prof["reputation"] = int(prof.get("reputation", 0)) + maxi(int(grade_info.get("reputation_reward", 0)), 0)
	prof["sessions_played"] = int(prof.get("sessions_played", 0)) + 1

	var new_grade: String = str(grade_info.get("grade", ""))
	var old_grade: String = str(prof.get("best_grade", ""))
	if int(GRADE_ORDER.get(new_grade, 0)) > int(GRADE_ORDER.get(old_grade, 0)):
		prof["best_grade"] = new_grade

	var achs: Array = (prof.get("achievements", []) as Array).duplicate()
	var added_achs_v = grade_info.get("achievements", [])
	if added_achs_v is Array:
		for ach_v in (added_achs_v as Array):
			var ach_id: String = str(ach_v)
			if not ach_id.is_empty() and not achs.has(ach_id):
				achs.append(ach_id)
	prof["achievements"] = achs
	updated["profile"] = prof
	return updated


## Добавляет оценку опроса (1..5) в профиль.
static func record_survey_rating(data: Dictionary, rating: int) -> Dictionary:
	var updated: Dictionary = _merge_defaults(data)
	var prof: Dictionary = updated["profile"]
	var ratings: Array = (prof.get("survey_ratings", []) as Array).duplicate()
	ratings.append(clampi(rating, 1, 5))
	prof["survey_ratings"] = ratings
	updated["profile"] = prof
	return updated


## Отмечает сложность preset как пройденную (для бонусов магазина).
static func record_difficulty_win(data: Dictionary, preset: String) -> Dictionary:
	var updated: Dictionary = _merge_defaults(data)
	var clean_preset: String = preset.strip_edges().to_lower()
	if clean_preset.is_empty():
		return updated
	var prof: Dictionary = updated["profile"]
	var comps: Array = (prof.get("completed_difficulties", []) as Array).duplicate()
	if not comps.has(clean_preset):
		comps.append(clean_preset)
	prof["completed_difficulties"] = comps
	updated["profile"] = prof
	return updated


## Добавляет сообщение в Telegram-профиль; дубликаты с тем же id игнорируются.
static func append_telegram_message(data: Dictionary, sender: String, title: String, body: String, msg_id: String = "") -> Dictionary:
	var updated: Dictionary = _merge_defaults(data)
	var prof: Dictionary = updated["profile"]
	var msgs: Array = (prof.get("telegram_messages", []) as Array).duplicate(true)
	var clean_id: String = msg_id if not msg_id.is_empty() else ("msg_%d" % (msgs.size() + 1))
	for m in msgs:
		if m is Dictionary and str((m as Dictionary).get("id", "")) == clean_id:
			return updated
	var t_dict: Dictionary = Time.get_time_dict_from_system()
	var time_str := "%02d:%02d" % [int(t_dict.get("hour", 9)), int(t_dict.get("minute", 0))]
	msgs.append({
		"id": clean_id,
		"sender": sender,
		"title": title,
		"body": body,
		"time": time_str,
		"unread": true,
	})
	prof["telegram_messages"] = msgs
	updated["profile"] = prof
	return updated


## Помечает все сообщения Telegram прочитанными.
static func mark_telegram_all_read(data: Dictionary) -> Dictionary:
	var updated: Dictionary = _merge_defaults(data)
	var prof: Dictionary = updated["profile"]
	var msgs: Array = (prof.get("telegram_messages", []) as Array).duplicate(true)
	for i in range(msgs.size()):
		if msgs[i] is Dictionary:
			var d: Dictionary = (msgs[i] as Dictionary).duplicate(true)
			d["unread"] = false
			msgs[i] = d
	prof["telegram_messages"] = msgs
	updated["profile"] = prof
	return updated
