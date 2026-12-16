class_name LabCheckDialog
extends CanvasLayer

## Интерактивная защита ЛР №23:
## 1) Проверка кода ученика через ИИ-ассистента (соответствует ли условию задания),
## 2) 3 контрольных вопроса на завал со шкалой подозрения/нервозности ученика,
## 3) Вердикт (Зачесть / Отправить доделывать / +Доп. вариант / Закрыть глаза при несоответствии).

signal resolved(student, accepted: bool)

const UiStyle := preload("res://scripts/ui/ui_style.gd")

const CODE_TEMPLATES := {
	"recursion": {
		"topic": "Рекурсия и факториал",
		"clean": [
			"static long Factorial(int n) {",
			"    if (n <= 1) return 1;",
			"    return n * Factorial(n - 1);",
			"}",
			"Console.Write(\"Введите N: \");",
			"int n = int.Parse(Console.ReadLine());",
			"Console.WriteLine($\"Результат: {Factorial(n)}\");",
		],
		"cheat_replace": {
			2: "    return 120; // TODO: подгонка результата для теста",
			6: "// Оптимизировано нейросетью: проверьте корректность вывода",
		},
		"mismatch_replace": {
			0: "// Лабораторная работа: Калькулятор (НЕ Рекурсия!)",
			6: "Console.WriteLine(\"Ответ другой задачи\"); // спутаны варианты",
		},
		"tactics": [
			{"btn": "По алгоритму: база рекурсии", "q": "Что будет, если убрать проверку if (n <= 1)?", "good": "Уйдём в бесконечную рекурсию и словим StackOverflowException.", "bad": "Эм... цикл наверное сам остановится и вернёт ноль?"},
			{"btn": "Крайний случай: переполнение int", "q": "Почему для больших n лучше long вместо int?", "good": "Факториал растёт быстрее степеней двойки: 13! уже не влезает в Int32.", "bad": "Да вроде разницы нет, компилятор сам расширит тип..."},
			{"btn": "Прижать деталями стека вызовов", "q": "Где хранятся параметры каждого рекурсивного вызова?", "good": "В стеке вызовов, на каждый вызов выделяется свой стековый кадр.", "bad": "Где-то в глобальной памяти программы... я не помню точно!"},
		],
	},
	"stringbuilder": {
		"topic": "Строки и StringBuilder",
		"clean": [
			"var sb = new StringBuilder();",
			"for (int i = 0; i < count; i++) {",
			"    sb.Append(words[i]);",
			"    if (i + 1 < count) sb.Append(' ');",
			"}",
			"string result = sb.ToString().Trim();",
			"Console.WriteLine(result);",
		],
		"cheat_replace": {
			2: "    sb.Append(\"готовый ответ\"); // скопировал у соседа Вариант 99",
			5: "// Вот оптимизированный код на C# по вашему запросу (ChatGPT):",
		},
		"mismatch_replace": {
			0: "// Задание: Двусвязный список (не StringBuilder)",
			6: "Console.WriteLine(\"Не по условию варианта\");",
		},
		"tactics": [
			{"btn": "По алгоритму: зачем StringBuilder", "q": "Почему нельзя просто склеивать string в большом цикле через +=?", "good": "Строки неизменяемы, каждый раз создаётся новая копия в куче и мусор для GC.", "bad": "Ну... потому что преподаватель сказал писать через StringBuilder."},
			{"btn": "Крайний случай: пустой ввод", "q": "Что вернёт код, если массив words окажется пустым?", "good": "ToString() вернёт пустую строку без исключений, цикл просто не выполнится.", "bad": "Вылетит ошибка деления на ноль... или нет?"},
			{"btn": "Прижать деталями памяти и Trim", "q": "Зачем в конце строки вызывается ToString()?", "good": "Чтобы собрать накопленный буфер StringBuilder в готовую неизменяемую строку.", "bad": "Без него вроде консоль сама строку не печатает, наверное..."},
		],
	},
	"linq": {
		"topic": "Коллекции и LINQ",
		"clean": [
			"var filtered = items",
			"    .Where(x => x.Score >= minScore)",
			"    .OrderByDescending(x => x.Score)",
			"    .ToList();",
			"foreach (var item in filtered) {",
			"    Console.WriteLine($\"{item.Name}: {item.Score}\");",
			"}",
		],
		"cheat_replace": {
			1: "    // переименуй переменные, чтобы препод не понял что это из GPT",
			3: "    .ToList(); // Вариант 15 - решение Иванова",
		},
		"mismatch_replace": {
			0: "// Практика по матрицам вместо LINQ",
			5: "Console.WriteLine(\"Матрица 3x3\"); // чужое условие",
		},
		"tactics": [
			{"btn": "По алгоритму: отложенное выполнение", "q": "В какой момент реально выполняется фильтрация Where без ToList?", "good": "LINQ отложенный - он выполняется только при переборе в foreach или вызове ToList.", "bad": "Сразу на строке с Where, разве не так?"},
			{"btn": "Крайний случай: нет подходящих записей", "q": "Что выведет программа, если ни один элемент не пройдёт Where?", "good": "Вернётся пустой список, цикл foreach сделает ноль шагов без падений.", "bad": "NullReferenceException наверное вылетит сразу!"},
			{"btn": "Прижать деталями сортировки", "q": "Как поменять сортировку на по возрастанию баллов?", "good": "Заменить OrderByDescending на OrderBy.", "bad": "Добавить знак минус перед Score... или Sort()?"},
		],
	},
	"general": {
		"topic": "Циклы и массивы C#",
		"clean": [
			"int sum = 0;",
			"for (int i = 0; i < arr.Length; i++) {",
			"    if (arr[i] > 0) sum += arr[i];",
			"}",
			"double avg = arr.Length > 0 ? (double)sum / arr.Length : 0.0;",
			"Console.WriteLine($\"Сумма: {sum}, Среднее: {avg:F2}\");",
			"// Проверка границ массива выполнена",
		],
		"cheat_replace": {
			3: "} // Взято из готового решения без проверки границ",
			6: "// Конечно! Вот готовое решение вашей задачи на C#:",
		},
		"mismatch_replace": {
			0: "string s = \"Не тот вариант!\";",
			6: "// Условие задания не совпадает с вариантом ученика",
		},
		"tactics": [
			{"btn": "По алгоритму: цикл и границы", "q": "Что случится, если написать i <= arr.Length вместо i < arr.Length?", "good": "Выйдем за пределы массива и получим IndexOutOfRangeException.", "bad": "Ничего страшного, цикл просто на один шаг дольше поработает."},
			{"btn": "Крайний случай: пустой массив", "q": "Зачем на 5-й строке проверка arr.Length > 0?", "good": "Чтобы избежать целочисленного деления на ноль или получения NaN при пустом массиве.", "bad": "Просто чтобы красивее смотрелось, без неё тоже сойдёт."},
			{"btn": "Прижать приведением типов", "q": "Зачем писать (double)sum перед делением на arr.Length?", "good": "Иначе два int поделятся нацело и дробная часть среднего потеряется.", "bad": "Чтобы число стало длиннее, как float..."},
		],
	},
}

