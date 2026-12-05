extends CanvasLayer

## Экран итогов пары:
## и победа, и поражение показываются в виде итоговой ведомости Excel (по данным наблюдения с камер),
## а в правом нижнем углу появляется кликабельное уведомление с письмом от Администрации колледжа.

const EX_GREEN := Color(0.129, 0.451, 0.275)
const EX_RED := Color(0.545, 0.118, 0.118)
const EX_RIBBON := Color(0.953, 0.949, 0.945)
const EX_GRID := Color(0.82, 0.84, 0.86)
const EX_HEAD_BG := Color(0.92, 0.93, 0.95)
const EX_TEXT := Color(0.12, 0.13, 0.15)

var _excel_panel: PanelContainer = null
var _excel_style: StyleBoxFlat = null
var _top_bar_style: StyleBoxFlat = null
var _title_lbl: Label = null
var _badge_lbl: Label = null
var _excel_formula_lbl: Label = null
var _excel_grid: GridContainer = null
var _excel_footer_lbl: Label = null

var _notif_panel: PanelContainer = null
var _notif_accent: ColorRect = null
var _notif_title_lbl: Label = null
var _notif_preview_lbl: Label = null

var _letter_dim: ColorRect = null
var _letter_panel: PanelContainer = null
var _letter_style: StyleBoxFlat = null
var _letter_title_lbl: Label = null
var _letter_body_lbl: Label = null
var _letter_tips_box: VBoxContainer = null
var _letter_tips_lbl: Label = null


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()


func show_result(result: Dictionary) -> void:
	var is_win := bool(result.get("win", false))
	var time_left := float(result.get("time_left", 0.0))
	var honest_cnt := int(result.get("honest_submissions", 0))
	var attempts := int(result.get("cheat_attempts", 0))
	var caught := int(result.get("caught_count", 0))
	var evidences := int(result.get("evidence_count", 0))
	var trust := int(result.get("trust", 70))
	var seed_val := int(result.get("seed", 1))
	var culprit_name := str(result.get("culprit_name", ""))
	var culprit_place := str(result.get("culprit_place", "?"))
	if culprit_name.is_empty():
		culprit_name = culprit_place
	var method_title := _method_title(str(result.get("culprit_method", "")))
	var where_teacher := "за компьютером (Veyon / ПК)" if bool(result.get("teacher_at_pc", false)) else "обходил класс"

	if is_win:
		_excel_style.border_color = EX_GREEN
		_top_bar_style.bg_color = EX_GREEN
		_title_lbl.text = "Ведомость группы ПО-2409 - Итоги пары.xlsx - Excel"
		_badge_lbl.text = "ПОБЕДА - НИКТО НЕ СПИСАЛ"
		_badge_lbl.add_theme_color_override("font_color", Color(0.82, 1.0, 0.86))
		_excel_formula_lbl.text = "A17   |   fx   =ИТОГ(\"Наблюдение с камер: чисто | Сдали %d/15 | Поймано: %d | Доверие: %d/100\")" % [
			honest_cnt, caught, trust
		]
	else:
		_excel_style.border_color = EX_RED
		_top_bar_style.bg_color = EX_RED
		_title_lbl.text = "Ведомость группы ПО-2409 - Итоги пары (АКТ).xlsx - Excel"
		_badge_lbl.text = "ПОРАЖЕНИЕ - ЗАФИКСИРОВАНО СПИСАНИЕ"
		_badge_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.84))
		_excel_formula_lbl.text = "A17   |   fx   =ОШИБКА(\"Списал: %s (%s) | Метод: %s | Оставалось: %s\")" % [
			culprit_name, culprit_place, method_title, _format_time(time_left)
		]

	_excel_footer_lbl.text = "Попыток: %d   |   Поймано: %d   |   Улик: %d   |   Доверие: %d/100   |   Seed: %d" % [
		attempts, caught, evidences, trust, seed_val
	]
	var rows: Array = result.get("students_summary", [])
	_fill_excel_grid(rows)

	_prepare_notification_and_letter(
		is_win, culprit_name, culprit_place, method_title,
		time_left, where_teacher, honest_cnt, caught, result.get("tips", [])
	)

	visible = true
	_letter_dim.visible = false
	_letter_panel.visible = false
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_show_notification()


