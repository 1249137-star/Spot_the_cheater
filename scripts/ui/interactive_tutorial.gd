extends CanvasLayer

## Полное озвученное интерактивное обучение по всем ключевым механикам игры:
## 1) включение ПК, 2) подготовка и выбор сложности в Excel,
## 3) приветствия + коробка телефонов и муляж,
## 4) отправка ЛР в Google Класс (запуск таймера),
## 5) загрузка ПК + Veyon -> ChatGPT (фиксация нарушения),
## 6) выдача доп. варианта [V], 7) второй телефон под партой [V],
## 8) спящий ученик [E] + помощь ученику с поднятой рукой [E],
## 9) защита лабы у стола, 10) Лист 2: Доска почета.

const StudentStateScript = preload("res://scripts/students/student_state.gd")
const SaveServiceScript = preload("res://scripts/core/save_service.gd")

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
var _initial_valid_evidence: int = 0
var _last_entries_count: int = 0
var _wrong_shot_hint: bool = false
var _cheat_target_place: String = "L2"
var _initial_l2_extras: int = 0
var _initial_l4_extras: int = 0
var _boot_timer: float = 0.0
var _cheater_triggered: bool = false
var _question_demo_active: bool = false
var _lab_signal_connected: bool = false
var _flash_timer: float = 0.0
var _switching_game: bool = false

var _panel: PanelContainer = null
var _style: StyleBoxFlat = null
var _step_lbl: Label = null
var _hint_lbl: Label = null
var _start_game_btn: Button = null


# --- Жизненный цикл обучения ---
func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	add_to_group("interactive_tutorial")
	_build_ui()


## Запускает пошаговое обучение с первого шага и включает подсказки.
func start() -> void:
	active = true
	_switching_game = false
	_step = STEP_POWER_PC
	_boot_timer = 0.0
	_cheater_triggered = false
	_question_demo_active = false
	_lab_signal_connected = false
	visible = true
	var store := get_tree().get_first_node_in_group("evidence_store")
	_initial_evidence_count = store.entries.size() if store != null else 0
	_initial_valid_evidence = _count_valid_evidence(store)
	_last_entries_count = _initial_evidence_count
	_wrong_shot_hint = false
	_cheat_target_place = "L2"
	_initial_l2_extras = _get_extra_count("L2")
	_refresh_text()
	_play_step_voice()


## Останавливает обучение и скрывает панель подсказок.
func stop() -> void:
	active = false
	visible = false
	var vm := get_tree().get_first_node_in_group("voice_manager")
	if vm != null and vm.has_method("stop_channel"):
		vm.stop_channel("tutorial")


# --- Основной цикл шагов ---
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
				_initial_valid_evidence = _count_valid_evidence(store)
				_last_entries_count = _initial_evidence_count
				_wrong_shot_hint = false
				_boot_timer = 0.0
				_cheater_triggered = false
				_advance_to(STEP_CATCH_VEYON)
		STEP_CATCH_VEYON:
			if not _cheater_triggered:
				var sim := get_tree().get_first_node_in_group("student_screens_sim")
				var l2_ready: bool = sim != null and sim.has_method("is_in_ide") and bool(sim.is_in_ide("L2"))
				if l2_ready:
					_boot_timer += delta
					if _boot_timer >= 0.8:
						_cheater_triggered = true
						_trigger_demo_cheat("L2", "gpt")
						_flash_banner()
			else:
				_keep_demo_cheat("L2", "gpt", StudentStateScript.State.CHEAT_GPT)
			var store := get_tree().get_first_node_in_group("evidence_store")
			if store != null and store.entries.size() > _last_entries_count:
				_last_entries_count = store.entries.size()
				var valid_cnt := _count_valid_evidence(store)
				if valid_cnt > _initial_valid_evidence:
					_wrong_shot_hint = false
					var last_entry: Dictionary = store.entries[store.entries.size() - 1]
					var ev_place := str(last_entry.get("student_id", "L2"))
					_cheat_target_place = ev_place if not ev_place.is_empty() else "L2"
					_initial_l2_extras = _get_extra_count(_cheat_target_place)
					_advance_to(STEP_EXTRA_VARIANT)
				else:
					_wrong_shot_hint = true
					if _style != null:
						_style.border_color = Color(0.95, 0.52, 0.18, 1.0)
						_flash_timer = 1.6
			_refresh_text()
		STEP_EXTRA_VARIANT:
			_refresh_text()
			if _get_extra_count(_cheat_target_place) > _initial_l2_extras:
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
			var session := get_tree().get_first_node_in_group("game_session")
			var qs = session.get("question_service") if session != null else null
			if not _question_demo_active:
				var st = manager.by_place("C4") if manager != null else null
				if st != null and int(st.state) != StudentStateScript.State.SLEEP:
					var r2 = manager.by_place("R2") if manager != null else null
					if qs != null and r2 != null:
						r2.state = StudentStateScript.State.WORK
						qs.raise_question(r2, 0)
						_question_demo_active = true
						_flash_banner()
						_refresh_text()
					else:
						_begin_tutorial_lab_check()
						_advance_to(STEP_LAB_CHECK)
			else:
				if qs == null or not bool(qs.call("has_question", "R2")):
					_question_demo_active = false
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


