class_name SessionController
extends RefCounted

## Автомат фаз сессии, управляющий единым временем симуляции, доверием и итогом пары.
## Работает как чистый доменный класс без привязки к 3D-сцене.

const SimClockScript = preload("res://scripts/core/sim_clock.gd")
const RngServiceScript = preload("res://scripts/core/rng_service.gd")
const ConfigLoaderScript = preload("res://scripts/core/config_loader.gd")

const PHASE_MENU := "Menu"
const PHASE_BRIEFING := "Briefing"
const PHASE_PREP := "Prep"
const PHASE_PLAYING := "Playing"
const PHASE_PAUSED := "Paused"
const PHASE_RESOLVING := "Resolving"
const PHASE_RESULT := "Result"

const ALLOWED_TRANSITIONS := {
	PHASE_MENU: [PHASE_BRIEFING],
	PHASE_BRIEFING: [PHASE_PREP, PHASE_MENU],
	PHASE_PREP: [PHASE_PLAYING, PHASE_PAUSED, PHASE_MENU],
	PHASE_PLAYING: [PHASE_PAUSED, PHASE_RESOLVING],
	PHASE_PAUSED: [PHASE_PLAYING, PHASE_PREP, PHASE_MENU],
	PHASE_RESOLVING: [PHASE_RESULT],
	PHASE_RESULT: [PHASE_BRIEFING, PHASE_PREP, PHASE_MENU],
}

var phase: String = PHASE_MENU
var clock = null
var rng = null
var balance: Dictionary = {}

var time_left: float = 600.0
var resolving_left: float = 0.0
var successful_cheats: int = 0
var trust: int = 7
var culprit_place: String = ""
var culprit_method: String = ""

var _bus: Node = null
var _phase_before_pause: String = PHASE_PLAYING
var _emit_accum: float = 0.0


func _init(initial_seed: int = 1, bus: Node = null, custom_balance: Dictionary = {}) -> void:
	_bus = bus
	clock = SimClockScript.new()
	rng = RngServiceScript.new(initial_seed)
	balance = custom_balance.duplicate(true) if not custom_balance.is_empty() else ConfigLoaderScript.load_balance()
	reset_session(initial_seed)


## Сбрасывает фазы, таймер, доверие и счётчики; при new_seed ≥ 0 пересоздаёт seed RNG.
func reset_session(new_seed: int = -1) -> void:
	if new_seed >= 0:
		rng.set_seed(new_seed)
	clock.reset()
	clock.set_paused(true)
	time_left = float(balance.get("session_duration_seconds", 600.0))
	resolving_left = 0.0
	successful_cheats = 0
	culprit_place = ""
	culprit_method = ""
	trust = int(balance.get("trust_start", 7))
	_emit_accum = 0.0


## Проверяет, разрешён ли переход из текущей фазы в to_phase по таблице ALLOWED_TRANSITIONS.
func can_transition(to_phase: String) -> bool:
	if not ALLOWED_TRANSITIONS.has(phase):
		return false
	var targets: Array = ALLOWED_TRANSITIONS[phase]
	return to_phase in targets


## Переводит контроллер в новую фазу, ставит часы на паузу вне Playing/Resolving и шлёт phase_changed.
func transition_to(to_phase: String) -> bool:
	if phase == to_phase:
		return true
	if not can_transition(to_phase):
		push_warning("SessionController: недопустимый переход %s -> %s" % [phase, to_phase])
		return false

	var old_phase := phase
	phase = to_phase

	var active := (phase == PHASE_PLAYING or phase == PHASE_RESOLVING)
	clock.set_paused(not active)

	if _bus != null:
		_bus.emit_signal("phase_changed", old_phase, phase)
	return true


## Ставит или снимает паузу, запоминая фазу, с которой ушли (Playing или Prep).
func set_paused(value: bool) -> void:
	if value:
		if phase == PHASE_PLAYING or phase == PHASE_PREP:
			_phase_before_pause = phase
			transition_to(PHASE_PAUSED)
		else:
			clock.set_paused(true)
	else:
		if phase == PHASE_PAUSED:
			transition_to(_phase_before_pause)


