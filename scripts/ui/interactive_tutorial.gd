extends CanvasLayer

## Живое интерактивное обучение по всем основным механикам игры:
## подготовка в Excel, сбор/пересчёт телефонов и штраф за отсутствие приветствия,
## загрузка ПК, Veyon + ChatGPT, 3D-маркер + доп. вариант и защита лабы через GPT.

const StudentStateScript = preload("res://scripts/students/student_state.gd")

const STEP_OPEN_PC: int = 0
const STEP_START_LESSON: int = 1
const STEP_PHONE_BOX: int = 2
const STEP_CATCH_VEYON: int = 3
const STEP_EXTRA_VARIANT: int = 4
const STEP_LAB_CHECK: int = 5
const STEP_DONE: int = 6

var active: bool = false
var _step: int = STEP_OPEN_PC
var _initial_evidence_count: int = 0
var _initial_l3_extras: int = 0
var _boot_timer: float = 0.0
var _cheater_triggered: bool = false
var _lab_signal_connected: bool = false
var _flash_timer: float = 0.0

var _panel: PanelContainer = null
var _style: StyleBoxFlat = null
var _step_lbl: Label = null
var _hint_lbl: Label = null


func _ready() -> void:
	# Выше CCTVOverlay (5) и LabCheckDialog (75), но ниже ResultScreen (100) и fade (110).
	layer = 90
	process_mode = Node.PROCESS_MODE_PAUSABLE
	visible = false
	add_to_group("interactive_tutorial")
	_build_ui()


func start() -> void:
	active = true
	_step = STEP_OPEN_PC
	_boot_timer = 0.0
	_cheater_triggered = false
	_lab_signal_connected = false
	visible = true
	var store := get_tree().get_first_node_in_group("evidence_store")
	_initial_evidence_count = store.entries.size() if store != null else 0
	_initial_l3_extras = _get_l3_extra_count()
	_refresh_text()


func stop() -> void:
	active = false
	visible = false


func _process(delta: float) -> void:
	if not active:
		return

	if _flash_timer > 0.0:
		_flash_timer = maxf(_flash_timer - delta, 0.0)
		if _flash_timer <= 0.0 and _step < STEP_DONE:
			_style.border_color = Color(0.32, 0.56, 0.78, 1.0)

	match _step:
		STEP_OPEN_PC:
			if _is_pc_open():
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
			var b_state: int = int(box.get_box_state()) if box != null and box.has_method("get_box_state") else 0
			if b_state == 4:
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
						_trigger_demo_cheater()
						_flash_banner()
			else:
				_keep_demo_cheater_visible()
			_refresh_text()
			var store := get_tree().get_first_node_in_group("evidence_store")
			if store != null and store.entries.size() > _initial_evidence_count:
				_initial_l3_extras = _get_l3_extra_count()
				_advance_to(STEP_EXTRA_VARIANT)
		STEP_EXTRA_VARIANT:
			_refresh_text()
			if _get_l3_extra_count() > _initial_l3_extras:
				_begin_tutorial_lab_check()
				_advance_to(STEP_LAB_CHECK)
		STEP_LAB_CHECK:
			_refresh_text()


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


func _flash_banner() -> void:
	_flash_timer = 1.0
	if _style != null:
		_style.border_color = Color(0.3, 0.85, 0.48, 1.0)
	var ui_fx := get_node_or_null("/root/UiFx")
	if ui_fx != null and ui_fx.has_method("play_click"):
		ui_fx.play_click()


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
		_advance_to(STEP_DONE)


func _get_l3_extra_count() -> int:
	var manager := get_tree().get_first_node_in_group("student_manager")
	if manager == null:
		return 0
	var st = manager.by_place("L3")
	if st == null:
		return 0
	return (st.extra_variants as Array).size()


func _trigger_demo_cheater() -> void:
	var manager := get_tree().get_first_node_in_group("student_manager")
	if manager == null:
		return
	var st = manager.by_place("L3")
	if st != null:
		if not st.methods.has("gpt"):
			st.methods.append("gpt")
		st.start_cheat("gpt")
		st.state_timer = 60.0


func _keep_demo_cheater_visible() -> void:
	var manager := get_tree().get_first_node_in_group("student_manager")
	if manager == null:
		return
	var st = manager.by_place("L3")
	if st != null and st.state != StudentStateScript.State.CHEAT_GPT:
		st.start_cheat("gpt")
		st.state_timer = 60.0
	elif st != null and st.state_timer < 5.0:
		st.state_timer = 30.0


