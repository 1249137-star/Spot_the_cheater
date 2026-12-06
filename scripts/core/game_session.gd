class_name GameSession
extends Node

## Сессия пары: обратный отсчёт 05:00, сигналы HUD, обучение и итоги.

const StudentManagerScript = preload("res://scripts/students/student_manager.gd")
const StudentStateScript = preload("res://scripts/students/student_state.gd")
const EvidenceStoreScript = preload("res://scripts/core/evidence_store.gd")
const SessionControllerScript = preload("res://scripts/core/session_controller.gd")
const ResultScreenScript = preload("res://scripts/ui/result_screen.gd")
const InteractiveTutorialScript = preload("res://scripts/ui/interactive_tutorial.gd")
const ActionFeedbackScript = preload("res://scripts/ui/action_feedback.gd")
const LessonIntroCutsceneScript = preload("res://scripts/world/lesson_intro_cutscene.gd")
const NpcWalkerScript = preload("res://scripts/characters/npc_walker.gd")
const PhoneBoxScript = preload("res://scripts/props/phone_box.gd")
const LabCheckDialogScript = preload("res://scripts/ui/lab_check_dialog.gd")
const CheaterMarkersScript = preload("res://scripts/world/cheater_markers.gd")
const VoiceManagerScript = preload("res://scripts/core/voice_manager.gd")

signal session_started
signal time_changed(seconds_left: float)
signal session_finished
signal lab_published_changed(published: bool)

@export var duration_seconds: float = 300.0
@export var auto_start: bool = true
@export var log_interval_seconds: float = 10.0
@export var session_seed: int = 1

var time_left: float = 0.0
var running: bool = false
var finished: bool = false
var lesson_started: bool = false
var lab_published: bool = false
var awaiting_pc_result: bool = false
var pending_result: Dictionary = {}
var lesson_elapsed: float = 0.0
var cutscene_active: bool = false

const BYE_LINES: Array[Dictionary] = [
	{"key": "student_bye_1", "text": "До свидания!"},
	{"key": "student_bye_2", "text": "Спасибо за пару, до свидания!"},
	{"key": "student_bye_3", "text": "Всего доброго!"},
	{"key": "student_bye_4", "text": "До следующей пары!"},
	{"key": "student_bye_5", "text": "До свидания, хорошего дня!"},
]
var student_manager = null
var evidence_store = null
var controller = null
var honest_submissions: int = 0
var cheat_attempts: int = 0

var _result_screen = null
var _interactive_tutorial = null
var _action_feedback = null
var _screens_sim = null
var _phone_box = null
var _lab_check_dialog = null
var _cheater_markers = null
var _voice_manager = null
var _lab_check_queue: Array = []
var _active_lab_student = null
var _active_lab_walker = null
var _end_walkers: Array = []
var _last_teacher_at_pc: bool = false
var _emit_accumulator: float = 0.0
var _log_accumulator: float = 0.0
var _last_logged_second: int = -1
var _minute_warn_shown: bool = false


func _ready() -> void:
	add_to_group("game_session")
	var ui_fx := get_node_or_null("/root/UiFx")
	if ui_fx != null and ui_fx.has_method("play_game_music"):
		ui_fx.play_game_music()
	var bus_node := get_node_or_null("/root/Bus")
	controller = SessionControllerScript.new(session_seed, bus_node)
	duration_seconds = float(controller.balance.get("session_duration_seconds", 300.0))
	_setup_result_screen()
	_setup_feedback_and_tutorial()
	_setup_evidence_store()
	_setup_student_screens()
	_setup_students()
	_setup_world_props_and_dialogs()

	if bus_node != null and bus_node.has_signal("sanction_applied"):
		bus_node.sanction_applied.connect(_on_sanction_applied)

	if auto_start:
		var in_tut := bus_node != null and bool(bus_node.get("start_in_tutorial"))
		if in_tut:
			_prepare_empty_classroom(false)
			if student_manager != null:
				student_manager.tutorial_mode = true
			if _interactive_tutorial != null:
				_interactive_tutorial.start()
		else:
			_prepare_empty_classroom(true)


