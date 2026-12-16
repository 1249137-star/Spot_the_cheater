class_name Director
extends RefCounted

## Режиссёр событий пары: очередь тяжёлых событий, проверка деканата, сбой сети, звонок и контрольная точка.

const ConfigLoaderScript := preload("res://scripts/core/config_loader.gd")

var events_enabled: bool = false
var enabled_events: Array[String] = []
var events_cfg: Dictionary = {}

var _active: Dictionary = {}
var _queue: Array[String] = []
var _next_event_timer: float = 75.0
var _rng := RandomNumberGenerator.new()


func _init(rng_seed: int = 1, level_cfg: Dictionary = {}, custom_events_cfg: Dictionary = {}) -> void:
	reset(rng_seed, level_cfg, custom_events_cfg)


## Сбрасывает очередь событий, таймеры и seed RNG для новой пары.
func reset(rng_seed: int = 1, level_cfg: Dictionary = {}, custom_events_cfg: Dictionary = {}) -> void:
	if custom_events_cfg.is_empty():
		events_cfg = ConfigLoaderScript.load_events()
	else:
		events_cfg = custom_events_cfg.duplicate(true)

	events_enabled = bool(level_cfg.get("events_enabled", false))
	enabled_events.clear()
	var ev_raw = level_cfg.get("events", [])
	if ev_raw is Array:
		for ev_v in (ev_raw as Array):
			var ev_id: String = str(ev_v)
			if events_cfg.has(ev_id):
				enabled_events.append(ev_id)

	_active.clear()
	_queue.clear()
	_rng.seed = maxi(rng_seed, 1) * 4099 + 11
	_next_event_timer = _rng.randf_range(65.0, 95.0)


## Истина, если сейчас активно тяжёлое событие (деканат, сбой сети, звонок).
func has_active_heavy() -> bool:
	for entry_v in _active.values():
		if entry_v is Dictionary and bool((entry_v as Dictionary).get("heavy", false)):
			return true
	return false


## Запускает событие event_id немедленно или ставит в очередь по приоритету.
func trigger_event(event_id: String) -> Dictionary:
	if not events_cfg.has(event_id):
		return {"ok": false, "started": false, "queued": false, "reason": "Неизвестное событие"}
	if _active.has(event_id) or _queue.has(event_id):
		return {"ok": false, "started": false, "queued": false, "reason": "Событие уже активно или ожидает в очереди"}

	var cfg: Dictionary = events_cfg.get(event_id, {})
	var is_heavy: bool = bool(cfg.get("heavy", false))
	if is_heavy and has_active_heavy():
		_queue.append(event_id)
		return {"ok": true, "started": false, "queued": true, "reason": ""}

	_start_event_now(event_id)
	return {"ok": true, "started": true, "queued": false, "reason": ""}


func _start_event_now(event_id: String) -> void:
	var cfg: Dictionary = events_cfg.get(event_id, {})
	_active[event_id] = {
		"time_left": float(cfg.get("duration", 20.0)),
		"heavy": bool(cfg.get("heavy", false)),
		"busy_time": 0.0,
		"total_time": 0.0,
	}


## Продвигает активные события, запускает новые из очереди и возвращает {started, ended}.
func tick(delta: float, context: Dictionary = {}) -> Dictionary:
	var started: Array[String] = []
	var ended: Array[Dictionary] = []
	if delta <= 0.0:
		return {"started": started, "ended": ended}

	var teacher_busy: bool = bool(context.get("teacher_busy", false))
	var to_finish: Array[String] = []
	var keys: Array = _active.keys()
	for k_v in keys:
		var eid: String = str(k_v)
		var entry: Dictionary = _active[eid]
		if eid == "deans_check":
			entry["total_time"] = float(entry.get("total_time", 0.0)) + delta
			if teacher_busy:
				entry["busy_time"] = float(entry.get("busy_time", 0.0)) + delta
		var left: float = float(entry.get("time_left", 0.0)) - delta
		entry["time_left"] = left
		_active[eid] = entry
		if left <= 0.0:
			to_finish.append(eid)

	for eid in to_finish:
		var finished_entry: Dictionary = _active.get(eid, {})
		_active.erase(eid)
		var cfg: Dictionary = events_cfg.get(eid, {})
		var title: String = str(cfg.get("title", eid))
		var trust_delta: int = 0
		var msg: String = "%s завершено" % title
		if eid == "deans_check":
			var total_t: float = maxf(float(finished_entry.get("total_time", 0.0)), 0.001)
			var busy_t: float = float(finished_entry.get("busy_time", 0.0))
			if busy_t > total_t * 0.5:
				trust_delta = int(cfg.get("trust_penalty_seated", -5))
				msg = "Деканат отметил, что вы сидели за ПК (%d доверия)" % trust_delta
			else:
				trust_delta = int(cfg.get("trust_bonus_walking", 5))
				msg = "Деканат одобрил контроль аудитории (+%d доверия)" % trust_delta
		ended.append({
			"id": eid,
			"trust_delta": trust_delta,
			"message": msg,
		})

	if not has_active_heavy() and not _queue.is_empty():
		var next_id: String = str(_queue.pop_front())
		if events_cfg.has(next_id) and not _active.has(next_id):
			_start_event_now(next_id)
			started.append(next_id)

	var time_left: float = float(context.get("time_left", 0.0))
	var busy_ui: bool = bool(context.get("teacher_busy_ui", false))
	if events_enabled and not enabled_events.is_empty() and time_left >= 25.0 and not busy_ui:
		_next_event_timer -= delta
		if _next_event_timer <= 0.0:
			var candidates: Array[String] = []
			for ev_id in enabled_events:
				if not _active.has(ev_id) and not _queue.has(ev_id):
					candidates.append(ev_id)
			if not candidates.is_empty():
				var pick: String = candidates[_rng.randi_range(0, candidates.size() - 1)]
				var res: Dictionary = trigger_event(pick)
				if bool(res.get("started", false)):
					started.append(pick)
			_next_event_timer = _rng.randf_range(65.0, 95.0)

	return {"started": started, "ended": ended}


## Истина, если событие event_id сейчас активно.
func is_event_active(event_id: String) -> bool:
	return _active.has(event_id)


## Список id активных событий (для отладочной панели).
func active_events_list() -> Array[String]:
	var out: Array[String] = []
	for k in _active.keys():
		out.append(str(k))
	return out


## Список id событий, ожидающих своей очереди.
func queued_events_list() -> Array[String]:
	var out: Array[String] = []
	for ev in _queue:
		out.append(ev)
	return out


## Истина, если сейчас действует сбой сети Veyon.
func is_network_outage() -> bool:
	return is_event_active("network_outage")


## Истина, если преподавателю сейчас звонят.
func is_teacher_call_active() -> bool:
	return is_event_active("teacher_call")


## Бонус риска списывания во время контрольной точки.
func get_checkpoint_risk_bonus() -> int:
	if not is_event_active("checkpoint"):
		return 0
	var cfg: Dictionary = events_cfg.get("checkpoint", {})
	return int(cfg.get("risk_bonus", 1))


## Завершает входящий звонок; true, если звонок был активен.
func dismiss_teacher_call() -> bool:
	if not _active.has("teacher_call"):
		return false
	_active.erase("teacher_call")
	return true