var _student = null
var _infractions: Array[String] = []
var _prompt_visible: bool = false
var _review_open: bool = false
var _condition_checked: bool = false
var _questions: Array = []
var _asked_mask: Array[bool] = [false, false, false]
var _fail_count: int = 0
var _good_answers: int = 0
var _suspicion: int = 0
var _ai_checking: bool = false
var _ai_mismatch_found: bool = false
var _ai_suspect_found: bool = false
var _award_extra_on_send_back: bool = false
var _evidence_logged: bool = false
var _screen_tex: Texture2D = null

var _prompt_panel: PanelContainer = null
var _prompt_lbl: Label = null
var _no_btn: Button = null

var _review_root: Control = null
var _header_lbl: Label = null
var _infractions_lbl: Label = null
var _preview_rect: TextureRect = null
var _code_view: Label = null
var _ai_verdict_panel: PanelContainer = null
var _ai_verdict_lbl: Label = null
var _check_cond_btn: Button = null

var _suspicion_bar: ProgressBar = null
var _suspicion_lbl: Label = null
var _status_lbl: Label = null
var _q_buttons: Array[Button] = []
var _qa_lbl: RichTextLabel = null
var _chat_scroll: ScrollContainer = null
var _chat_box: VBoxContainer = null
var _side_student_lbl: Label = null
var _send_back_btn: Button = null
var _extra_var_btn: Button = null
var _blind_pass_btn: Button = null
var _pass_btn: Button = null



# --- Жизненный цикл и запрос на защиту ---
func _ready() -> void:
	layer = 75
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("lab_check_dialog")
	if _prompt_lbl == null:
		_build_ui()


## Истина, если диалог защиты ЛР сейчас открыт.
func is_busy() -> bool:
	return _prompt_visible or _review_open


## Открывает защиту ЛР для ученика student и показывает запрос.
func show_request(student) -> void:
	if _prompt_lbl == null:
		_build_ui()
	layer = 75
	_student = student
	_infractions = _load_infractions(str(student.place))
	_prompt_visible = true
	_review_open = false
	_condition_checked = false
	_questions = []
	_asked_mask = [false, false, false]
	_fail_count = 0
	_good_answers = 0
	_suspicion = 0
	_ai_checking = false
	_ai_mismatch_found = false
	_ai_suspect_found = false
	_award_extra_on_send_back = false
	_evidence_logged = false
	_screen_tex = null

	var inf_line: String = "Нарушений за пару нет" if _infractions.is_empty() else "Замеченные проколы: %s" % ", ".join(_infractions)
	_prompt_lbl.text = "%s (%s) подошёл сдать лабораторную (вар. %d)\n%s" % [
		str(student.name), str(student.place), int(student.variant), inf_line
	]
	if _no_btn != null:
		_no_btn.text = "[N] Отказать" if not _infractions.is_empty() else "[N] Отказать (нет оснований)"
	_prompt_panel.visible = true
	_review_root.visible = false



# --- Данные и вспомогательные методы ---
func _load_infractions(place: String) -> Array[String]:
	var session := get_tree().get_first_node_in_group("game_session")
	if session != null and session.has_method("get_student_infractions"):
		return session.get_student_infractions(place)
	return []


## Закрывает все окна защиты ЛР.
func hide_all() -> void:
	_prompt_visible = false
	_review_open = false
	layer = 75
	if _prompt_panel != null:
		_prompt_panel.visible = false
	if _review_root != null:
		_review_root.visible = false
	_student = null



# --- Ввод ---
func _input(event: InputEvent) -> void:
	if not _prompt_visible and not _review_open:
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return

	if _prompt_visible and not _review_open:
		if event.physical_keycode == KEY_Y:
			_on_accept_request()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_N:
			_on_decline_request()
			get_viewport().set_input_as_handled()
	elif _review_open:
		if event.physical_keycode == KEY_ESCAPE and not _infractions.is_empty() and not (_good_answers >= 3 and _fail_count == 0 and not _ai_mismatch_found):
			_finish_review(false)
			get_viewport().set_input_as_handled()


func _on_accept_request() -> void:
	if _student == null:
		return
	_prompt_visible = false
	_prompt_panel.visible = false
	_open_review_window()


func _on_decline_request() -> void:
	if _student == null:
		return
	if _infractions.is_empty():
		var vm := get_tree().get_first_node_in_group("voice_manager")
		if vm != null and vm.has_method("play_voice"):
			vm.play_voice("teacher_cant_refuse")
		var fb := get_tree().get_first_node_in_group("action_feedback")
		if fb != null and fb.has_method("show_toast"):
			fb.show_toast("Нет оснований отказать в проверке! Примите работу [Y].", "warn", 3.2)
		return

	var st = _student
	hide_all()
	if st != null:
		resolved.emit(st, false)