## Сбрасывает сессию, проводит цепочку Menu → Briefing → Prep → Playing и запускает таймер.
func start_playing(duration: float = -1.0) -> void:
	reset_session()
	if duration > 0.0:
		time_left = duration

	# Проводим контроллер по разрешённой цепочке фаз до начала пары.
	if phase == PHASE_MENU:
		transition_to(PHASE_BRIEFING)
	if phase == PHASE_BRIEFING or phase == PHASE_RESULT:
		transition_to(PHASE_PREP)
	if phase == PHASE_PREP:
		transition_to(PHASE_PLAYING)

	_emit_accum = 0.0
	if _bus != null:
		_bus.emit_signal("time_changed", time_left)


## Продвигает симуляцию на raw_delta: часы, таймер и Resolving; возвращает эффективный шаг.
func step(raw_delta: float, has_pending_submits: bool = false) -> float:
	if phase != PHASE_PLAYING and phase != PHASE_RESOLVING:
		return 0.0

	var sim_dt: float = clock.step(raw_delta)
	if sim_dt <= 0.0:
		return 0.0

	if phase == PHASE_PLAYING:
		time_left = maxf(time_left - sim_dt, 0.0)
		_emit_accum += sim_dt
		if _emit_accum >= 1.0 or time_left <= 0.0:
			_emit_accum = 0.0
			if _bus != null:
				_bus.emit_signal("time_changed", time_left)

		if time_left <= 0.0:
			transition_to(PHASE_RESOLVING)
			resolving_left = float(balance.get("submit_window_seconds", 2.5)) if has_pending_submits else 0.0
			if resolving_left <= 0.0:
				_finish_to_result()
	elif phase == PHASE_RESOLVING:
		resolving_left = maxf(resolving_left - sim_dt, 0.0)
		if resolving_left <= 0.0:
			_finish_to_result()

	return sim_dt


## Фиксирует успешную сдачу списанной работы и переводит пару в Resolving/Result.
func register_cheat_submit(place: String = "", method: String = "", delay_seconds: float = 0.0) -> void:
	if phase != PHASE_PLAYING and phase != PHASE_RESOLVING:
		return
	successful_cheats += 1
	if culprit_place.is_empty():
		culprit_place = place
		culprit_method = method

	if phase == PHASE_PLAYING:
		transition_to(PHASE_RESOLVING)
	resolving_left = maxf(delay_seconds, 0.0)
	if resolving_left <= 0.0:
		_finish_to_result()


## Меняет доверие класса в пределах trust_min..trust_max и возвращает новое значение.
func change_trust(delta: int) -> int:
	var min_val := int(balance.get("trust_min", 1))
	var max_val := int(balance.get("trust_max", 10))
	trust = clampi(trust + delta, min_val, max_val)
	return trust


## Собирает итог пары: победа/поражение, причина, виновник, остаток времени и seed.
func build_result() -> Dictionary:
	var is_win: bool = successful_cheats == 0 and trust > 5
	var lose_reason: String = ""
	if not is_win:
		if successful_cheats > 0:
			lose_reason = "cheat"
		elif trust <= 1:
			lose_reason = "low_trust"
		else:
			lose_reason = "low_trust_end"
	return {
		"win": is_win,
		"lose_reason": lose_reason,
		"successful_cheats": successful_cheats,
		"culprit_place": culprit_place,
		"culprit_method": culprit_method,
		"time_left": time_left,
		"trust": trust,
		"seed": rng.session_seed,
	}


## Переводит контроллер в Result и публикует session_result в Bus.
func _finish_to_result() -> void:
	if not transition_to(PHASE_RESULT):
		return
	if _bus != null:
		_bus.emit_signal("session_result", build_result())
