class_name GameSession
extends Node

## Сессия пары: обратный отсчёт 10:00, сигналы HUD и состояния учеников.

const StudentManagerScript = preload("res://scripts/students/student_manager.gd")
const StudentStateScript = preload("res://scripts/students/student_state.gd")
const EvidenceStoreScript = preload("res://scripts/core/evidence_store.gd")
const SessionControllerScript = preload("res://scripts/core/session_controller.gd")

signal session_started
signal time_changed(seconds_left: float)
signal session_finished

@export var duration_seconds: float = 600.0
@export var auto_start: bool = true
@export var log_interval_seconds: float = 10.0
@export var session_seed: int = 1

var time_left: float = 0.0
var running: bool = false
var finished: bool = false
var student_manager = null
var evidence_store = null
var controller = null

var _emit_accumulator: float = 0.0
var _log_accumulator: float = 0.0
var _last_logged_second: int = -1


func _ready() -> void:
	add_to_group("game_session")
	if UiFx != null:
		UiFx.play_game_music()
	var bus_node := get_node_or_null("/root/Bus")
	controller = SessionControllerScript.new(session_seed, bus_node)
	_setup_evidence_store()
	_setup_student_screens()
	_setup_students()
	if auto_start:
		start_session()


func _setup_evidence_store() -> void:
	evidence_store = EvidenceStoreScript.new()
	evidence_store.name = "EvidenceStore"
	add_child(evidence_store)


func _setup_students() -> void:
	student_manager = StudentManagerScript.new()
	student_manager.name = "StudentManager"
	add_child(student_manager)
	if controller != null:
		student_manager.setup(controller.rng)

	var player := get_tree().get_first_node_in_group("player") as Node3D
	var classroom := get_parent().get_node_or_null("Classroom") as Node3D
	student_manager.set_teacher(player, classroom)
	print("[Сессия] Учеников: %d" % student_manager.students.size())


func _setup_student_screens() -> void:
	var sim_script := load("res://scripts/props/student_screens_sim.gd") as Script
	if sim_script == null:
		return
	var sim := Node.new()
	sim.name = "StudentScreensSim"
	sim.set_script(sim_script)
	add_child(sim)


func start_session(duration: float = -1.0) -> void:
	if duration > 0.0:
		duration_seconds = duration

	if controller != null:
		controller.start_playing(duration_seconds)
		time_left = controller.time_left
	else:
		time_left = maxf(duration_seconds, 0.0)

	running = true
	finished = false
	_emit_accumulator = 0.0
	_log_accumulator = 0.0
	_last_logged_second = -1
	set_process(true)

	session_started.emit()
	time_changed.emit(time_left)
	print("[Сессия] Старт пары: %s" % format_time(time_left))


func stop_session() -> void:
	if not running:
		return
	running = false
	if controller != null:
		controller.set_paused(true)
	print("[Сессия] Остановлена, осталось %s" % format_time(time_left))


func reset_session() -> void:
	running = false
	finished = false
	if controller != null:
		controller.reset_session()
		time_left = controller.time_left
	else:
		time_left = maxf(duration_seconds, 0.0)
	_emit_accumulator = 0.0
	_log_accumulator = 0.0
	_last_logged_second = -1
	time_changed.emit(time_left)


func _process(delta: float) -> void:
	if not running:
		return

	var sim_dt := delta
	if controller != null:
		sim_dt = controller.step(delta, _has_pending_submits())
		if sim_dt <= 0.0:
			return
		time_left = controller.time_left
	else:
		time_left = maxf(time_left - delta, 0.0)

	if student_manager != null and (controller == null or controller.phase == SessionControllerScript.PHASE_PLAYING):
		student_manager.tick(sim_dt, _teacher_context())

	_emit_accumulator += sim_dt
	if _emit_accumulator >= 1.0 or time_left <= 0.0:
		_emit_accumulator = 0.0
		time_changed.emit(time_left)

	_log_accumulator += sim_dt
	if log_interval_seconds > 0.0 and _log_accumulator >= log_interval_seconds:
		_log_accumulator = 0.0
		var whole_seconds := int(time_left)
		if whole_seconds != _last_logged_second:
			_last_logged_second = whole_seconds
			print("[Сессия] Осталось: %s" % format_time(time_left))

	if controller != null:
		if controller.phase == SessionControllerScript.PHASE_RESULT:
			_finish_session()
	elif time_left <= 0.0:
		_finish_session()


func set_paused(value: bool) -> void:
	if controller != null:
		controller.set_paused(value)


func _has_pending_submits() -> bool:
	if student_manager == null:
		return false
	for student in student_manager.students:
		if student.state == StudentStateScript.State.SUBMIT:
			return true
	return false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and running and not get_tree().paused:
		var pause_menu := get_tree().get_first_node_in_group("pause_menu")
		if pause_menu != null and pause_menu.has_method("open_pause"):
			pause_menu.open_pause()


func _finish_session() -> void:
	if finished:
		return

	running = false
	finished = true
	time_left = 0.0
	time_changed.emit(0.0)
	session_finished.emit()
	print("[Сессия] Пара завершена")


func _teacher_context() -> Dictionary:
	return {"time_left": time_left}


func format_time(seconds: float = -1.0) -> String:
	var value := time_left if seconds < 0.0 else seconds
	var total := int(ceil(maxf(value, 0.0)))
	var minutes := int(total / 60.0)
	var seconds_part := total % 60
	return "%02d:%02d" % [minutes, seconds_part]


func get_time_left() -> float:
	return time_left
