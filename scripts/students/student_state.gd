class_name StudentState
extends RefCounted

## Состояние одного ученика: прогресс работы, списывание, FSM и санкции.

const ConfigLoaderScript = preload("res://scripts/core/config_loader.gd")

signal state_changed(state: int)
signal cheat_started(method: String)
signal submit_started
signal submitted(copied: float)

enum State {
	WORK,
	PEEK,
	CHEAT_GPT,
	CHEAT_SEARCH,
	CHEAT_CLASSROOM,
	CHEAT_PHONE,
	HIDE,
	QUESTION,
	SUBMIT,
	DONE,
	PENALIZED,
	SLEEP,
}

const SUBMIT_SECONDS := 2.5
const HIDE_SECONDS := 2.0
const CHEAT_SECONDS := {
	"gpt": 14.0,
	"google": 8.0,
	"classroom": 16.0,
	"phone": 20.0,
}

## Ученик замечает преподавателя, если тот ближе этого расстояния (в метрах).
const TEACHER_CLOSE_DISTANCE := 2.5

const CHEAT_METHOD_STATES := {
	"gpt": State.CHEAT_GPT,
	"google": State.CHEAT_SEARCH,
	"classroom": State.CHEAT_CLASSROOM,
	"phone": State.CHEAT_PHONE,
}
const CHEAT_STATE_METHODS := {
	State.CHEAT_GPT: "gpt",
	State.CHEAT_SEARCH: "google",
	State.CHEAT_CLASSROOM: "classroom",
	State.CHEAT_PHONE: "phone",
}

var place: String = ""
var name: String = ""
var variant: int = 0
var status: String = "работает"

var diligence: int = 1
var skill: int = 1
var risk: int = 1
var attention: int = 1
var sociability: int = 1
var methods: Array = []

var lab_progress: float = 0.0
var lab_target: float = 100.0
var copied: float = 0.0
var extra_variants: Array[int] = []
var extra_variant_labels: Array[String] = []

var state: int = State.WORK
var state_timer: float = 0.0
var risk_cooldown: float = 0.0
var cheat_method: String = ""
var last_cheat_method: String = ""
var cheat_visible_elapsed: float = 0.0
var cheat_attempts: int = 0
var speed_multiplier: float = 1.0
var greeted_teacher: bool = true
var greeting_penalty_used: bool = false
var evidence_variants_given: int = 0
var entered_at: float = 0.0
var phone_surrendered: bool = false
var has_second_phone: bool = false
var pc_broken: bool = false
var absent: bool = false
var difficulty_preset: String = "normal"
var awaiting_lab_check: bool = false
var sleep_enabled: bool = false
var slept_in_class: bool = false
var lab_has_mismatch: bool = false
var fake_phone_caught: bool = false
var quirk: String = ""
var temp_risk_bonus: int = 0
var temp_risk_timer: float = 0.0
var wifi_blocked: bool = false
var whisper_partner: String = ""
var whisper_timer: float = 0.0

var _decision_timer: float = 1.0
var _seen_time: float = 0.0
var _rng := RandomNumberGenerator.new()
var _balance: Dictionary = {}
var _methods_cfg: Dictionary = {}
var _classroom_applied: bool = false


func _init(data: Dictionary = {}, custom_rng: RandomNumberGenerator = null, custom_balance: Dictionary = {}, custom_methods: Dictionary = {}) -> void:
	place = str(data.get("place", ""))
	name = str(data.get("name", place))
	variant = int(data.get("variant", 0))
	status = str(data.get("status", "работает"))
	diligence = int(data.get("diligence", 1))
	skill = int(data.get("skill", 1))
	risk = int(data.get("risk", 1))
	attention = int(data.get("attention", 1))
	sociability = int(data.get("sociability", 1))
	methods = (data.get("methods", []) as Array).duplicate()
	has_second_phone = int(data.get("phones_hidden", 0)) > 0
	absent = bool(data.get("absent", false))
	quirk = str(data.get("quirk", ""))
	_balance = custom_balance if not custom_balance.is_empty() else ConfigLoaderScript.load_balance()
	_methods_cfg = custom_methods if not custom_methods.is_empty() else ConfigLoaderScript.load_methods()
	if custom_rng != null:
		_rng = custom_rng
	else:
		_rng.seed = place.hash()
	_decision_timer = _rng.randf_range(0.8, 2.5)