func _prepare_notification_and_letter(
	is_win: bool,
	culprit_name: String,
	culprit_place: String,
	method_title: String,
	time_left: float,
	where_teacher: String,
	honest_cnt: int,
	caught: int,
	tips: Array
) -> void:
	if is_win:
		_notif_accent.color = Color(0.22, 0.78, 0.42)
		_notif_title_lbl.text = "Администрация колледжа"
		_notif_preview_lbl.text = "Новое письмо: Отличная работа! Мы наблюдали по камерам. Нажмите, чтобы прочитать."

		_letter_style.border_color = Color(0.24, 0.76, 0.44, 1.0)
		_letter_title_lbl.text = "БЛАГОДАРНОСТЬ ОТ АДМИНИСТРАЦИИ КОЛЛЕДЖА"
		_letter_title_lbl.add_theme_color_override("font_color", Color(0.45, 0.94, 0.62))
		_letter_body_lbl.text = "Уважаемый преподаватель!\n\nАдминистрация колледжа наблюдала за ходом вашей пары и за работой студентов по камерам в аудитории.\n\nХорошая работа! Вы провели занятие уверенно, вовремя пресекли нарушения (%d поймано) и не допустили ни одной списанной сдачи (честных сдач: %d из 15).\n\nМы в вас не сомневались. Ведомость утверждена без замечаний!" % [
			caught, honest_cnt
		]
		_letter_tips_box.visible = false
	else:
		_notif_accent.color = Color(0.88, 0.25, 0.25)
		_notif_title_lbl.text = "Администрация колледжа (ВАЖНО)"
		_notif_preview_lbl.text = "Срочное сообщение: зафиксировано списание по камерам. Нажмите, чтобы открыть приказ."

		_letter_style.border_color = Color(0.86, 0.28, 0.28, 1.0)
		_letter_title_lbl.text = "УВЕДОМЛЕНИЕ ОТ АДМИНИСТРАЦИИ КОЛЛЕДЖА"
		_letter_title_lbl.add_theme_color_override("font_color", Color(0.98, 0.46, 0.46))
		_letter_body_lbl.text = "Уважаемый преподаватель!\n\nАдминистрация колледжа наблюдала за вашей работой и за аудиторией по камерам видеонаблюдения.\n\nПо камерам зафиксирован факт сдачи списанной работы студентом %s (%s) за %s до конца пары (метод: %s, преподаватель в этот момент: %s).\n\nЭто плохая работа по подготовке и контролю студентов. Вы не доказали свою компетентность на занятии. По приказу директора принято решение о вашем увольнении." % [
			culprit_name, culprit_place, _format_time(time_left), method_title, where_teacher
		]
		if not tips.is_empty():
			var lines := PackedStringArray()
			for i in range(tips.size()):
				lines.append("%d. %s" % [i + 1, str(tips[i])])
			_letter_tips_lbl.text = "\n".join(lines)
			_letter_tips_box.visible = true
		else:
			_letter_tips_box.visible = false


func _show_notification() -> void:
	_notif_panel.visible = true
	_notif_panel.modulate.a = 0.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_notif_panel, "modulate:a", 1.0, 0.28)
	var ui_fx := get_node_or_null("/root/UiFx")
	if ui_fx != null and ui_fx.has_method("play_click"):
		ui_fx.play_click()


func _open_letter() -> void:
	_notif_panel.visible = false
	_letter_dim.visible = true
	_letter_panel.visible = true
	var ui_fx := get_node_or_null("/root/UiFx")
	if ui_fx != null and ui_fx.has_method("play_click"):
		ui_fx.play_click()


func _close_letter() -> void:
	_letter_dim.visible = false
	_letter_panel.visible = false


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	_build_excel_panel(center)
	_build_notification(root)
	_build_letter_modal(root)

	var ui_fx := get_node_or_null("/root/UiFx")
	if ui_fx != null and ui_fx.has_method("bind_controls"):
		ui_fx.bind_controls(self)