func _prepare_empty_classroom(show_toast: bool = true) -> void:
	lesson_started = false
	lab_published = false
	running = false
	_set_classroom_students_visible(false)
	_set_screens_powered(false)
	if controller != null:
		controller.transition_to(SessionControllerScript.PHASE_BRIEFING)
		controller.transition_to(SessionControllerScript.PHASE_PREP)
		time_left = controller.time_left
	else:
		time_left = duration_seconds
	time_changed.emit(time_left)
	if show_toast and _action_feedback != null:
		_action_feedback.show_toast("Кабинет пуст. Откройте ПК (C / ПКМ) -> Excel, настройте варианты и нажмите Начать урок", "info", 6.5)


func begin_lesson_with_fade(preset: String = "normal") -> void:
	if lesson_started or cutscene_active:
		return

	var overlay := get_tree().get_first_node_in_group("cctv_overlay")
	if overlay != null and bool(overlay.get("is_open")) and overlay.has_method("close"):
		overlay.close()

	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("set_controls_enabled"):
		player.set_controls_enabled(false)

	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 110
	add_child(fade_layer)

	var fade_rect := ColorRect.new()
	fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade_layer.add_child(fade_rect)

	var tw_out := create_tween()
	tw_out.tween_property(fade_rect, "color:a", 1.0, 0.35)
	await tw_out.finished

	var is_tut: bool = student_manager != null and bool(student_manager.tutorial_mode)
	_apply_difficulty_preset(preset)
	_assign_student_greetings()
	_set_classroom_students_visible(false)
	_set_screens_powered(false)
	if _screens_sim != null and _screens_sim.has_method("configure_for_difficulty"):
		_screens_sim.configure_for_difficulty(preset, is_tut)

	lesson_started = true
	lab_published = false
	lab_published_changed.emit(false)
	lesson_elapsed = 0.0
	cutscene_active = false
	for pc in get_tree().get_nodes_in_group("pc_desktop"):
		if pc.has_method("set_lesson_started"):
			pc.set_lesson_started(true)

	start_session()

	var classroom := get_parent().get_node_or_null("Classroom") as Node3D
	var cutscene := LessonIntroCutsceneScript.new()
	cutscene.name = "LessonIntroCutscene"
	get_parent().add_child(cutscene)
	cutscene.cutscene_finished.connect(func() -> void:
		if not finished:
			_set_classroom_students_visible(true)
			_set_screens_powered(true)
	)
	var rng_arg = controller.rng if controller != null else null
	cutscene.play(classroom, student_manager, _screens_sim, rng_arg, self)

	var tw_in := create_tween()
	tw_in.tween_property(fade_rect, "color:a", 0.0, 0.35)
	await tw_in.finished
	fade_layer.queue_free()

	if player != null:
		if player.has_method("set_controls_enabled"):
			player.set_controls_enabled(true)
		var cam := player.get_node_or_null("Camera3D") as Camera3D
		if cam != null:
			cam.current = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if _action_feedback != null:
		_action_feedback.show_toast("Ученики заходят! Соберите и проверьте телефоны, затем отправьте ЛР в Google Класс", "good", 4.5)


func publish_lab_assignment() -> bool:
	if not lesson_started or lab_published:
		return false
	lab_published = true
	lab_published_changed.emit(true)
	if _action_feedback != null:
		_action_feedback.show_toast("Лабораторная отправлена в Google Класс! Время пары пошло!", "good", 4.0)
	return true


