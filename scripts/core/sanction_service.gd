class_name SanctionService
extends RefCounted

## Единый доменный сервис применения санкций преподавателя,
## проверки условий, кулдаунов и расчёта изменения доверия класса.

const ConfigLoaderScript = preload("res://scripts/core/config_loader.gd")
const StudentStateScript = preload("res://scripts/students/student_state.gd")

var sanctions_cfg: Dictionary = {}
var balance_cfg: Dictionary = {}
var _cooldowns: Dictionary = {}


func _init(custom_sanctions: Dictionary = {}, custom_balance: Dictionary = {}) -> void:
	sanctions_cfg = custom_sanctions.duplicate(true) if not custom_sanctions.is_empty() else ConfigLoaderScript.load_sanctions()
	balance_cfg = custom_balance.duplicate(true) if not custom_balance.is_empty() else ConfigLoaderScript.load_balance()


## Очищает кулдауны санкций по ученикам.
func reset() -> void:
	_cooldowns.clear()


## Продвигает кулдауны санкций.
func tick(delta: float) -> void:
	if delta <= 0.0 or _cooldowns.is_empty():
		return
	var expired: Array[String] = []
	for key in _cooldowns:
		var left: float = float(_cooldowns[key]) - delta
		if left <= 0.0:
			expired.append(str(key))
		else:
			_cooldowns[key] = left
	for key in expired:
		_cooldowns.erase(key)


## Остаток кулдауна санкции kind для ученика place.
func cooldown_left(place: String, kind: String) -> float:
	var key := "%s:%s" % [place, kind]
	return maxf(float(_cooldowns.get(key, 0.0)), 0.0)


## Проверяет, можно ли применить санкцию kind к ученику (причина, кулдаун, контекст).
func can_apply(student, kind: String, context: Dictionary = {}) -> Dictionary:
	if student == null:
		return {"ok": false, "reason": "Ученик не выбран"}
	if int(student.state) == StudentStateScript.State.DONE:
		return {"ok": false, "reason": "Ученик уже сдал работу"}

	var place: String = str(student.place)
	var cd: float = cooldown_left(place, kind)
	if cd > 0.0:
		return {"ok": false, "reason": "Перезарядка санкции: ещё %d с" % int(ceil(cd))}

	match kind:
		"warning":
			return {"ok": true, "reason": ""}
		"return_to_work":
			var has_proof: bool = bool(context.get("has_proof", false))
			var active_cheat: bool = bool(student.is_cheating()) or float(student.copied) > 0.0
			if not has_proof and not active_cheat:
				return {"ok": false, "reason": "Нужно доказательство (скриншот из Veyon или факт списывания)"}
			return {"ok": true, "reason": ""}
		"search_desk":
			return {"ok": true, "reason": ""}
		"extra_variant":
			var max_extra: int = int(balance_cfg.get("extra_variant_max", 10))
			if (student.extra_variants as Array).size() >= max_extra:
				return {"ok": false, "reason": "Достигнут лимит доп. вариантов (+%d)" % max_extra}
			if not bool(context.get("extra_allowed", false)):
				return {"ok": false, "reason": "Нельзя выдать доп. вариант без нарушения!"}
			return {"ok": true, "reason": ""}
		_:
			return {"ok": false, "reason": "Неизвестный тип санкции"}


## Применяет санкцию и возвращает результат с текстом для HUD и признаком ложности.
func apply(student, kind: String, context: Dictionary = {}) -> Dictionary:
	var check: Dictionary = can_apply(student, kind, context)
	if not bool(check.get("ok", false)):
		var err_reason: String = str(check.get("reason", "Недоступно"))
		return {
			"ok": false,
			"reason": err_reason,
			"valid_hit": false,
			"trust_delta": 0,
			"message": err_reason,
			"emit_reason": "",
		}

	var place: String = str(student.place)
	var cfg: Dictionary = sanctions_cfg.get(kind, {})
	var cd_sec: float = float(cfg.get("cooldown_seconds", 0.0))
	var false_cost: int = int(cfg.get("false_trust_cost", 1))
	var valid_hit: bool = false
	var trust_delta: int = 0
	var message: String = ""
	var emit_reason: String = ""

	match kind:
		"warning":
			var is_cheat: bool = bool(student.is_cheating()) or float(student.copied) > 0.0
			if is_cheat:
				student.apply_sanction("warning")
				valid_hit = true
				trust_delta = 1
				emit_reason = "valid"
				message = "Замечание (%s): списанное снижено (-25%%), +1 доверия" % place
			else:
				valid_hit = false
				trust_delta = -false_cost
				emit_reason = "false_alarm"
				message = "Ложное замечание (%s работал честно): -%d доверия" % [place, false_cost]
		"return_to_work":
			student.apply_sanction("return_to_work")
			valid_hit = true
			trust_delta = 1
			emit_reason = "valid"
			message = "Ученик %s возвращён к работе: списанное сброшено (+1 доверия)" % place
		"search_desk":
			var has_hidden: bool = bool(student.has_second_phone) or int(student.state) == StudentStateScript.State.CHEAT_PHONE
			if has_hidden:
				student.has_second_phone = false
				student.apply_sanction("confiscate")
				valid_hit = true
				trust_delta = 1
				emit_reason = "confiscate"
				message = "Обыск (%s): найден и изъят второй телефон! (+1 доверия)" % place
			else:
				valid_hit = false
				trust_delta = -false_cost
				emit_reason = "clean_desk"
				message = "Обыск (%s): второго телефона не найдено (-%d доверия)" % [place, false_cost]
		"extra_variant":
			var was_cheating: bool = float(student.copied) > 0.0 or bool(student.is_cheating())
			var perm_reason: String = str(context.get("perm_reason", ""))
			var var_label: String = str(context.get("variant_label", ""))
			student.apply_extra_variant(var_label)
			if was_cheating:
				student.risk_cooldown = maxf(float(student.risk_cooldown), float(cfg.get("risk_cooldown_seconds", 90.0)))
				student.cheat_method = ""
				student.set_state(StudentStateScript.State.PENALIZED, 2.0)
			emit_reason = "no_greeting" if perm_reason == "no_greeting" else ("valid" if was_cheating else "clean")
			valid_hit = was_cheating or perm_reason in ["evidence", "sleep", "phone_cheat", "caught_in_person"]
			trust_delta = 1 if (was_cheating or perm_reason == "caught_in_person") else 0
			message = "Доп. вариант выдан (%s)" % place

	if cd_sec > 0.0:
		_cooldowns["%s:%s" % [place, kind]] = cd_sec

	return {
		"ok": true,
		"reason": "",
		"valid_hit": valid_hit,
		"trust_delta": trust_delta,
		"message": message,
		"emit_reason": emit_reason,
	}
