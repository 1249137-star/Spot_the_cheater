class_name ToolService
extends RefCounted

## Доменный сервис инструментов преподавателя (Wi-Fi, строгий взгляд, блеф, зеркало).

const StudentStateScript := preload("res://scripts/students/student_state.gd")

const WIFI_DURATION := 20.0
const WIFI_COOLDOWN := 150.0
const WIFI_TRUST_COST := -8
const GLARE_COOLDOWN := 25.0
const BLUFF_FALSE_TRUST_COST := -10
const MIRROR_DURATION := 5.0
const MIRROR_COOLDOWN := 60.0

var _rng := RandomNumberGenerator.new()
var allowed_tools: Array = ["wifi_off", "strict_glare", "bluff", "mirror"]
var _cooldowns: Dictionary = {}
var _active_timers: Dictionary = {}
var bluff_used: bool = false
var tools_used_count: int = 0
var wifi_cooldown_mult: float = 1.0
var glare_cooldown_mult: float = 1.0
var glare_hold_seconds: float = 25.0
var mirror_duration_sec: float = MIRROR_DURATION


func _init(rng_seed: int = 1, tools_list: Array = []) -> void:
	reset(rng_seed, tools_list)


## Сбрасывает кулдауны, активные эффекты и seed RNG.
func reset(rng_seed: int = 1, tools_list: Array = []) -> void:
	_rng.seed = maxi(rng_seed, 1) * 9173 + 17
	if tools_list.is_empty():
		allowed_tools = ["wifi_off", "strict_glare", "bluff", "mirror"]
	else:
		allowed_tools = []
		for t in tools_list:
			allowed_tools.append(str(t))
	_cooldowns = {
		"wifi_off": 0.0,
		"strict_glare": 0.0,
		"bluff": 0.0,
		"mirror": 0.0,
	}
	_active_timers = {
		"wifi_off": 0.0,
		"mirror": 0.0,
	}
	bluff_used = false
	tools_used_count = 0


## Применяет купленные улучшения (кулдауны Wi-Fi, взгляда и зеркала).
func apply_upgrades(upgrades: Array) -> void:
	wifi_cooldown_mult = 1.0
	glare_cooldown_mult = 1.0
	glare_hold_seconds = 25.0
	mirror_duration_sec = MIRROR_DURATION
	for up_v in upgrades:
		var up_id: String = str(up_v)
		if up_id == "wifi_fast_cd":
			wifi_cooldown_mult = 0.75
		elif up_id == "glare_range":
			glare_cooldown_mult = 0.80
			glare_hold_seconds = 30.0
		elif up_id == "mirror_long":
			mirror_duration_sec = 8.0


## Продвигает кулдауны и длительность активных инструментов.
func tick(delta: float, students: Array = []) -> void:
	if delta <= 0.0:
		return

	for key in _cooldowns.keys():
		var k: String = str(key)
		var cd: float = float(_cooldowns.get(k, 0.0))
		if cd > 0.0:
			_cooldowns[k] = maxf(0.0, cd - delta)

	var mirror_left: float = float(_active_timers.get("mirror", 0.0))
	if mirror_left > 0.0:
		_active_timers["mirror"] = maxf(0.0, mirror_left - delta)

	var wifi_left: float = float(_active_timers.get("wifi_off", 0.0))
	if wifi_left > 0.0:
		var next_wifi: float = maxf(0.0, wifi_left - delta)
		_active_timers["wifi_off"] = next_wifi
		if next_wifi <= 0.0:
			for st in students:
				if st != null:
					st.wifi_blocked = false


## Проверяет доступность инструмента tool_id сейчас (кулдаун, цель, ограничения).
func can_use(tool_id: String, target_student = null) -> Dictionary:
	if not allowed_tools.has(tool_id):
		return {"ok": false, "reason": "Инструмент недоступен на этом уровне"}
	if tool_id == "bluff" and bluff_used:
		return {"ok": false, "reason": "Блеф уже использован в этой паре"}
	var cd: float = get_cooldown(tool_id)
	if cd > 0.0:
		return {"ok": false, "reason": "Перезарядка: %d с" % ceili(cd)}
	if tool_id == "strict_glare":
		if target_student == null:
			return {"ok": false, "reason": "Наведите прицел на ученика"}
		if int(target_student.state) == StudentStateScript.State.DONE:
			return {"ok": false, "reason": "Ученик уже сдал работу"}
	return {"ok": true, "reason": ""}


## Применяет инструмент к классу/цели, списывает кулдаун и возвращает {ok, reason, message, ...}.
func use_tool(tool_id: String, students: Array, target_student = null) -> Dictionary:
	var check: Dictionary = can_use(tool_id, target_student)
	if not bool(check.get("ok", false)):
		var err_reason: String = str(check.get("reason", "Инструмент недоступен"))
		return {"ok": false, "trust_delta": 0, "reason": err_reason, "message": err_reason}

	var res: Dictionary
	match tool_id:
		"wifi_off":
			res = _apply_wifi_off(students)
		"strict_glare":
			res = _apply_strict_glare(students, target_student)
		"bluff":
			res = _apply_bluff(students)
		"mirror":
			res = _apply_mirror()
		_:
			res = {"ok": false, "trust_delta": 0, "reason": "Неизвестный инструмент", "message": "Неизвестный инструмент"}
	if bool(res.get("ok", false)):
		tools_used_count += 1
	return res


