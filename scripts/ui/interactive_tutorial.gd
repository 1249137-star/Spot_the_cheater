extends CanvasLayer

## Полное озвученное интерактивное обучение по всем 10 механикам игры:
## 1) включение ПК (Windows 10), 2) подготовка в Excel,
## 3) приветствия + коробка телефонов + проверка смартфонов и муляжа,
## 4) отправка ЛР в Google Класс (запуск таймера),
## 5) загрузка ПК + Veyon -> ChatGPT (фото на Доску почета),
## 6) красный маркер + доп. вариант, 7) списывание со второго телефона (облачко -> V),
## 8) спящий ученик (облачко Zzz -> E), 9) защита лабы, 10) Лист 2: Доска почета.

const StudentStateScript = preload("res://scripts/students/student_state.gd")

const STEP_POWER_PC: int = 0
const STEP_START_LESSON: int = 1
const STEP_PHONE_BOX: int = 2
const STEP_PUBLISH_LAB: int = 3
const STEP_CATCH_VEYON: int = 4
const STEP_EXTRA_VARIANT: int = 5
const STEP_PHONE_CHEAT: int = 6
const STEP_SLEEP_STUDENT: int = 7
const STEP_LAB_CHECK: int = 8
const STEP_HONOR_BOARD: int = 9
const STEP_DONE: int = 10

var active: bool = false
var _step: int = STEP_POWER_PC
var _initial_evidence_count: int = 0
var _initial_l3_extras: int = 0
var _initial_l4_extras: int = 0
var _boot_timer: float = 0.0
var _cheater_triggered: bool = false
var _lab_signal_connected: bool = false
var _flash_timer: float = 0.0
var _switching_game: bool = false

var _panel: PanelContainer = null
var _style: StyleBoxFlat = null
var _step_lbl: Label = null
var _hint_lbl: Label = null
var _start_game_btn: Button = null


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	add_to_group("interactive_tutorial")
	_build_ui()


func start() -> void:
	active = true
	_switching_game = false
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
			var culprit_busy: bool = box != null and bool(box.get("_culprit_scene_active"))
			if insp_done and not insp_open and not culprit_busy:
				_advance_to(STEP_PUBLISH_LAB)
		STEP_PUBLISH_LAB:
			_refresh_text()
			var session := get_tree().get_first_node_in_group("game_session")
			if session != null and bool(session.get("lab_published")):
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
				_initial_l4_extras = _get_extra_count("L4")
				_trigger_demo_cheat("L4", "phone")
				_advance_to(STEP_PHONE_CHEAT)
		STEP_PHONE_CHEAT:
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
				var board_opened: bool = false
				var ov_pc: Node = _get_overlay_desktop()
				if ov_pc != null and ov_pc.has_method("get_excel_sheet") and int(ov_pc.get_excel_sheet()) == 1:
					board_opened = true
				if not board_opened:
					for pc in get_tree().get_nodes_in_group("pc_desktop"):
						if pc != null and pc.has_method("get_excel_sheet") and int(pc.get_excel_sheet()) == 1:
							board_opened = true
							break
				if board_opened:
					_advance_to(STEP_DONE)


func _input(event: InputEvent) -> void:
	if not active or _switching_game:
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return

	var key_ev := event as InputEventKey
	var is_enter: bool = (
			key_ev.keycode == KEY_ENTER
		or key_ev.keycode == KEY_KP_ENTER
		or key_ev.physical_keycode == KEY_ENTER
		or key_ev.physical_keycode == KEY_KP_ENTER
		or (event.is_action_pressed("ui_accept") and key_ev.keycode != KEY_SPACE and key_ev.physical_keycode != KEY_SPACE)
	)
	if key_ev.physical_keycode == KEY_F9 or key_ev.keycode == KEY_F9:
		_switch_to_normal_game()
		get_viewport().set_input_as_handled()
	elif _step == STEP_DONE and is_enter:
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
	if _switching_game:
		return
	_switching_game = true
	active = false
	var vm := get_tree().get_first_node_in_group("voice_manager")
	if vm != null and vm.has_method("stop_channel"):
		vm.stop_channel("tutorial")
	var overlay := get_tree().get_first_node_in_group("cctv_overlay")
	if overlay != null and bool(overlay.get("is_open")) and overlay.has_method("close"):
		overlay.close()
	var bus := get_node_or_null("/root/Bus")
	if bus != null:
		bus.start_in_tutorial = false
	get_tree().paused = false
	var ui_fx := get_node_or_null("/root/UiFx")
	if ui_fx != null and ui_fx.has_method("fade_to_scene"):
		ui_fx.fade_to_scene("res://scenes/game/game.tscn")
	else:
		get_tree().change_scene_to_file("res://scenes/game/game.tscn")


