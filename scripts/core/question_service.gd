class_name QuestionService
extends RefCounted

## Доменный сервис вопросов учеников во время пары:
## поднятие руки (до 2 активных), ручной ответ (5 вариантов), быстрый ответ через ChatGPT и таймаут 45 с.

const ConfigLoaderScript = preload("res://scripts/core/config_loader.gd")
const StudentStateScript = preload("res://scripts/students/student_state.gd")

const MAX_ACTIVE := 2
const QUESTION_TIMEOUT := 45.0
const SPAWN_COOLDOWN := 32.0

var questions_bank: Array = []
var active_questions: Dictionary = {}

var _spawn_cd: float = 25.0
var _asked_places: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _init(custom_questions: Array = [], rng_seed: int = 1) -> void:
	questions_bank = custom_questions.duplicate(true) if not custom_questions.is_empty() else ConfigLoaderScript.load_questions()
	reset(rng_seed)


## Очищает активные вопросы и пересоздаёт RNG с новым seed.
func reset(rng_seed: int = 1) -> void:
	active_questions.clear()
	_asked_places.clear()
	_spawn_cd = 25.0
	_rng.seed = rng_seed


## Истина, если у ученика на месте place есть активный вопрос.
func has_question(place: String) -> bool:
	return active_questions.has(place)


## Возвращает данные активного вопроса ученика или пустой словарь.
func get_question(place: String) -> Dictionary:
	if not active_questions.has(place):
		return {}
	return active_questions[place]


## Количество активных вопросов в классе.
func active_count() -> int:
	return active_questions.size()


## Поднимает ученику вопрос из банка (или forced_index) с таймером и возвращает запись.
func raise_question(student, forced_index: int = -1) -> Dictionary:
	if student == null or questions_bank.is_empty():
		return {}
	if active_questions.size() >= MAX_ACTIVE:
		return {}
	var place: String = str(student.place)
	if active_questions.has(place):
		return {}
	if int(student.state) != StudentStateScript.State.WORK or bool(student.pc_broken):
		return {}

	var idx: int = forced_index if (forced_index >= 0 and forced_index < questions_bank.size()) else _rng.randi_range(0, questions_bank.size() - 1)
	var raw_q: Dictionary = questions_bank[idx]
	var q_copy: Dictionary = raw_q.duplicate(true)
	var opts: Array = (q_copy.get("options", []) as Array).duplicate(true)
	if forced_index < 0:
		for i in range(opts.size() - 1, 0, -1):
			var j: int = _rng.randi_range(0, i)
			var tmp = opts[i]
			opts[i] = opts[j]
			opts[j] = tmp
	q_copy["options"] = opts

	student.ask_question(QUESTION_TIMEOUT)
	var entry := {
		"place": place,
		"student_name": str(student.name),
		"question": q_copy,
		"time_left": QUESTION_TIMEOUT,
	}
	active_questions[place] = entry
	_asked_places[place] = true
	return entry


## Продвигает таймеры вопросов, истекает просроченные и иногда поднимает новые; возвращает события.
func tick(delta: float, students: Array, allow_spawn: bool = true) -> Dictionary:
	var raised: Array[String] = []
	var expired: Array[String] = []
	if delta <= 0.0:
		return {"raised": raised, "expired": expired}

	var by_place: Dictionary = {}
	for st in students:
		by_place[str(st.place)] = st

	var keys: Array = active_questions.keys()
	for k in keys:
		var pl: String = str(k)
		var st = by_place.get(pl)
		if st == null or int(st.state) != StudentStateScript.State.QUESTION:
			active_questions.erase(pl)
			continue
		var entry: Dictionary = active_questions[pl]
		var left: float = float(entry.get("time_left", 0.0)) - delta
		entry["time_left"] = left
		if left <= 0.0:
			active_questions.erase(pl)
			expired.append(pl)
			st.risk_cooldown = 0.0
			if int(st.state) == StudentStateScript.State.QUESTION:
				st.set_state(StudentStateScript.State.WORK)

	if allow_spawn and active_questions.size() < MAX_ACTIVE and not questions_bank.is_empty():
		_spawn_cd -= delta
		if _spawn_cd <= 0.0:
			var fresh: Array = []
			var fallback: Array = []
			for st in students:
				if int(st.state) != StudentStateScript.State.WORK or bool(st.pc_broken):
					continue
				if active_questions.has(str(st.place)):
					continue
				if float(st.lab_progress) < 15.0 or float(st.lab_progress) >= float(st.lab_target) * 0.90:
					continue
				fallback.append(st)
				if not _asked_places.has(str(st.place)):
					fresh.append(st)

			var pool: Array = fresh if not fresh.is_empty() else fallback
			if not pool.is_empty():
				var chosen = pool[_rng.randi_range(0, pool.size() - 1)]
				var created: Dictionary = raise_question(chosen)
				if not created.is_empty():
					raised.append(str(chosen.place))
					_spawn_cd = SPAWN_COOLDOWN
				else:
					_spawn_cd = 6.0
			else:
				_spawn_cd = 6.0

	return {"raised": raised, "expired": expired}