func _build_excel_panel(parent: Control) -> void:
	_excel_panel = PanelContainer.new()
	_excel_panel.custom_minimum_size = Vector2(820.0, 0.0)
	_excel_style = StyleBoxFlat.new()
	_excel_style.bg_color = Color(1.0, 1.0, 1.0, 1.0)
	_excel_style.border_color = EX_GREEN
	_excel_style.set_border_width_all(3)
	_excel_style.set_corner_radius_all(6)
	_excel_style.set_content_margin_all(0)
	_excel_panel.add_theme_stylebox_override("panel", _excel_style)
	parent.add_child(_excel_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 0)
	_excel_panel.add_child(vbox)

	var top_bar := PanelContainer.new()
	_top_bar_style = StyleBoxFlat.new()
	_top_bar_style.bg_color = EX_GREEN
	_top_bar_style.set_content_margin_all(10)
	top_bar.add_theme_stylebox_override("panel", _top_bar_style)
	vbox.add_child(top_bar)

	var top_row := HBoxContainer.new()
	top_bar.add_child(top_row)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", 15)
	_title_lbl.add_theme_color_override("font_color", Color.WHITE)
	top_row.add_child(_title_lbl)

	_badge_lbl = Label.new()
	_badge_lbl.add_theme_font_size_override("font_size", 14)
	top_row.add_child(_badge_lbl)

	var formula_bar := PanelContainer.new()
	var f_st := StyleBoxFlat.new()
	f_st.bg_color = EX_RIBBON
	f_st.border_color = EX_GRID
	f_st.border_width_bottom = 1
	f_st.set_content_margin_all(8)
	formula_bar.add_theme_stylebox_override("panel", f_st)
	vbox.add_child(formula_bar)

	_excel_formula_lbl = Label.new()
	_excel_formula_lbl.add_theme_font_size_override("font_size", 12)
	_excel_formula_lbl.add_theme_color_override("font_color", EX_TEXT)
	formula_bar.add_child(_excel_formula_lbl)

	var table_pad := MarginContainer.new()
	table_pad.add_theme_constant_override("margin_left", 10)
	table_pad.add_theme_constant_override("margin_top", 8)
	table_pad.add_theme_constant_override("margin_right", 10)
	table_pad.add_theme_constant_override("margin_bottom", 8)
	vbox.add_child(table_pad)

	_excel_grid = GridContainer.new()
	_excel_grid.columns = 6
	_excel_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_excel_grid.add_theme_constant_override("h_separation", 0)
	_excel_grid.add_theme_constant_override("v_separation", 0)
	table_pad.add_child(_excel_grid)

	var bot_bar := PanelContainer.new()
	var b_st := StyleBoxFlat.new()
	b_st.bg_color = EX_RIBBON
	b_st.border_color = EX_GRID
	b_st.border_width_top = 1
	b_st.set_content_margin_all(10)
	bot_bar.add_theme_stylebox_override("panel", b_st)
	vbox.add_child(bot_bar)

	var bot_row := HBoxContainer.new()
	bot_row.add_theme_constant_override("separation", 8)
	bot_bar.add_child(bot_row)

	_excel_footer_lbl = Label.new()
	_excel_footer_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_excel_footer_lbl.add_theme_font_size_override("font_size", 12)
	_excel_footer_lbl.add_theme_color_override("font_color", Color(0.28, 0.32, 0.36))
	bot_row.add_child(_excel_footer_lbl)

	var letter_btn := Button.new()
	letter_btn.text = "Письмо от администрации"
	letter_btn.custom_minimum_size = Vector2(185.0, 34.0)
	letter_btn.focus_mode = Control.FOCUS_NONE
	letter_btn.pressed.connect(_open_letter)
	bot_row.add_child(letter_btn)

	var menu_btn := Button.new()
	menu_btn.text = "В главное меню"
	menu_btn.custom_minimum_size = Vector2(130.0, 34.0)
	menu_btn.focus_mode = Control.FOCUS_NONE
	menu_btn.pressed.connect(_on_menu_pressed)
	bot_row.add_child(menu_btn)

	var restart_btn := Button.new()
	restart_btn.text = "Заново"
	restart_btn.custom_minimum_size = Vector2(105.0, 34.0)
	restart_btn.focus_mode = Control.FOCUS_NONE
	restart_btn.pressed.connect(_on_restart_pressed)
	bot_row.add_child(restart_btn)


