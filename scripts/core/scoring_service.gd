class_name ScoringService
extends RefCounted

## Система рангов S/A/B/C, репутации, улучшений, достижений и ежедневного сида.

const SaveServiceScript = preload("res://scripts/core/save_service.gd")

const UPGRADES := {
	"fishing_game": {
		"title": "Игра «Рыбалка 2D»",
		"desc": "Добавляет уютную 2D-рыбалку на рабочий стол преподавателя перед парой",
		"cost": 0,
		"required_difficulty": "tutorial",
		"difficulty_label": "Обучение",
		"tg_sender": "Сисадмин Алексей",
		"tg_title": "Установлена мини-игра «Рыбалка 2D»",
		"tg_body": "Доброе утро! С успешным прохождением обучения! Закинул вам на рабочий стол «Рыбалку 2D» с нашего старого сервера. Можно половить карасей и щуку до звонка!",
	},
	"phone_box_access": {
		"title": "Коробка для телефонов",
		"desc": "Открывает сбор телефонов в коробку перед парой (без неё все нарушители списывают с телефонов)",
		"cost": 35,
		"required_difficulty": "calm",
		"difficulty_label": "Спокойно (лёгкая)",
		"tg_sender": "Администрация колледжа",
		"tg_title": "Выдан органайзер для сбора телефонов",
		"tg_body": "Завхоз передал коробку для смартфонов в ваш кабинет. Перед отправкой задания в Google Класс собирайте телефоны в коробку на столе (проверяйте режим полёта и муляжи).",
	},
	"search_permit": {
		"title": "Разрешение на обыск",
		"desc": "Разрешение администрации на обыск парт ([3]) для поиска второго телефона",
		"cost": 40,
		"required_difficulty": "",
		"difficulty_label": "Доступно с начала",
		"tg_sender": "Администрация колледжа",
		"tg_title": "Приказ №18-ОД: разрешение на обыск",
		"tg_body": "Коллега, вам выдано официальное разрешение на обыск рабочего места ([3]) с целью поиска скрытого второго телефона. ВНИМАНИЕ: обыскивать без причины строго запрещено, безосновательный обыск вызовет падение доверия!",
	},
	"veyon_access": {
		"title": "Доступ к Veyon Master",
		"desc": "Полный безлимитный доступ ко всем экранам группы (сетка 5x3) на ПК",
		"cost": 50,
		"required_difficulty": "normal",
		"difficulty_label": "Обычно (средняя)",
		"tg_sender": "Администрация колледжа",
		"tg_title": "Сисадмин установил Veyon Master",
		"tg_body": "Заявка одобрена! Системный администратор установил приложение Veyon Master на ваш ПК в аудитории. Просмотр всех 15 экранов работает постоянно без ограничений по времени.",
	},
	"wifi_fast_cd": {
		"title": "Ускоренный роутер",
		"desc": "Перезарядка отключения Wi-Fi короче на 25%",
		"cost": 60,
	},
	"glare_range": {
		"title": "Острый взгляд",
		"desc": "Строгий взгляд быстрее и дольше сдерживает цель",
		"cost": 50,
	},
	"mirror_long": {
		"title": "Широкое зеркало",
		"desc": "Карманное зеркало работает 8 с вместо 5 с",
		"cost": 45,
	},
	"trust_start_boost": {
		"title": "Высокий авторитет",
		"desc": "+1 к стартовому доверию класса (шкала 1..10)",
		"cost": 80,
	},
}

const SHOP_BONUSES: Array[String] = ["fishing_game", "phone_box_access", "veyon_access"]
const DIFFICULTY_RANK := {"calm": 1, "normal": 2, "hard": 3}

const ACHIEVEMENT_TITLES := {
	"no_false_sanctions": "Без ложных санкций",
	"caught_5": "Поймал 5 за пару",
	"no_tools_win": "Победа без инструментов",
	"perfect_trust": "Авторитет группы",
}


## Считает оценку S/A/B/C, награду репутации и список достижений по итогам пары.
static func calculate_grade(result: Dictionary) -> Dictionary:
	var is_win: bool = bool(result.get("win", false))
	var trust: int = int(result.get("trust", 7))
	var caught: int = int(result.get("caught_count", 0))
	var false_s: int = int(result.get("false_sanctions", 0))
	var tools_used: int = int(result.get("tools_used_count", 0))
	var cheated_cnt: int = int(result.get("cheated_students_count", 0 if is_win else 1))

	var grade: String = "C"
	var rep: int = 15

	if is_win and false_s == 0 and (trust >= 8 or (trust >= 7 and caught >= 2)):
		grade = "S"
		rep = 100
	elif is_win and trust >= 6:
		grade = "A"
		rep = 65
	elif is_win or (cheated_cnt <= 2 and caught >= 2):
		grade = "B"
		rep = 40

	var achievements: Array[String] = []
	if is_win and false_s == 0:
		achievements.append("no_false_sanctions")
	if caught >= 5:
		achievements.append("caught_5")
	if is_win and tools_used == 0:
		achievements.append("no_tools_win")
	if is_win and trust >= 9:
		achievements.append("perfect_trust")

	return {
		"grade": grade,
		"reputation_reward": rep,
		"achievements": achievements,
	}


## Возвращает детерминированный seed из даты (ГГГГММДД) для ежедневного режима.
static func daily_seed(date_dict: Dictionary = {}) -> int:
	var d: Dictionary = Time.get_date_dict_from_system() if date_dict.is_empty() else date_dict
	var y: int = int(d.get("year", 2026))
	var m: int = int(d.get("month", 1))
	var day: int = int(d.get("day", 1))
	return maxi(y * 10000 + m * 100 + day, 1)