# --- Окно проверки кода и вопросов ---
## Открывает окно проверки кода и вопросов по ЛР.
func _open_review_window() -> void:
	_review_open = true
	_condition_checked = false
	layer = 8

	var overlay := get_tree().get_first_node_in_group("cctv_overlay")
	if overlay != null:
		overlay.set("pc_powered_on", true)
		overlay.set("_pc_booting", false)
		var p_ov := overlay.get("_power_overlay") as Control
		if p_ov != null:
			p_ov.visible = false
		if not bool(overlay.get("is_open")) and overlay.has_method("open"):
			overlay.open()

	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		if player.has_method("sit_at_desk"):
			player.sit_at_desk()
		if player.has_method("set_controls_enabled"):
			player.set_controls_enabled(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var place: String = str(_student.place)
	_infractions = _load_infractions(place)
	var tmpl: Dictionary = _template_for_place(place)
	_header_lbl.text = "Код-ревью (Veyon) · %s (%s) · Вар. %d · %s" % [
		str(_student.name), place, int(_student.variant), str(tmpl.get("topic", "C#"))
	]
	if _side_student_lbl != null:
		_side_student_lbl.text = "%s (%s)\nВариант %d" % [str(_student.name), place, int(_student.variant)]

	if _infractions.is_empty():
		_infractions_lbl.text = "Чистый журнал · Проверьте код через ИИ и задайте 3 вопроса"
		_infractions_lbl.add_theme_color_override("font_color", Color(0.14, 0.56, 0.24))
		_suspicion = 0
	else:
		_infractions_lbl.text = "Проколы: %s" % ", ".join(_infractions)
		_infractions_lbl.add_theme_color_override("font_color", Color(0.84, 0.18, 0.18))
		_suspicion = mini(30 + _infractions.size() * 15, 55)

	var sim := get_tree().get_first_node_in_group("student_screens_sim")
	if sim != null and sim.has_method("get_screen_texture"):
		_screen_tex = sim.get_screen_texture(place)
	_preview_rect.texture = _screen_tex

	_build_review_code_text(tmpl)

	_clear_chat()
	var intro_txt: String = "Шаг 1: Нажмите слева «Проверить код через ИИ (по условию ли)».\nШаг 2: После вердикта ИИ задайте ученику 3 вопроса на завал."
	_add_chat_bubble("gpt", intro_txt)
	_qa_lbl.text = intro_txt

	_fail_count = 0
	_good_answers = 0
	_ai_checking = false
	_ai_mismatch_found = false
	_ai_suspect_found = false
	_award_extra_on_send_back = false
	_evidence_logged = false
	_questions = (tmpl.get("tactics", []) as Array).duplicate(true)
	_asked_mask = [false, false, false]

	_check_cond_btn.disabled = false
	_check_cond_btn.text = "Проверить код через ИИ (по условию ли)"
	_set_ai_verdict_style("idle", "ИИ-ассистент: нажмите кнопку ниже, чтобы сверить код ученика с условием варианта.")

	for i in range(_q_buttons.size()):
		if i < _questions.size():
			_q_buttons[i].text = "Вопрос %d) %s" % [i + 1, str((_questions[i] as Dictionary).get("btn", "Вопрос"))]
			_q_buttons[i].visible = true
			_q_buttons[i].disabled = true

	_review_root.visible = true
	_refresh_controls_and_suspicion()


func _build_review_code_text(tmpl: Dictionary) -> void:
	if _code_view == null or _student == null:
		return
	var clean_lines: Array = tmpl.get("clean", [])
	var is_cheat: bool = float(_student.copied) > 0.0
	var is_mismatch: bool = bool(_student.lab_has_mismatch)
	var overrides: Dictionary = {}
	if is_cheat:
		overrides = tmpl.get("cheat_replace", {})
	elif is_mismatch:
		overrides = tmpl.get("mismatch_replace", {})

	var formatted: PackedStringArray = []
	for i in range(clean_lines.size()):
		var txt: String = str(overrides[i]) if overrides.has(i) else str(clean_lines[i])
		formatted.append("%02d | %s" % [i + 1, txt])
	_code_view.text = "\n".join(formatted)


func _set_ai_verdict_style(kind: String, text: String) -> void:
	if _ai_verdict_lbl != null:
		_ai_verdict_lbl.text = text
	if _ai_verdict_panel == null:
		return
	var st := StyleBoxFlat.new()
	st.set_border_width_all(1)
	st.set_corner_radius_all(8)
	st.set_content_margin_all(9)
	match kind:
		"good":
			st.bg_color = Color(0.89, 0.96, 0.91)
			st.border_color = Color(0.18, 0.62, 0.34)
			if _ai_verdict_lbl != null:
				_ai_verdict_lbl.add_theme_color_override("font_color", Color(0.08, 0.36, 0.18))
		"warn":
			st.bg_color = Color(0.99, 0.94, 0.84)
			st.border_color = Color(0.84, 0.56, 0.14)
			if _ai_verdict_lbl != null:
				_ai_verdict_lbl.add_theme_color_override("font_color", Color(0.48, 0.28, 0.04))
		"bad":
			st.bg_color = Color(0.99, 0.89, 0.89)
			st.border_color = Color(0.82, 0.20, 0.20)
			if _ai_verdict_lbl != null:
				_ai_verdict_lbl.add_theme_color_override("font_color", Color(0.56, 0.10, 0.10))
		_:
			st.bg_color = Color(0.91, 0.93, 0.97)
			st.border_color = Color(0.68, 0.74, 0.84)
			if _ai_verdict_lbl != null:
				_ai_verdict_lbl.add_theme_color_override("font_color", Color(0.18, 0.24, 0.34))
	_ai_verdict_panel.add_theme_stylebox_override("panel", st)


## Проверяет условие задачи через ИИ и показывает вердикт.
func _on_check_condition() -> void:
	if _student == null or _condition_checked or _ai_checking:
		return
	_ai_checking = true
	_check_cond_btn.disabled = true
	_check_cond_btn.text = "ИИ проверяет соответствие условию..."
	_set_ai_verdict_style("idle", "ИИ-ассистент: анализирую структуру кода и условие варианта...")

	if is_inside_tree() and DisplayServer.get_name() != "headless":
		await get_tree().create_timer(0.65, true).timeout
		if not is_inside_tree() or not _review_open or _student == null:
			_ai_checking = false
			return

	_ai_checking = false
	_finalize_ai_check()


func _finalize_ai_check() -> void:
	if _student == null:
		return
	_condition_checked = true
	var place: String = str(_student.place)
	var is_mismatch: bool = bool(_student.lab_has_mismatch)
	var is_cheat: bool = float(_student.copied) > 0.0

	if is_mismatch:
		_ai_mismatch_found = true
		_evidence_logged = true
		_suspicion = mini(_suspicion + 65, 100)
		_check_cond_btn.text = "ИИ: Код НЕ по условию!"
		_set_ai_verdict_style("bad", "ИИ-вердикт: НЕ ПО УСЛОВИЮ! Код решает другую задачу (несоответствие варианту).")
		var session := get_tree().get_first_node_in_group("game_session")
		var ev_store := get_tree().get_first_node_in_group("evidence_store")
		if ev_store != null and ev_store.has_method("add"):
			var t_left: float = float(session.get("time_left")) if session != null else 0.0
			ev_store.add(place, "lab_mismatch", t_left, null, "ИИ выявил код не по условию на защите", "ai_check", true)
		_add_chat_bubble("bad", "ИИ-ассистент: код %s (%s) НЕ по условию задания!\nМожете отправить доделывать, выдать +вариант, задать 3 вопроса или закрыть глаза." % [str(_student.name), place])
	elif is_cheat:
		_ai_suspect_found = true
		_suspicion = maxi(_suspicion, 45)
		_check_cond_btn.text = "ИИ: По условию (есть подозрения)"
		_set_ai_verdict_style("warn", "ИИ-вердикт: ПОДОЗРЕНИЕ НА СПИСЫВАНИЕ! Формально по условию, но стиль шаблонный - завалите ученика 3 вопросами.")
		_add_chat_bubble("warn", "ИИ-ассистент: программа %s (%s) формально по условию, но видны признаки списанного кода.\nЗадайте 3 вопроса на завал справа!" % [str(_student.name), place])
	else:
		_check_cond_btn.text = "ИИ: Код соответствует условию"
		_set_ai_verdict_style("good", "ИИ-вердикт: КОД ПО УСЛОВИЮ. Следов подмены не найдено - задайте 3 контрольных вопроса.")
		_add_chat_bubble("good", "ИИ-ассистент: работа %s (%s) решает поставленную задачу.\nПроверьте понимание 3 вопросами на завал." % [str(_student.name), place])

	_unlock_tactics()
	_refresh_controls_and_suspicion()
	_scroll_chat_bottom.call_deferred()


func _unlock_tactics() -> void:
	for i in range(_q_buttons.size()):
		if i < _questions.size() and not _asked_mask[i]:
			_q_buttons[i].disabled = false


## Задаёт ученику вопрос по коду и обновляет подозрение.
func _on_ask_question(idx: int) -> void:
	if _student == null or idx < 0 or idx >= _questions.size() or not _condition_checked:
		return
	if _asked_mask[idx]:
		return
	_asked_mask[idx] = true
	_q_buttons[idx].disabled = true

	var item: Dictionary = _questions[idx]
	var q_str: String = str(item.get("q", ""))
	var is_cheater: bool = float(_student.copied) > 0.0 or bool(_student.lab_has_mismatch)
	var answer: String = str(item.get("bad", "")) if is_cheater else str(item.get("good", ""))

	_add_chat_bubble("user", q_str)

	var status_note: String = ""
	var card_kind: String = "good"
	if is_cheater:
		_fail_count += 1
		var delta_susp: int = 35 if idx == 2 else 25
		_suspicion = mini(_suspicion + delta_susp, 100)
		if _fail_count >= 2 or _suspicion >= 75:
			if not _evidence_logged:
				_evidence_logged = true
				var session := get_tree().get_first_node_in_group("game_session")
				var ev_store := get_tree().get_first_node_in_group("evidence_store")
				if ev_store != null and ev_store.has_method("add"):
					var t_left: float = float(session.get("time_left")) if session != null else 0.0
					ev_store.add(str(_student.place), "lab_code", t_left, null, "Завален на 3 вопросах при защите кода", "lab_review", true)
			card_kind = "bad"
			status_note = "\nУченик поплыл на защите! Смело отправляйте доделывать или выдайте +вариант."
		else:
			card_kind = "warn"
			status_note = "\nОтвет мутный... Добейте следующими вопросами из 3!"
	else:
		_good_answers += 1
		_suspicion = maxi(_suspicion - 15, 0)
		if _good_answers >= 3 and _fail_count == 0 and not _ai_mismatch_found:
			status_note = "\nУченик уверенно ответил на все 3 вопроса - пора ставить зачёт."
		else:
			status_note = "\nУверенный ответ (%d/3)." % _good_answers

	var mood_line: String = "[Спокоен и уверен]" if not is_cheater else ("[Замялся и отводит взгляд...]" if _fail_count <= 1 else "[Запаниковал и запутался!]")
	var plain_msg: String = "%s\n%s: «%s»%s" % [mood_line, str(_student.name), answer, status_note]
	_qa_lbl.text = plain_msg
	_add_chat_bubble(card_kind, plain_msg)
	_refresh_controls_and_suspicion()
	_scroll_chat_bottom.call_deferred()


func _refresh_controls_and_suspicion() -> void:
	if _student == null:
		return
	if _suspicion_bar != null:
		_suspicion_bar.value = float(_suspicion)
	if _suspicion_lbl != null:
		var tag := "Спокоен"
		var col := Color(0.32, 0.90, 0.56)
		if _suspicion >= 70:
			tag = "Поплыл! Читер!"
			col = Color(1.0, 0.36, 0.32)
		elif _suspicion >= 35:
			tag = "Нервничает"
			col = Color(0.98, 0.78, 0.32)
		_suspicion_lbl.text = "Подозрение: %d%% (%s)" % [_suspicion, tag]
		_suspicion_lbl.add_theme_color_override("font_color", col)

	var can_send_back: bool = _ai_mismatch_found or _fail_count >= 1 or not _infractions.is_empty()
	var forced_pass: bool = _good_answers >= 3 and _fail_count == 0 and not _ai_mismatch_found
	var caught_hard: bool = _ai_mismatch_found or _fail_count >= 2 or _suspicion >= 75

	_send_back_btn.visible = can_send_back and not forced_pass
	_send_back_btn.disabled = not can_send_back
	_send_back_btn.text = "Отправить доделывать" if caught_hard else "Доделывать"

	if _extra_var_btn != null:
		_extra_var_btn.visible = can_send_back and not forced_pass
		_extra_var_btn.disabled = not (can_send_back and not forced_pass)

	_pass_btn.disabled = not _condition_checked or caught_hard
	_pass_btn.text = "✓ Зачесть (обязательно)" if forced_pass else "Поставить зачёт"

	if _blind_pass_btn != null:
		var has_mismatch := bool(_student.lab_has_mismatch)
		_blind_pass_btn.visible = _condition_checked and has_mismatch and _infractions.is_empty() and _fail_count == 0
		_blind_pass_btn.disabled = not _blind_pass_btn.visible

	_status_lbl.text = "Верных: %d/3 · Провалов: %d · Подозрение: %d%%" % [_good_answers, _fail_count, _suspicion]



# --- Итоги защиты ---
## Принимает работу и завершает защиту.
func _on_grade_pass() -> void:
	_finish_review(true)


## Отправляет работу на доработку.
func _on_send_back() -> void:
	if _good_answers >= 3 and _fail_count == 0 and not _ai_mismatch_found:
		var vm := get_tree().get_first_node_in_group("voice_manager")
		if vm != null and vm.has_method("play_voice"):
			vm.play_voice("teacher_cant_refuse")
		var fb := get_tree().get_first_node_in_group("action_feedback")
		if fb != null and fb.has_method("show_toast"):
			fb.show_toast("Ученик ответил на все вопросы! Вы не имеете права не поставить зачёт.", "warn", 3.2)
		return
	_finish_review(false)


## Выдаёт доп. вариант и отправляет ученика доделывать.
func _on_extra_variant_and_send_back() -> void:
	if _student == null:
		return
	var base_v: int = int(_student.variant)
	var ex_cnt: int = (_student.extra_variant_labels as Array).size()
	var next_v: int = ((base_v + 3 + ex_cnt * 4) % 15) + 1
	var had_cheat: bool = float(_student.copied) > 0.0 or bool(_student.lab_has_mismatch) or _ai_mismatch_found or _fail_count >= 2 or _suspicion >= 75 or not _infractions.is_empty()
	_student.set_meta("lab_extra_given", next_v)
	_student.set_meta("lab_was_cheater", had_cheat)
	_student.apply_extra_variant(str(next_v))
	var desktop := get_tree().get_first_node_in_group("pc_desktop")
	if desktop != null and desktop.has_method("refresh_excel_state"):
		desktop.refresh_excel_state()
	var bus := get_node_or_null("/root/Bus")
	if bus != null:
		bus.emit_signal("variant_changed", str(_student.place))
		bus.emit_signal("sanction_applied", str(_student.place), "extra_variant", true, "lab_extra")
	_finish_review(false)


## Завершает проверку, скрывает окно и сообщает результат сигналом resolved.
func _finish_review(accepted: bool) -> void:
	var st = _student
	hide_all()

	var overlay := get_tree().get_first_node_in_group("cctv_overlay")
	if overlay != null and bool(overlay.get("is_open")) and overlay.has_method("close"):
		overlay.close()

	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		if player.has_method("stand_from_desk"):
			player.stand_from_desk()
		if player.has_method("set_controls_enabled"):
			player.set_controls_enabled(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if st != null:
		resolved.emit(st, accepted)


func _template_for_place(place: String) -> Dictionary:
	match place:
		"L2":
			return CODE_TEMPLATES["recursion"]
		"L3":
			return CODE_TEMPLATES["stringbuilder"]
		"T3", "C1", "C3":
			return CODE_TEMPLATES["linq"]
		_:
			return CODE_TEMPLATES["general"]



# --- Сборка интерфейса ---
## Собирает интерфейс защиты ЛР: код, чат с учеником, кнопки и подсказки.
func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# 1. Баннер запроса внизу центра экрана
	var bottom_center := CenterContainer.new()
	bottom_center.anchor_left = 0.0
	bottom_center.anchor_top = 1.0
	bottom_center.anchor_right = 1.0
	bottom_center.anchor_bottom = 1.0
	bottom_center.offset_top = -170.0
	bottom_center.offset_bottom = -96.0
	bottom_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom_center)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.visible = false
	var p_style := UiStyle.make_panel(
		Color(0.09, 0.11, 0.15, 0.94),
		Color(UiStyle.FLUENT_ACCENT_LIGHT.r, UiStyle.FLUENT_ACCENT_LIGHT.g, UiStyle.FLUENT_ACCENT_LIGHT.b, 0.72),
		12,
		1,
		16,
		16.0,
		12.0
	)
	_prompt_panel.add_theme_stylebox_override("panel", p_style)
	bottom_center.add_child(_prompt_panel)

	var p_vbox := VBoxContainer.new()
	p_vbox.add_theme_constant_override("separation", 10)
	_prompt_panel.add_child(p_vbox)

	_prompt_lbl = Label.new()
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.add_theme_font_size_override("font_size", 14)
	_prompt_lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	p_vbox.add_child(_prompt_lbl)

	var p_btns := HBoxContainer.new()
	p_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	p_btns.add_theme_constant_override("separation", 12)
	p_vbox.add_child(p_btns)

	var yes_btn := Button.new()
	yes_btn.text = "[Y] Проверить работу"
	UiStyle.style_button(yes_btn, UiStyle.FLUENT_ACCENT, UiStyle.FLUENT_ACCENT_LIGHT, Color(0.0, 0.36, 0.68), Color(1, 1, 1, 0.16), Color.WHITE, 8, 14.0, 7.0, 4)
	yes_btn.pressed.connect(_on_accept_request)
	p_btns.add_child(yes_btn)

	_no_btn = Button.new()
	_no_btn.text = "[N] Отказать"
	UiStyle.style_button(_no_btn, UiStyle.FLUENT_BG_CARD, UiStyle.FLUENT_BG_HOVER, UiStyle.FLUENT_BG_PANEL, Color(1, 1, 1, 0.14), Color(0.92, 0.94, 0.97), 8, 14.0, 7.0, 4)
	_no_btn.pressed.connect(_on_decline_request)
	p_btns.add_child(_no_btn)

	# 2. Двухоконная интерактивная защита
	_review_root = Control.new()
	_review_root.visible = false
	_review_root.anchor_left = 0.12
	_review_root.anchor_top = 0.13
	_review_root.anchor_right = 0.88
	_review_root.anchor_bottom = 0.87
	_review_root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_review_root)

	var pc_pad := MarginContainer.new()
	pc_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pc_pad.offset_left = 6.0
	pc_pad.offset_top = 6.0
	pc_pad.offset_right = -6.0
	pc_pad.offset_bottom = -36.0
	_review_root.add_child(pc_pad)

	var windows_row := HBoxContainer.new()
	windows_row.add_theme_constant_override("separation", 10)
	pc_pad.add_child(windows_row)

	# --- ЛЕВОЕ ОКНО: Код-ревью в Veyon / IDE ---
	var left_win := PanelContainer.new()
	left_win.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_win.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_win.size_flags_stretch_ratio = 1.04
	var lw_st := UiStyle.make_panel(Color(0.95, 0.96, 0.98, 0.99), Color(0.24, 0.28, 0.34, 0.85), 10, 1, 18, 0.0, 0.0)
	left_win.add_theme_stylebox_override("panel", lw_st)
	windows_row.add_child(left_win)

	var lw_vbox := VBoxContainer.new()
	lw_vbox.add_theme_constant_override("separation", 0)
	left_win.add_child(lw_vbox)

	var lw_titlebar := PanelContainer.new()
	var lwt_st := StyleBoxFlat.new()
	lwt_st.bg_color = Color(0.16, 0.19, 0.24, 1.0)
	lwt_st.corner_radius_top_left = 9
	lwt_st.corner_radius_top_right = 9
	lwt_st.content_margin_left = 10.0
	lwt_st.content_margin_right = 10.0
	lwt_st.content_margin_top = 7.0
	lwt_st.content_margin_bottom = 7.0
	lw_titlebar.add_theme_stylebox_override("panel", lwt_st)
	lw_vbox.add_child(lw_titlebar)

	var lw_tb_row := HBoxContainer.new()
	lw_tb_row.add_theme_constant_override("separation", 7)
	lw_titlebar.add_child(lw_tb_row)

	var veyon_tex := load("res://assets/ui/icons/veyon.svg") as Texture2D
	if veyon_tex != null:
		var v_ico := TextureRect.new()
		v_ico.texture = veyon_tex
		v_ico.custom_minimum_size = Vector2(18.0, 18.0)
		v_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		v_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lw_tb_row.add_child(v_ico)

	_header_lbl = Label.new()
	_header_lbl.text = "Код-ревью (Veyon)"
	_header_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_lbl.clip_text = true
	_header_lbl.add_theme_font_size_override("font_size", 12)
	_header_lbl.add_theme_color_override("font_color", Color.WHITE)
	lw_tb_row.add_child(_header_lbl)

	var lw_pad := MarginContainer.new()
	lw_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lw_pad.add_theme_constant_override("margin_left", 10)
	lw_pad.add_theme_constant_override("margin_top", 8)
	lw_pad.add_theme_constant_override("margin_right", 10)
	lw_pad.add_theme_constant_override("margin_bottom", 10)
	lw_vbox.add_child(lw_pad)

	var left_v := VBoxContainer.new()
	left_v.add_theme_constant_override("separation", 6)
	lw_pad.add_child(left_v)

	# Строка с проколами и мини-превью монитора ученика
	var top_info_row := HBoxContainer.new()
	top_info_row.add_theme_constant_override("separation", 8)
	left_v.add_child(top_info_row)

	_infractions_lbl = Label.new()
	_infractions_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_infractions_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_infractions_lbl.add_theme_font_size_override("font_size", 11)
	top_info_row.add_child(_infractions_lbl)

	var scr_frame := PanelContainer.new()
	var sf_st := StyleBoxFlat.new()
	sf_st.bg_color = Color(0.08, 0.09, 0.11, 1.0)
	sf_st.border_color = Color(0.55, 0.60, 0.68, 1.0)
	sf_st.set_border_width_all(1)
	sf_st.set_corner_radius_all(4)
	sf_st.set_content_margin_all(2)
	scr_frame.add_theme_stylebox_override("panel", sf_st)
	top_info_row.add_child(scr_frame)

	_preview_rect = TextureRect.new()
	_preview_rect.custom_minimum_size = Vector2(118.0, 66.0)
	_preview_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	scr_frame.add_child(_preview_rect)

	var code_lbl_hdr := Label.new()
	code_lbl_hdr.text = "Код программы ученика (Visual Studio C#):"
	code_lbl_hdr.add_theme_font_size_override("font_size", 11)
	code_lbl_hdr.add_theme_color_override("font_color", Color(0.24, 0.30, 0.40))
	left_v.add_child(code_lbl_hdr)

	var code_panel := PanelContainer.new()
	code_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var cp_st := StyleBoxFlat.new()
	cp_st.bg_color = Color(0.09, 0.105, 0.14, 1.0)
	cp_st.border_color = Color(0.24, 0.28, 0.36, 1.0)
	cp_st.set_border_width_all(1)
	cp_st.set_corner_radius_all(8)
	cp_st.set_content_margin_all(10)
	code_panel.add_theme_stylebox_override("panel", cp_st)
	left_v.add_child(code_panel)

	var mono_font := SystemFont.new()
	mono_font.font_names = PackedStringArray(["Consolas", "Cascadia Mono", "DejaVu Sans Mono", "monospace"])

	_code_view = Label.new()
	_code_view.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_code_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_code_view.add_theme_font_override("font", mono_font)
	_code_view.add_theme_font_size_override("font_size", 12)
	_code_view.add_theme_color_override("font_color", Color(0.86, 0.91, 0.98))
	code_panel.add_child(_code_view)

	_ai_verdict_panel = PanelContainer.new()
	left_v.add_child(_ai_verdict_panel)

	_ai_verdict_lbl = Label.new()
	_ai_verdict_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ai_verdict_lbl.add_theme_font_size_override("font_size", 11)
	_ai_verdict_panel.add_child(_ai_verdict_lbl)

	_check_cond_btn = Button.new()
	_check_cond_btn.text = "Проверить код через ИИ (по условию ли)"
	_check_cond_btn.custom_minimum_size = Vector2(0.0, 32.0)
	UiStyle.style_button(_check_cond_btn, UiStyle.FLUENT_ACCENT, UiStyle.FLUENT_ACCENT_LIGHT, Color(0.0, 0.36, 0.68), Color(1, 1, 1, 0.14), Color.WHITE, 7, 12.0, 5.0, 2)
	_check_cond_btn.add_theme_font_size_override("font_size", 12)
	_check_cond_btn.pressed.connect(_on_check_condition)
	left_v.add_child(_check_cond_btn)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 6)
	left_v.add_child(footer)

	_send_back_btn = Button.new()
	_send_back_btn.text = "Доделывать"
	_send_back_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_send_back_btn.custom_minimum_size = Vector2(0.0, 32.0)
	UiStyle.style_button(_send_back_btn, Color(0.84, 0.87, 0.91), Color(0.76, 0.80, 0.86), Color(0.68, 0.72, 0.78), Color(0.55, 0.60, 0.68, 0.5), Color(0.14, 0.16, 0.20), 7, 10.0, 5.0, 2)
	_send_back_btn.pressed.connect(_on_send_back)
	footer.add_child(_send_back_btn)

	_extra_var_btn = Button.new()
	_extra_var_btn.text = "+Доп. вариант"
	_extra_var_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_extra_var_btn.custom_minimum_size = Vector2(0.0, 32.0)
	_extra_var_btn.visible = false
	UiStyle.style_button(_extra_var_btn, Color(0.74, 0.22, 0.18), Color(0.86, 0.28, 0.22), Color(0.58, 0.14, 0.12), Color(1, 1, 1, 0.14), Color.WHITE, 7, 10.0, 5.0, 2)
	_extra_var_btn.pressed.connect(_on_extra_variant_and_send_back)
	footer.add_child(_extra_var_btn)

	_blind_pass_btn = Button.new()
	_blind_pass_btn.text = "Закрыть глаза"
	_blind_pass_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_blind_pass_btn.custom_minimum_size = Vector2(0.0, 32.0)
	_blind_pass_btn.visible = false
	UiStyle.style_button(_blind_pass_btn, Color(0.72, 0.44, 0.14), Color(0.82, 0.52, 0.18), Color(0.58, 0.34, 0.10), Color(1, 1, 1, 0.14), Color.WHITE, 7, 10.0, 5.0, 2)
	_blind_pass_btn.pressed.connect(_on_grade_pass)
	footer.add_child(_blind_pass_btn)

	_pass_btn = Button.new()
	_pass_btn.text = "Поставить зачёт"
	_pass_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pass_btn.custom_minimum_size = Vector2(0.0, 32.0)
	UiStyle.style_button(_pass_btn, UiStyle.EXCEL_GREEN, Color(0.09, 0.58, 0.32), UiStyle.EXCEL_GREEN_DARK, Color(1, 1, 1, 0.14), Color.WHITE, 7, 10.0, 5.0, 2)
	_pass_btn.pressed.connect(_on_grade_pass)
	footer.add_child(_pass_btn)

	# --- ПРАВОЕ ОКНО: Блиц-защита и детектор подозрения ---
	var right_win := PanelContainer.new()
	right_win.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_win.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_win.size_flags_stretch_ratio = 0.96
	var rw_st := UiStyle.make_panel(UiStyle.GPT_CANVAS, Color(1.0, 1.0, 1.0, 0.12), 10, 1, 18, 0.0, 0.0)
	right_win.add_theme_stylebox_override("panel", rw_st)
	windows_row.add_child(right_win)

	var rw_vbox := VBoxContainer.new()
	rw_vbox.add_theme_constant_override("separation", 6)
	right_win.add_child(rw_vbox)

	var rw_titlebar := PanelContainer.new()
	var rwt_st := StyleBoxFlat.new()
	rwt_st.bg_color = UiStyle.GPT_SIDEBAR
	rwt_st.border_color = Color(1.0, 1.0, 1.0, 0.08)
	rwt_st.border_width_bottom = 1
	rwt_st.corner_radius_top_left = 9
	rwt_st.corner_radius_top_right = 9
	rwt_st.content_margin_left = 12.0
	rwt_st.content_margin_right = 12.0
	rwt_st.content_margin_top = 7.0
	rwt_st.content_margin_bottom = 7.0
	rw_titlebar.add_theme_stylebox_override("panel", rwt_st)
	rw_vbox.add_child(rw_titlebar)

	var rwt_row := HBoxContainer.new()
	rwt_row.add_theme_constant_override("separation", 8)
	rw_titlebar.add_child(rwt_row)

	var gpt_tex := load("res://assets/ui/icons/chatgpt.svg") as Texture2D
	if gpt_tex != null:
		var g_ico := TextureRect.new()
		g_ico.texture = gpt_tex
		g_ico.custom_minimum_size = Vector2(16.0, 16.0)
		g_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		g_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rwt_row.add_child(g_ico)

	var gpt_title := Label.new()
	gpt_title.text = "3 вопроса на завал · Детектор уверенности"
	gpt_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gpt_title.add_theme_font_size_override("font_size", 12)
	gpt_title.add_theme_color_override("font_color", Color(0.925, 0.925, 0.925))
	rwt_row.add_child(gpt_title)

	_side_student_lbl = Label.new()
	_side_student_lbl.add_theme_font_size_override("font_size", 10)
	_side_student_lbl.add_theme_color_override("font_color", Color(0.70, 0.74, 0.80))
	rwt_row.add_child(_side_student_lbl)

	var rw_pad := MarginContainer.new()
	rw_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rw_pad.add_theme_constant_override("margin_left", 10)
	rw_pad.add_theme_constant_override("margin_right", 10)
	rw_pad.add_theme_constant_override("margin_bottom", 10)
	rw_vbox.add_child(rw_pad)

	var right_v := VBoxContainer.new()
	right_v.add_theme_constant_override("separation", 7)
	rw_pad.add_child(right_v)

	# Шкала подозрения
	_suspicion_lbl = Label.new()
	_suspicion_lbl.text = "Подозрение: 0% (Спокоен)"
	_suspicion_lbl.add_theme_font_size_override("font_size", 12)
	right_v.add_child(_suspicion_lbl)

	_suspicion_bar = ProgressBar.new()
	_suspicion_bar.min_value = 0.0
	_suspicion_bar.max_value = 100.0
	_suspicion_bar.value = 0.0
	_suspicion_bar.show_percentage = false
	_suspicion_bar.custom_minimum_size = Vector2(0.0, 12.0)
	var sb_bg := StyleBoxFlat.new()
	sb_bg.bg_color = Color(0.12, 0.13, 0.16)
	sb_bg.set_corner_radius_all(6)
	var sb_fill := StyleBoxFlat.new()
	sb_fill.bg_color = Color(0.92, 0.42, 0.22)
	sb_fill.set_corner_radius_all(6)
	_suspicion_bar.add_theme_stylebox_override("background", sb_bg)
	_suspicion_bar.add_theme_stylebox_override("fill", sb_fill)
	right_v.add_child(_suspicion_bar)

	_chat_scroll = ScrollContainer.new()
	_chat_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_v.add_child(_chat_scroll)

	_chat_box = VBoxContainer.new()
	_chat_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_box.add_theme_constant_override("separation", 6)
	_chat_scroll.add_child(_chat_box)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 11)
	_status_lbl.add_theme_color_override("font_color", Color(0.706, 0.706, 0.706))
	right_v.add_child(_status_lbl)

	for i in range(3):
		var qb := Button.new()
		qb.visible = true
		qb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		qb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		qb.custom_minimum_size = Vector2(0.0, 30.0)
		qb.add_theme_font_size_override("font_size", 11)
		UiStyle.style_button(qb, Color(0.184, 0.184, 0.184), Color(0.24, 0.25, 0.28), Color(0.14, 0.14, 0.15), Color(1, 1, 1, 0.10), Color(0.925, 0.925, 0.925), 9, 10.0, 6.0, 0)
		qb.pressed.connect(_on_ask_question.bind(i))
		right_v.add_child(qb)
		_q_buttons.append(qb)

	_qa_lbl = RichTextLabel.new()
	_qa_lbl.visible = false
	_qa_lbl.bbcode_enabled = false
	right_v.add_child(_qa_lbl)