func _build_notification(root: Control) -> void:
	_notif_panel = PanelContainer.new()
	_notif_panel.anchor_left = 1.0
	_notif_panel.anchor_top = 1.0
	_notif_panel.anchor_right = 1.0
	_notif_panel.anchor_bottom = 1.0
	_notif_panel.offset_left = -390.0
	_notif_panel.offset_top = -132.0
	_notif_panel.offset_right = -18.0
	_notif_panel.offset_bottom = -18.0
	_notif_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_notif_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_notif_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_notif_panel.visible = false
	_notif_panel.gui_input.connect(_on_notif_gui_input)

	var n_st := StyleBoxFlat.new()
	n_st.bg_color = Color(0.11, 0.13, 0.16, 0.98)
	n_st.border_color = Color(0.32, 0.4, 0.48, 1.0)
	n_st.set_border_width_all(2)
	n_st.set_corner_radius_all(6)
	n_st.set_content_margin_all(0)
	_notif_panel.add_theme_stylebox_override("panel", n_st)
	root.add_child(_notif_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notif_panel.add_child(hbox)

	_notif_accent = ColorRect.new()
	_notif_accent.custom_minimum_size = Vector2(6.0, 0.0)
	_notif_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_notif_accent)

	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_top", 10)
	pad.add_theme_constant_override("margin_right", 12)
	pad.add_theme_constant_override("margin_bottom", 10)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(pad)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(vbox)

	var head_row := HBoxContainer.new()
	head_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(head_row)

	_notif_title_lbl = Label.new()
	_notif_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notif_title_lbl.add_theme_font_size_override("font_size", 13)
	_notif_title_lbl.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	_notif_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head_row.add_child(_notif_title_lbl)

	var open_btn := Button.new()
	open_btn.text = "Открыть"
	open_btn.custom_minimum_size = Vector2(76.0, 24.0)
	open_btn.focus_mode = Control.FOCUS_NONE
	open_btn.pressed.connect(_open_letter)
	head_row.add_child(open_btn)

	_notif_preview_lbl = Label.new()
	_notif_preview_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notif_preview_lbl.add_theme_font_size_override("font_size", 12)
	_notif_preview_lbl.add_theme_color_override("font_color", Color(0.78, 0.84, 0.9))
	_notif_preview_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_notif_preview_lbl)


func _build_letter_modal(root: Control) -> void:
	_letter_dim = ColorRect.new()
	_letter_dim.color = Color(0.0, 0.0, 0.0, 0.65)
	_letter_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_letter_dim.visible = false
	root.add_child(_letter_dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)

	_letter_panel = PanelContainer.new()
	_letter_panel.custom_minimum_size = Vector2(600.0, 0.0)
	_letter_panel.visible = false
	_letter_style = StyleBoxFlat.new()
	_letter_style.bg_color = Color(0.055, 0.075, 0.1, 0.99)
	_letter_style.border_color = Color(0.32, 0.48, 0.62, 1.0)
	_letter_style.set_border_width_all(2)
	_letter_style.set_corner_radius_all(8)
	_letter_style.set_content_margin_all(22)
	_letter_panel.add_theme_stylebox_override("panel", _letter_style)
	center.add_child(_letter_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	_letter_panel.add_child(vbox)

	_letter_title_lbl = Label.new()
	_letter_title_lbl.add_theme_font_size_override("font_size", 20)
	_letter_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_letter_title_lbl)

	vbox.add_child(HSeparator.new())

	_letter_body_lbl = Label.new()
	_letter_body_lbl.add_theme_font_size_override("font_size", 14)
	_letter_body_lbl.add_theme_color_override("font_color", Color(0.9, 0.93, 0.97))
	_letter_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_letter_body_lbl)

	_letter_tips_box = VBoxContainer.new()
	_letter_tips_box.add_theme_constant_override("separation", 4)
	_letter_tips_box.visible = false
	vbox.add_child(_letter_tips_box)

	var tips_head := Label.new()
	tips_head.text = "Замечания комиссии:"
	tips_head.add_theme_font_size_override("font_size", 13)
	tips_head.add_theme_color_override("font_color", Color(0.95, 0.82, 0.48))
	_letter_tips_box.add_child(tips_head)

	_letter_tips_lbl = Label.new()
	_letter_tips_lbl.add_theme_font_size_override("font_size", 13)
	_letter_tips_lbl.add_theme_color_override("font_color", Color(0.84, 0.88, 0.92))
	_letter_tips_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_letter_tips_box.add_child(_letter_tips_lbl)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 8)
	vbox.add_child(buttons)

	var back_btn := Button.new()
	back_btn.text = "К ведомости"
	back_btn.custom_minimum_size = Vector2(130.0, 36.0)
	back_btn.focus_mode = Control.FOCUS_NONE
	back_btn.pressed.connect(_close_letter)
	buttons.add_child(back_btn)

	var menu_btn := Button.new()
	menu_btn.text = "В главное меню"
	menu_btn.custom_minimum_size = Vector2(145.0, 36.0)
	menu_btn.focus_mode = Control.FOCUS_NONE
	menu_btn.pressed.connect(_on_menu_pressed)
	buttons.add_child(menu_btn)

	var restart_btn := Button.new()
	restart_btn.text = "Заново"
	restart_btn.custom_minimum_size = Vector2(115.0, 36.0)
	restart_btn.focus_mode = Control.FOCUS_NONE
	restart_btn.pressed.connect(_on_restart_pressed)
	buttons.add_child(restart_btn)