func _switch_to_normal_game() -> void:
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
		STEP_OPEN_PC:
			return PackedStringArray([
				"Обучение (1/6): Кабинет пуст. Подойдите к столу преподавателя (WASD, Shift - бег) и откройте ПК (C или ПКМ)",
				"Перед началом пары нужно настроить варианты и сложность в Excel (F9 - пропустить обучение)",
			])
		STEP_START_LESSON:
			if not pc_open:
				return PackedStringArray([
					"Обучение (2/6): Откройте ПК преподавателя (C или ПКМ), чтобы подготовить урок",
					"Зайдите в Excel, выберите сложность и нажмите Начать урок",
				])
			if app != "excel":
				return PackedStringArray([
					"Обучение (2/6): На рабочем столе ПК откройте ярлык Excel",
					"На Спокойном часть ПК не грузится, на Сложном у учеников есть вторые телефоны",
				])
			return PackedStringArray([
				"Обучение (2/6): Настройте варианты (или Случайно), сложность и нажмите Начать урок",
				"На Спокойном часть ПК не включится, на Сложном ученики прячут вторые телефоны",
			])
		STEP_PHONE_BOX:
			var box := get_tree().get_first_node_in_group("phone_box")
			var b_state: int = int(box.get_box_state()) if box != null and box.has_method("get_box_state") else 0
			match b_state:
				1:
					return PackedStringArray([
						"Обучение (3/6): Ученики несут телефоны в коробку на столе (можно свободно ходить по классу)",
						"Слушайте приветствия: кто не сказал Здравствуйте, тому первые 30 с доступен + Доп. вариант без улики!",
					])
				2:
					return PackedStringArray([
						"Обучение (3/6): Сбор завершён! Наведите прицел на коробку ТЕЛЕФОНЫ и нажмите E, чтобы пересчитать",
						"Кто-то из учеников мог не сдать телефон. Непоздоровавшимся в первые 30 с можно выдать +вариант без улики!",
					])
				3:
					return PackedStringArray([
						"Обучение (3/6): Телефонов не хватает! Нажмите E на коробке и прикажите досдать под угрозой",
						"Угроза выдать всем по доп. варианту заставит хитрецов донести телефоны",
					])
				_:
					return PackedStringArray([
						"Обучение (3/6): Подойдите к столу, наведите на коробку ТЕЛЕФОНЫ и нажмите E (сдать телефоны)",
						"Слушайте приветствия входящих: кто не сказал Здравствуйте, тому в течение 30 с можно выдать + Доп. вариант без улики!",
					])
		STEP_CATCH_VEYON:
			if not _cheater_triggered:
				return PackedStringArray([
					"Обучение (4/6): Ученики сели и загружают Windows -> рабочий стол -> Visual Studio...",
					"Откройте ПК -> Veyon Master (C), чтобы увидеть загрузку экранов",
				])
			if not pc_open:
				return PackedStringArray([
					"Обучение (4/6): Настя Р. (L3) открыла ChatGPT! Откройте ПК преподавателя (C или ПКМ)",
					"Откройте Veyon Master и сделайте скрин L3 (просто так +вариант не выдать - нужна улика!)",
				])
			if app != "cctv":
				return PackedStringArray([
					"Обучение (4/6): Настя Р. (L3) открыла ChatGPT! Откройте Veyon Master",
					"Нажмите на ярлык Veyon на рабочем столе или на нижней панели",
				])
			return PackedStringArray([
				"Обучение (4/6): Выберите L3 (Настя Р.) в Veyon и нажмите Скрин -> в GPT",
				"Улика попадёт в Excel (без улики + Доп. вариант не выдать, кроме не поздоровавшихся в первые 30 с)",
			])
		STEP_EXTRA_VARIANT:
			if pc_open and app == "excel":
				return PackedStringArray([
					"Обучение (5/6): Улика в строке L3! Выберите L3 в Excel и нажмите + Доп. вариант",
					"Над L3 в классе также горит красный 3D-маркер. Либо закройте ПК (C) и нажмите V у парты L3",
				])
			if pc_open:
				return PackedStringArray([
					"Обучение (5/6): Откройте Excel (или закройте ПК: над L3 горит красный 3D-маркер) и выдайте + Доп. вариант",
					"Красный 3D-маркер подсвечивает учеников с непотраченной уликой, чтобы не искать их по классу",
				])
			return PackedStringArray([
				"Обучение (5/6): Найдите L3 под красным 3D-маркером и нажмите V (или в Excel -> + Доп. вариант)",
				"Доп. вариант сбрасывает списанный прогресс. Красный 3D-маркер пропадёт после выдачи",
			])
		STEP_LAB_CHECK:
			var dlg := get_tree().get_first_node_in_group("lab_check_dialog")
			var review_open: bool = dlg != null and bool(dlg.get("_review_open"))
			var prompt_open: bool = dlg != null and bool(dlg.get("_prompt_visible"))
			if review_open:
				var fails: int = int(dlg.get("_fail_count"))
				if fails < 2:
					return PackedStringArray([
						"Обучение (6/6): Нажмите Отправить скрин в ChatGPT и задайте 2 вопроса ученику (он списал!)",
						"На 2-м провале ответа автоматически запишется улика в Excel",
					])
				return PackedStringArray([
					"Обучение (6/6): Улика получена! Нажмите + Доп. вариант (или Отправить доделывать)",
					"Не жмите Зачесть работу списавшему - в настоящей игре это сразу поражение!",
				])
			if prompt_open:
				var prefix: String = "Закройте ПК (C / Esc) или нажмите " if pc_open else "Нажмите "
				return PackedStringArray([
					"Обучение (6/6): %sY (Посмотреть работу), чтобы проверить лабораторную Тимура А. (C2)" % prefix,
					"N - отправить подождать. Проверьте код через вопросы от ChatGPT!",
				])
			return PackedStringArray([
				"Обучение (6/6): Тимур А. (C2) идёт к вашему столу на защиту лабораторной...",
				"Закройте ПК (C), если он открыт. Скоро появится запрос [Y / N]" if pc_open else "Готовые ученики сами подходят к столу для защиты работы",
			])
		_:
			return PackedStringArray([
				"Обучение пройдено! Нажмите Enter, чтобы начать настоящую пару",
				"На Сложном режиме ищите вторые телефоны под партой (голова опущена, 1 рука на клавиатуре, F - улика). Esc - меню",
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
	_panel.custom_minimum_size = Vector2(740.0, 0.0)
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