func _assign_student_greetings() -> void:
	if student_manager == null:
		return
	var students_list: Array = student_manager.students
	if students_list.is_empty():
		return
	for st in students_list:
		st.greeted_teacher = true
		st.greeting_penalty_used = false
		st.evidence_variants_given = 0
		st.entered_at = -1.0

	var indices: Array[int] = []
	for i in range(students_list.size()):
		indices.append(i)

	var rng: RandomNumberGenerator = null
	if controller != null and controller.rng != null:
		rng = controller.rng.stream("greetings")
	else:
		rng = RandomNumberGenerator.new()
		rng.randomize()

	for i in range(indices.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := indices[i]
		indices[i] = indices[j]
		indices[j] = tmp

	var silent_count := rng.randi_range(3, mini(5, students_list.size()))
	for k in range(silent_count):
		var st = students_list[indices[k]]
		st.greeted_teacher = false


func check_extra_variant_permission(place: String) -> Dictionary:
	if not lesson_started or student_manager == null:
		return {"allowed": false, "reason": "no_evidence"}
	var student = student_manager.by_place(place)
	if student == null:
		return {"allowed": false, "reason": "no_evidence"}

	var ev_count: int = evidence_store.count_for(place) if evidence_store != null else 0
	if ev_count > int(student.evidence_variants_given):
		return {"allowed": true, "reason": "evidence"}

	var entered: float = float(student.entered_at)
	if entered >= 0.0 and not bool(student.greeted_teacher) and not bool(student.greeting_penalty_used) and (lesson_elapsed - entered) <= 30.0:
		return {"allowed": true, "reason": "no_greeting"}

	if int(student.state) == StudentStateScript.State.SLEEP:
		return {"allowed": true, "reason": "sleep"}

	if int(student.state) == StudentStateScript.State.CHEAT_PHONE:
		return {"allowed": true, "reason": "phone_cheat"}

	return {"allowed": false, "reason": "no_evidence"}


func consume_extra_variant_permission(place: String, reason: String) -> void:
	if student_manager == null:
		return
	var student = student_manager.by_place(place)
	if student == null:
		return
	if reason == "no_greeting":
		student.greeting_penalty_used = true
	elif reason == "evidence":
		student.evidence_variants_given += 1
	elif reason == "sleep":
		student.wake_up()
	elif reason == "phone_cheat":
		student.evidence_variants_given += 1
		if evidence_store != null:
			evidence_store.add(place, "phone", time_left, null, "Списывал со второго телефона", "observation")


func get_student_infractions(place: String) -> Array[String]:
	var result: Array[String] = []
	if student_manager == null:
		return result
	var st = student_manager.by_place(place)
	if st == null:
		return result

	if (st.extra_variants as Array).size() > 0:
		result.append("Доп. вариантов: %d" % (st.extra_variants as Array).size())
	if float(st.entered_at) >= 0.0 and not bool(st.greeted_teacher):
		result.append("Не поздоровался")
	if bool(st.slept_in_class):
		result.append("Спал на уроке")
	if bool(st.fake_phone_caught):
		result.append("Сдал муляж телефона")

	if evidence_store != null:
		var had_gpt := false
		var had_search := false
		var had_cls := false
		var had_phone := false
		for e in evidence_store.entries:
			if str(e.get("student_id", "")) != place:
				continue
			var m := str(e.get("method", ""))
			if m == "gpt" and not had_gpt:
				had_gpt = true
				result.append("Списывал в ChatGPT")
			elif m == "google" and not had_search:
				had_search = true
				result.append("Искал ответы в Google")
			elif m == "classroom" and not had_cls:
				had_cls = true
				result.append("Открывал Classroom")
			elif m == "phone" and not had_phone:
				had_phone = true
				result.append("Прятал телефон")

	return result


func wake_sleeping_student(place: String) -> bool:
	if finished or student_manager == null:
		return false
	var st = student_manager.by_place(place)
	if st == null or int(st.state) != StudentStateScript.State.SLEEP:
		return false
	st.wake_up()
	_play_voice("teacher_wake_up")
	if evidence_store != null:
		evidence_store.add(place, "sleep", time_left, null, "Спал на уроке", "observation")
	if _action_feedback != null:
		_action_feedback.show_toast("Разбудили %s (%s)! Запись в Доске почета" % [st.name, place], "good", 3.0)
	_delayed_wake_reply()
	return true


func _delayed_wake_reply() -> void:
	await get_tree().create_timer(1.1, true).timeout
	if is_inside_tree() and not finished:
		_play_voice("student_wake_sorry")


func _play_voice(key: String, pitch: float = 1.0, channel: String = "") -> void:
	if _voice_manager != null and _voice_manager.has_method("play_voice"):
		_voice_manager.play_voice(key, pitch, channel)


func debug_skip_time(seconds: float) -> void:
	if not lesson_started or finished or seconds <= 0.0:
		return
	var prev_left := time_left
	if controller != null:
		controller.time_left = maxf(controller.time_left - seconds, 0.0)
		time_left = controller.time_left
	else:
		time_left = maxf(time_left - seconds, 0.0)
	lesson_elapsed += maxf(prev_left - time_left, 0.0)
	time_changed.emit(time_left)


func debug_set_time_left(target_seconds: float) -> void:
	if not lesson_started or finished:
		return
	var clamped := maxf(target_seconds, 0.0)
	if clamped < time_left:
		lesson_elapsed += time_left - clamped
	time_left = clamped
	if controller != null:
		controller.time_left = clamped
	time_changed.emit(time_left)


func debug_force_result(win: bool) -> void:
	if finished:
		return
	set_paused(false)
	if not lesson_started:
		lesson_started = true
		running = true
		_set_classroom_students_visible(true)
		_set_screens_powered(true)
		for pc in get_tree().get_nodes_in_group("pc_desktop"):
			if pc.has_method("set_lesson_started"):
				pc.set_lesson_started(true)
		if controller != null:
			controller.start_playing(duration_seconds)

	if win:
		if controller != null:
			controller.set_paused(false)
			controller.successful_cheats = 0
			controller.time_left = 0.0
			controller.transition_to(SessionControllerScript.PHASE_RESOLVING)
			controller.transition_to(SessionControllerScript.PHASE_RESULT)
		_finish_session(null)
	else:
		var culprit = null
		if student_manager != null:
			culprit = student_manager.by_place("L3")
			if culprit == null:
				for st in student_manager.students:
					if not (st.methods as Array).is_empty():
						culprit = st
						break
			if culprit == null and not (student_manager.students as Array).is_empty():
				culprit = student_manager.students[0]
		if culprit != null:
			if str(culprit.last_cheat_method).is_empty():
				culprit.last_cheat_method = "gpt"
			culprit.copied = maxf(float(culprit.copied), 25.0)
			culprit.cheat_attempts = maxi(int(culprit.cheat_attempts), 1)
			if controller != null:
				controller.set_paused(false)
				controller.register_cheat_submit(culprit.place, culprit.last_cheat_method, 0.0)
		_finish_session(culprit)


func _apply_difficulty_preset(preset: String) -> void:
	if controller == null or student_manager == null:
		return
	var presets: Dictionary = controller.balance.get("presets", {})
	var p_cfg: Dictionary = presets.get(preset, {})
	var mult := float(p_cfg.get("cheat_speed_mult", 1.0))
	var is_tut: bool = student_manager != null and bool(student_manager.tutorial_mode)
	for st in student_manager.students:
		st.speed_multiplier = mult
		st.difficulty_preset = preset
		st.pc_broken = false
		st.phone_surrendered = false
		st.awaiting_lab_check = false
		st.sleep_enabled = not is_tut
		st.slept_in_class = false
		st.fake_phone_caught = false

	if not is_tut:
		# Раздаём скрытые вторые телефоны на всех режимах (больше на высокой сложности)
		var extra_left: int = 2
		if preset == "calm":
			extra_left = 1
		elif preset == "hard":
			extra_left = 4

		var candidates: Array = []
		for st in student_manager.students:
			if not bool(st.has_second_phone):
				candidates.append(st)
		candidates.sort_custom(func(a, b) -> bool: return int(a.risk) > int(b.risk))
		for st in candidates:
			if extra_left <= 0:
				break
			st.has_second_phone = true
			if not (st.methods as Array).has("phone"):
				(st.methods as Array).append("phone")
			extra_left -= 1


func _set_classroom_students_visible(is_vis: bool) -> void:
	var classroom := get_parent().get_node_or_null("Classroom")
	if classroom == null:
		return
	var desks := classroom.get_node_or_null("Desks")
	if desks == null:
		return
	for child in desks.get_children():
		if str(child.name).begins_with("Student_"):
			child.visible = is_vis


func _set_screens_powered(powered: bool) -> void:
	if _screens_sim != null and _screens_sim.has_method("set_powered_on"):
		_screens_sim.set_powered_on(powered)


func _setup_result_screen() -> void:
	_result_screen = ResultScreenScript.new()
	_result_screen.name = "ResultScreen"
	add_child(_result_screen)


func _setup_feedback_and_tutorial() -> void:
	_action_feedback = ActionFeedbackScript.new()
	_action_feedback.name = "ActionFeedback"
	add_child(_action_feedback)

	_interactive_tutorial = InteractiveTutorialScript.new()
	_interactive_tutorial.name = "InteractiveTutorial"
	add_child(_interactive_tutorial)


func _setup_world_props_and_dialogs() -> void:
	_voice_manager = VoiceManagerScript.new()
	_voice_manager.name = "VoiceManager"
	add_child(_voice_manager)

	_lab_check_dialog = LabCheckDialogScript.new()
	_lab_check_dialog.name = "LabCheckDialog"
	_lab_check_dialog.resolved.connect(_on_lab_check_resolved)
	add_child(_lab_check_dialog)

	var host := get_parent()
	if host == null:
		host = self

	_phone_box = PhoneBoxScript.new()
	_phone_box.name = "PhoneBox"
	host.add_child.call_deferred(_phone_box)

	_cheater_markers = CheaterMarkersScript.new()
	_cheater_markers.name = "CheaterMarkers"
	host.add_child.call_deferred(_cheater_markers)
	_setup_board_text.call_deferred()


func _setup_board_text() -> void:
	var host := get_parent()
	if host == null:
		return
	var board_face := host.find_child("BoardFace", true, false) as Node3D
	if board_face == null or board_face.get_node_or_null("BoardTrpoText") != null:
		return
	var lbl := Label3D.new()
	lbl.name = "BoardTrpoText"
	lbl.text = "ТРПО · Группа ПО-2409\nЛабораторная работа N 23: Паттерны проектирования\nПорождающие: Singleton, Factory Method, Builder\nСтруктурные: Adapter, Decorator, Facade\nПринципы SOLID и архитектура в Google Класс"
	lbl.font_size = 34
	lbl.pixel_size = 0.0042
	lbl.outline_size = 0
	lbl.modulate = Color(0.08, 0.22, 0.46, 0.96)
	lbl.position = Vector3(0.0, 0.02, 0.015)
	board_face.add_child(lbl)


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
	_connect_students()
	print("[Сессия] Учеников: %d" % student_manager.students.size())


func _connect_students() -> void:
	if student_manager == null:
		return
	for student in student_manager.students:
		student.submitted.connect(_on_student_submitted.bind(student))
		student.submit_started.connect(_on_student_submit_started.bind(student))
		student.cheat_started.connect(_on_student_cheat_started)


func _setup_student_screens() -> void:
	var sim_script := load("res://scripts/props/student_screens_sim.gd") as Script
	if sim_script == null:
		return
	var sim := Node.new()
	sim.name = "StudentScreensSim"
	sim.set_script(sim_script)
	add_child(sim)
	_screens_sim = sim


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
	honest_submissions = 0
	cheat_attempts = 0
	_emit_accumulator = 0.0
	_log_accumulator = 0.0
	_last_logged_second = -1
	_minute_warn_shown = false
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
	_minute_warn_shown = false
	time_changed.emit(time_left)


func _process(delta: float) -> void:
	if not running:
		return

	var is_tut: bool = student_manager != null and bool(student_manager.tutorial_mode)
	if not lab_published and not is_tut:
		if not get_tree().paused:
			lesson_elapsed += delta
		return

	var sim_dt := delta
	if controller != null:
		sim_dt = controller.step(delta, _has_pending_submits())
		if sim_dt <= 0.0:
			return
		time_left = controller.time_left
	else:
		time_left = maxf(time_left - delta, 0.0)

	lesson_elapsed += sim_dt

	if not is_tut and not _minute_warn_shown and time_left > 0.0 and time_left <= 60.0:
		_minute_warn_shown = true
		if _action_feedback != null:
			_action_feedback.show_toast("Осталась 1 минута! Ученики торопятся сдать работы - следите за классом и Veyon.", "warn", 4.0)

	if student_manager != null and (controller == null or controller.phase == SessionControllerScript.PHASE_PLAYING or controller.phase == SessionControllerScript.PHASE_RESOLVING):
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


func _on_student_cheat_started(_method: String) -> void:
	cheat_attempts += 1


func _on_student_submit_started(student) -> void:
	if finished:
		return
	if student_manager != null and student_manager.tutorial_mode:
		return

	student.awaiting_lab_check = true
	if _action_feedback != null:
		_action_feedback.show_toast("%s (%s) хочет сдать лабораторную!" % [student.name, student.place], "info", 3.5)

	if _active_lab_student != null:
		_lab_check_queue.append(student)
		return
	_start_lab_check_for(student)


func trigger_tutorial_lab_check(place: String = "C2") -> void:
	if finished or student_manager == null or _active_lab_student != null:
		return
	var student = student_manager.by_place(place)
	if student == null:
		return
	student.lab_progress = student.lab_target
	student.copied = 45.0
	student.lab_has_mismatch = false
	student.last_cheat_method = "gpt"
	student.awaiting_lab_check = true
	_start_lab_check_for(student)


func _start_lab_check_for(student) -> void:
	if finished or student == null or not is_inside_tree():
		return
	_active_lab_student = student
	var place: String = str(student.place)
	var classroom := get_parent().get_node_or_null("Classroom") as Node3D
	NpcWalkerScript.set_seated_student_visible(classroom, place, false)

	var walker := NpcWalkerScript.new()
	walker.name = "LabCheckWalker_" + place
	var host := get_parent() if get_parent() != null else self
	host.add_child(walker)
	walker.setup_model(NpcWalkerScript.model_for_place(place), "%s (%s)" % [str(student.name), place])
	_active_lab_walker = walker

	var route_to: Array[Vector3] = NpcWalkerScript.build_desk_to_point_route(classroom, place, Vector3(-1.55, 0.0, 1.92))
	await walker.walk_route(route_to, 1.95)

	if finished or not is_inside_tree() or _active_lab_student != student:
		if is_instance_valid(walker):
			walker.queue_free()
		return

	walker.look_at(Vector3(0.0, 0.0, 2.5), Vector3.UP)
	walker.play_nod()
	_play_voice("student_lab_ready")
	if _lab_check_dialog != null and _lab_check_dialog.has_method("show_request"):
		_lab_check_dialog.show_request(student)


func _on_lab_check_resolved(student, accepted: bool) -> void:
	if student != null:
		var was_tut_cheat: bool = accepted and float(student.copied) > 0.0 and student_manager != null and bool(student_manager.tutorial_mode)
		if was_tut_cheat:
			if _action_feedback != null:
				_action_feedback.show_toast("Осторожно: работа была списана! В настоящей паре это поражение", "warn", 4.0)
		student.complete_lab_check(accepted)
		if not was_tut_cheat and _action_feedback != null and not finished:
			if accepted:
				_action_feedback.show_toast("Зачёт поставлен: %s (%s)!" % [str(student.name), str(student.place)], "good", 2.8)
			else:
				_action_feedback.show_toast("%s (%s) отправлен доделывать лабораторную" % [str(student.name), str(student.place)], "info", 2.8)

	var walker = _active_lab_walker
	_active_lab_walker = null
	_active_lab_student = null

	if not finished and is_inside_tree() and student != null:
		var place: String = str(student.place)
		var classroom := get_parent().get_node_or_null("Classroom") as Node3D
		if is_instance_valid(walker):
			var route_back := NpcWalkerScript.reverse_route(
				NpcWalkerScript.build_desk_to_point_route(classroom, place, Vector3(-1.55, 0.0, 1.92))
			)
			_return_lab_walker(walker, classroom, place, route_back)
		else:
			NpcWalkerScript.set_seated_student_visible(classroom, place, true)

		if not _lab_check_queue.is_empty():
			var next_st = _lab_check_queue.pop_front()
			_start_lab_check_for(next_st)
	elif is_instance_valid(walker):
		walker.queue_free()


func _return_lab_walker(walker, classroom: Node3D, place: String, route_back: Array[Vector3]) -> void:
	await walker.walk_route(route_back, 1.95)
	if is_instance_valid(walker):
		walker.queue_free()
	if is_inside_tree() and not finished:
		NpcWalkerScript.set_seated_student_visible(classroom, place, true)


func _on_sanction_applied(place: String, kind: String, ok: bool, reason: String) -> void:
	if not ok or _action_feedback == null:
		return
	if kind == "extra_variant":
		if reason == "valid":
			_action_feedback.add_caught()
			_action_feedback.show_toast("+1 поймано! Списанный прогресс (%s) сброшен" % place, "good", 3.0)
		elif reason == "no_greeting":
			_action_feedback.show_toast("Доп. вариант выдан (%s)" % place, "info", 2.5)
		else:
			_action_feedback.show_toast("Доп. вариант выдан (%s был чист)" % place, "info", 2.5)


func _on_student_submitted(copied: float, student) -> void:
	if finished:
		return
	if student_manager != null and student_manager.tutorial_mode:
		return
	if copied > 0.0:
		var info: Dictionary = student_manager._teacher_info() if student_manager != null else {}
		_last_teacher_at_pc = bool(info.get("at_pc", false))
		var method: String = str(student.last_cheat_method)
		if controller != null:
			controller.register_cheat_submit(student.place, method, 0.0)
		_finish_session(student)
	else:
		honest_submissions += 1
		student.status = "зач"


func _finish_session(culprit = null) -> void:
	if finished:
		return

	running = false
	finished = true
	if controller != null:
		time_left = controller.time_left
	else:
		time_left = 0.0

	time_changed.emit(time_left)
	session_finished.emit()
	print("[Сессия] Пара завершена")

	_close_active_overlays()
	_set_screens_powered(false)
	_set_classroom_students_visible(true)

	var result: Dictionary = controller.build_result() if controller != null else {
		"win": culprit == null,
		"culprit_place": culprit.place if culprit != null else "",
		"culprit_method": culprit.last_cheat_method if culprit != null else "",
		"time_left": time_left,
		"trust": 70,
		"seed": session_seed,
	}
	result["honest_submissions"] = honest_submissions
	result["cheat_attempts"] = cheat_attempts
	result["caught_count"] = _action_feedback.caught_count if _action_feedback != null else 0
	result["evidence_count"] = evidence_store.entries.size() if evidence_store != null else 0
	result["culprit_name"] = culprit.name if culprit != null else ""
	result["teacher_at_pc"] = _last_teacher_at_pc
	result["tips"] = _build_loss_tips(culprit)
	result["students_summary"] = _build_students_summary(culprit)

	var cheated_cnt: int = 0
	if student_manager != null:
		for st in student_manager.students:
			if float(st.copied) > 0.0 or (culprit != null and st == culprit):
				cheated_cnt += 1
	elif culprit != null:
		cheated_cnt = 1
	if culprit != null and cheated_cnt < 1:
		cheated_cnt = 1
	var is_win: bool = bool(result.get("win", culprit == null))
	var star_info: Dictionary = calculate_stars(is_win, cheated_cnt)
	result["stars"] = int(star_info.get("stars", 5 if is_win else 4))
	result["stars_label"] = str(star_info.get("label", ""))
	result["cheated_students_count"] = cheated_cnt

	pending_result = result
	awaiting_pc_result = true

	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("set_controls_enabled"):
		player.set_controls_enabled(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	_play_lesson_end_sequence()


func _exit_tree() -> void:
	_clear_end_walkers()


func _clear_end_walkers() -> void:
	for w in _end_walkers:
		if is_instance_valid(w):
			w.queue_free()
	_end_walkers.clear()


func _play_lesson_end_sequence() -> void:
	if not is_inside_tree():
		return
	_clear_end_walkers()
	_play_voice("teacher_lesson_end", 1.0, "dialogue")
	if _action_feedback != null:
		_action_feedback.show_toast("Пара окончена! Ученики выключают компьютеры и выходят из кабинета.", "info", 3.5)

	if student_manager == null or (student_manager.students as Array).is_empty():
		return

	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var pool: Array = (student_manager.students as Array).duplicate()
	for i in range(pool.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp

	var bye_pool: Array = BYE_LINES.duplicate()
	for i in range(bye_pool.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp = bye_pool[i]
		bye_pool[i] = bye_pool[j]
		bye_pool[j] = tmp

	var classroom: Node3D = null
	var p: Node = get_parent()
	if p != null:
		classroom = p.get_node_or_null("Classroom") as Node3D

	var bye_idx: int = 0
	for k in range(pool.size()):
		var wait_s: float = 0.28 if k == 0 else 0.26
		await get_tree().create_timer(wait_s, true).timeout
		if not is_inside_tree() or not finished:
			return
		var st = pool[k]
		if classroom != null:
			_walk_student_out(classroom, st)
		if (k % 3 == 0) and bye_idx < bye_pool.size():
			var line: Dictionary = bye_pool[bye_idx]
			bye_idx += 1
			_play_voice(str(line["key"]), rng.randf_range(0.95, 1.06), "")
			if _action_feedback != null:
				_action_feedback.show_toast("%s (%s): «%s»" % [str(st.name), str(st.place), str(line["text"])], "info", 2.4)

	await get_tree().create_timer(0.9, true).timeout
	if not is_inside_tree() or not awaiting_pc_result:
		return
	var overlay := get_tree().get_first_node_in_group("cctv_overlay")
	if _action_feedback != null and (overlay == null or not bool(overlay.get("is_open"))):
		_action_feedback.show_toast("Нажмите C (или ПКМ по компьютеру), чтобы открыть итоги пары", "good", 5.0)


func _walk_student_out(classroom: Node3D, student) -> void:
	if classroom == null or student == null or not is_inside_tree():
		return
	var place: String = str(student.place)
	NpcWalkerScript.set_seated_student_visible(classroom, place, false)

	var walker := NpcWalkerScript.new()
	walker.name = "EndWalker_" + place
	var host: Node = get_parent() if get_parent() != null else self
	host.add_child(walker)
	_end_walkers.append(walker)
	walker.setup_model(NpcWalkerScript.model_for_place(place), "%s (%s)" % [str(student.name), place])

	var exit_route: Array[Vector3] = NpcWalkerScript.reverse_route(
		NpcWalkerScript.build_entry_route(classroom, place, Vector3(-4.5, 0.0, 4.5), Vector3(-2.45, 0.0, 4.0))
	)
	await walker.walk_route(exit_route, 2.05)
	_end_walkers.erase(walker)
	if is_instance_valid(walker):
		walker.queue_free()


static func calculate_stars(is_win: bool, cheated_count: int) -> Dictionary:
	if is_win:
		return {"stars": 5, "label": "Идеальная пара! Никто не списал"}
	if cheated_count <= 2:
		return {"stars": 4, "label": "Почти удержали! Пара человек успела списать"}
	if cheated_count <= 4:
		return {"stars": 3, "label": "Средний контроль: списали несколько человек"}
	if cheated_count <= 7:
		return {"stars": 2, "label": "Слабый контроль: списала половина класса"}
	return {"stars": 1, "label": "Полный хаос на паре!"}


func _build_students_summary(culprit = null) -> Array:
	var summary: Array = []
	if student_manager == null:
		return summary
	for student in student_manager.students:
		var var_text := str(student.variant)
		for extra in student.extra_variant_labels:
			var_text += "+" + str(extra)

		var status_text := "не сдал"
		if culprit != null and student == culprit:
			status_text = "списал"
		elif student.is_done() and float(student.copied) <= 0.0:
			status_text = "зач"
		elif not (student.extra_variants as Array).is_empty():
			status_text = "доп. работа"

		summary.append({
			"place": student.place,
			"name": student.name,
			"variant_text": var_text,
			"cheat_attempts": student.cheat_attempts,
			"status": status_text,
		})
	return summary


func _close_active_overlays() -> void:
	var overlay := get_tree().get_first_node_in_group("cctv_overlay")
	if overlay != null and bool(overlay.get("is_open")):
		overlay.is_open = false
		overlay.visible = false
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("stand_from_desk"):
		player.stand_from_desk()
	var journal := get_tree().get_first_node_in_group("evidence_journal")
	if journal != null and journal.has_method("close"):
		journal.close()
	var card := get_tree().get_first_node_in_group("student_card")
	if card != null and card.has_method("close_if_open"):
		card.close_if_open()
	if _lab_check_dialog != null and _lab_check_dialog.has_method("hide_all"):
		_lab_check_dialog.hide_all()
	if _phone_box != null and _phone_box.has_method("force_close"):
		_phone_box.force_close()
	if _cheater_markers != null and _cheater_markers.has_method("hide_all"):
		_cheater_markers.hide_all()
	if is_instance_valid(_active_lab_walker):
		_active_lab_walker.queue_free()
		_active_lab_walker = null
	_active_lab_student = null
	_lab_check_queue.clear()
	if _interactive_tutorial != null and _interactive_tutorial.has_method("stop"):
		_interactive_tutorial.stop()


func _build_loss_tips(culprit) -> Array:
	if culprit == null:
		return []
	var method := str(culprit.last_cheat_method)
	match method:
		"phone":
			return [
				"Телефон не виден в Veyon - нужно чаще обходить ряды и подходить к партам.",
				"Обращайте внимание на тех, чей экран не обновляется и кто прячет телефон при вашем подходе.",
				"После фиксации нарушения нажмите V и выдайте дополнительный вариант, чтобы обнулить списанную часть.",
			]
		"classroom":
			return [
				"Google Classroom даёт мгновенный скачок прогресса - регулярно проверяйте сетку из 15 экранов в Veyon.",
				"При обнаружении окна Classroom сделайте скриншот в GPT и сразу выдайте дополнительный вариант (V).",
			]
		_:
			return [
				"Регулярно открывайте Veyon Master (клавиша C), чтобы вовремя замечать окна браузера и ChatGPT.",
				"Сделайте скриншот из Veyon в ChatGPT (или нажмите V у парты при телефоне), чтобы обнулить списанный прогресс.",
			]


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