## Продвигает FSM ученика на delta секунд: работа, списывание, таймеры, сон и сдача.
func tick(delta: float, context: Dictionary = {}) -> void:
	if absent:
		return
	risk_cooldown = maxf(0.0, risk_cooldown - delta)
	if temp_risk_timer > 0.0:
		temp_risk_timer = maxf(0.0, temp_risk_timer - delta)
		if temp_risk_timer <= 0.0:
			temp_risk_bonus = 0
	if whisper_timer > 0.0:
		whisper_timer = maxf(0.0, whisper_timer - delta)
		if whisper_timer <= 0.0:
			whisper_partner = ""
	_update_observation(delta, context)

	var cheat_delta: float = delta * (0.35 if bool(context.get("teacher_busy_ui", false)) else 1.0)

	match state:
		State.WORK:
			if pc_broken:
				return
			var room_left := maxf(lab_target - lab_progress, 0.0)
			lab_progress += minf(honest_rate() * delta, room_left)
			_decision_timer -= delta
			if _decision_timer <= 0.0:
				_decision_timer = 0.5
				var sleep_chance: float = 0.032 if bool(context.get("teacher_at_pc", false)) else 0.014
				if sleep_enabled and diligence <= 3 and lab_progress < lab_target * 0.92 and not bool(context.get("sleep_blocked", false)) and _rng.randf() < sleep_chance:
					start_sleep()
					return
				_consider_cheating(context)
			if _can_submit_now():
				begin_submit()
		State.CHEAT_GPT, State.CHEAT_SEARCH, State.CHEAT_CLASSROOM, State.CHEAT_PHONE:
			_process_cheat(cheat_delta, str(CHEAT_STATE_METHODS.get(state, "")))
		State.HIDE:
			_tick_timer(delta, State.WORK)
		State.PEEK:
			_tick_timer(delta, State.WORK)
		State.QUESTION:
			_tick_timer(delta, State.WORK)
		State.SUBMIT:
			if awaiting_lab_check:
				return
			state_timer -= delta
			if state_timer <= 0.0:
				_complete_submit()
		State.PENALIZED:
			_tick_timer(delta, State.WORK)
		State.SLEEP:
			_tick_timer(delta, State.WORK)


## Переводит ученика в состояние value с таймером duration и уведомляет подписчиков.
func set_state(value: int, duration: float = 0.0) -> void:
	state = value
	state_timer = duration
	state_changed.emit(state)


## Запускает сдачу работы (окно submit_window_seconds) и фиксирует возможное несоответствие варианту.
func begin_submit() -> void:
	if state == State.SUBMIT or state == State.DONE:
		return
	lab_has_mismatch = _rng.randf() < 0.45
	var submit_sec := float(_balance.get("submit_window_seconds", SUBMIT_SECONDS))
	set_state(State.SUBMIT, submit_sec)
	submit_started.emit()


## Начинает списывание доступным ученику способом (если он есть в methods).
func start_cheat(method: String) -> void:
	if not methods.has(method):
		return
	cheat_method = method
	last_cheat_method = method
	cheat_attempts += 1
	_classroom_applied = false
	var target_state: int = int(CHEAT_METHOD_STATES.get(method, State.PEEK))
	var cycle := float(_methods_cfg.get(method, {}).get("cycle_seconds", CHEAT_SECONDS.get(method, 10.0)))
	set_state(target_state, cycle)
	cheat_started.emit(method)


## Прячет нарушение: ученик возвращается к работе через hide_seconds и получает cooldown.
func hide() -> void:
	if not is_cheating():
		return
	cheat_method = ""
	risk_cooldown = maxf(risk_cooldown, float(_balance.get("post_cheat_cooldown_seconds", 20.0)))
	set_state(State.HIDE, float(_balance.get("hide_seconds", HIDE_SECONDS)))


## Поднимает вопрос ученика на duration секунд.
func ask_question(duration: float = 3.0) -> void:
	set_state(State.QUESTION, duration)


## Применяет санкцию преподавателя и переводит ученика в PENALIZED.
func apply_sanction(kind: String) -> void:
	match kind:
		"warning":
			copied = maxf(0.0, copied * 0.75)
			risk_cooldown = 30.0
		"return_to_work":
			lab_progress = maxf(0.0, lab_progress - copied)
			_clear_copied()
			risk_cooldown = 60.0
		"confiscate":
			methods.erase("phone")
			lab_progress = maxf(0.0, lab_progress - copied)
			_clear_copied()
			risk_cooldown = 60.0
		"extra_variant":
			apply_extra_variant()
			risk_cooldown = 90.0
		"wipe":
			lab_progress = 0.0
			_clear_copied()
			risk_cooldown = 60.0

	cheat_method = ""
	set_state(State.PENALIZED, 2.0)


