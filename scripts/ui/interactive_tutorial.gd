extends CanvasLayer

## Полное озвученное интерактивное обучение по всем 9 механикам игры:
## 1) включение ПК, 2) подготовка в Excel, 3) приветствия + коробка телефонов + проверка муляжа,
## 4) загрузка ПК + Veyon -> GPT, 5) красный маркер + доп. вариант,
## 6) списывание с телефона под партой (F/V), 7) спящий ученик (E),
## 8) защита лабы (проверка условия + ChatGPT), 9) Лист 2: Доска почета.

const StudentStateScript = preload("res://scripts/students/student_state.gd")

const STEP_POWER_PC: int = 0
const STEP_START_LESSON: int = 1
const STEP_PHONE_BOX: int = 2
const STEP_CATCH_VEYON: int = 3
const STEP_EXTRA_VARIANT: int = 4
const STEP_PHONE_CHEAT: int = 5
const STEP_SLEEP_STUDENT: int = 6
const STEP_LAB_CHECK: int = 7
const STEP_HONOR_BOARD: int = 8
const STEP_DONE: int = 9

var active: bool = false
var _step: int = STEP_POWER_PC
var _initial_evidence_count: int = 0
var _initial_l3_extras: int = 0
var _initial_l4_ev: int = 0
var _initial_l4_extras: int = 0
var _boot_timer: float = 0.0
var _cheater_triggered: bool = false
var _lab_signal_connected: bool = false
var _flash_timer: float = 0.0

var _panel: PanelContainer = null
var _style: StyleBoxFlat = null
var _step_lbl: Label = null
var _hint_lbl: Label = null


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_PAUSABLE
	visible = false
	add_to_group("interactive_tutorial")
	_build_ui()


func start() -> void:
	active = true
	_step = STEP_POWER_PC
	_boot_timer = 0.0
	_cheater_triggered = false
	_lab_signal_connected = false
	visible = true
	var store := get_tree().get_first_node_in_group("evidence_store")
	_initial_evidence_count = store.entries.size() if store != null else 0
	_initial_l3_extras = _get_extra_count("L3")
	_refresh_text()
	_play_step_voice()


func stop() -> void:
	active = false
	visible = false
	var vm := get_tree().get_first_node_in_group("voice_manager")
	if vm != null and vm.has_method("stop_channel"):
		vm.stop_channel("tutorial")