func _on_notif_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_open_letter()


func _fill_excel_grid(rows: Array) -> void:
	for child in _excel_grid.get_children():
		child.queue_free()

	var col_widths := [42.0, 68.0, 210.0, 145.0, 96.0, 145.0]
	for i in range(6):
		_excel_grid.add_child(_make_excel_cell(["A", "B", "C", "D", "E", "F"][i], col_widths[i], EX_HEAD_BG, Color(0.35, 0.38, 0.42), true, i == 2))
	var headers := ["№", "Место", "Ученик", "Вариант", "Попыток", "Итог"]
	for i in range(6):
		_excel_grid.add_child(_make_excel_cell(headers[i], col_widths[i], EX_HEAD_BG, EX_TEXT, true, i == 2))

	for idx in range(rows.size()):
		var item: Dictionary = rows[idx]
		var status_text := str(item.get("status", "не сдал"))
		var row_bg := Color(1.0, 1.0, 1.0) if idx % 2 == 0 else Color(0.975, 0.98, 0.985)
		var row_fg := EX_TEXT

		var st_bg := Color(0.93, 0.94, 0.95)
		var st_col := Color(0.42, 0.45, 0.48)
		if status_text == "списал":
			row_bg = Color(0.99, 0.89, 0.89)
			row_fg = Color(0.55, 0.08, 0.08)
			st_bg = Color(0.82, 0.16, 0.16)
			st_col = Color.WHITE
		elif status_text == "зач":
			st_bg = Color(0.84, 0.95, 0.86)
			st_col = Color(0.08, 0.46, 0.18)
		elif status_text == "доп. работа":
			st_bg = Color(0.99, 0.91, 0.78)
			st_col = Color(0.65, 0.34, 0.05)

		_excel_grid.add_child(_make_excel_cell(str(idx + 1), col_widths[0], row_bg, row_fg, false, false))
		_excel_grid.add_child(_make_excel_cell(str(item.get("place", "")), col_widths[1], row_bg, row_fg, false, false))
		_excel_grid.add_child(_make_excel_cell(str(item.get("name", "")), col_widths[2], row_bg, row_fg, status_text == "списал", true))
		_excel_grid.add_child(_make_excel_cell(str(item.get("variant_text", "")), col_widths[3], row_bg, row_fg, false, false))
		_excel_grid.add_child(_make_excel_cell(str(item.get("cheat_attempts", 0)), col_widths[4], row_bg, row_fg, false, false))
		_excel_grid.add_child(_make_excel_cell(status_text, col_widths[5], st_bg, st_col, true, false))


func _make_excel_cell(text: String, width: float, bg: Color, fg: Color, bold: bool, expand: bool) -> PanelContainer:
	var cell := PanelContainer.new()
	cell.custom_minimum_size = Vector2(width, 23.0)
	if expand:
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = EX_GRID
	st.set_border_width_all(1)
	st.content_margin_left = 6.0
	st.content_margin_right = 6.0
	st.content_margin_top = 2.0
	st.content_margin_bottom = 2.0
	cell.add_theme_stylebox_override("panel", st)

	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if expand else HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", fg)
	cell.add_child(lbl)
	return cell


func _on_restart_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_menu_pressed() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var ui_fx := get_node_or_null("/root/UiFx")
	if ui_fx != null and ui_fx.has_method("fade_to_scene"):
		ui_fx.fade_to_scene("res://scenes/ui/main_menu.tscn")
	else:
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


func _method_title(method: String) -> String:
	match method:
		"gpt":
			return "ChatGPT в браузере"
		"google":
			return "Быстрый поиск Google"
		"classroom":
			return "Google Classroom (готовая лаба)"
		"phone":
			return "Телефон под партой"
		_:
			return "Неизвестно"


func _format_time(seconds_left: float) -> String:
	var total := int(ceil(maxf(seconds_left, 0.0)))
	return "%02d:%02d" % [int(total / 60.0), total % 60]