## Выдаёт дополнительный вариант: увеличивает цель, обнуляет списанное и сохраняет метку.
func apply_extra_variant(label: String = "") -> void:
	var max_extra := int(_balance.get("extra_variant_max", 10))
	if extra_variants.size() >= max_extra:
		return
	lab_target += float(_balance.get("extra_variant_target_add", 100.0))
	lab_progress = maxf(0.0, lab_progress - copied)
	_clear_copied()
	var next_num := extra_variants.size() + 1
	extra_variants.append(next_num)
	var text := label.strip_edges()
	if text.is_empty():
		text = str(next_num)
	extra_variant_labels.append(text)


func _clear_copied() -> void:
	copied = 0.0
	cheat_visible_elapsed = 0.0
	last_cheat_method = ""


func _can_submit_now() -> bool:
	if lab_progress < lab_target:
		return false
	if copied <= 0.0:
		return true
	var min_window := float(_balance.get("min_reaction_window_seconds", 12.0))
	return cheat_visible_elapsed >= min_window


## Проверяет инварианты I1 (0 ≤ copied ≤ progress ≤ target) и I2 (лимит доп. вариантов).
func check_invariants() -> bool:
	var i1 := (copied >= -0.0001) and (copied <= lab_progress + 0.0001) and (lab_progress <= lab_target + 0.0001)
	var max_extra := int(_balance.get("extra_variant_max", 10))
	var i2 := extra_variants.size() <= max_extra
	return i1 and i2


func _update_observation(delta: float, context: Dictionary) -> void:
	if not is_cheating():
		_seen_time = 0.0
		return

	var looking := bool(context.get("teacher_looking", false))
	var distance := float(context.get("teacher_distance", 999.0))
	if looking or distance < TEACHER_CLOSE_DISTANCE:
		_seen_time += delta
		if _seen_time >= _reaction_delay():
			_seen_time = 0.0
			hide()
	else:
		_seen_time = 0.0


func _consider_cheating(context: Dictionary) -> void:
	if bool(context.get("cheat_blocked", false)):
		return
	if methods.is_empty():
		return
	if risk_cooldown > 0.0:
		return

	var looking := bool(context.get("teacher_looking", false))
	var distance := float(context.get("teacher_distance", 999.0))
	if looking or distance < TEACHER_CLOSE_DISTANCE:
		return

	var teacher_at_pc := bool(context.get("teacher_at_pc", false))
	var time_left := float(context.get("time_left", 600.0))
	var urgency := 1.0
	if time_left <= 120.0:
		urgency = lerpf(1.0, 1.6, clampf((120.0 - time_left) / 120.0, 0.0, 1.0))

	var target := maxf(lab_target, 1.0)
	var need := clampf(1.0 - lab_progress / target, 0.0, 1.0) * urgency
	var opportunity := 0.8 if teacher_at_pc else (0.6 if distance > 6.0 else 0.1)
	var detection := 1.0 if looking else (0.5 if distance < 3.0 else 0.0)
	var eff_risk: int = clampi(risk + temp_risk_bonus + int(context.get("checkpoint_risk_bonus", 0)), 1, 5)
	var threshold := 1.15 + float(diligence - 3) * 0.1 - float(eff_risk - 3) * 0.05
	var trust_val: int = int(context.get("trust", 7))
	if trust_val <= 5:
		threshold -= lerpf(0.0, 0.14, float(6 - trust_val) / 5.0)
	elif trust_val >= 8:
		threshold += lerpf(0.0, 0.08, float(trust_val - 8) / 2.0)

	var score := (
		1.2 * need
		+ 0.6 * float(eff_risk) / 5.0
		+ 0.8 * opportunity
		- 1.5 * detection
		+ _rng.randf_range(-0.12, 0.12)
	)

	if score > threshold:
		var pools := _available_method_pools()
		var method := _pick_cheat_method(pools["pool"], pools["pc_pool"], teacher_at_pc)
		if not method.is_empty():
			start_cheat(method)


## Собирает доступные способы списывания: pool — все, pc_pool — только через ПК.
func _available_method_pools() -> Dictionary:
	var pool: Array[String] = []
	var pc_pool: Array[String] = []
	for m in methods:
		var m_str := str(m)
		if m_str == "phone":
			var can_phone: bool = (not phone_surrendered) or has_second_phone
			if not can_phone:
				continue
		else:
			if wifi_blocked:
				continue
			pc_pool.append(m_str)
		pool.append(m_str)
	return {"pool": pool, "pc_pool": pc_pool}