func _process(delta: float) -> void:
	if not active:
		return

	if _flash_timer > 0.0:
		_flash_timer = maxf(_flash_timer - delta, 0.0)
		if _flash_timer <= 0.0 and _step < STEP_DONE:
			_style.border_color = Color(0.32, 0.56, 0.78, 1.0)

	match _step:
		STEP_POWER_PC:
			var overlay := get_tree().get_first_node_in_group("cctv_overlay")
			if overlay != null and bool(overlay.get("pc_powered_on")):
				_advance_to(STEP_START_LESSON)
		STEP_START_LESSON:
			var session := get_tree().get_first_node_in_group("game_session")
			if session != null and bool(session.get("lesson_started")):
				_advance_to(STEP_PHONE_BOX)
			else:
				_refresh_text()
		STEP_PHONE_BOX:
			_refresh_text()
			var box := get_tree().get_first_node_in_group("phone_box")
			var insp_done: bool = box != null and box.has_method("is_inspection_done") and bool(box.is_inspection_done())
			var insp_open: bool = box != null and box.has_method("is_inspect_open") and bool(box.is_inspect_open())
			if insp_done and not insp_open:
				var store := get_tree().get_first_node_in_group("evidence_store")
				_initial_evidence_count = store.entries.size() if store != null else 0
				_boot_timer = 0.0
				_cheater_triggered = false
				_advance_to(STEP_CATCH_VEYON)
		STEP_CATCH_VEYON:
			if not _cheater_triggered:
				var sim := get_tree().get_first_node_in_group("student_screens_sim")
				var l3_ready: bool = sim != null and sim.has_method("is_in_ide") and bool(sim.is_in_ide("L3"))
				if l3_ready:
					_boot_timer += delta
					if _boot_timer >= 0.8:
						_cheater_triggered = true
						_trigger_demo_cheat("L3", "gpt")
						_flash_banner()
			else:
				_keep_demo_cheat("L3", "gpt", StudentStateScript.State.CHEAT_GPT)
			_refresh_text()
			var store := get_tree().get_first_node_in_group("evidence_store")
			if store != null and store.entries.size() > _initial_evidence_count:
				_initial_l3_extras = _get_extra_count("L3")
				_advance_to(STEP_EXTRA_VARIANT)
		STEP_EXTRA_VARIANT:
			_refresh_text()
			if _get_extra_count("L3") > _initial_l3_extras:
				var store := get_tree().get_first_node_in_group("evidence_store")
				_initial_l4_ev = store.count_for("L4") if store != null else 0
				_initial_l4_extras = _get_extra_count("L4")
				_trigger_demo_cheat("L4", "phone")
				_advance_to(STEP_PHONE_CHEAT)
		STEP_PHONE_CHEAT:
			var store := get_tree().get_first_node_in_group("evidence_store")
			var l4_ev_now: int = store.count_for("L4") if store != null else 0
			if l4_ev_now <= _initial_l4_ev:
				_keep_demo_cheat("L4", "phone", StudentStateScript.State.CHEAT_PHONE)
			_refresh_text()
			if _get_extra_count("L4") > _initial_l4_extras:
				_trigger_sleep("C4")
				_advance_to(STEP_SLEEP_STUDENT)
		STEP_SLEEP_STUDENT:
			_refresh_text()
			var manager := get_tree().get_first_node_in_group("student_manager")
			var st = manager.by_place("C4") if manager != null else null
			if st != null and int(st.state) != StudentStateScript.State.SLEEP:
				_begin_tutorial_lab_check()
				_advance_to(STEP_LAB_CHECK)
		STEP_LAB_CHECK:
			_refresh_text()
		STEP_HONOR_BOARD:
			_refresh_text()
			if _is_pc_open() and _get_pc_active_app() == "excel":
				var pc := get_tree().get_first_node_in_group("pc_desktop")
				if pc != null and pc.has_method("get_excel_sheet") and int(pc.get_excel_sheet()) == 1:
					_advance_to(STEP_DONE)


func _input(event: InputEvent) -> void:
	if not active:
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return

	if event.physical_keycode == KEY_F9:
		_switch_to_normal_game()
		get_viewport().set_input_as_handled()
	elif _step == STEP_DONE and (event.physical_keycode == KEY_ENTER or event.physical_keycode == KEY_KP_ENTER):
		_switch_to_normal_game()
		get_viewport().set_input_as_handled()


func _advance_to(next_step: int) -> void:
	_step = next_step
	_flash_banner()
	_refresh_text()
	_play_step_voice()


func _flash_banner() -> void:
	_flash_timer = 1.0
	if _style != null:
		_style.border_color = Color(0.3, 0.85, 0.48, 1.0)
	var ui_fx := get_node_or_null("/root/UiFx")
	if ui_fx != null and ui_fx.has_method("play_click"):
		ui_fx.play_click()


func _play_step_voice() -> void:
	var vm := get_tree().get_first_node_in_group("voice_manager")
	if vm == null or not vm.has_method("play_voice"):
		return
	var key: String = "tut_done" if _step == STEP_DONE else "tut_%d" % _step
	vm.play_voice(key, 1.0, "tutorial")


func _begin_tutorial_lab_check() -> void:
	var dlg := get_tree().get_first_node_in_group("lab_check_dialog")
	if dlg != null and not _lab_signal_connected and dlg.has_signal("resolved"):
		dlg.resolved.connect(_on_tutorial_lab_resolved)
		_lab_signal_connected = true
	var session := get_tree().get_first_node_in_group("game_session")
	if session != null and session.has_method("trigger_tutorial_lab_check"):
		session.trigger_tutorial_lab_check("C2")