# --- Чат ---
func _clear_chat() -> void:
	if _chat_box == null:
		return
	for ch in _chat_box.get_children():
		_chat_box.remove_child(ch)
		ch.queue_free()


func _add_chat_bubble(kind: String, text: String) -> void:
	if _chat_box == null:
		return
	var bubble := PanelContainer.new()
	var is_user: bool = (kind == "user")
	bubble.size_flags_horizontal = Control.SIZE_SHRINK_END if is_user else Control.SIZE_EXPAND_FILL
	if is_user:
		bubble.custom_minimum_size = Vector2(220.0, 0.0)
	var st := StyleBoxFlat.new()
	match kind:
		"user":
			st.bg_color = Color(0.184, 0.184, 0.194, 1.0)
		"good":
			st.bg_color = Color(0.10, 0.22, 0.15, 1.0)
			st.border_color = Color(0.24, 0.68, 0.42, 1.0)
			st.set_border_width_all(1)
		"warn":
			st.bg_color = Color(0.24, 0.18, 0.09, 1.0)
			st.border_color = Color(0.84, 0.62, 0.22, 1.0)
			st.set_border_width_all(1)
		"bad":
			st.bg_color = Color(0.25, 0.11, 0.11, 1.0)
			st.border_color = Color(0.86, 0.30, 0.30, 1.0)
			st.set_border_width_all(1)
		_:
			st.bg_color = Color(0.15, 0.155, 0.17, 1.0)
	st.set_corner_radius_all(8)
	st.set_content_margin_all(8)
	bubble.add_theme_stylebox_override("panel", st)

	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color(0.92, 0.94, 0.96))
	bubble.add_child(lbl)
	_chat_box.add_child(bubble)


func _scroll_chat_bottom() -> void:
	if _chat_scroll != null:
		_chat_scroll.scroll_vertical = int(_chat_scroll.get_v_scroll_bar().max_value)