## Проверяет ручной ответ ученика (вариант option_idx): качество, доверие и сообщение.
func answer_manual(student, option_idx: int) -> Dictionary:
	if student == null:
		return {"ok": false, "reason": "Ученик не выбран"}
	var place: String = str(student.place)
	if not active_questions.has(place):
		return {"ok": false, "reason": "У ученика нет активного вопроса"}

	var entry: Dictionary = active_questions[place]
	var q: Dictionary = entry.get("question", {})
	var opts: Array = q.get("options", [])
	if option_idx < 0 or option_idx >= opts.size():
		return {"ok": false, "reason": "Неверный номер ответа"}

	var opt: Dictionary = opts[option_idx]
	var quality: String = str(opt.get("quality", "bad"))
	var trust_delta: int = 0
	var message: String = ""

	match quality:
		"good":
			student.lab_progress = minf(float(student.lab_target), float(student.lab_progress) + 5.0)
			student.risk_cooldown = maxf(float(student.risk_cooldown), 25.0)
			student.set_state(StudentStateScript.State.WORK)
			trust_delta = 1
			message = "Верный ответ (%s): +5%% к работе, +1 доверия" % place
		"partial":
			student.lab_progress = minf(float(student.lab_target), float(student.lab_progress) + 2.0)
			student.set_state(StudentStateScript.State.WORK)
			trust_delta = 0
			message = "Частичный ответ (%s): +2%% к работе" % place
		_:
			student.set_state(StudentStateScript.State.PENALIZED, 10.0)
			trust_delta = -1
			message = "Неверный ответ (%s): пауза 10 с, -1 доверия" % place

	active_questions.erase(place)
	return {
		"ok": true,
		"quality": quality,
		"trust_delta": trust_delta,
		"message": message,
		"question_text": str(q.get("text", "")),
	}


## Отвечает на вопрос ученика через ChatGPT: без штрафа доверия, но с записью в журнал.
func answer_via_gpt(student) -> Dictionary:
	if student == null:
		return {"ok": false, "reason": "Ученик не выбран"}
	var place: String = str(student.place)
	if not active_questions.has(place):
		return {"ok": false, "reason": "У ученика нет активного вопроса"}

	var entry: Dictionary = active_questions[place]
	var q: Dictionary = entry.get("question", {})
	student.lab_progress = minf(float(student.lab_target), float(student.lab_progress) + 4.0)
	student.risk_cooldown = maxf(float(student.risk_cooldown), 20.0)
	student.set_state(StudentStateScript.State.WORK)

	active_questions.erase(place)
	return {
		"ok": true,
		"quality": "gpt",
		"trust_delta": 1,
		"gpt_hint": str(q.get("gpt_hint", "")),
		"question_text": str(q.get("text", "")),
		"message": "Быстрый ответ через ChatGPT (%s): +4%% к работе, +1 доверия" % place,
	}


## Простая помощь поднявшему руку ученику: снимает вопрос и возвращает награду доверия.
func help_student(student) -> Dictionary:
	## Быстрая и простая помощь учащемуся, поднявшему руку.
	if student == null:
		return {"ok": false, "reason": "Ученик не выбран"}
	var place: String = str(student.place)
	if not active_questions.has(place) and int(student.state) != StudentStateScript.State.QUESTION:
		return {"ok": false, "reason": "У ученика нет активного вопроса"}

	var entry: Dictionary = active_questions.get(place, {})
	var q: Dictionary = entry.get("question", {})
	student.lab_progress = minf(float(student.lab_target), float(student.lab_progress) + 4.0)
	student.risk_cooldown = maxf(float(student.risk_cooldown), 20.0)
	student.set_state(StudentStateScript.State.WORK)
	active_questions.erase(place)

	return {
		"ok": true,
		"quality": "good",
		"trust_delta": 1,
		"question_text": str(q.get("text", "")),
		"message": "Вы помогли ученику %s (%s) разобраться с заданием (+1 доверия)" % [str(student.name), place],
	}