func _on_tutorial_lab_resolved(_student, _accepted: bool) -> void:
	if active and _step == STEP_LAB_CHECK:
		_advance_to(STEP_HONOR_BOARD)


func _get_extra_count(place: String) -> int:
	var manager := get_tree().get_first_node_in_group("student_manager")
	if manager == null:
		return 0
	var st = manager.by_place(place)
	if st == null:
		return 0
	return (st.extra_variants as Array).size()


func _trigger_demo_cheat(place: String, method: String) -> void:
	var manager := get_tree().get_first_node_in_group("student_manager")
	if manager == null:
		return
	var st = manager.by_place(place)
	if st != null:
		if not st.methods.has(method):
			st.methods.append(method)
		st.phone_surrendered = false
		st.start_cheat(method)
		st.state_timer = 60.0
		st._seen_time = 0.0


func _keep_demo_cheat(place: String, method: String, expected_state: int) -> void:
	var manager := get_tree().get_first_node_in_group("student_manager")
	if manager == null:
		return
	var st = manager.by_place(place)
	if st == null:
		return
	st._seen_time = 0.0
	if int(st.state) != expected_state:
		if not st.methods.has(method):
			st.methods.append(method)
		st.start_cheat(method)
		st.state_timer = 60.0
	elif float(st.state_timer) < 5.0:
		st.state_timer = 30.0


func _trigger_sleep(place: String) -> void:
	var manager := get_tree().get_first_node_in_group("student_manager")
	if manager == null:
		return
	var st = manager.by_place(place)
	if st != null:
		st.start_sleep(90.0)


func _switch_to_normal_game() -> void:
	var vm := get_tree().get_first_node_in_group("voice_manager")
	if vm != null and vm.has_method("stop_channel"):
		vm.stop_channel("tutorial")
	var bus := get_node_or_null("/root/Bus")
	if bus != null:
		bus.start_in_tutorial = false
	get_tree().paused = false
	get_tree().reload_current_scene()


func _is_pc_open() -> bool:
	var overlay := get_tree().get_first_node_in_group("cctv_overlay")
	return overlay != null and bool(overlay.get("is_open"))


func _get_pc_active_app() -> String:
	var pc := get_tree().get_first_node_in_group("pc_desktop")
	if pc == null:
		return ""
	return str(pc.get("active_app"))


func _refresh_text() -> void:
	var pair := _compute_step_texts()
	if _step_lbl.text != pair[0]:
		_step_lbl.text = pair[0]
	if _hint_lbl.text != pair[1]:
		_hint_lbl.text = pair[1]


