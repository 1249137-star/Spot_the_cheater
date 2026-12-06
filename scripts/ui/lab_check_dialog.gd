class_name LabCheckDialog
extends CanvasLayer

## Диалог проверки лабораторной: сначала короткий запрос [Y/N] у стола,
## затем просмотр кода ученика, отправка скриншота в ChatGPT за вопросами,
## допрос по 3 вопросам и решение (зачесть / отправить / выдать +вариант).

signal resolved(student, accepted: bool)

const QA_BY_TOPIC := {
	"recursion": [
		{
			"q": "Что произойдёт с функцией Factorial, если убрать условие if (n <= 1)?",
			"good": "Будет бесконечная рекурсия и программа упадёт со StackOverflowException.",
			"bad": "Ну... она просто ноль вернёт, наверное, или цикл закончится сам.",
		},
		{
			"q": "Где хранятся локальные переменные каждого вызова в рекурсии?",
			"good": "В стеке вызовов, для каждого вызова выделяется свой стековый кадр.",
			"bad": "Вроде в общей глобальной переменной, я точно не помню где именно.",
		},
		{
			"q": "Почему для больших значений n int здесь может переполниться?",
			"good": "Факториал растёт быстрее степеней двойки, после 12! не влезает в Int32.",
			"bad": "Не знаю, компилятор сам должен увеличить размер числа.",
		},
	],
	"stringbuilder": [
		{
			"q": "Зачем здесь использовать StringBuilder вместо обычного string?",
			"good": "Строки в C# неизменяемые, а StringBuilder собирает символы в буфере без лишних аллокаций.",
			"bad": "Эм, просто такой класс под рукой был, разницы со string особой нет.",
		},
		{
			"q": "Что делает ReadOnlySpan<char> в параметре метода?",
			"good": "Даёт срез символов без копирования самой строки в памяти.",
			"bad": "Это вроде список массивов? Не уверен, IDE сама подсказала тип.",
		},
		{
			"q": "Почему цикл идёт с input.Length - 1 до 0, а не с input.Length?",
			"good": "Индексация в C# начинается с нуля, последний символ имеет индекс Length - 1.",
			"bad": "Чтобы на один символ меньше проверять, кажется так принято.",
		},
	],
	"linq": [
		{
			"q": "Зачем в начале метода стоит проверка ArgumentNullException.ThrowIfNull?",
			"good": "Чтобы сразу выбросить понятное исключение, если вместо коллекции передали null.",
			"bad": "Это чтобы null преобразовался в ноль и не мешал вычислениям.",
		},
		{
			"q": "Когда реально выполняется запрос LINQ Where(...)?",
			"good": "Отложенно, только при переборе или вызове материализующего метода вроде Average или ToArray.",
			"bad": "Сразу прямо в этой же строчке, ещё до return.",
		},
		{
			"q": "Что делает DefaultIfEmpty(0) перед вычислением среднего?",
			"good": "Подставляет 0, чтобы Average() не упал с исключением на пустой выборке.",
			"bad": "Удаляет нули из массива перед делением.",
		},
	],
	"generic": [
		{
			"q": "Что означает ограничение where T : class у обобщённого класса?",
			"good": "Параметр типа T может быть только ссылочным типом, структуры запрещены.",
			"bad": "Что внутри можно писать только методы с модификатором public.",
		},
		{
			"q": "Зачем метод GetAll возвращает AsReadOnly(), а не сам список _storage?",
			"good": "Чтобы вызывающий код не мог напрямую очистить или изменить внутреннюю коллекцию.",
			"bad": "Просто для красоты, так список быстрее работает.",
		},
		{
			"q": "Зачем в конце конструктора поля стоит readonly?",
			"good": "Ссылку _storage нельзя переназначить после инициализации объекта.",
			"bad": "Чтобы элементы внутри списка вообще нельзя было добавлять.",
		},
	],
	"general": [
		{
			"q": "Как в C# работает цикл for по сравнению с foreach на массиве?",
			"good": "В for у нас есть индекс элемента, а foreach просто последовательно читает элементы.",
			"bad": "Foreach только для строк работает, а for только для чисел.",
		},
		{
			"q": "Почему для чтения с консоли перед int.Parse нужно учитывать формат ввода?",
			"good": "Если пользователь введёт не число, int.Parse выбросит FormatException.",
			"bad": "Он сам всё преобразует, ошибок быть не может.",
		},
		{
			"q": "Как изменится поведение программы при замене i < n на i <= n?",
			"good": "На границе массива можно выйти за пределы и получить IndexOutOfRangeException.",
			"bad": "Никак не изменится, цикл всё равно остановится.",
		},
	],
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
var _evidence_logged: bool = false
var _screen_tex: Texture2D = null

var _prompt_panel: PanelContainer = null
var _prompt_lbl: Label = null
var _no_btn: Button = null

var _review_root: Control = null
var _header_lbl: Label = null
var _infractions_lbl: Label = null
var _preview_rect: TextureRect = null
var _status_lbl: Label = null
var _check_cond_btn: Button = null
var _gpt_btn: Button = null
var _q_buttons: Array[Button] = []
var _qa_lbl: RichTextLabel = null
var _chat_scroll: ScrollContainer = null
var _chat_box: VBoxContainer = null
var _gpt_side_student_lbl: Label = null
var _send_back_btn: Button = null
var _blind_pass_btn: Button = null
var _pass_btn: Button = null


func _ready() -> void:
	layer = 75
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("lab_check_dialog")
	if _prompt_lbl == null:
		_build_ui()


func is_busy() -> bool:
	return _prompt_visible or _review_open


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
	_evidence_logged = false
	_screen_tex = null

	var inf_line: String = "Замечаний за урок нет (отказать нельзя)" if _infractions.is_empty() else "Проколы: %s" % ", ".join(_infractions)
	_prompt_lbl.text = "%s (%s) подошёл сдать лабораторную (вар. %d)\n%s" % [
		str(student.name), str(student.place), int(student.variant), inf_line
	]
	if _no_btn != null:
		_no_btn.text = "[N] Отказать" if not _infractions.is_empty() else "[N] Отказать (нет оснований)"
	_prompt_panel.visible = true
	_review_root.visible = false


func _load_infractions(place: String) -> Array[String]:
	var session := get_tree().get_first_node_in_group("game_session")
	if session != null and session.has_method("get_student_infractions"):
		return session.get_student_infractions(place)
	return []


func hide_all() -> void:
	_prompt_visible = false
	_review_open = false
	layer = 75
	if _prompt_panel != null:
		_prompt_panel.visible = false
	if _review_root != null:
		_review_root.visible = false
	_student = null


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
		if event.physical_keycode == KEY_ESCAPE and not _infractions.is_empty() and not (_good_answers >= 3 and _fail_count == 0):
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
	_header_lbl.text = "Veyon Master · %s (%s) · Вариант %d" % [
		str(_student.name), place, int(_student.variant)
	]
	if _gpt_side_student_lbl != null:
		_gpt_side_student_lbl.text = "%s (%s)\nВариант %d" % [str(_student.name), place, int(_student.variant)]
	if _infractions.is_empty():
		_infractions_lbl.text = "Нарушений за урок не зафиксировано"
		_infractions_lbl.add_theme_color_override("font_color", Color(0.14, 0.56, 0.24))
	else:
		_infractions_lbl.text = "Проколы: %s" % ", ".join(_infractions)
		_infractions_lbl.add_theme_color_override("font_color", Color(0.80, 0.16, 0.16))

	var sim := get_tree().get_first_node_in_group("student_screens_sim")
	if sim != null and sim.has_method("get_screen_texture"):
		_screen_tex = sim.get_screen_texture(place)
	_preview_rect.texture = _screen_tex

	_clear_chat()
	var intro_txt: String = "Чат проверки ЛР готов.\nОтправьте из Veyon скрин кода ученика вместе с условием варианта, затем получите вопросы."
	_add_chat_bubble("gpt", intro_txt)
	_qa_lbl.text = intro_txt

	_fail_count = 0
	_good_answers = 0
	_evidence_logged = false
	_questions = []
	_asked_mask = [false, false, false]

	_check_cond_btn.disabled = false
	_check_cond_btn.text = "📷 Скрин + условие → в ChatGPT"
	_gpt_btn.disabled = true
	_gpt_btn.visible = true
	_gpt_btn.text = "Спросить у ChatGPT, как завалить"
	_pass_btn.disabled = true
	_pass_btn.text = "Зачесть"
	_send_back_btn.visible = not _infractions.is_empty()
	_send_back_btn.disabled = false
	_send_back_btn.text = "Доделывать"
	_blind_pass_btn.visible = false
	for i in range(_q_buttons.size()):
		_q_buttons[i].visible = false
		_q_buttons[i].disabled = false
	_review_root.visible = true
	_refresh_status_and_extra_btn()


func _on_check_condition() -> void:
	if _student == null or _condition_checked:
		return
	_condition_checked = true
	_check_cond_btn.disabled = true

	var place: String = str(_student.place)
	var var_num: int = int(_student.variant)
	_add_chat_screenshot_bubble(
		"%s (%s) · Скрин кода и условие варианта №%d\nПроверь, соответствует ли программа заданию." % [
			str(_student.name), place, var_num
		],
		_screen_tex
	)

	var has_mismatch: bool = bool(_student.lab_has_mismatch)
	if has_mismatch:
		_check_cond_btn.text = "Найдены несостыковки"
		_send_back_btn.visible = true
		_blind_pass_btn.visible = true
		_blind_pass_btn.disabled = not _infractions.is_empty()
		if _infractions.is_empty():
			var msg_ok: String = "Проверка по скриншоту и условию (вар. %d): найдены несостыковки с заданием.\nНарушений у ученика нет: можно отправить доделывать или закрыть глаза и зачесть." % var_num
			_qa_lbl.text = msg_ok
			_add_chat_bubble("warn", msg_ok)
		else:
			var msg_bad: String = "Проверка по скриншоту и условию (вар. %d): найдены несостыковки с заданием.\nУ ученика уже есть проколы за урок, закрыть глаза нельзя. Отправьте доделывать." % var_num
			_qa_lbl.text = msg_bad
			_add_chat_bubble("bad", msg_bad)
	else:
		_check_cond_btn.text = "Условие выполнено"
		_gpt_btn.disabled = false
		_pass_btn.disabled = false
		var msg_good: String = "Проверка по скриншоту и условию (вар. %d): всё соответствует заданию.\nНажмите ниже «Спросить у ChatGPT, как завалить», чтобы получить вопросы для защиты." % var_num
		_qa_lbl.text = msg_good
		_add_chat_bubble("good", msg_good)
	_scroll_chat_bottom.call_deferred()


func _on_send_to_gpt() -> void:
	if _student == null:
		return
	var place: String = str(_student.place)
	_questions = _pick_questions_for_place(place)
	_asked_mask = [false, false, false]
	_gpt_btn.disabled = true
	_gpt_btn.text = "Вопросы получены (выберите ниже)"

	_add_chat_bubble("user", "Как завалить %s по этому коду? Подбери 3 вопроса по решению." % str(_student.name))

	var q_texts: Array = []
	var q_list_lines := PackedStringArray()
	for i in range(_q_buttons.size()):
		if i < _questions.size():
			var item: Dictionary = _questions[i]
			var q_str: String = str(item.get("q", ""))
			q_texts.append(q_str)
			q_list_lines.append("%d. %s" % [i + 1, q_str])
			_q_buttons[i].text = "%d) %s" % [i + 1, q_str]
			_q_buttons[i].visible = true
			_q_buttons[i].disabled = false

	for pc in get_tree().get_nodes_in_group("pc_desktop"):
		if pc.has_method("append_lab_questions"):
			pc.append_lab_questions(place, str(_student.name), _screen_tex, q_texts)

	var gpt_msg: String = "Вопросы для проверки %s:\n%s\n\nНажмите на любой вопрос ниже, чтобы задать его ученику." % [
		str(_student.name), "\n".join(q_list_lines)
	]
	_qa_lbl.text = gpt_msg
	_add_chat_bubble("gpt", gpt_msg)
	_scroll_chat_bottom.call_deferred()


func _on_ask_question(idx: int) -> void:
	if _student == null or idx < 0 or idx >= _questions.size():
		return
	if _asked_mask[idx]:
		return
	_asked_mask[idx] = true
	_q_buttons[idx].disabled = true

	var item: Dictionary = _questions[idx]
	var q_str: String = str(item.get("q", ""))
	var is_cheater: bool = float(_student.copied) > 0.0
	var answer: String = str(item.get("bad", "")) if is_cheater else str(item.get("good", ""))

	_add_chat_bubble("user", "Вопрос %d: %s" % [idx + 1, q_str])

	var status_note: String = ""
	var card_kind: String = "good"
	if is_cheater:
		_fail_count += 1
		if _fail_count >= 2:
			_evidence_logged = true
			_pass_btn.disabled = true
			_send_back_btn.visible = true
			_send_back_btn.disabled = false
			_send_back_btn.text = "Отправить доделывать"
			card_kind = "bad"
			status_note = "\nПровал защиты (%d/2): ученик не понимает свой код. Отправьте его доделывать работу." % _fail_count
		elif _fail_count == 1:
			card_kind = "warn"
			status_note = "\nОтвет неуверенный (1/2). Задайте ещё один вопрос для проверки понимания."
	else:
		_good_answers += 1
		if _good_answers >= 3 and _fail_count == 0:
			_send_back_btn.visible = false
			_send_back_btn.disabled = true
			_pass_btn.disabled = false
			_pass_btn.text = "✓ Зачесть (обязательно)"
			status_note = "\nУченик уверенно ответил на все 3 вопроса! Вы обязаны поставить зачёт."
		else:
			status_note = "\nВердикт ChatGPT: ученик уверенно объяснил свой код (%d/3)." % _good_answers

	var mood_line: String = ""
	if not is_cheater:
		mood_line = "[Студент спокоен и уверенно отвечает]"
	elif _fail_count == 1:
		mood_line = "[Ученик замялся и отводит взгляд...]"
	else:
		mood_line = "[Ученик путается и не знает, как написан код!]"

	var plain_msg: String = "%s\n%s: «%s»%s" % [mood_line, str(_student.name), answer, status_note]
	_qa_lbl.text = plain_msg
	_add_chat_bubble(card_kind, plain_msg)
	_refresh_status_and_extra_btn()
	_scroll_chat_bottom.call_deferred()


func _refresh_status_and_extra_btn() -> void:
	if _student == null:
		return
	_status_lbl.text = "Ответов верно: %d/3 · Провалов: %d/2" % [_good_answers, _fail_count]


func _on_grade_pass() -> void:
	_finish_review(true)


func _on_send_back() -> void:
	if _good_answers >= 3 and _fail_count == 0:
		var vm := get_tree().get_first_node_in_group("voice_manager")
		if vm != null and vm.has_method("play_voice"):
			vm.play_voice("teacher_cant_refuse")
		var fb := get_tree().get_first_node_in_group("action_feedback")
		if fb != null and fb.has_method("show_toast"):
			fb.show_toast("Ученик ответил на все вопросы! Вы не имеете права не поставить зачёт.", "warn", 3.2)
		return
	_finish_review(false)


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


func _pick_questions_for_place(place: String) -> Array:
	var topic: String = "general"
	match place:
		"L2":
			topic = "recursion"
		"L3":
			topic = "stringbuilder"
		"T3", "C1", "C3":
			topic = "linq"
		"R2":
			topic = "generic"
		_:
			topic = "general"
	var src: Array = QA_BY_TOPIC.get(topic, QA_BY_TOPIC["general"])
	return src.duplicate(true)


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# 1. Компактный баннер-запрос внизу центра экрана.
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
	var p_style := StyleBoxFlat.new()
	p_style.bg_color = Color(0.05, 0.075, 0.11, 0.94)
	p_style.border_color = Color(0.35, 0.72, 0.96, 1.0)
	p_style.set_border_width_all(2)
	p_style.set_corner_radius_all(8)
	p_style.set_content_margin_all(12)
	_prompt_panel.add_theme_stylebox_override("panel", p_style)
	bottom_center.add_child(_prompt_panel)

	var p_vbox := VBoxContainer.new()
	p_vbox.add_theme_constant_override("separation", 8)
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
	yes_btn.text = "[Y] Посмотреть работу"
	yes_btn.focus_mode = Control.FOCUS_NONE
	yes_btn.pressed.connect(_on_accept_request)
	p_btns.add_child(yes_btn)

	_no_btn = Button.new()
	_no_btn.text = "[N] Отказать"
	_no_btn.focus_mode = Control.FOCUS_NONE
	_no_btn.pressed.connect(_on_decline_request)
	p_btns.add_child(_no_btn)

	# 2. Два окна на экране учительского ПК: слева Veyon (монитор ученика), справа ChatGPT (вопросы).
	_review_root = Control.new()
	_review_root.visible = false
	_review_root.anchor_left = 0.155
	_review_root.anchor_top = 0.155
	_review_root.anchor_right = 0.845
	_review_root.anchor_bottom = 0.845
	_review_root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_review_root)

	var pc_pad := MarginContainer.new()
	pc_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pc_pad.offset_left = 8.0
	pc_pad.offset_top = 6.0
	pc_pad.offset_right = -8.0
	pc_pad.offset_bottom = -42.0
	_review_root.add_child(pc_pad)

	var windows_row := HBoxContainer.new()
	windows_row.add_theme_constant_override("separation", 8)
	pc_pad.add_child(windows_row)

	# --- ЛЕВОЕ ОКНО: Veyon Master (точный стиль CCTVWindow из pc_desktop.gd) ---
	var left_win := PanelContainer.new()
	left_win.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_win.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_win.size_flags_stretch_ratio = 0.94
	var lw_st := StyleBoxFlat.new()
	lw_st.bg_color = Color(0.94, 0.95, 0.97, 0.99)
	lw_st.border_color = Color(0.28, 0.34, 0.42, 1.0)
	lw_st.set_border_width_all(1)
	lw_st.set_corner_radius_all(6)
	lw_st.set_content_margin_all(0)
	left_win.add_theme_stylebox_override("panel", lw_st)
	windows_row.add_child(left_win)

	var lw_vbox := VBoxContainer.new()
	lw_vbox.add_theme_constant_override("separation", 0)
	left_win.add_child(lw_vbox)

	var lw_titlebar := PanelContainer.new()
	var lwt_st := StyleBoxFlat.new()
	lwt_st.bg_color = Color(0.20, 0.23, 0.28, 1.0)
	lwt_st.corner_radius_top_left = 5
	lwt_st.corner_radius_top_right = 5
	lwt_st.content_margin_left = 8.0
	lwt_st.content_margin_right = 8.0
	lwt_st.content_margin_top = 5.0
	lwt_st.content_margin_bottom = 5.0
	lw_titlebar.add_theme_stylebox_override("panel", lwt_st)
	lw_vbox.add_child(lw_titlebar)

	var lw_tb_row := HBoxContainer.new()
	lw_tb_row.add_theme_constant_override("separation", 6)
	lw_titlebar.add_child(lw_tb_row)

	var veyon_tex := load("res://assets/ui/veyon_icon.png") as Texture2D
	if veyon_tex != null:
		var v_ico := TextureRect.new()
		v_ico.texture = veyon_tex
		v_ico.custom_minimum_size = Vector2(18.0, 18.0)
		v_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		v_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lw_tb_row.add_child(v_ico)

	_header_lbl = Label.new()
	_header_lbl.text = "Veyon Master · Экран ученика"
	_header_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_lbl.clip_text = true
	_header_lbl.add_theme_font_size_override("font_size", 12)
	_header_lbl.add_theme_color_override("font_color", Color.WHITE)
	lw_tb_row.add_child(_header_lbl)

	var v_x := Label.new()
	v_x.text = "×"
	v_x.add_theme_font_size_override("font_size", 14)
	v_x.add_theme_color_override("font_color", Color(0.75, 0.78, 0.84))
	lw_tb_row.add_child(v_x)

	# Тулбар Veyon как в окне наблюдения
	var v_toolbar := PanelContainer.new()
	var vtb_st := StyleBoxFlat.new()
	vtb_st.bg_color = Color(0.89, 0.91, 0.94, 1.0)
	vtb_st.border_color = Color(0.78, 0.81, 0.86, 1.0)
	vtb_st.border_width_bottom = 1
	vtb_st.content_margin_left = 8.0
	vtb_st.content_margin_right = 8.0
	vtb_st.content_margin_top = 4.0
	vtb_st.content_margin_bottom = 4.0
	v_toolbar.add_theme_stylebox_override("panel", vtb_st)
	lw_vbox.add_child(v_toolbar)

	var vtb_row := HBoxContainer.new()
	vtb_row.add_theme_constant_override("separation", 6)
	v_toolbar.add_child(vtb_row)

	_infractions_lbl = Label.new()
	_infractions_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_infractions_lbl.clip_text = true
	_infractions_lbl.add_theme_font_size_override("font_size", 11)
	vtb_row.add_child(_infractions_lbl)

	_check_cond_btn = Button.new()
	_check_cond_btn.text = "📷 Скрин + условие → в ChatGPT"
	_check_cond_btn.custom_minimum_size = Vector2(0.0, 26.0)
	_check_cond_btn.focus_mode = Control.FOCUS_NONE
	_check_cond_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var ccb_st := StyleBoxFlat.new()
	ccb_st.bg_color = Color(0.11, 0.45, 0.78, 1.0)
	ccb_st.set_corner_radius_all(4)
	ccb_st.content_margin_left = 8.0
	ccb_st.content_margin_right = 8.0
	_check_cond_btn.add_theme_stylebox_override("normal", ccb_st)
	_check_cond_btn.add_theme_color_override("font_color", Color.WHITE)
	_check_cond_btn.add_theme_font_size_override("font_size", 11)
	_check_cond_btn.pressed.connect(_on_check_condition)
	vtb_row.add_child(_check_cond_btn)

	var lw_pad := MarginContainer.new()
	lw_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lw_pad.add_theme_constant_override("margin_left", 8)
	lw_pad.add_theme_constant_override("margin_top", 6)
	lw_pad.add_theme_constant_override("margin_right", 8)
	lw_pad.add_theme_constant_override("margin_bottom", 8)
	lw_vbox.add_child(lw_pad)

	var left_v := VBoxContainer.new()
	left_v.add_theme_constant_override("separation", 6)
	lw_pad.add_child(left_v)

	var scr_frame := PanelContainer.new()
	scr_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sf_st := StyleBoxFlat.new()
	sf_st.bg_color = Color(0.08, 0.09, 0.11, 1.0)
	sf_st.border_color = Color(0.62, 0.66, 0.72, 1.0)
	sf_st.set_border_width_all(2)
	sf_st.set_corner_radius_all(4)
	sf_st.set_content_margin_all(2)
	scr_frame.add_theme_stylebox_override("panel", sf_st)
	left_v.add_child(scr_frame)

	_preview_rect = TextureRect.new()
	_preview_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_rect.custom_minimum_size = Vector2(220.0, 120.0)
	_preview_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	scr_frame.add_child(_preview_rect)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 11)
	_status_lbl.add_theme_color_override("font_color", Color(0.24, 0.32, 0.42))
	left_v.add_child(_status_lbl)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 6)
	left_v.add_child(footer)

	_send_back_btn = Button.new()
	_send_back_btn.text = "Доделывать"
	_send_back_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_send_back_btn.custom_minimum_size = Vector2(0.0, 30.0)
	_send_back_btn.focus_mode = Control.FOCUS_NONE
	_send_back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_send_back_btn.pressed.connect(_on_send_back)
	footer.add_child(_send_back_btn)

	_blind_pass_btn = Button.new()
	_blind_pass_btn.text = "Закрыть глаза"
	_blind_pass_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_blind_pass_btn.custom_minimum_size = Vector2(0.0, 30.0)
	_blind_pass_btn.visible = false
	_blind_pass_btn.focus_mode = Control.FOCUS_NONE
	_blind_pass_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_blind_pass_btn.pressed.connect(_on_grade_pass)
	footer.add_child(_blind_pass_btn)

	_pass_btn = Button.new()
	_pass_btn.text = "Зачесть"
	_pass_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pass_btn.custom_minimum_size = Vector2(0.0, 30.0)
	_pass_btn.focus_mode = Control.FOCUS_NONE
	_pass_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var pb_st := StyleBoxFlat.new()
	pb_st.bg_color = Color(0.14, 0.56, 0.30, 1.0)
	pb_st.set_corner_radius_all(4)
	_pass_btn.add_theme_stylebox_override("normal", pb_st)
	var pb_dis := StyleBoxFlat.new()
	pb_dis.bg_color = Color(0.70, 0.72, 0.76, 1.0)
	pb_dis.set_corner_radius_all(4)
	_pass_btn.add_theme_stylebox_override("disabled", pb_dis)
	_pass_btn.add_theme_color_override("font_color", Color.WHITE)
	_pass_btn.pressed.connect(_on_grade_pass)
	footer.add_child(_pass_btn)

	# --- ПРАВОЕ ОКНО: ChatGPT (точный стиль GptWindow из pc_desktop.gd) ---
	var right_win := PanelContainer.new()
	right_win.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_win.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_win.size_flags_stretch_ratio = 1.08
	var rw_st := StyleBoxFlat.new()
	rw_st.bg_color = Color(0.129, 0.129, 0.129, 0.99)
	rw_st.border_color = Color(0.26, 0.26, 0.28, 1.0)
	rw_st.set_border_width_all(1)
	rw_st.set_corner_radius_all(6)
	rw_st.set_content_margin_all(0)
	right_win.add_theme_stylebox_override("panel", rw_st)
	windows_row.add_child(right_win)

	var rw_hbox := HBoxContainer.new()
	rw_hbox.add_theme_constant_override("separation", 0)
	right_win.add_child(rw_hbox)

	# Сайдбар ChatGPT как в GptWindow
	var gpt_side := PanelContainer.new()
	gpt_side.custom_minimum_size = Vector2(96.0, 0.0)
	var gs_st := StyleBoxFlat.new()
	gs_st.bg_color = Color(0.09, 0.09, 0.09, 1.0)
	gs_st.border_color = Color(0.18, 0.18, 0.20, 1.0)
	gs_st.border_width_right = 1
	gs_st.corner_radius_top_left = 5
	gs_st.corner_radius_bottom_left = 5
	gs_st.set_content_margin_all(8)
	gpt_side.add_theme_stylebox_override("panel", gs_st)
	rw_hbox.add_child(gpt_side)

	var gs_v := VBoxContainer.new()
	gs_v.add_theme_constant_override("separation", 8)
	gpt_side.add_child(gs_v)

	var gs_head := HBoxContainer.new()
	gs_head.add_theme_constant_override("separation", 5)
	gs_v.add_child(gs_head)

	var gpt_tex := load("res://assets/ui/gpt_icon.png") as Texture2D
	if gpt_tex != null:
		var g_ico := TextureRect.new()
		g_ico.texture = gpt_tex
		g_ico.custom_minimum_size = Vector2(18.0, 18.0)
		g_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		g_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		gs_head.add_child(g_ico)

	var gs_brand := Label.new()
	gs_brand.text = "ChatGPT"
	gs_brand.add_theme_font_size_override("font_size", 12)
	gs_brand.add_theme_color_override("font_color", Color(0.92, 0.92, 0.92))
	gs_head.add_child(gs_brand)

	var gs_chat_pill := PanelContainer.new()
	var gcp_st := StyleBoxFlat.new()
	gcp_st.bg_color = Color(0.16, 0.17, 0.19, 1.0)
	gcp_st.set_corner_radius_all(4)
	gcp_st.set_content_margin_all(6)
	gs_chat_pill.add_theme_stylebox_override("panel", gcp_st)
	gs_v.add_child(gs_chat_pill)

	_gpt_side_student_lbl = Label.new()
	_gpt_side_student_lbl.text = "Защита ЛР"
	_gpt_side_student_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_gpt_side_student_lbl.add_theme_font_size_override("font_size", 10)
	_gpt_side_student_lbl.add_theme_color_override("font_color", Color(0.90, 0.92, 0.95))
	gs_chat_pill.add_child(_gpt_side_student_lbl)

	var gs_hint := Label.new()
	gs_hint.text = "1. Скрин + условие\n2. Вопросы\n3. Вердикт"
	gs_hint.add_theme_font_size_override("font_size", 9)
	gs_hint.add_theme_color_override("font_color", Color(0.55, 0.58, 0.64))
	gs_v.add_child(gs_hint)

	# Основная колонка чата ChatGPT
	var rw_vbox := VBoxContainer.new()
	rw_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rw_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rw_vbox.add_theme_constant_override("separation", 6)
	rw_hbox.add_child(rw_vbox)

	var rw_titlebar := PanelContainer.new()
	var rwt_st := StyleBoxFlat.new()
	rwt_st.bg_color = Color(0.129, 0.129, 0.129, 1.0)
	rwt_st.border_color = Color(0.22, 0.22, 0.24, 1.0)
	rwt_st.border_width_bottom = 1
	rwt_st.content_margin_left = 10.0
	rwt_st.content_margin_right = 10.0
	rwt_st.content_margin_top = 6.0
	rwt_st.content_margin_bottom = 6.0
	rw_titlebar.add_theme_stylebox_override("panel", rwt_st)
	rw_vbox.add_child(rw_titlebar)

	var rwt_row := HBoxContainer.new()
	rw_titlebar.add_child(rwt_row)

	var gpt_title := Label.new()
	gpt_title.text = "ChatGPT · Проверка работ"
	gpt_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gpt_title.add_theme_font_size_override("font_size", 12)
	gpt_title.add_theme_color_override("font_color", Color(0.92, 0.92, 0.92))
	rwt_row.add_child(gpt_title)

	var g_x := Label.new()
	g_x.text = "×"
	g_x.add_theme_font_size_override("font_size", 14)
	g_x.add_theme_color_override("font_color", Color(0.70, 0.74, 0.80))
	rwt_row.add_child(g_x)

	var rw_pad := MarginContainer.new()
	rw_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rw_pad.add_theme_constant_override("margin_left", 8)
	rw_pad.add_theme_constant_override("margin_right", 8)
	rw_pad.add_theme_constant_override("margin_bottom", 8)
	rw_vbox.add_child(rw_pad)

	var right_v := VBoxContainer.new()
	right_v.add_theme_constant_override("separation", 6)
	rw_pad.add_child(right_v)

	_chat_scroll = ScrollContainer.new()
	_chat_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_v.add_child(_chat_scroll)

	_chat_box = VBoxContainer.new()
	_chat_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_box.add_theme_constant_override("separation", 6)
	_chat_scroll.add_child(_chat_box)

	_gpt_btn = Button.new()
	_gpt_btn.text = "Спросить у ChatGPT, как завалить"
	_gpt_btn.custom_minimum_size = Vector2(0.0, 30.0)
	_gpt_btn.focus_mode = Control.FOCUS_NONE
	_gpt_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var gbtn_st := StyleBoxFlat.new()
	gbtn_st.bg_color = Color(0.10, 0.56, 0.44, 1.0)
	gbtn_st.set_corner_radius_all(5)
	_gpt_btn.add_theme_stylebox_override("normal", gbtn_st)
	var gbtn_dis := StyleBoxFlat.new()
	gbtn_dis.bg_color = Color(0.22, 0.24, 0.26, 1.0)
	gbtn_dis.set_corner_radius_all(5)
	_gpt_btn.add_theme_stylebox_override("disabled", gbtn_dis)
	_gpt_btn.add_theme_color_override("font_color", Color.WHITE)
	_gpt_btn.add_theme_font_size_override("font_size", 11)
	_gpt_btn.pressed.connect(_on_send_to_gpt)
	right_v.add_child(_gpt_btn)

	for i in range(3):
		var qb := Button.new()
		qb.visible = false
		qb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		qb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		qb.custom_minimum_size = Vector2(0.0, 26.0)
		qb.focus_mode = Control.FOCUS_NONE
		qb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		qb.add_theme_font_size_override("font_size", 10)
		var q_st := StyleBoxFlat.new()
		q_st.bg_color = Color(0.184, 0.184, 0.196, 1.0)
		q_st.border_color = Color(0.28, 0.28, 0.30, 1.0)
		q_st.set_border_width_all(1)
		q_st.set_corner_radius_all(8)
		q_st.content_margin_left = 8.0
		q_st.content_margin_right = 8.0
		q_st.content_margin_top = 4.0
		q_st.content_margin_bottom = 4.0
		qb.add_theme_stylebox_override("normal", q_st)
		qb.add_theme_color_override("font_color", Color(0.92, 0.92, 0.92))
		qb.pressed.connect(_on_ask_question.bind(i))
		right_v.add_child(qb)
		_q_buttons.append(qb)

	# Пилюля-подпись ввода в стиле GptWindow
	var pill := PanelContainer.new()
	var pill_st := StyleBoxFlat.new()
	pill_st.bg_color = Color(0.184, 0.184, 0.184, 1.0)
	pill_st.border_color = Color(0.26, 0.26, 0.26, 1.0)
	pill_st.set_border_width_all(1)
	pill_st.set_corner_radius_all(14)
	pill_st.content_margin_left = 10.0
	pill_st.content_margin_right = 10.0
	pill_st.content_margin_top = 4.0
	pill_st.content_margin_bottom = 4.0
	pill.add_theme_stylebox_override("panel", pill_st)
	right_v.add_child(pill)

	var pill_lbl := Label.new()
	pill_lbl.text = "Чат с ChatGPT · используйте кнопки выше ↑"
	pill_lbl.add_theme_font_size_override("font_size", 10)
	pill_lbl.add_theme_color_override("font_color", Color(0.58, 0.62, 0.68))
	pill.add_child(pill_lbl)

	_qa_lbl = RichTextLabel.new()
	_qa_lbl.visible = false
	_qa_lbl.bbcode_enabled = false
	right_v.add_child(_qa_lbl)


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
		bubble.custom_minimum_size = Vector2(210.0, 0.0)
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


func _add_chat_screenshot_bubble(caption: String, tex: Texture2D) -> void:
	if _chat_box == null:
		return
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_SHRINK_END
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.184, 0.184, 0.194, 1.0)
	st.set_corner_radius_all(8)
	st.set_content_margin_all(7)
	card.add_theme_stylebox_override("panel", st)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	card.add_child(vb)

	if tex != null:
		var preview := TextureRect.new()
		preview.texture = tex
		preview.custom_minimum_size = Vector2(180.0, 100.0)
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		vb.add_child(preview)

	var cap := Label.new()
	cap.text = caption
	cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cap.add_theme_font_size_override("font_size", 10)
	cap.add_theme_color_override("font_color", Color(0.92, 0.94, 0.96))
	vb.add_child(cap)
	_chat_box.add_child(card)


func _scroll_chat_bottom() -> void:
	if _chat_scroll != null:
		_chat_scroll.scroll_vertical = int(_chat_scroll.get_v_scroll_bar().max_value)
