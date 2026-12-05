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
var _send_back_btn: Button = null
var _blind_pass_btn: Button = null
var _extra_btn: Button = null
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
	_student = student
	_infractions = _load_infractions(str(student.place))
	_prompt_visible = true
	_review_open = false
	_condition_checked = false
	_questions = []
	_asked_mask = [false, false, false]
	_fail_count = 0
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
		if event.physical_keycode == KEY_ESCAPE and not _infractions.is_empty():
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
	_review_root.visible = true
	_condition_checked = false

	var overlay := get_tree().get_first_node_in_group("cctv_overlay")
	if overlay != null and bool(overlay.get("is_open")) and overlay.has_method("close"):
		overlay.close()

	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("set_controls_enabled"):
		player.set_controls_enabled(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var place: String = str(_student.place)
	_infractions = _load_infractions(place)
	_header_lbl.text = "Проверка работы: %s (%s) · Вариант %d" % [
		str(_student.name), place, int(_student.variant)
	]
	if _infractions.is_empty():
		_infractions_lbl.text = "Нарушений за урок не зафиксировано"
		_infractions_lbl.add_theme_color_override("font_color", Color(0.58, 0.92, 0.68))
	else:
		_infractions_lbl.text = "Проколы за урок: %s" % ", ".join(_infractions)
		_infractions_lbl.add_theme_color_override("font_color", Color(1.0, 0.68, 0.42))

	var sim := get_tree().get_first_node_in_group("student_screens_sim")
	if sim != null and sim.has_method("get_screen_texture"):
		_screen_tex = sim.get_screen_texture(place)
	_preview_rect.texture = _screen_tex

	_check_cond_btn.disabled = false
	_check_cond_btn.text = "Проверить условие"
	_gpt_btn.disabled = true
	_gpt_btn.text = "Отправить скрин в ChatGPT за вопросами"
	_pass_btn.disabled = true
	_send_back_btn.visible = not _infractions.is_empty()
	_blind_pass_btn.visible = false
	for i in range(_q_buttons.size()):
		_q_buttons[i].visible = false
		_q_buttons[i].disabled = false
	_qa_lbl.text = "Сначала нажмите «Проверить условие», чтобы сверить решение с заданием."
	_refresh_status_and_extra_btn()


func _on_check_condition() -> void:
	if _student == null or _condition_checked:
		return
	_condition_checked = true
	_check_cond_btn.disabled = true

	var has_mismatch: bool = bool(_student.lab_has_mismatch)
	if has_mismatch:
		_check_cond_btn.text = "Найдены несостыковки!"
		_send_back_btn.visible = true
		_blind_pass_btn.visible = true
		_blind_pass_btn.disabled = not _infractions.is_empty()
		if _infractions.is_empty():
			_qa_lbl.text = "[color=#ffbb66][b]Найдена несостыковка с условием задачи![/b][/color]\nТак как ученик ничем не отличился, вы можете либо отправить его доделывать, либо закрыть глаза и зачесть."
		else:
			_qa_lbl.text = "[color=#ff7766][b]Найдена несостыковка с условием задачи![/b][/color]\nУ ученика уже есть проколы за урок, поэтому закрыть глаза нельзя - отправьте доделывать."
	else:
		_check_cond_btn.text = "Условие выполнено"
		_gpt_btn.disabled = false
		_pass_btn.disabled = false
		_qa_lbl.text = "[color=#77ee99][b]Условие задания выполнено![/b][/color]\nТеперь можете отправить скриншот в ChatGPT за вопросами или зачесть работу."


func _on_send_to_gpt() -> void:
	if _student == null:
		return
	var place: String = str(_student.place)
	_questions = _pick_questions_for_place(place)
	_asked_mask = [false, false, false]
	_gpt_btn.disabled = true
	_gpt_btn.text = "Вопросы от ChatGPT получены"

	var q_texts: Array = []
	for i in range(_q_buttons.size()):
		if i < _questions.size():
			var item: Dictionary = _questions[i]
			var q_str: String = str(item.get("q", ""))
			q_texts.append(q_str)
			_q_buttons[i].text = "Вопрос %d: %s" % [i + 1, q_str]
			_q_buttons[i].visible = true
			_q_buttons[i].disabled = false

	for pc in get_tree().get_nodes_in_group("pc_desktop"):
		if pc.has_method("append_lab_questions"):
			pc.append_lab_questions(place, str(_student.name), _screen_tex, q_texts)

	_qa_lbl.text = "[b]ChatGPT подобрал 3 вопроса по коду.[/b]\nНажмите на любой вопрос ниже, чтобы спросить ученика."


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

	var status_note: String = ""
	if is_cheater:
		_fail_count += 1
		if _fail_count >= 2 and not _evidence_logged:
			_evidence_logged = true
			var store := get_tree().get_first_node_in_group("evidence_store")
			var session := get_tree().get_first_node_in_group("game_session")
			var t_left: float = float(session.time_left) if session != null else 0.0
			if store != null:
				store.add(str(_student.place), "lab_check", t_left, _screen_tex, "Ученик не смог объяснить свой код на защите!", "lab_check")
			_send_back_btn.visible = true
			status_note = "\n[color=#ff7766]Провал защиты (%d): ученик плавает в своём коде! Запись добавлена на Доску почета.[/color]" % _fail_count
		elif _fail_count == 1:
			status_note = "\n[color=#ffbb66]Ответ неуверенный (%d/2). Задайте ещё один вопрос для записи нарушения.[/color]" % _fail_count
	else:
		status_note = "\n[color=#77ee99]Ученик уверенно объяснил логику своего кода.[/color]"

	_qa_lbl.text = "[b]Преподаватель:[/b] %s\n\n[b]%s:[/b] %s%s" % [
		q_str, str(_student.name), answer, status_note
	]
	_refresh_status_and_extra_btn()


func _refresh_status_and_extra_btn() -> void:
	if _student == null:
		return
	var place: String = str(_student.place)
	var store := get_tree().get_first_node_in_group("evidence_store")
	var ev_count: int = store.count_for(place) if store != null else 0

	var session := get_tree().get_first_node_in_group("game_session")
	var can_extra: bool = false
	if session != null and session.has_method("check_extra_variant_permission"):
		var perm: Dictionary = session.check_extra_variant_permission(place)
		can_extra = bool(perm.get("allowed", false))

	_status_lbl.text = "Доска почета: %d · Неудачных ответов: %d" % [ev_count, _fail_count]
	_extra_btn.visible = can_extra
	_extra_btn.disabled = not can_extra


func _on_grade_pass() -> void:
	_finish_review(true)


func _on_send_back() -> void:
	_finish_review(false)


func _on_give_extra_variant() -> void:
	if _student == null:
		return
	var place: String = str(_student.place)
	var session := get_tree().get_first_node_in_group("game_session")
	var perm_reason: String = ""
	if session != null and session.has_method("check_extra_variant_permission"):
		var perm: Dictionary = session.check_extra_variant_permission(place)
		if not bool(perm.get("allowed", false)):
			return
		perm_reason = str(perm.get("reason", ""))

	var was_cheating: bool = float(_student.copied) > 0.0 or bool(_student.is_cheating())
	_student.apply_extra_variant("")
	if session != null and session.has_method("consume_extra_variant_permission"):
		session.consume_extra_variant_permission(place, perm_reason)

	var emit_reason: String = "no_greeting" if perm_reason == "no_greeting" else ("valid" if was_cheating else "clean")
	var bus := get_node_or_null("/root/Bus")
	if bus != null:
		bus.emit_signal("sanction_applied", place, "extra_variant", true, emit_reason)
		bus.emit_signal("variant_changed", place)

	_finish_review(false)


func _finish_review(accepted: bool) -> void:
	var st = _student
	hide_all()
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("set_controls_enabled"):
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

	# 2. Полноценное окно проверки работы.
	_review_root = Control.new()
	_review_root.visible = false
	_review_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_review_root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_review_root)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.65)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_review_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_review_root.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(820.0, 440.0)
	var c_style := StyleBoxFlat.new()
	c_style.bg_color = Color(0.07, 0.09, 0.12, 0.98)
	c_style.border_color = Color(0.28, 0.48, 0.68, 1.0)
	c_style.set_border_width_all(2)
	c_style.set_corner_radius_all(8)
	c_style.set_content_margin_all(18)
	card.add_theme_stylebox_override("panel", c_style)
	center.add_child(card)

	var main_v := VBoxContainer.new()
	main_v.add_theme_constant_override("separation", 12)
	card.add_child(main_v)

	_header_lbl = Label.new()
	_header_lbl.add_theme_font_size_override("font_size", 19)
	_header_lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	main_v.add_child(_header_lbl)

	_infractions_lbl = Label.new()
	_infractions_lbl.add_theme_font_size_override("font_size", 12)
	_infractions_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	main_v.add_child(_infractions_lbl)

	var body_h := HBoxContainer.new()
	body_h.add_theme_constant_override("separation", 16)
	body_h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_v.add_child(body_h)

	var left_v := VBoxContainer.new()
	left_v.add_theme_constant_override("separation", 8)
	body_h.add_child(left_v)

	_preview_rect = TextureRect.new()
	_preview_rect.custom_minimum_size = Vector2(340.0, 192.0)
	_preview_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	left_v.add_child(_preview_rect)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", Color(0.75, 0.85, 0.95))
	left_v.add_child(_status_lbl)

	_check_cond_btn = Button.new()
	_check_cond_btn.text = "Проверить условие"
	_check_cond_btn.custom_minimum_size = Vector2(340.0, 36.0)
	_check_cond_btn.focus_mode = Control.FOCUS_NONE
	_check_cond_btn.pressed.connect(_on_check_condition)
	left_v.add_child(_check_cond_btn)

	_gpt_btn = Button.new()
	_gpt_btn.text = "Отправить скрин в ChatGPT за вопросами"
	_gpt_btn.custom_minimum_size = Vector2(340.0, 36.0)
	_gpt_btn.focus_mode = Control.FOCUS_NONE
	_gpt_btn.pressed.connect(_on_send_to_gpt)
	left_v.add_child(_gpt_btn)

	var right_v := VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 8)
	body_h.add_child(right_v)

	for i in range(3):
		var qb := Button.new()
		qb.visible = false
		qb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		qb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		qb.custom_minimum_size = Vector2(420.0, 34.0)
		qb.focus_mode = Control.FOCUS_NONE
		qb.pressed.connect(_on_ask_question.bind(i))
		right_v.add_child(qb)
		_q_buttons.append(qb)

	var qa_panel := PanelContainer.new()
	qa_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var qa_style := StyleBoxFlat.new()
	qa_style.bg_color = Color(0.04, 0.055, 0.08, 1.0)
	qa_style.set_corner_radius_all(6)
	qa_style.set_content_margin_all(10)
	qa_panel.add_theme_stylebox_override("panel", qa_style)
	right_v.add_child(qa_panel)

	_qa_lbl = RichTextLabel.new()
	_qa_lbl.bbcode_enabled = true
	_qa_lbl.fit_content = false
	_qa_lbl.add_theme_font_size_override("normal_font_size", 13)
	_qa_lbl.add_theme_font_size_override("bold_font_size", 13)
	_qa_lbl.add_theme_color_override("default_color", Color(0.9, 0.94, 0.98))
	qa_panel.add_child(_qa_lbl)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override("separation", 10)
	main_v.add_child(footer)

	_send_back_btn = Button.new()
	_send_back_btn.text = "Отправить доделывать"
	_send_back_btn.custom_minimum_size = Vector2(180.0, 36.0)
	_send_back_btn.focus_mode = Control.FOCUS_NONE
	_send_back_btn.pressed.connect(_on_send_back)
	footer.add_child(_send_back_btn)

	_blind_pass_btn = Button.new()
	_blind_pass_btn.text = "Закрыть глаза и зачесть"
	_blind_pass_btn.custom_minimum_size = Vector2(190.0, 36.0)
	_blind_pass_btn.visible = false
	_blind_pass_btn.focus_mode = Control.FOCUS_NONE
	_blind_pass_btn.pressed.connect(_on_grade_pass)
	footer.add_child(_blind_pass_btn)

	_extra_btn = Button.new()
	_extra_btn.text = "+ Доп. вариант"
	_extra_btn.custom_minimum_size = Vector2(150.0, 36.0)
	_extra_btn.focus_mode = Control.FOCUS_NONE
	_extra_btn.pressed.connect(_on_give_extra_variant)
	footer.add_child(_extra_btn)

	_pass_btn = Button.new()
	_pass_btn.text = "Зачесть работу"
	_pass_btn.custom_minimum_size = Vector2(150.0, 36.0)
	_pass_btn.focus_mode = Control.FOCUS_NONE
	_pass_btn.pressed.connect(_on_grade_pass)
	footer.add_child(_pass_btn)