func _compute_step_texts() -> PackedStringArray:
	var pc_open := _is_pc_open()
	var app := _get_pc_active_app() if pc_open else ""

	match _step:
		STEP_POWER_PC:
			if pc_open:
				return PackedStringArray([
					"Обучение (1/9): Нажмите Включить ПК и дождитесь загрузки Windows",
					"Компьютер нужно включать перед началом пары (F9 - пропустить обучение)",
				])
			return PackedStringArray([
				"Обучение (1/9): Вы у двери. Подойдите к столу преподавателя (WASD), откройте ПК (C / ПКМ) и включите его",
				"Перед приходом учеников нужно включить свой ПК и настроить Excel (F9 - пропустить)",
			])
		STEP_START_LESSON:
			if not pc_open:
				return PackedStringArray([
					"Обучение (2/9): Откройте ПК (C или ПКМ), чтобы подготовить урок",
					"Зайдите в Excel, настройте варианты и сложность, затем Начать урок",
				])
			if app != "excel":
				return PackedStringArray([
					"Обучение (2/9): На рабочем столе ПК откройте ярлык Excel",
					"На Спокойном часть ПК не грузится, на Сложном есть вторые телефоны",
				])
			return PackedStringArray([
				"Обучение (2/9): Настройте варианты (или Случайно), сложность и нажмите Начать урок",
				"На Спокойном часть ПК не включится, на Сложном ученики прячут вторые телефоны",
			])
		STEP_PHONE_BOX:
			var box := get_tree().get_first_node_in_group("phone_box")
			var b_state: int = int(box.get_box_state()) if box != null and box.has_method("get_box_state") else 0
			var insp_open: bool = box != null and box.has_method("is_inspect_open") and bool(box.is_inspect_open())
			if insp_open:
				return PackedStringArray([
					"Обучение (3/9) [Необязательно]: Проверьте телефоны (Проверить все) и нажмите Спросить: Чей это телефон?",
					"Выдавайте + Доп. вариант сдавшему муляж, затем закройте окно",
				])
			match b_state:
				1:
					return PackedStringArray([
						"Обучение (3/9) [Необязательно]: Ученики несут телефоны в коробку (можно свободно ходить)",
						"Не сказавшие Здравствуйте отмечены в Excel - им 30 с доступен + Доп. вариант без записи!",
					])
				2:
					return PackedStringArray([
						"Обучение (3/9) [Необязательно]: Наведите прицел на коробку ТЕЛЕФОНЫ и нажмите E - пересчитать",
						"Не поздоровавшиеся уже помечены в Доске почета Excel (штраф 30 с - необязательно)",
					])
				3:
					return PackedStringArray([
						"Обучение (3/9) [Необязательно]: Телефонов меньше 15! Нажмите E на коробке и прикажите досдать",
						"Угроза всем выдать доп. вариант заставит сдать телефоны",
					])
				4:
					return PackedStringArray([
						"Обучение (3/9) [Необязательно]: Все 15 в коробке! Нажмите E на коробке, чтобы проверить включение телефонов",
						"Среди них есть неработающий муляж! Выясните владельца и выдайте +вариант",
					])
				_:
					return PackedStringArray([
						"Обучение (3/9) [Необязательно]: Подойдите к коробке ТЕЛЕФОНЫ на столе и нажмите E (сдать телефоны)",
						"Кто не сказал Здравствуйте, тот помечен в Excel - ему 30 с можно + Доп. вариант (необязательно)",
					])
		STEP_CATCH_VEYON:
			if not _cheater_triggered:
				return PackedStringArray([
					"Обучение (4/9): ПК учеников загружают Windows -> рабочий стол -> Visual Studio...",
					"Откройте ПК -> Veyon Master (C), чтобы следить за экранами учеников",
				])
			if not pc_open:
				return PackedStringArray([
					"Обучение (4/9): Настя Р. (L3) открыла ChatGPT! Откройте ПК (C или ПКМ)",
					"Зайдите в Veyon Master и сделайте скрин L3 (блокировка экранов убрана - ловим скриншотом!)",
				])
			if app != "cctv":
				return PackedStringArray([
					"Обучение (4/9): Настя Р. (L3) открыла ChatGPT! Откройте Veyon Master",
					"Нажмите на ярлык Veyon на рабочем столе или нижней панели",
				])
			return PackedStringArray([
				"Обучение (4/9): Выберите L3 (Настя Р.) в Veyon и нажмите Скрин -> в GPT",
				"Запись сразу попадёт на Доску почета в Excel",
			])
		STEP_EXTRA_VARIANT:
			if pc_open and app == "excel":
				return PackedStringArray([
					"Обучение (5/9): Нарушение L3 в Excel! Выберите L3 и нажмите + Доп. вариант",
					"Над L3 в классе также горит красный 3D-маркер. Можно закрыть ПК (C) и нажать V у L3",
				])
			return PackedStringArray([
				"Обучение (5/9): Найдите L3 под красным 3D-маркером и нажмите V (или в Excel -> + Доп. вариант)",
				"Красный 3D-маркер подсвечивает учеников с непотраченным нарушением",
			])
		STEP_PHONE_CHEAT:
			var store := get_tree().get_first_node_in_group("evidence_store")
			var l4_ev: int = store.count_for("L4") if store != null else 0
			if pc_open:
				return PackedStringArray([
					"Обучение (6/9): Закройте ПК (C / Esc) и подойдите к парте L4 (Артём Ж.)!",
					"Он опустил голову и прячет телефон под партой (телефон не виден в Veyon)",
				])
			if l4_ev <= _initial_l4_ev:
				return PackedStringArray([
					"Обучение (6/9): Подойдите к L4 (голова опущена, 1 рука на клавиатуре)! Нажмите F для Доски почета",
					"Сначала зафиксируйте списывание с телефона клавишей F",
				])
			return PackedStringArray([
				"Обучение (6/9): Запись сделана! Нажмите V у парты L4, чтобы выдать + Доп. вариант",
				"На Сложном режиме ученики используют даже вторые спрятанные телефоны!",
			])
		STEP_SLEEP_STUDENT:
			return PackedStringArray([
				"Обучение (7/9) [Необязательно]: На C4 уснула ученица! Подойдите к парте C4 и нажмите E, чтобы разбудить",
				"Разбудив на E, вы добавите запись в Доску почета (можно также нажать V для доп. варианта)",
			])
		STEP_LAB_CHECK:
			var dlg := get_tree().get_first_node_in_group("lab_check_dialog")
			var review_open: bool = dlg != null and bool(dlg.get("_review_open"))
			var prompt_open: bool = dlg != null and bool(dlg.get("_prompt_visible"))
			if review_open:
				var cond_ok: bool = bool(dlg.get("_condition_checked"))
				if not cond_ok:
					return PackedStringArray([
						"Обучение (8/9): Нажмите Проверить условие (сверяем код с заданием)",
						"Без проверки условия вопросы ChatGPT и зачёт заблокированы",
					])
				var fails: int = int(dlg.get("_fail_count"))
				if fails < 2:
					return PackedStringArray([
						"Обучение (8/9): Отправьте скрин в ChatGPT и задайте 2 вопроса (он списал - поплывёт!)",
						"При несостыковке в условии можно отправить доделывать или закрыть глаза (если без проколов)",
					])
				return PackedStringArray([
					"Обучение (8/9): Запись на Доске почета! Нажмите + Доп. вариант (не жмите Зачесть!)",
					"Если у ученика есть проколы, на подходе [N] позволяет сразу отказать ему",
				])
			if prompt_open:
				return PackedStringArray([
					"Обучение (8/9): Нажмите Y (Посмотреть работу) для защиты Тимура А. (C2)",
					"Если у ученика нет проколов, отказать кнопкой N нельзя!",
				])
			return PackedStringArray([
				"Обучение (8/9): Тимур А. (C2) идёт к вашему столу на защиту лабораторной...",
				"Закройте ПК (C), если он открыт, и дождитесь запроса [Y / N]",
			])
		STEP_HONOR_BOARD:
			return PackedStringArray([
				"Обучение (9/9): Откройте ПК (C) -> Excel и выберите внизу Лист 2: Доска почета",
				"Там хранится полная таблица всех нарушений и не поздоровавшихся за урок",
			])
		_:
			return PackedStringArray([
				"Обучение пройдено! Нажмите Enter, чтобы начать настоящую пару",
				"На Сложном режиме ищите вторые телефоны под партой. F9 - рестарт, Esc - меню",
			])


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var top_center := CenterContainer.new()
	top_center.anchor_left = 0.0
	top_center.anchor_top = 0.0
	top_center.anchor_right = 1.0
	top_center.anchor_bottom = 0.0
	top_center.offset_top = 8.0
	top_center.offset_bottom = 94.0
	top_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(760.0, 0.0)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style = StyleBoxFlat.new()
	_style.bg_color = Color(0.045, 0.065, 0.09, 0.94)
	_style.border_color = Color(0.32, 0.56, 0.78, 1.0)
	_style.set_border_width_all(2)
	_style.set_corner_radius_all(8)
	_style.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", _style)
	top_center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(vbox)

	_step_lbl = Label.new()
	_step_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_step_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_step_lbl.add_theme_font_size_override("font_size", 14)
	_step_lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	_step_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_step_lbl)

	_hint_lbl = Label.new()
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_lbl.add_theme_font_size_override("font_size", 12)
	_hint_lbl.add_theme_color_override("font_color", Color(0.68, 0.78, 0.88))
	_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_hint_lbl)