func _is_pc_open() -> bool:
	var overlay := get_tree().get_first_node_in_group("cctv_overlay")
	return overlay != null and bool(overlay.get("is_open"))


func _get_overlay_desktop() -> Node:
	var overlay := get_tree().get_first_node_in_group("cctv_overlay")
	if overlay != null:
		var ov_pc: Node = overlay.get("desktop") as Node
		if ov_pc != null:
			return ov_pc
	return get_tree().get_first_node_in_group("pc_desktop")


func _get_pc_active_app() -> String:
	var pc := _get_overlay_desktop()
	if pc == null:
		return ""
	return str(pc.get("active_app"))


func _refresh_text() -> void:
	var pair := _compute_step_texts()
	if _step_lbl.text != pair[0]:
		_step_lbl.text = pair[0]
	if _hint_lbl.text != pair[1]:
		_hint_lbl.text = pair[1]
	if _start_game_btn != null:
		_start_game_btn.visible = (_step == STEP_DONE)
		if _panel != null:
			_panel.mouse_filter = Control.MOUSE_FILTER_STOP if _step == STEP_DONE else Control.MOUSE_FILTER_IGNORE


func _compute_step_texts() -> PackedStringArray:
	var pc_open := _is_pc_open()
	var app := _get_pc_active_app() if pc_open else ""

	match _step:
		STEP_POWER_PC:
			if pc_open:
				return PackedStringArray([
					"Обучение (1/10): Нажмите Включить ПК и дождитесь загрузки Windows 10",
					"Монитор выключен до начала пары (F9 - пропустить обучение)",
				])
			return PackedStringArray([
				"Обучение (1/10): Вы у двери. Подойдите к столу преподавателя (WASD), откройте ПК (C / ПКМ) и включите его",
				"Перед приходом учеников нужно включить свой ПК и настроить Excel (F9 - пропустить)",
			])
		STEP_START_LESSON:
			if not pc_open:
				return PackedStringArray([
					"Обучение (2/10): Откройте ПК (C или ПКМ), чтобы подготовить урок",
					"Зайдите в Excel, настройте варианты и сложность, затем Начать урок",
				])
			if app != "excel":
				return PackedStringArray([
					"Обучение (2/10): На рабочем столе ПК откройте ярлык Excel",
					"На Спокойном часть ПК остаётся выключенной (чёрный экран), на Сложном есть вторые телефоны",
				])
			return PackedStringArray([
				"Обучение (2/10): Настройте варианты (или Случайно), сложность и нажмите Начать урок",
				"На Спокойном часть ПК не включится, на Сложном ученики прячут вторые телефоны",
			])
		STEP_PHONE_BOX:
			var box := get_tree().get_first_node_in_group("phone_box")
			var b_state: int = int(box.get_box_state()) if box != null and box.has_method("get_box_state") else 0
			var insp_open: bool = box != null and box.has_method("is_inspect_open") and bool(box.is_inspect_open())
			if insp_open:
				return PackedStringArray([
					"Обучение (3/10) [Необязательно]: Возьмите телефон в руку и нажмите питание (ЛКМ / Пробел)",
					"Рабочий вернётся в коробку сам; на муляже нажмите Спросить: Чей это телефон?",
				])
			match b_state:
				1:
					return PackedStringArray([
						"Обучение (3/10) [Необязательно]: Ученики несут телефоны в коробку (можно свободно ходить)",
						"Не сказавшие Здравствуйте отмечены в Excel - им 30 с можно поставить +вариант на V (необязательно)",
					])
				2:
					return PackedStringArray([
						"Обучение (3/10) [Необязательно]: Наведите прицел на коробку ТЕЛЕФОНЫ и нажмите E - пересчитать",
						"Не поздоровавшиеся уже помечены в Доске почета Excel (штраф 30 с - необязательно)",
					])
				3:
					return PackedStringArray([
						"Обучение (3/10) [Необязательно]: Телефонов меньше 15! Нажмите E на коробке и прикажите досдать",
						"Угроза всем выдать доп. вариант заставит сдать телефоны",
					])
				4:
					return PackedStringArray([
						"Обучение (3/10) [Необязательно]: Нажмите E на коробке - берите телефоны в руки и включайте экран",
						"Если попался муляж, спросите чей он - муляж отложим на стол, а нарушителя отметим в Excel",
					])
				5:
					return PackedStringArray([
						"Обучение (3/10): Дождитесь, пока виновник с муляжом принесёт настоящий телефон (и выдайте ему V при желании)",
						"Закройте окно проверки телефонов (Esc), если оно открыто",
					])
				_:
					return PackedStringArray([
						"Обучение (3/10) [Необязательно]: Подойдите к коробке ТЕЛЕФОНЫ на столе и нажмите E (сдать телефоны)",
						"Кто не сказал Здравствуйте, помечен в Excel - можно сразу поставить +вариант (необязательно)",
					])
		STEP_PUBLISH_LAB:
			if not pc_open:
				return PackedStringArray([
					"Обучение (4/10): Откройте ПК (C или ПКМ), чтобы отправить лабораторную работу группе",
					"Таймер пары запустится только после отправки задания в Google Класс!",
				])
			if app != "google":
				return PackedStringArray([
					"Обучение (4/10): Откройте приложение Google (Google Класс) на рабочем столе",
					"Без выдачи ЛР № 23 (шаблоны) в Google Классе отсчёт пары не начнётся",
				])
			return PackedStringArray([
				"Обучение (4/10): Нажмите Отправить лабораторную в Google Классе справа",
				"После проверки всех 15 телефонов задание можно выдать, и время пары пойдёт",
			])
		STEP_CATCH_VEYON:
			if not _cheater_triggered:
				return PackedStringArray([
					"Обучение (5/10): ПК учеников загружают Windows 10 -> рабочий стол -> Visual Studio...",
					"Откройте ПК -> Veyon Master (C), чтобы следить за экранами учеников",
				])
			if not pc_open:
				return PackedStringArray([
					"Обучение (5/10): Настя Р. (L3) открыла ChatGPT! Откройте ПК (C или ПКМ)",
					"Зайдите в Veyon Master и отправьте скрин L3 в GPT (блокировка экранов убрана!)",
				])
			if app != "cctv":
				return PackedStringArray([
					"Обучение (5/10): Настя Р. (L3) открыла ChatGPT! Откройте Veyon Master",
					"Нажмите на ярлык Veyon на рабочем столе или нижней панели",
				])
			return PackedStringArray([
				"Обучение (5/10): Выберите L3 (Настя Р.) в Veyon и нажмите Скрин -> в GPT",
				"Скриншот ChatGPT сохранится прямо на Доску почета в Excel!",
			])
		STEP_EXTRA_VARIANT:
			if pc_open and app == "excel":
				return PackedStringArray([
					"Обучение (6/10): Нарушение L3 в Excel! Выберите L3 и нажмите + Доп. вариант",
					"Над L3 в классе также горит красный 3D-маркер. Можно закрыть ПК (C) и нажать V у L3",
				])
			return PackedStringArray([
				"Обучение (6/10): Найдите L3 под красным 3D-маркером и нажмите V (или в Excel -> + Доп. вариант)",
				"Мы ставим +варианты вручную - на Доску почета нарушения пишутся автоматически",
			])
		STEP_PHONE_CHEAT:
			if pc_open:
				return PackedStringArray([
					"Обучение (7/10): Закройте ПК (C / Esc) и посмотрите на парту L4 (Артём Ж.)!",
					"Над головой появилось комикс-облачко с телефоном, ученик списывает со второго телефона",
				])
			return PackedStringArray([
				"Обучение (7/10): Подойдите к L4 (облачко с телефоном над головой) и сразу нажмите V (+ вариант)!",
				"По телефону в руке можно сразу поставить +вариант, запись попадёт на Доску почета",
			])
		STEP_SLEEP_STUDENT:
			return PackedStringArray([
				"Обучение (8/10) [Необязательно]: На C4 уснула ученица (облачко Zzz)! Подойдите и нажмите E, чтобы разбудить",
				"Разбудив на E, вы отметите её на Доске почета (затем можно выдать +вариант на V)",
			])
		STEP_LAB_CHECK:
			var dlg := get_tree().get_first_node_in_group("lab_check_dialog")
			var review_open: bool = dlg != null and bool(dlg.get("_review_open"))
			var prompt_open: bool = dlg != null and bool(dlg.get("_prompt_visible"))
			if review_open:
				var cond_ok: bool = bool(dlg.get("_condition_checked"))
				if not cond_ok:
					return PackedStringArray([
						"Обучение (9/10): Нажмите Проверить условие (сверяем код с заданием)",
						"Без проверки условия вопросы ChatGPT и зачёт заблокированы",
					])
				var fails: int = int(dlg.get("_fail_count"))
				if fails < 2:
					return PackedStringArray([
						"Обучение (9/10): Отправьте скрин в ChatGPT и задайте 2 вопроса (он списал - поплывёт!)",
						"При несостыковке в условии можно отправить доделывать или закрыть глаза (если без проколов)",
					])
				return PackedStringArray([
					"Обучение (9/10): Нажмите + Доп. вариант (не жмите Зачесть списанную работу!)",
					"Если у ученика есть проколы, на подходе [N] позволяет сразу отказать ему",
				])
			if prompt_open:
				return PackedStringArray([
					"Обучение (9/10): Нажмите Y (Посмотреть работу) для защиты Тимура А. (C2)",
					"Если у ученика нет проколов, отказать кнопкой N нельзя!",
				])
			return PackedStringArray([
				"Обучение (9/10): Тимур А. (C2) идёт к вашему столу на защиту лабораторной...",
				"Закройте ПК (C), если он открыт, и дождитесь запроса [Y / N]",
			])
		STEP_HONOR_BOARD:
			return PackedStringArray([
				"Обучение (10/10): Откройте ПК (C) -> Excel и выберите внизу Лист 2: Доска почета",
				"Там видны все нарушения за пару, а по списавшим в ChatGPT открывается скриншот!",
			])
		_:
			return PackedStringArray([
				"Обучение пройдено! Нажмите Enter, чтобы начать настоящую пару",
				"Не забудьте в настоящей паре: включить ПК -> начать в Excel -> телефоны -> Google -> пара!",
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
	top_center.offset_bottom = 136.0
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
	vbox.add_theme_constant_override("separation", 6)
	vbox.mouse_filter = Control.MOUSE_FILTER_PASS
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

	_start_game_btn = Button.new()
	_start_game_btn.text = "Начать основную пару (Enter)"
	_start_game_btn.custom_minimum_size = Vector2(260.0, 32.0)
	_start_game_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_start_game_btn.focus_mode = Control.FOCUS_NONE
	_start_game_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_start_game_btn.visible = false
	var b_st := StyleBoxFlat.new()
	b_st.bg_color = Color(0.14, 0.56, 0.30, 1.0)
	b_st.set_corner_radius_all(6)
	b_st.content_margin_left = 14.0
	b_st.content_margin_right = 14.0
	_start_game_btn.add_theme_stylebox_override("normal", b_st)
	_start_game_btn.add_theme_color_override("font_color", Color.WHITE)
	_start_game_btn.pressed.connect(_switch_to_normal_game)
	vbox.add_child(_start_game_btn)
