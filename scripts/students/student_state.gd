class_name StudentState
extends RefCounted

## Состояние одного ученика: прогресс работы, списывание, FSM и санкции.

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
}

const STATE_NAMES := {
	State.WORK: "работает",
	State.PEEK: "оглядывается",
	State.CHEAT_GPT: "GPT",
	State.CHEAT_SEARCH: "поиск",
	State.CHEAT_CLASSROOM: "Classroom",
	State.CHEAT_PHONE: "телефон",
	State.HIDE: "прячется",
	State.QUESTION: "вопрос",
	State.SUBMIT: "сдаёт",
	State.DONE: "сдал",
	State.PENALIZED: "санкция",
}

const SUBMIT_SECONDS := 2.5
const HIDE_SECONDS := 2.0
const CHEAT_SECONDS := {
	"gpt": 14.0,
	"google": 8.0,
	"classroom": 16.0,
	"phone": 20.0,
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

var _decision_timer: float = 1.0
var _seen_time: float = 0.0
var _rng := RandomNumberGenerator.new()


func _init(data: Dictionary = {}, custom_rng: RandomNumberGenerator = null) -> void:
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
	if custom_rng != null:
		_rng = custom_rng
	else:
		_rng.seed = place.hash()
	_decision_timer = _rng.randf_range(0.8, 2.5)


func tick(delta: float, context: Dictionary = {}) -> void:
	risk_cooldown = maxf(0.0, risk_cooldown - delta)
	_update_observation(delta, context)

	match state:
		State.WORK:
			lab_progress += honest_rate() * delta
			_decision_timer -= delta
			if _decision_timer <= 0.0:
				_decision_timer = 0.5
				_consider_cheating(context)
			if lab_progress >= lab_target:
				begin_submit()
		State.CHEAT_GPT:
			_process_cheat(delta, "gpt")
		State.CHEAT_SEARCH:
			_process_cheat(delta, "google")
		State.CHEAT_CLASSROOM:
			_process_cheat(delta, "classroom")
		State.CHEAT_PHONE:
			_process_cheat(delta, "phone")
		State.HIDE:
			_tick_timer(delta, State.WORK)
		State.PEEK:
			_tick_timer(delta, State.WORK)
		State.QUESTION:
			_tick_timer(delta, State.WORK)
		State.SUBMIT:
			state_timer -= delta
			if state_timer <= 0.0:
				_complete_submit()
		State.PENALIZED:
			_tick_timer(delta, State.WORK)


func set_state(value: int, duration: float = 0.0) -> void:
	state = value
	state_timer = duration
	state_changed.emit(state)


func begin_submit() -> void:
	if state == State.SUBMIT or state == State.DONE:
		return
	set_state(State.SUBMIT, SUBMIT_SECONDS)
	submit_started.emit()


func start_cheat(method: String) -> void:
	if not methods.has(method):
		return
	cheat_method = method
	var target_state: int = State.PEEK
	match method:
		"gpt":
			target_state = State.CHEAT_GPT
		"google":
			target_state = State.CHEAT_SEARCH
		"classroom":
			target_state = State.CHEAT_CLASSROOM
		"phone":
			target_state = State.CHEAT_PHONE
	set_state(target_state, float(CHEAT_SECONDS.get(method, 10.0)))
	cheat_started.emit(method)


func hide() -> void:
	if not is_cheating():
		return
	set_state(State.HIDE, HIDE_SECONDS)


func ask_question(duration: float = 3.0) -> void:
	set_state(State.QUESTION, duration)


func apply_sanction(kind: String) -> void:
	match kind:
		"warning":
			copied = maxf(0.0, copied * 0.75)
			risk_cooldown = 30.0
		"return_to_work":
			lab_progress = maxf(0.0, lab_progress - copied)
			copied = 0.0
			risk_cooldown = 60.0
		"confiscate":
			methods.erase("phone")
			lab_progress = maxf(0.0, lab_progress - copied)
			copied = 0.0
			risk_cooldown = 60.0
		"extra_variant":
			apply_extra_variant()
			risk_cooldown = 90.0
		"wipe":
			lab_progress = 0.0
			copied = 0.0
			risk_cooldown = 60.0

	cheat_method = ""
	set_state(State.PENALIZED, 2.0)


func apply_extra_variant(label: String = "") -> void:
	lab_target += 100.0
	lab_progress = maxf(0.0, lab_progress - copied)
	copied = 0.0
	var next_num := extra_variants.size() + 1
	extra_variants.append(next_num)
	var text := label.strip_edges()
	if text.is_empty():
		text = str(next_num)
	extra_variant_labels.append(text)


func _update_observation(delta: float, context: Dictionary) -> void:
	if not is_cheating():
		_seen_time = 0.0
		return

	var looking := bool(context.get("teacher_looking", false))
	var distance := float(context.get("teacher_distance", 999.0))
	if looking or distance < 2.5:
		_seen_time += delta
		if _seen_time >= _reaction_delay():
			_seen_time = 0.0
			hide()
	else:
		_seen_time = 0.0


func _consider_cheating(context: Dictionary) -> void:
	if methods.is_empty():
		return
	if risk_cooldown > 0.0:
		return

	var looking := bool(context.get("teacher_looking", false))
	var distance := float(context.get("teacher_distance", 999.0))
	if looking or distance < 2.5:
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
	var threshold := 1.15 + float(diligence - 3) * 0.1 - float(risk - 3) * 0.05

	var score := (
		1.2 * need
		+ 0.6 * float(risk) / 5.0
		+ 0.8 * opportunity
		- 1.5 * detection
		+ _rng.randf_range(-0.12, 0.12)
	)

	if score > threshold:
		var method: String = methods[_rng.randi_range(0, methods.size() - 1)]
		start_cheat(method)


func _reaction_delay() -> float:
	return lerpf(1.8, 0.4, clampf(float(attention - 1) / 4.0, 0.0, 1.0))


func is_cheating() -> bool:
	return state in [
		State.CHEAT_GPT,
		State.CHEAT_SEARCH,
		State.CHEAT_CLASSROOM,
		State.CHEAT_PHONE,
	]


func is_done() -> bool:
	return state == State.DONE


func state_name() -> String:
	return str(STATE_NAMES.get(state, "неизвестно"))


func honest_rate() -> float:
	return 0.05 + float(skill) * 0.04


func cheat_rate(method: String) -> float:
	match method:
		"gpt":
			return 0.22
		"google":
			return 0.12
		"classroom":
			return 0.20
		"phone":
			return 0.14
		_:
			return 0.0


func _process_cheat(delta: float, method: String) -> void:
	var rate := cheat_rate(method)
	lab_progress = minf(lab_target, lab_progress + rate * delta)
	copied = minf(lab_target, copied + rate * delta)
	state_timer -= delta
	if state_timer <= 0.0:
		cheat_method = ""
		set_state(State.WORK)
	elif lab_progress >= lab_target:
		begin_submit()


func _tick_timer(delta: float, next_state: int) -> void:
	state_timer -= delta
	if state_timer <= 0.0:
		set_state(next_state)


func _complete_submit() -> void:
	set_state(State.DONE)
	submitted.emit(copied)