func _apply_wifi_off(students: Array) -> Dictionary:
	_cooldowns["wifi_off"] = WIFI_COOLDOWN * wifi_cooldown_mult
	_active_timers["wifi_off"] = WIFI_DURATION
	var interrupted: Array[String] = []
	for st in students:
		if st == null:
			continue
		st.wifi_blocked = true
		var st_state: int = int(st.state)
		if st_state in [
			StudentStateScript.State.CHEAT_GPT,
			StudentStateScript.State.CHEAT_SEARCH,
			StudentStateScript.State.CHEAT_CLASSROOM,
		]:
			st.cheat_method = ""
			st.set_state(StudentStateScript.State.WORK)
			interrupted.append(str(st.place))
	var msg: String = "Wi-Fi отключён на 20 с (прервано: %d, %d доверия)" % [interrupted.size(), WIFI_TRUST_COST]
	return {
		"ok": true,
		"trust_delta": WIFI_TRUST_COST,
		"interrupted": interrupted,
		"message": msg,
	}


func _apply_strict_glare(students: Array, target_student) -> Dictionary:
	_cooldowns["strict_glare"] = GLARE_COOLDOWN * glare_cooldown_mult
	var target_place: String = str(target_student.place)
	target_student.risk_cooldown = maxf(float(target_student.risk_cooldown), glare_hold_seconds)
	var hid_target: bool = false
	if target_student.is_cheating():
		target_student.hide()
		hid_target = true

	var neighbors: Array[String] = []
	var row_char: String = target_place.substr(0, 1)
	var target_num: int = int(target_place.substr(1))
	if target_num > 0:
		for st in students:
			if st == null:
				continue
			var pl: String = str(st.place)
			if pl == target_place or int(st.state) == StudentStateScript.State.DONE:
				continue
			if pl.substr(0, 1) == row_char and absi(int(pl.substr(1)) - target_num) == 1:
				st.temp_risk_bonus = 1
				st.temp_risk_timer = 20.0
				neighbors.append(pl)

	var msg: String = "Строгий взгляд на %s: ученик притих (+риск соседям)" % target_place
	if hid_target:
		msg = "Строгий взгляд спугнул %s (соседи напряглись)" % target_place
	return {
		"ok": true,
		"trust_delta": 0,
		"target": target_place,
		"neighbors": neighbors,
		"message": msg,
	}


func _apply_bluff(students: Array) -> Dictionary:
	bluff_used = true
	var cheaters: Array = []
	for st in students:
		if st != null and st.is_cheating():
			cheaters.append(st)

	if cheaters.is_empty():
		for st in students:
			if st != null and int(st.state) != StudentStateScript.State.DONE:
				st.temp_risk_bonus = 1
				st.temp_risk_timer = 20.0
		return {
			"ok": true,
			"false_bluff": true,
			"trust_delta": BLUFF_FALSE_TRUST_COST,
			"exposed": [],
			"hidden": [],
			"message": "Блеф не сработал: никто не списывал (-10 доверия)",
		}

	var exposed: Array[String] = []
	var hidden: Array[String] = []
	for st in cheaters:
		var pl: String = str(st.place)
		if int(st.risk) >= 4 and _rng.randf() < 0.5:
			exposed.append(pl)
		else:
			st.hide()
			hidden.append(pl)

	var msg: String = "Блеф 'Я всё вижу': выдали себя %d, спрятались %d" % [exposed.size(), hidden.size()]
	return {
		"ok": true,
		"false_bluff": false,
		"trust_delta": 0,
		"exposed": exposed,
		"hidden": hidden,
		"message": msg,
	}


func _apply_mirror() -> Dictionary:
	_active_timers["mirror"] = mirror_duration_sec
	_cooldowns["mirror"] = MIRROR_COOLDOWN
	return {
		"ok": true,
		"trust_delta": 0,
		"message": "Карманное зеркало активно на %d с" % int(roundf(mirror_duration_sec)),
	}


## Остаток кулдауна инструмента в секундах.
func get_cooldown(tool_id: String) -> float:
	return float(_cooldowns.get(tool_id, 0.0))


## Сколько секунд ещё действует активный эффект инструмента.
func get_active_left(tool_id: String) -> float:
	return float(_active_timers.get(tool_id, 0.0))


## Истина, если инструмент сейчас активен.
func is_active(tool_id: String) -> bool:
	return get_active_left(tool_id) > 0.0


## Истина, если Wi-Fi отключён и ученики не могут списывать через ПК.
func is_wifi_down() -> bool:
	return is_active("wifi_off")


## Истина, если карманное зеркало сейчас активно.
func is_mirror_active() -> bool:
	return is_active("mirror")


## Краткая сводка состояния инструментов для отладочной панели.
func get_state_summary() -> Dictionary:
	return {
		"allowed": allowed_tools.duplicate(),
		"wifi_active": is_wifi_down(),
		"wifi_left": get_active_left("wifi_off"),
		"wifi_cd": get_cooldown("wifi_off"),
		"glare_cd": get_cooldown("strict_glare"),
		"bluff_used": bluff_used,
		"mirror_active": is_mirror_active(),
		"mirror_left": get_active_left("mirror"),
		"mirror_cd": get_cooldown("mirror"),
	}
