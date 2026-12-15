extends SceneTree

## Автотесты Этапа 4: банк вопросов, QuestionService, UI и интеграция в сцену.

const ConfigLoaderScript := preload("res://scripts/core/config_loader.gd")
const QuestionServiceScript := preload("res://scripts/core/question_service.gd")
const StudentStateScript := preload("res://scripts/students/student_state.gd")

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	call_deferred("_run")


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[OK] ", label)
	else:
		_failed += 1
		push_error("[FAIL] " + label)


func _find_with_method(node: Node, method_name: String) -> Node:
	if node == null:
		return null
	if node.has_method(method_name):
		return node
	for child in node.get_children():
		var found: Node = _find_with_method(child, method_name)
		if found != null:
			return found
	return null


func _find_option_idx(options: Array, target_quality: String) -> int:
	for i in range(options.size()):
		var opt_v = options[i]
		if opt_v is Dictionary:
			var opt: Dictionary = opt_v
			if str(opt.get("quality", "")) == target_quality:
				return i
	return -1


func _run() -> void:
	_test_questions_bank()
	_test_question_service_logic()
	await _test_scene_integration()

	print("=== stage4_questions: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_questions_bank() -> void:
	var questions: Array = ConfigLoaderScript.load_questions()
	_check(questions.size() >= 8, "questions.json содержит не менее 8 вопросов")

	var all_valid := true
	for q_v in questions:
		if not (q_v is Dictionary):
			all_valid = false
			break
		var q: Dictionary = q_v
		var opts_v = q.get("options", [])
		if not (opts_v is Array):
			all_valid = false
			break
		var opts: Array = opts_v
		if str(q.get("id", "")) == "" or str(q.get("text", "")) == "" or str(q.get("gpt_hint", "")) == "":
			all_valid = false
			break
		if opts.size() != 5:
			all_valid = false
			break
		var good_cnt := 0
		var partial_cnt := 0
		var bad_cnt := 0
		for o_v in opts:
			if not (o_v is Dictionary):
				all_valid = false
				break
			var o: Dictionary = o_v
			var qual: String = str(o.get("quality", ""))
			if qual == "good":
				good_cnt += 1
			elif qual == "partial":
				partial_cnt += 1
			elif qual == "bad":
				bad_cnt += 1
		if good_cnt != 1 or partial_cnt != 1 or bad_cnt != 3:
			all_valid = false
			break
	_check(all_valid, "каждый вопрос имеет id, text, gpt_hint и 5 вариантов (1 good, 1 partial, 3 bad)")


func _test_question_service_logic() -> void:
	var questions: Array = ConfigLoaderScript.load_questions()
	var s1 := StudentStateScript.new({"place": "C1", "name": "Иванов"})
	var s2 := StudentStateScript.new({"place": "C2", "name": "Петров"})
	var s3 := StudentStateScript.new({"place": "C3", "name": "Сидоров"})
	s1.lab_progress = 20.0
	s2.lab_progress = 30.0
	s3.lab_progress = 40.0

	var qs := QuestionServiceScript.new(questions, 77)
	var r1: Dictionary = qs.raise_question(s1, 0)
	_check(not r1.is_empty(), "raise_question поднимает вопрос для C1")
	_check(int(s1.state) == StudentStateScript.State.QUESTION, "студент C1 перешёл в состояние QUESTION")
	_check(qs.has_question("C1") and qs.active_count() == 1, "active_count == 1 после первого вопроса")

	var r2: Dictionary = qs.raise_question(s2, 1)
	_check(not r2.is_empty() and qs.active_count() == 2, "raise_question допускает второй одновременный вопрос")

	var r3: Dictionary = qs.raise_question(s3, 2)
	_check(r3.is_empty() and qs.active_count() == 2, "MAX_ACTIVE = 2 не даёт поднять третий вопрос")
	_check(int(s3.state) == StudentStateScript.State.WORK, "студент C3 остался в WORK при отказе лимита")

	var q1_entry: Dictionary = qs.get_question("C1")
	var q1_data: Dictionary = q1_entry.get("question", {})
	var q1_opts: Array = q1_data.get("options", [])
	var good_idx: int = _find_option_idx(q1_opts, "good")
	var res_good: Dictionary = qs.answer_manual(s1, good_idx)
	_check(bool(res_good.get("ok", false)) and str(res_good.get("quality", "")) == "good", "ручной верный ответ засчитан")
	_check(int(res_good.get("trust_delta", 0)) == 1, "верный ответ даёт +1 доверия")
	_check(absf(s1.lab_progress - 25.0) < 0.01, "верный ответ даёт +5% прогресса лабы")
	_check(s1.risk_cooldown >= 25.0 and int(s1.state) == StudentStateScript.State.WORK, "верный ответ возвращает в WORK и даёт risk_cooldown >= 25")
	_check(not qs.has_question("C1"), "вопрос C1 снят после ответа")

	qs.raise_question(s1, 1)
	var q1_partial_entry: Dictionary = qs.get_question("C1")
	var q1_partial_opts: Array = (q1_partial_entry.get("question", {}) as Dictionary).get("options", [])
	var partial_idx: int = _find_option_idx(q1_partial_opts, "partial")
	var prog_before_partial: float = s1.lab_progress
	var res_partial: Dictionary = qs.answer_manual(s1, partial_idx)
	_check(bool(res_partial.get("ok", false)) and str(res_partial.get("quality", "")) == "partial", "частичный ответ засчитан")
	_check(int(res_partial.get("trust_delta", -99)) == 0, "частичный ответ даёт 0 к доверию")
	_check(absf(s1.lab_progress - (prog_before_partial + 2.0)) < 0.01, "частичный ответ даёт +2% прогресса")
	_check(int(s1.state) == StudentStateScript.State.WORK, "частичный ответ возвращает студента в WORK")

	qs.raise_question(s1, 2)
	var q1_bad_entry: Dictionary = qs.get_question("C1")
	var q1_bad_opts: Array = (q1_bad_entry.get("question", {}) as Dictionary).get("options", [])
	var bad_idx: int = _find_option_idx(q1_bad_opts, "bad")
	var res_bad: Dictionary = qs.answer_manual(s1, bad_idx)
	_check(bool(res_bad.get("ok", false)) and str(res_bad.get("quality", "")) == "bad", "неверный ответ обработан")
	_check(int(res_bad.get("trust_delta", 0)) == -1, "неверный ответ снижает доверие на -1")
	_check(int(s1.state) == StudentStateScript.State.PENALIZED, "неверный ответ переводит в PENALIZED")

	var gpt_res: Dictionary = qs.answer_via_gpt(s2)
	_check(bool(gpt_res.get("ok", false)) and str(gpt_res.get("quality", "")) == "gpt", "ответ через ChatGPT сработал для C2")
	_check(int(gpt_res.get("trust_delta", 0)) == 1 and absf(s2.lab_progress - 34.0) < 0.01, "ответ через GPT даёт +1 доверия и +4% прогресса")
	_check(s2.risk_cooldown >= 20.0 and int(s2.state) == StudentStateScript.State.WORK and not qs.has_question("C2"), "после ответа через GPT вопрос снят и студент в WORK")

	var s4 := StudentStateScript.new({"place": "R4", "name": "Помощник"})
	s4.lab_progress = 40.0
	qs.raise_question(s4, 0)
	var help_res: Dictionary = qs.help_student(s4)
	_check(bool(help_res.get("ok", false)) and int(help_res.get("trust_delta", 0)) == 1, "help_student даёт +1 доверия")
	_check(absf(s4.lab_progress - 44.0) < 0.01 and s4.risk_cooldown >= 20.0 and int(s4.state) == StudentStateScript.State.WORK and not qs.has_question("R4"), "help_student даёт +4% прогресса, кулдаун >= 20с и снимает вопрос")

	qs.raise_question(s3, 0)
	var tick_mid: Dictionary = qs.tick(44.0, [s3], false)
	var expired_mid: Array = tick_mid.get("expired", [])
	_check(expired_mid.is_empty() and qs.has_question("C3"), "до 45с вопрос C3 не просрочен")
	var tick_end: Dictionary = qs.tick(2.0, [s3], false)
	var expired_end: Array = tick_end.get("expired", [])
	_check(expired_end.has("C3") and not qs.has_question("C3"), "после 45с игнорирования вопрос C3 снимается по таймауту")
	_check(int(s3.state) == StudentStateScript.State.WORK and s3.risk_cooldown == 0.0, "при таймауте студент вернулся в WORK с risk_cooldown = 0")


func _test_scene_integration() -> void:
	await process_frame
	var game_scene := load("res://scenes/game/game.tscn") as PackedScene
	var game_root: Node = game_scene.instantiate()
	root.add_child(game_root)
	await process_frame
	await process_frame

	var session: Node = get_first_node_in_group("game_session")
	var q_dlg: Node = get_first_node_in_group("question_dialog")
	var markers: Node = game_root.find_child("CheaterMarkers", true, false)
	var cctv_grid: Node = _find_with_method(game_root, "_refresh_question_indicators")
	var pc_desktop: Node = get_first_node_in_group("pc_desktop")

	_check(session != null and session.get("question_service") != null, "в GameSession инициализирован question_service")
	_check(q_dlg == null and markers != null and cctv_grid != null and pc_desktop != null, "QuestionDialog отключён, найдены CheaterMarkers, CctvGrid и PcDesktop")

	if session != null and session.get("student_manager") != null:
		session.set("lesson_started", true)
		session.set("finished", false)
		session.set("lab_published", true)

		var sm: Node = session.get("student_manager")
		var r2 = sm.call("by_place", "R2")
		_check(r2 != null, "ученик R2 найден в StudentManager")
		if r2 != null:
			r2.state = StudentStateScript.State.WORK
			r2.lab_progress = 10.0

			var qs = session.get("question_service")
			var raised: Dictionary = qs.raise_question(r2, 0)
			_check(not raised.is_empty() and int(r2.state) == StudentStateScript.State.QUESTION, "в живой сцене R2 поднял вопрос")

			if markers != null:
				markers.call("_process", 0.05)
				var bubbles_v = markers.get("_question_bubbles")
				var r2_bubble_ok := false
				if bubbles_v is Dictionary:
					var bubbles: Dictionary = bubbles_v
					var b = bubbles.get("R2", null)
					if b != null and bool(b.get("visible")):
						r2_bubble_ok = true
				_check(r2_bubble_ok, "CheaterMarkers показывает 3D-облачко '?' над R2")

			if cctv_grid != null:
				cctv_grid.call("_refresh_question_indicators")
				var cards_v = cctv_grid.get("_card_labels")
				var students_v = cctv_grid.get("STUDENTS")
				var r2_label_ok := false
				if cards_v is Array and students_v is Array:
					var cards: Array = cards_v
					var students_arr: Array = students_v
					for i in range(mini(cards.size(), students_arr.size())):
						var info_v = students_arr[i]
						if info_v is Dictionary and str((info_v as Dictionary).get("place", "")) == "R2":
							var lbl: Label = cards[i]
							if lbl != null and lbl.text.begins_with("[?] R2"):
								r2_label_ok = true
				_check(r2_label_ok, "CctvGrid отображает метку '[?] R2' на карточке")

			var ctrl = session.get("controller")
			var trust_before: int = int(ctrl.get("trust")) if ctrl != null else 0

			var helped: bool = bool(session.call("help_student", "R2"))
			_check(helped and not bool(qs.call("has_question", "R2")), "help_student('R2') снимает вопрос R2 в простой помощи")
			var trust_after: int = int(ctrl.get("trust")) if ctrl != null else 0
			_check(trust_after == trust_before + 1, "доверие в контроллере выросло на +1 после помощи по [E]")
			_check(not bool(session.call("open_student_question", "R2")), "повторный вызов помощи при отсутствии вопроса возвращает false")

	game_root.queue_free()
	await process_frame