# --- Управление шагами и подсказками ---
## Переводит обучение на шаг next_step и обновляет тексты.
func _advance_to(next_step: int) -> void:
	_step = next_step
	if _step == STEP_DONE:
		var sd: Dictionary = SaveServiceScript.record_difficulty_win(SaveServiceScript.load_data(), "tutorial")
		SaveServiceScript.save_data(sd)
	_flash_banner()
	_refresh_text()
	_play_step_voice()


func _flash_banner() -> void:
	_flash_timer = 1.0
	if _style != null:
		_style.border_color = Color(0.3, 0.85, 0.48, 1.0)
	if UiFx != null:
		UiFx.play_click()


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


func _count_valid_evidence(store) -> int:
	if store == null:
		return 0
	var cnt := 0
	for e in store.entries:
		if bool(e.get("valid", true)):
			cnt += 1
	return cnt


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
	if UiFx != null:
		UiFx.fade_to_scene("res://scenes/game/game.tscn")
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


# --- Тексты шагов ---
## Формирует заголовок и подсказку для текущего шага обучения.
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
					"Зайдите в Excel, выберите сложность и нажмите Начать урок",
				])
			if app != "excel":
				return PackedStringArray([
					"Обучение (2/10): На рабочем столе ПК откройте ярлык Excel",
					"Сложность задаёт число читеров, темп списывания и скрытые телефоны",
				])
			return PackedStringArray([
				"Обучение (2/10): Выберите сложность (Спокойно / Обычно / Жёстко), настройте варианты и нажмите Начать урок",
				"Можно перемешать варианты кнопкой Случайно или оставить по умолчанию",
			])
		STEP_PHONE_BOX:
			var box := get_tree().get_first_node_in_group("phone_box")
			var b_state: int = int(box.get_box_state()) if box != null and box.has_method("get_box_state") else 0
			var insp_open: bool = box != null and box.has_method("is_inspect_open") and bool(box.is_inspect_open())
			if insp_open:
				return PackedStringArray([
					"Обучение (3/10): Возьмите телефон в руку, выключите режим полёта и проверьте питание (ЛКМ / Пробел)",
					"Если на экране Нет SIM (муляж), нажмите Спросить чей это телефон и дождитесь замены",
				])
			match b_state:
				1:
					return PackedStringArray([
						"Обучение (3/10): Ученики несут телефоны в коробку (можно свободно ходить)",
						"Наведите прицел на коробку ТЕЛЕФОНЫ и дождитесь пересчёта после сдачи",
					])
				2:
					return PackedStringArray([
						"Обучение (3/10): Наведите прицел на коробку ТЕЛЕФОНЫ и нажмите E - пересчитать",
						"Если кто-то не сдал телефон, коробка сразу предупредит об этом",
					])
				3:
					return PackedStringArray([
						"Обучение (3/10): Телефонов не хватает! Нажмите E на коробке и прикажите досдать",
						"Угроза всем выдать доп. вариант заставит сдать спрятанные смартфоны",
					])
				4:
					return PackedStringArray([
						"Обучение (3/10): Нажмите E на коробке - осмотрите телефоны на муляжи и режим полёта",
						"При обнаружении муляжа спросите чей он и оставьте его лежать на своём столе",
					])
				5:
					return PackedStringArray([
						"Обучение (3/10): Дождитесь, пока виновник с муляжом принесёт настоящий телефон",
						"Закройте окно проверки телефонов (Esc), если оно ещё открыто",
					])
				_:
					return PackedStringArray([
						"Обучение (3/10): Подойдите к коробке ТЕЛЕФОНЫ на столе и нажмите E (сдать телефоны)",
						"Проверьте все устройства до запуска лабораторной работы в Google Классе",
					])
		STEP_PUBLISH_LAB:
			if not pc_open:
				return PackedStringArray([
					"Обучение (4/10): Откройте ПК (C или ПКМ), чтобы отправить ЛР в Google Класс",
					"Таймер пары и инструменты преподавателя включатся только после отправки задания!",
				])
			if app != "google":
				return PackedStringArray([
					"Обучение (4/10): Откройте приложение Google (Google Класс) на рабочем столе",
					"Без выдачи ЛР № 23 (шаблоны) в Google Классе отсчёт пары не начнётся",
				])
			return PackedStringArray([
				"Обучение (4/10): Нажмите Отправить лабораторную в Google Классе справа",
				"После проверки всех телефонов задание выдаётся группе и запускает таймер",
			])
		STEP_CATCH_VEYON:
			if _wrong_shot_hint:
				return PackedStringArray([
					"Обучение (5/10): На этом скриншоте нарушений нет! Вернитесь в Veyon и выберите L2 (Дима С.)",
					"Дима С. (L2) сейчас открыл ChatGPT — нажмите на его экран и сделайте Скрин -> в GPT",
				])
			if not _cheater_triggered:
				return PackedStringArray([
					"Обучение (5/10): ПК учеников загружаются... Откройте ПК -> Veyon Master (C)",
					"Microsoft Learn и консоль отладки разрешены, а ChatGPT, Google и Classroom это нарушения",
				])
			if not pc_open:
				return PackedStringArray([
					"Обучение (5/10): Дима С. (L2) открыл ChatGPT! Откройте ПК (C или ПКМ)",
					"Различайте честную документацию Microsoft и ChatGPT: ложный скрин снижает Доверие",
				])
			if app != "cctv":
				return PackedStringArray([
					"Обучение (5/10): Дима С. (L2) открыл ChatGPT! Откройте Veyon Master",
					"Нажмите на ярлык Veyon на рабочем столе или нижней панели задач",
				])
			return PackedStringArray([
				"Обучение (5/10): Выберите L2 (Дима С.) в Veyon и нажмите Скрин -> в GPT",
				"Улика попадёт на Доску почета; за Microsoft Learn и консоль наказывать нельзя",
			])
		STEP_EXTRA_VARIANT:
			if pc_open and app == "excel":
				return PackedStringArray([
					"Обучение (6/10): Нарушение %s в Excel! Выберите %s и нажмите + Доп. вариант" % [_cheat_target_place, _cheat_target_place],
					"У парты доступны: [3] Обыскать парту и [V] +вариант. Ложные обыски роняют Доверие!",
				])
			return PackedStringArray([
				"Обучение (6/10): Найдите %s под красным маркером и нажмите V (или в Excel -> + Доп. вариант)" % _cheat_target_place,
				"Доверие класса (1..10, старт 7): победа при > 5, на 1 - проигрыш; помощь [E] и поимки его растят",
			])
		STEP_PHONE_CHEAT:
			if pc_open:
				return PackedStringArray([
					"Обучение (7/10): Закройте ПК (C / Esc) и посмотрите на парту L4 (Артём Ж.)!",
					"Второй телефон под партой не виден в Veyon - нужно обходить класс пешком",
				])
			return PackedStringArray([
				"Обучение (7/10): Подойдите к L4 (облачко с телефоном) и нажмите [3] Обыскать парту или [V] +вариант",
				"Серия верных поимок и изъятие скрытых телефонов повышают Доверие класса и дают комбо-бонусы",
			])
		STEP_SLEEP_STUDENT:
			if _question_demo_active:
				return PackedStringArray([
					"Обучение (8/10): Ученик R2 (Кирилл П.) поднял руку и просит помощи! Подойдите и нажмите E",
					"Простая подсказка по [E] сразу поднимает Доверие (+1) и успокаивает ученика",
				])
			return PackedStringArray([
				"Обучение (8/10): На C4 уснула ученица (облачко Zzz)! Подойдите и нажмите E, чтобы разбудить",
				"Разбудив на E, вы зафиксируете нарушение на Доске почета; затем появится ученик с вопросом",
			])
		STEP_LAB_CHECK:
			var dlg := get_tree().get_first_node_in_group("lab_check_dialog")
			var review_open: bool = dlg != null and bool(dlg.get("_review_open"))
			var prompt_open: bool = dlg != null and bool(dlg.get("_prompt_visible"))
			if review_open:
				var cond_ok: bool = bool(dlg.get("_condition_checked"))
				if not cond_ok:
					return PackedStringArray([
						"Обучение (9/10): Нажмите слева «Проверить код через ИИ (по условию ли)»!",
						"ИИ проверит, решает ли программа нужный вариант и есть ли подозрение на списание",
					])
				var fails: int = int(dlg.get("_fail_count"))
				if fails < 2:
					return PackedStringArray([
						"Обучение (9/10): Задайте ученику 3 вопроса на завал справа и следите за шкалой подозрения!",
						"Честный студент отвечает уверенно, а читер начинает путаться и сыпется на деталях",
					])
				return PackedStringArray([
					"Обучение (9/10): Подозрение зашкаливает - нажмите Отправить доделывать (или +Доп. вариант)!",
					"Разоблачение читера на защите сохраняет Доверие класса и даёт серию поимок",
				])
			if prompt_open:
				return PackedStringArray([
					"Обучение (9/10): Нажмите Y (Проверить работу) для защиты Тимура А. (C2)",
					"Доверие падает, если безосновательно отказывать [N], когда проколов у ученика ещё нет",
				])
			return PackedStringArray([
				"Обучение (9/10): Тимур А. (C2) идёт к вашему столу на защиту лабораторной...",
				"Закройте ПК (C), если он открыт, и дождитесь запроса [Y / N]",
			])
		STEP_HONOR_BOARD:
			return PackedStringArray([
				"Обучение (10/10): Откройте ПК (C) -> Excel и выберите Лист 2: Доска почета",
				"Там собираются все зафиксированные нарушения; после конца пары на ПК откроются итоги",
			])
		_:
			return PackedStringArray([
				"Обучение пройдено! Нажмите Enter, чтобы начать основную пару",
				"В Магазине на ПК теперь открыта «Рыбалка 2D»! Цикл: ПК -> Excel -> Телефоны -> Google -> обход",
			])


# --- Сборка интерфейса ---
## Создаёт панель подсказок и кнопки управления обучением.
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