## Человекочитаемое название достижения по id.
static func achievement_title(ach_id: String) -> String:
	return str(ACHIEVEMENT_TITLES.get(ach_id, ach_id))


## Проверяет, куплено ли улучшение или бонус в профиле.
static func has_upgrade(save_data: Dictionary, upgrade_id: String) -> bool:
	var prof = save_data.get("profile", {})
	if not (prof is Dictionary):
		return false
	var ups = (prof as Dictionary).get("upgrades", [])
	return (ups is Array) and (ups as Array).has(upgrade_id)


## Покупает улучшение за репутацию и возвращает {ok, reason, data}.
static func buy_upgrade(save_data: Dictionary, upgrade_id: String) -> Dictionary:
	if not UPGRADES.has(upgrade_id):
		return {"ok": false, "reason": "Неизвестное улучшение", "data": save_data}

	var data: Dictionary = save_data.duplicate(true)
	var prof_v = data.get("profile", {})
	var prof: Dictionary = prof_v.duplicate(true) if prof_v is Dictionary else {}
	var ups_v = prof.get("upgrades", [])
	var ups: Array = ups_v.duplicate() if ups_v is Array else []
	if ups.has(upgrade_id):
		return {"ok": false, "reason": "Улучшение уже куплено", "data": save_data}

	var cfg: Dictionary = UPGRADES[upgrade_id]
	var cost: int = int(cfg.get("cost", 0))
	var rep: int = int(prof.get("reputation", 0))
	if rep < cost:
		return {"ok": false, "reason": "Недостаточно репутации (нужно %d)" % cost, "data": save_data}

	prof["reputation"] = rep - cost
	ups.append(upgrade_id)
	prof["upgrades"] = ups
	data["profile"] = prof
	return {"ok": true, "reason": "", "data": data}


## Истина, если сложность пройдена (учитывает ранги calm < normal < hard).
static func has_completed_difficulty(save_data: Dictionary, diff_id: String) -> bool:
	var prof = save_data.get("profile", {})
	if not (prof is Dictionary):
		return false
	var comps = (prof as Dictionary).get("completed_difficulties", [])
	if not (comps is Array):
		return false
	var target: String = diff_id.strip_edges().to_lower()
	if target == "tutorial":
		for item in (comps as Array):
			if str(item).strip_edges().to_lower() == "tutorial":
				return true
		return false
	var req_rank: int = int(DIFFICULTY_RANK.get(target, 1))
	for item in (comps as Array):
		var c_str: String = str(item).strip_edges().to_lower()
		if c_str == target or int(DIFFICULTY_RANK.get(c_str, 0)) >= req_rank:
			return true
	return false


## Выдаёт бонус магазина после требуемой сложности и добавляет Telegram-письмо.
static func claim_shop_bonus(save_data: Dictionary, bonus_id: String) -> Dictionary:
	if not UPGRADES.has(bonus_id):
		return {"ok": false, "reason": "Неизвестный бонус", "data": save_data}
	if has_upgrade(save_data, bonus_id):
		return {"ok": false, "reason": "Уже получено и активно", "data": save_data}

	var cfg: Dictionary = UPGRADES[bonus_id]
	var req_diff: String = str(cfg.get("required_difficulty", ""))
	if not req_diff.is_empty() and not has_completed_difficulty(save_data, req_diff):
		var d_title: String = str(cfg.get("difficulty_label", req_diff))
		if req_diff == "tutorial":
			return {"ok": false, "reason": "Пройдите «%s»" % d_title, "data": save_data}
		return {"ok": false, "reason": "Пройдите игру на сложности «%s»" % d_title, "data": save_data}

	var data: Dictionary = save_data.duplicate(true)
	var prof_v = data.get("profile", {})
	var prof: Dictionary = prof_v.duplicate(true) if prof_v is Dictionary else {}
	var ups_v = prof.get("upgrades", [])
	var ups: Array = ups_v.duplicate() if ups_v is Array else []
	ups.append(bonus_id)
	prof["upgrades"] = ups
	data["profile"] = prof

	var tg_sender: String = str(cfg.get("tg_sender", "Администрация колледжа"))
	var tg_title: String = str(cfg.get("tg_title", cfg.get("title", bonus_id)))
	var tg_body: String = str(cfg.get("tg_body", cfg.get("desc", "")))
	if not tg_body.is_empty():
		data = SaveServiceScript.append_telegram_message(data, tg_sender, tg_title, tg_body, "shop_" + bonus_id)

	return {"ok": true, "reason": "", "data": data}


## Истина, если все бонусы магазина уже получены.
static func are_all_shop_bonuses_unlocked(save_data: Dictionary) -> bool:
	for bid in SHOP_BONUSES:
		if not has_upgrade(save_data, bid):
			return false
	return true


## Открывает все сложности и бонусы магазина (кнопка в настройках паузы).
static func unlock_all_shop(save_data: Dictionary) -> Dictionary:
	var data: Dictionary = save_data.duplicate(true)
	for diff_id in ["tutorial", "calm", "normal", "hard"]:
		data = SaveServiceScript.record_difficulty_win(data, diff_id)
	for bid in SHOP_BONUSES:
		if not has_upgrade(data, bid):
			var res: Dictionary = claim_shop_bonus(data, bid)
			if bool(res.get("ok", false)):
				data = res.get("data", data)
	return data