## Выбирает способ списывания с учётом того, сидит ли преподаватель за ПК.
func _pick_cheat_method(pool: Array[String], pc_pool: Array[String], teacher_at_pc: bool) -> String:
	if pool.is_empty():
		return ""
	if teacher_at_pc:
		# За учительским ПК ученики в основном достают телефон, редко ошибаются с ПК
		if pool.has("phone") and _rng.randf() < 0.85:
			return "phone"
		if not pc_pool.is_empty() and _rng.randf() >= 0.80:
			return pc_pool[_rng.randi_range(0, pc_pool.size() - 1)]
		return ""
	# При обходе класса списывают преимущественно на ПК, телефон достают редко
	if not pc_pool.is_empty() and _rng.randf() < 0.85:
		return pc_pool[_rng.randi_range(0, pc_pool.size() - 1)]
	return pool[_rng.randi_range(0, pool.size() - 1)]


func _reaction_delay() -> float:
	return lerpf(1.8, 0.4, clampf(float(attention - 1) / 4.0, 0.0, 1.0))


## Истина, если ученик сейчас в одном из состояний списывания.
func is_cheating() -> bool:
	return state in [
		State.CHEAT_GPT,
		State.CHEAT_SEARCH,
		State.CHEAT_CLASSROOM,
		State.CHEAT_PHONE,
	]


## Истина, если работа уже сдана.
func is_done() -> bool:
	return state == State.DONE


## Скорость честной работы (процентов в секунду) с учётом навыка и Wi-Fi.
func honest_rate() -> float:
	var base := float(_balance.get("honest_rate_base", 0.05))
	var per_skill := float(_balance.get("honest_rate_per_skill", 0.04))
	var rate: float = base + float(skill) * per_skill
	if wifi_blocked:
		rate *= 0.65
	return rate


## Скорость списывания способом method (процентов в секунду).
func cheat_rate(method: String) -> float:
	if _methods_cfg.has(method):
		return float(_methods_cfg[method].get("rate", 0.0))
	match method:
		"gpt":
			return 1.8
		"google":
			return 1.2
		"classroom":
			return 0.0
		"phone":
			return 0.9
		_:
			return 0.0


func _process_cheat(delta: float, method: String) -> void:
	if method == "classroom":
		if not _classroom_applied:
			_classroom_applied = true
			var jump := float(_methods_cfg.get("classroom", {}).get("instant_leaked_min", 25.0)) * speed_multiplier
			var room_left := maxf(lab_target - lab_progress, 0.0)
			var added := minf(jump, room_left)
			lab_progress += added
			copied += added
	else:
		var rate := cheat_rate(method) * speed_multiplier
		var room_left := maxf(lab_target - lab_progress, 0.0)
		var added := minf(rate * delta, room_left)
		lab_progress += added
		copied += added

	if copied > 0.0:
		cheat_visible_elapsed += delta

	state_timer -= delta
	if _can_submit_now():
		begin_submit()
	elif state_timer <= 0.0:
		# Если 100% уже набрано, но окно реакции не вышло, остаёмся в видимом нарушении.
		if lab_progress >= lab_target and copied > 0.0:
			return
		cheat_method = ""
		risk_cooldown = maxf(risk_cooldown, float(_balance.get("post_cheat_cooldown_seconds", 20.0)))
		set_state(State.WORK)


func _tick_timer(delta: float, next_state: int) -> void:
	state_timer -= delta
	if state_timer <= 0.0:
		set_state(next_state)


func _complete_submit() -> void:
	set_state(State.DONE)
	submitted.emit(copied)


## Усыпляет ученика на duration секунд, если он ещё не сдал и ПК не сломан.
func start_sleep(duration: float = 25.0) -> void:
	if pc_broken or state == State.DONE or state == State.SUBMIT:
		return
	slept_in_class = true
	set_state(State.SLEEP, duration)


## Будит спящего ученика и даёт короткий cooldown риска.
func wake_up() -> void:
	if state != State.SLEEP:
		return
	risk_cooldown = maxf(risk_cooldown, 10.0)
	set_state(State.WORK)


## Завершает защиту ЛР: при принятии сдаёт работу, иначе урезает прогресс.
func complete_lab_check(accepted: bool) -> void:
	awaiting_lab_check = false
	if accepted:
		_complete_submit()
	else:
		if copied > 0.0:
			lab_progress = minf(maxf(0.0, lab_progress - copied), lab_target * 0.78)
			_clear_copied()
		else:
			lab_progress = minf(lab_progress, lab_target * 0.80)
		lab_has_mismatch = false
		risk_cooldown = maxf(risk_cooldown, 22.0)
		set_state(State.WORK)
