extends CanvasLayer

## Экран итогов пары:
## и победа, и поражение показываются в виде итоговой ведомости Excel (по данным наблюдения с камер),
## а в правом нижнем углу появляется кликабельное уведомление с письмом от Администрации колледжа.

const SaveServiceScript = preload("res://scripts/core/save_service.gd")
const ScoringServiceScript = preload("res://scripts/core/scoring_service.gd")

const UiStyle := preload("res://scripts/ui/ui_style.gd")

const EX_GREEN := Color(0.063, 0.486, 0.255) # #107c41 Excel 365
const EX_RED := Color(0.64, 0.16, 0.18)
const EX_RIBBON := Color(0.961, 0.961, 0.961) # #f5f5f5
const EX_GRID := Color(0.878, 0.878, 0.878) # #e0e0e0
const EX_HEAD_BG := Color(0.980, 0.980, 0.980) # #fafafa
const EX_TEXT := Color(0.141, 0.141, 0.141) # #242424

const TG_BG_SIDE := Color("#17212b")
const TG_BG_CHATS := Color("#17212b")
const TG_BG_CHAT := Color("#0e1621")
const TG_BUBBLE_IN := Color("#182533")
const TG_BUBBLE_OUT := Color("#2b5278")
const TG_ACCENT := Color("#2b5278")
const TG_BLUE := Color("#2aabee")
const TG_TEXT := Color("#f5f5f5")
const TG_MUTED := Color("#7f8b99")
const TG_BORDER := Color("#0f1c26")

var _root: Control = null
var _bg_dim: ColorRect = null
var _inside_pc: bool = false

var _excel_panel: PanelContainer = null
var _excel_style: StyleBoxFlat = null
var _top_bar_style: StyleBoxFlat = null
var _title_lbl: Label = null
var _badge_lbl: Label = null
var _excel_formula_lbl: Label = null
var _star_labels: Array[Label] = []
var _stars_title_lbl: Label = null
var _grade_lbl: Label = null
var _excel_grid: GridContainer = null
var _excel_footer_lbl: Label = null
var _survey_row: HBoxContainer = null
var _survey_status_lbl: Label = null
var _survey_btns: Array[Button] = []

var _notif_panel: PanelContainer = null
var _notif_accent: ColorRect = null
var _notif_title_lbl: Label = null
var _notif_preview_lbl: Label = null
var _notif_icon_style: StyleBoxFlat = null

var _letter_dim: ColorRect = null
var _letter_panel: PanelContainer = null
var _letter_style: StyleBoxFlat = null
var _letter_title_lbl: Label = null
var _letter_body_lbl: Label = null
var _letter_tips_box: VBoxContainer = null
var _letter_tips_lbl: Label = null

var _tg_header_sub_lbl: Label = null
var _tg_chat_preview_lbl: Label = null
var _tg_unread_badge: PanelContainer = null
var _tg_unread_lbl: Label = null
var _tg_avatar_style: StyleBoxFlat = null
var _tg_head_avatar_style: StyleBoxFlat = null
var _tg_msg_avatar_style: StyleBoxFlat = null


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("result_screen")
	visible = false
	_build_ui()


func show_result(result: Dictionary, inside_pc: bool = false) -> void:
	_inside_pc = inside_pc
	var is_win := bool(result.get("win", false))
	var time_left := float(result.get("time_left", 0.0))
	var honest_cnt := int(result.get("honest_submissions", 0))
	var attempts := int(result.get("cheat_attempts", 0))
	var caught := int(result.get("caught_count", 0))
	var evidences := int(result.get("evidence_count", 0))
	var trust := int(result.get("trust", 7))
	var lose_reason := str(result.get("lose_reason", ""))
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
		_excel_formula_lbl.text = "A17   |   fx   =ИТОГ(\"Наблюдение: чисто | Сдали %d/15 | Поймано: %d | Доверие: %d/10\")" % [
			honest_cnt, caught, trust
		]
	elif lose_reason in ["low_trust", "low_trust_end"]:
		_excel_style.border_color = EX_RED
		_top_bar_style.bg_color = EX_RED
		_title_lbl.text = "Ведомость группы ПО-2409 - Итоги пары (АКТ).xlsx - Excel"
		_badge_lbl.text = "ПОРАЖЕНИЕ - ПОТЕРЯ ДОВЕРИЯ КЛАССА"
		_badge_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.84))
		var reason_note := "упало до 1" if trust <= 1 else "не выше 5 к концу пары"
		_excel_formula_lbl.text = "A17   |   fx   =ОШИБКА(\"Доверие: %d/10 (%s) | Оставалось: %s\")" % [
			trust, reason_note, _format_time(time_left)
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

	var grade_val: String = str(result.get("grade", ""))
	var rep_reward: int = int(result.get("reputation_reward", 0))
	var ach_raw = result.get("achievements_unlocked", [])
	if grade_val.is_empty():
		var calc: Dictionary = ScoringServiceScript.calculate_grade(result)
		grade_val = str(calc.get("grade", "B"))
		rep_reward = int(calc.get("reputation_reward", 40))
		ach_raw = calc.get("achievements", [])
	if _grade_lbl != null:
		_grade_lbl.text = "  |  Ранг: %s" % grade_val

	var ach_names: Array[String] = []
	if ach_raw is Array:
		for av in (ach_raw as Array):
			ach_names.append(ScoringServiceScript.achievement_title(str(av)))
	var ach_suffix: String = ("   |   Достижения: " + ", ".join(ach_names)) if not ach_names.is_empty() else ""

	_excel_footer_lbl.text = "Попыток: %d   |   Поймано: %d   |   Улик: %d   |   Доверие: %d/10   |   Seed: %d%s" % [
		attempts, caught, evidences, trust, seed_val, ach_suffix
	]
	_reset_survey_ui()
	var stars_val: int = clampi(int(result.get("stars", 5 if is_win else 4)), 1, 5)
	var stars_lbl_txt: String = str(result.get("stars_label", "Идеальная пара! Никто не списал" if is_win else "Пара человек успела списать"))
	var cheated_cnt: int = int(result.get("cheated_students_count", 0 if is_win else 1))
	_update_stars_view(stars_val, stars_lbl_txt, cheated_cnt)

	var rows: Array = result.get("students_summary", [])
	_fill_excel_grid(rows)

	_prepare_notification_and_letter(
		is_win, culprit_name, culprit_place, method_title,
		time_left, where_teacher, honest_cnt, caught, result.get("tips", []),
		stars_val, stars_lbl_txt, lose_reason, trust
	)

	if _inside_pc:
		layer = 8
		if _root != null:
			_root.anchor_left = 0.155
			_root.anchor_top = 0.155
			_root.anchor_right = 0.845
			_root.anchor_bottom = 0.845
			_root.offset_left = 0.0
			_root.offset_top = 0.0
			_root.offset_right = 0.0
			_root.offset_bottom = 0.0
			_root.mouse_filter = Control.MOUSE_FILTER_STOP
		if _bg_dim != null:
			_bg_dim.visible = false
	else:
		layer = 100
		if _root != null:
			_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			_root.mouse_filter = Control.MOUSE_FILTER_STOP
		if _bg_dim != null:
			_bg_dim.visible = true

	visible = true
	_letter_dim.visible = false
	_letter_panel.visible = false
	if not _inside_pc:
		get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_layout_panels()
	_layout_panels.call_deferred()
	_animate_stars(stars_val)
	_show_notification()


func hide_from_pc() -> void:
	if _inside_pc and visible:
		visible = false


func _fit_inside_pc() -> void:
	_layout_panels()


func _layout_panels() -> void:
	if _root == null:
		return
	var r_size: Vector2 = _root.size
	if r_size.x < 40.0 or r_size.y < 40.0:
		var vp_rect := get_viewport().get_visible_rect()
		r_size = Vector2(
			vp_rect.size.x * maxf(_root.anchor_right - _root.anchor_left, 0.1),
			vp_rect.size.y * maxf(_root.anchor_bottom - _root.anchor_top, 0.1)
		)
	var pad_x: float = 16.0 if _inside_pc else 48.0
	var pad_y: float = 14.0 if _inside_pc else 36.0
	if _excel_panel != null:
		var min_ex: Vector2 = _excel_panel.get_combined_minimum_size()
		var w: float = maxf(clampf(r_size.x - pad_x, 420.0, 860.0), min_ex.x)
		var h: float = maxf(clampf(r_size.y - pad_y, 320.0, 620.0), min_ex.y)
		_excel_panel.scale = Vector2.ONE
		_excel_panel.pivot_offset = Vector2.ZERO
		_excel_panel.anchor_left = 0.5
		_excel_panel.anchor_top = 0.5
		_excel_panel.anchor_right = 0.5
		_excel_panel.anchor_bottom = 0.5
		_excel_panel.offset_left = -w * 0.5
		_excel_panel.offset_right = w * 0.5
		_excel_panel.offset_top = -h * 0.5
		_excel_panel.offset_bottom = h * 0.5
	if _letter_panel != null:
		var min_lt: Vector2 = _letter_panel.get_combined_minimum_size()
		var lw: float = maxf(clampf(r_size.x - pad_x, 440.0, 860.0), min_lt.x)
		var lh: float = maxf(clampf(r_size.y - pad_y, 320.0, 520.0), min_lt.y)
		_letter_panel.scale = Vector2.ONE
		_letter_panel.pivot_offset = Vector2.ZERO
		_letter_panel.anchor_left = 0.5
		_letter_panel.anchor_top = 0.5
		_letter_panel.anchor_right = 0.5
		_letter_panel.anchor_bottom = 0.5
		_letter_panel.offset_left = -lw * 0.5
		_letter_panel.offset_right = lw * 0.5
		_letter_panel.offset_top = -lh * 0.5
		_letter_panel.offset_bottom = lh * 0.5


func _prepare_notification_and_letter(
	is_win: bool,
	culprit_name: String,
	culprit_place: String,
	method_title: String,
	time_left: float,
	where_teacher: String,
	honest_cnt: int,
	caught: int,
	tips: Array,
	stars_val: int = 5,
	stars_lbl_txt: String = "",
	lose_reason: String = "",
	trust_val: int = 7
) -> void:
	if is_win:
		_notif_accent.color = TG_BLUE
		_notif_title_lbl.text = "Telegram · Администрация колледжа"
		_notif_preview_lbl.text = "Новое сообщение: %d/5 звёзд! Отличная работа по итогам пары." % stars_val
		if _notif_icon_style != null:
			_notif_icon_style.bg_color = TG_BLUE
		if _tg_avatar_style != null:
			_tg_avatar_style.bg_color = TG_BLUE
		if _tg_head_avatar_style != null:
			_tg_head_avatar_style.bg_color = TG_BLUE
		if _tg_msg_avatar_style != null:
			_tg_msg_avatar_style.bg_color = TG_BLUE
		if _tg_header_sub_lbl != null:
			_tg_header_sub_lbl.text = "официальный канал · в сети"
		if _tg_chat_preview_lbl != null:
			_tg_chat_preview_lbl.text = "Благодарность за пару (%d/5 ★)" % stars_val
		if _tg_unread_badge != null:
			_tg_unread_badge.visible = true
		if _tg_unread_lbl != null:
			_tg_unread_lbl.text = "1"

		_letter_style.border_color = Color(0.24, 0.56, 0.86, 1.0)
		_letter_title_lbl.text = "БЛАГОДАРНОСТЬ ОТ АДМИНИСТРАЦИИ КОЛЛЕДЖА"
		_letter_title_lbl.add_theme_color_override("font_color", Color(0.45, 0.94, 0.62))
		_letter_body_lbl.text = "Уважаемый преподаватель!\n\nАдминистрация колледжа наблюдала за ходом вашей пары и за работой студентов по камерам в аудитории.\n\nИтоговый рейтинг пары: %d / 5 ★ (%s).\nВы уверенно провели занятие, вовремя пресекли нарушения (%d поймано) и не допустили ни одной списанной сдачи (честных сдач: %d из 15).\n\nВедомость утверждена без замечаний!" % [
			stars_val, stars_lbl_txt, caught, honest_cnt
		]
		_letter_tips_box.visible = false
	else:
		_notif_accent.color = Color(0.88, 0.25, 0.25)
		_notif_title_lbl.text = "Telegram · Администрация (ВАЖНО)"
		var is_trust_loss: bool = lose_reason in ["low_trust", "low_trust_end"]
		_notif_preview_lbl.text = ("Оценка пары: %d/5 звёзд. Критическая потеря доверия (%d/10)." % [stars_val, trust_val]) if is_trust_loss else ("Оценка пары: %d/5 звёзд. Зафиксировано списание по камерам." % stars_val)
		var warn_col := Color(0.80, 0.26, 0.26)
		if _notif_icon_style != null:
			_notif_icon_style.bg_color = warn_col
		if _tg_avatar_style != null:
			_tg_avatar_style.bg_color = warn_col
		if _tg_head_avatar_style != null:
			_tg_head_avatar_style.bg_color = warn_col
		if _tg_msg_avatar_style != null:
			_tg_msg_avatar_style.bg_color = warn_col
		if _tg_header_sub_lbl != null:
			_tg_header_sub_lbl.text = "официальный канал · акт проверки"
		if _tg_chat_preview_lbl != null:
			_tg_chat_preview_lbl.text = ("Потеря доверия (%d/10)" % trust_val) if is_trust_loss else ("Зафиксировано списание (%s)" % culprit_place)
		if _tg_unread_badge != null:
			_tg_unread_badge.visible = true
		if _tg_unread_lbl != null:
			_tg_unread_lbl.text = "2" if not tips.is_empty() else "1"

		_letter_style.border_color = Color(0.86, 0.28, 0.28, 1.0)
		_letter_title_lbl.text = "УВЕДОМЛЕНИЕ ОТ АДМИНИСТРАЦИИ КОЛЛЕДЖА"
		_letter_title_lbl.add_theme_color_override("font_color", Color(0.98, 0.46, 0.46))
		if is_trust_loss:
			var trust_desc := "Доверие группы упало до 1/10 прямо во время пары." if trust_val <= 1 else "К концу пары доверие группы составило %d/10 (нужно строго выше 5/10)." % trust_val
			_letter_body_lbl.text = "Уважаемый преподаватель!\n\nАдминистрация колледжа зафиксировала потерю контакта с аудиторией.\n\nИтоговый рейтинг пары: %d / 5 ★ (%s).\n%s\n\nПомогайте студентам и избегайте необоснованных санкций." % [
				stars_val, stars_lbl_txt, trust_desc
			]
		else:
			_letter_body_lbl.text = "Уважаемый преподаватель!\n\nАдминистрация колледжа наблюдала за вашей работой и за аудиторией по камерам видеонаблюдения.\n\nИтоговый рейтинг пары: %d / 5 ★ (%s).\nПо камерам зафиксирован факт сдачи списанной работы студентом %s (%s) за %s до конца пары (метод: %s, преподаватель: %s).\n\nКомиссия ожидает более строгого контроля аудитории на следующих парах." % [
				stars_val, stars_lbl_txt, culprit_name, culprit_place, _format_time(time_left), method_title, where_teacher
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
	if _tg_unread_badge != null:
		_tg_unread_badge.visible = false
	_letter_dim.visible = true
	_letter_panel.visible = true
	if _inside_pc:
		_fit_inside_pc.call_deferred()
	var ui_fx := get_node_or_null("/root/UiFx")
	if ui_fx != null and ui_fx.has_method("play_click"):
		ui_fx.play_click()


func _close_letter() -> void:
	_letter_dim.visible = false
	_letter_panel.visible = false


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.resized.connect(_fit_inside_pc)
	add_child(root)
	_root = root

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	_bg_dim = dim

	_build_excel_panel(root)
	_build_notification(root)
	_build_letter_modal(root)

	var ui_fx := get_node_or_null("/root/UiFx")
	if ui_fx != null and ui_fx.has_method("bind_controls"):
		ui_fx.bind_controls(self)


func _build_excel_panel(parent: Control) -> void:
	_excel_panel = PanelContainer.new()
	_excel_panel.custom_minimum_size = Vector2(360.0, 280.0)
	_excel_style = UiStyle.make_panel(Color(1.0, 1.0, 1.0, 1.0), EX_GREEN, 10, 2, 22, 0.0, 0.0)
	_excel_panel.add_theme_stylebox_override("panel", _excel_style)
	parent.add_child(_excel_panel)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 0)
	_excel_panel.add_child(vbox)

	var top_bar := PanelContainer.new()
	_top_bar_style = StyleBoxFlat.new()
	_top_bar_style.bg_color = EX_GREEN
	_top_bar_style.corner_radius_top_left = 8
	_top_bar_style.corner_radius_top_right = 8
	_top_bar_style.content_margin_left = 14.0
	_top_bar_style.content_margin_right = 14.0
	_top_bar_style.content_margin_top = 10.0
	_top_bar_style.content_margin_bottom = 10.0
	top_bar.add_theme_stylebox_override("panel", _top_bar_style)
	vbox.add_child(top_bar)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	top_bar.add_child(top_row)

	var ex_tex := load("res://assets/ui/icons/excel.svg") as Texture2D
	if ex_tex != null:
		var ex_ico := TextureRect.new()
		ex_ico.texture = ex_tex
		ex_ico.custom_minimum_size = Vector2(20.0, 20.0)
		ex_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ex_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		top_row.add_child(ex_ico)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.clip_text = true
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
	_excel_formula_lbl.clip_text = true
	_excel_formula_lbl.add_theme_font_size_override("font_size", 12)
	_excel_formula_lbl.add_theme_color_override("font_color", EX_TEXT)
	formula_bar.add_child(_excel_formula_lbl)

	# Блок оценки пары в звёздах (1–5 ★)
	var stars_bar := PanelContainer.new()
	var sb_st := StyleBoxFlat.new()
	sb_st.bg_color = Color(0.08, 0.10, 0.14, 1.0)
	sb_st.border_color = Color(0.24, 0.28, 0.36, 1.0)
	sb_st.border_width_bottom = 1
	sb_st.set_content_margin_all(8)
	stars_bar.add_theme_stylebox_override("panel", sb_st)
	vbox.add_child(stars_bar)

	var stars_row := HBoxContainer.new()
	stars_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stars_row.add_theme_constant_override("separation", 10)
	stars_bar.add_child(stars_row)

	var stars_icons := HBoxContainer.new()
	stars_icons.add_theme_constant_override("separation", 4)
	stars_row.add_child(stars_icons)

	_star_labels.clear()
	for i in range(5):
		var sl := Label.new()
		sl.text = "☆"
		sl.custom_minimum_size = Vector2(30.0, 32.0)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sl.pivot_offset = Vector2(15.0, 16.0)
		sl.add_theme_font_size_override("font_size", 28)
		sl.add_theme_color_override("font_color", Color(0.40, 0.44, 0.50))
		stars_icons.add_child(sl)
		_star_labels.append(sl)

	_stars_title_lbl = Label.new()
	_stars_title_lbl.text = "Оценка пары: 5 / 5"
	_stars_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_stars_title_lbl.add_theme_font_size_override("font_size", 15)
	_stars_title_lbl.add_theme_color_override("font_color", Color(0.98, 0.88, 0.52))
	stars_row.add_child(_stars_title_lbl)

	_grade_lbl = Label.new()
	_grade_lbl.text = "  |  Ранг: S"
	_grade_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_grade_lbl.add_theme_font_size_override("font_size", 15)
	_grade_lbl.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0))
	stars_row.add_child(_grade_lbl)

	var table_pad := MarginContainer.new()
	table_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	table_pad.add_theme_constant_override("margin_left", 10)
	table_pad.add_theme_constant_override("margin_top", 8)
	table_pad.add_theme_constant_override("margin_right", 10)
	table_pad.add_theme_constant_override("margin_bottom", 8)
	vbox.add_child(table_pad)

	var table_scroll := ScrollContainer.new()
	table_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	table_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	table_pad.add_child(table_scroll)

	_excel_grid = GridContainer.new()
	_excel_grid.columns = 6
	_excel_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_excel_grid.add_theme_constant_override("h_separation", 0)
	_excel_grid.add_theme_constant_override("v_separation", 0)
	table_scroll.add_child(_excel_grid)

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
	_excel_footer_lbl.clip_text = true
	_excel_footer_lbl.add_theme_font_size_override("font_size", 12)
	_excel_footer_lbl.add_theme_color_override("font_color", Color(0.28, 0.32, 0.36))
	bot_row.add_child(_excel_footer_lbl)

	var letter_btn := Button.new()
	letter_btn.text = "Открыть в Telegram"
	var tg_btn_tex := load("res://assets/ui/icons/telegram.png") as Texture2D
	if tg_btn_tex == null:
		tg_btn_tex = load("res://assets/ui/icons/telegram.svg") as Texture2D
	if tg_btn_tex != null:
		letter_btn.icon = tg_btn_tex
		letter_btn.add_theme_constant_override("icon_max_width", 16)
	letter_btn.custom_minimum_size = Vector2(166.0, 34.0)
	UiStyle.style_button(letter_btn, UiStyle.TG_BLUE, Color(0.38, 0.72, 0.98), Color(0.22, 0.54, 0.84), Color(1, 1, 1, 0.16), Color.WHITE, 7, 10.0, 5.0, 2)
	letter_btn.pressed.connect(_open_letter)
	bot_row.add_child(letter_btn)

	var menu_btn := Button.new()
	menu_btn.text = "В главное меню"
	menu_btn.custom_minimum_size = Vector2(126.0, 34.0)
	UiStyle.style_button(menu_btn, Color(0.86, 0.88, 0.92), Color(0.78, 0.82, 0.88), Color(0.70, 0.74, 0.80), Color(0.60, 0.65, 0.72, 0.5), EX_TEXT, 7, 10.0, 5.0, 2)
	menu_btn.pressed.connect(_on_menu_pressed)
	bot_row.add_child(menu_btn)

	var restart_btn := Button.new()
	restart_btn.text = "Заново"
	restart_btn.custom_minimum_size = Vector2(96.0, 34.0)
	UiStyle.style_button(restart_btn, EX_GREEN, Color(0.09, 0.58, 0.32), UiStyle.EXCEL_GREEN_DARK, Color(1, 1, 1, 0.16), Color.WHITE, 7, 10.0, 5.0, 2)
	restart_btn.pressed.connect(_on_restart_pressed)
	bot_row.add_child(restart_btn)

	var survey_bar := PanelContainer.new()
	survey_bar.visible = false
	var sv_st := StyleBoxFlat.new()
	sv_st.bg_color = Color(0.92, 0.94, 0.97)
	sv_st.border_color = EX_GRID
	sv_st.border_width_top = 1
	sv_st.content_margin_left = 10.0
	sv_st.content_margin_right = 10.0
	sv_st.content_margin_top = 6.0
	sv_st.content_margin_bottom = 6.0
	survey_bar.add_theme_stylebox_override("panel", sv_st)
	vbox.add_child(survey_bar)

	_survey_row = HBoxContainer.new()
	_survey_row.add_theme_constant_override("separation", 6)
	survey_bar.add_child(_survey_row)

	var sv_lbl := Label.new()
	sv_lbl.text = "Было ли понятно, что делать?"
	sv_lbl.add_theme_font_size_override("font_size", 12)
	sv_lbl.add_theme_color_override("font_color", EX_TEXT)
	_survey_row.add_child(sv_lbl)

	_survey_btns.clear()
	for r_val in range(1, 6):
		var rb := Button.new()
		rb.text = str(r_val)
		rb.custom_minimum_size = Vector2(28.0, 24.0)
		rb.focus_mode = Control.FOCUS_NONE
		rb.pressed.connect(_on_survey_rated.bind(r_val))
		_survey_row.add_child(rb)
		_survey_btns.append(rb)

	_survey_status_lbl = Label.new()
	_survey_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_survey_status_lbl.add_theme_font_size_override("font_size", 12)
	_survey_status_lbl.add_theme_color_override("font_color", EX_GREEN)
	_survey_row.add_child(_survey_status_lbl)


func _build_notification(root: Control) -> void:
	_notif_panel = PanelContainer.new()
	_notif_panel.anchor_left = 1.0
	_notif_panel.anchor_top = 1.0
	_notif_panel.anchor_right = 1.0
	_notif_panel.anchor_bottom = 1.0
	_notif_panel.offset_left = -418.0
	_notif_panel.offset_top = -134.0
	_notif_panel.offset_right = -18.0
	_notif_panel.offset_bottom = -18.0
	_notif_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_notif_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_notif_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_notif_panel.visible = false
	_notif_panel.gui_input.connect(_on_notif_gui_input)

	var n_st := UiStyle.make_panel(UiStyle.TG_SIDEBAR, Color(0.24, 0.52, 0.78, 0.85), 12, 1, 18, 0.0, 0.0)
	_notif_panel.add_theme_stylebox_override("panel", n_st)
	root.add_child(_notif_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notif_panel.add_child(hbox)

	_notif_accent = ColorRect.new()
	_notif_accent.custom_minimum_size = Vector2(5.0, 0.0)
	_notif_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_notif_accent)

	var icon_wrap := CenterContainer.new()
	icon_wrap.custom_minimum_size = Vector2(40.0, 40.0)
	icon_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(icon_wrap)

	var icon_badge := PanelContainer.new()
	icon_badge.custom_minimum_size = Vector2(36.0, 36.0)
	icon_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notif_icon_style = StyleBoxFlat.new()
	_notif_icon_style.bg_color = TG_BLUE
	_notif_icon_style.set_corner_radius_all(18)
	_notif_icon_style.set_content_margin_all(7)
	icon_badge.add_theme_stylebox_override("panel", _notif_icon_style)
	icon_wrap.add_child(icon_badge)

	var tg_ico_tex := load("res://assets/ui/icons/telegram.png") as Texture2D
	if tg_ico_tex == null:
		tg_ico_tex = load("res://assets/ui/icons/telegram.svg") as Texture2D
	if tg_ico_tex != null:
		var ico_rect := TextureRect.new()
		ico_rect.texture = tg_ico_tex
		ico_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_badge.add_child(ico_rect)
	else:
		var icon_lbl := Label.new()
		icon_lbl.text = "TG"
		icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		icon_lbl.add_theme_font_size_override("font_size", 13)
		icon_lbl.add_theme_color_override("font_color", Color.WHITE)
		icon_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_badge.add_child(icon_lbl)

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
	head_row.add_theme_constant_override("separation", 8)
	head_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(head_row)

	_notif_title_lbl = Label.new()
	_notif_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notif_title_lbl.add_theme_font_size_override("font_size", 13)
	_notif_title_lbl.add_theme_color_override("font_color", TG_TEXT)
	_notif_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head_row.add_child(_notif_title_lbl)

	var open_btn := Button.new()
	open_btn.text = "Открыть"
	open_btn.custom_minimum_size = Vector2(78.0, 24.0)
	open_btn.focus_mode = Control.FOCUS_NONE
	open_btn.pressed.connect(_open_letter)
	head_row.add_child(open_btn)

	_notif_preview_lbl = Label.new()
	_notif_preview_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notif_preview_lbl.add_theme_font_size_override("font_size", 12)
	_notif_preview_lbl.add_theme_color_override("font_color", TG_MUTED)
	_notif_preview_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_notif_preview_lbl)


func _build_letter_modal(root: Control) -> void:
	_letter_dim = ColorRect.new()
	_letter_dim.color = Color(0.0, 0.0, 0.0, 0.68)
	_letter_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_letter_dim.visible = false
	root.add_child(_letter_dim)

	_letter_panel = PanelContainer.new()
	_letter_panel.custom_minimum_size = Vector2(380.0, 260.0)
	_letter_panel.visible = false
	_letter_style = UiStyle.make_panel(TG_BG_CHATS, Color("#2aabee"), 12, 1, 24, 0.0, 0.0)
	_letter_panel.add_theme_stylebox_override("panel", _letter_style)
	root.add_child(_letter_panel)

	var win_vbox := VBoxContainer.new()
	win_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	win_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	win_vbox.add_theme_constant_override("separation", 0)
	_letter_panel.add_child(win_vbox)

	var title_bar := PanelContainer.new()
	var tb_st := StyleBoxFlat.new()
	tb_st.bg_color = TG_BG_SIDE
	tb_st.border_color = TG_BORDER
	tb_st.border_width_bottom = 1
	tb_st.corner_radius_top_left = 11
	tb_st.corner_radius_top_right = 11
	tb_st.content_margin_left = 12.0
	tb_st.content_margin_right = 8.0
	tb_st.content_margin_top = 6.0
	tb_st.content_margin_bottom = 6.0
	title_bar.add_theme_stylebox_override("panel", tb_st)
	win_vbox.add_child(title_bar)

	var tb_row := HBoxContainer.new()
	tb_row.add_theme_constant_override("separation", 8)
	title_bar.add_child(tb_row)

	var tg_tb_tex := load("res://assets/ui/icons/telegram.png") as Texture2D
	if tg_tb_tex == null:
		tg_tb_tex = load("res://assets/ui/icons/telegram.svg") as Texture2D
	if tg_tb_tex != null:
		var tg_tb_ico := TextureRect.new()
		tg_tb_ico.texture = tg_tb_tex
		tg_tb_ico.custom_minimum_size = Vector2(16.0, 16.0)
		tg_tb_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tg_tb_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tb_row.add_child(tg_tb_ico)

	var tg_app_lbl := Label.new()
	tg_app_lbl.text = "Telegram Desktop · Администрация колледжа"
	tg_app_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tg_app_lbl.add_theme_font_size_override("font_size", 12)
	tg_app_lbl.add_theme_color_override("font_color", TG_MUTED)
	tb_row.add_child(tg_app_lbl)

	var min_lbl := Label.new()
	min_lbl.text = "_   □"
	min_lbl.add_theme_font_size_override("font_size", 12)
	min_lbl.add_theme_color_override("font_color", TG_MUTED)
	tb_row.add_child(min_lbl)

	var win_close := Button.new()
	win_close.text = "✕"
	win_close.custom_minimum_size = Vector2(30.0, 24.0)
	UiStyle.style_button(win_close, Color(0, 0, 0, 0), Color(0.76, 0.16, 0.18), Color(0.60, 0.12, 0.14), Color(0, 0, 0, 0), Color(0.86, 0.90, 0.94), 6, 6.0, 2.0, 0)
	win_close.add_theme_font_size_override("font_size", 12)
	win_close.pressed.connect(_close_letter)
	tb_row.add_child(win_close)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 0)
	win_vbox.add_child(cols)

	# 1. Левая полоса папок Telegram
	var rail := PanelContainer.new()
	rail.custom_minimum_size = Vector2(62.0, 0.0)
	var rail_st := StyleBoxFlat.new()
	rail_st.bg_color = TG_BG_SIDE
	rail_st.border_color = TG_BORDER
	rail_st.border_width_right = 1
	rail_st.content_margin_left = 4.0
	rail_st.content_margin_right = 4.0
	rail_st.content_margin_top = 8.0
	rail_st.content_margin_bottom = 8.0
	rail.add_theme_stylebox_override("panel", rail_st)
	cols.add_child(rail)

	var rail_box := VBoxContainer.new()
	rail_box.add_theme_constant_override("separation", 10)
	rail.add_child(rail_box)

	var burger := Label.new()
	burger.text = "≡"
	burger.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	burger.add_theme_font_size_override("font_size", 18)
	burger.add_theme_color_override("font_color", TG_MUTED)
	rail_box.add_child(burger)

	var folders: Array = [
		{"icon": "💬", "title": "Все чаты", "active": false, "badge": ""},
		{"icon": "👤", "title": "ЛС", "active": true, "badge": "1"},
		{"icon": "🏛", "title": "Колледж", "active": false, "badge": ""},
		{"icon": "📁", "title": "Архив", "active": false, "badge": ""},
	]
	for f in folders:
		var f_panel := PanelContainer.new()
		var f_st := StyleBoxFlat.new()
		f_st.bg_color = TG_ACCENT if bool(f["active"]) else Color(0.0, 0.0, 0.0, 0.0)
		f_st.set_corner_radius_all(6)
		f_st.set_content_margin_all(4)
		f_panel.add_theme_stylebox_override("panel", f_st)
		rail_box.add_child(f_panel)

		var fv := VBoxContainer.new()
		fv.add_theme_constant_override("separation", 1)
		f_panel.add_child(fv)

		var fi := Label.new()
		fi.text = str(f["icon"])
		fi.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fi.add_theme_font_size_override("font_size", 14)
		fi.add_theme_color_override("font_color", Color.WHITE if bool(f["active"]) else TG_MUTED)
		fv.add_child(fi)

		var fl := Label.new()
		fl.text = str(f["title"])
		fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fl.add_theme_font_size_override("font_size", 9)
		fl.add_theme_color_override("font_color", Color.WHITE if bool(f["active"]) else TG_MUTED)
		fv.add_child(fl)

	# 2. Колонка списка диалогов
	var chat_list := PanelContainer.new()
	chat_list.custom_minimum_size = Vector2(204.0, 0.0)
	var cl_st := StyleBoxFlat.new()
	cl_st.bg_color = TG_BG_CHATS
	cl_st.border_color = TG_BORDER
	cl_st.border_width_right = 1
	cl_st.set_content_margin_all(8)
	chat_list.add_theme_stylebox_override("panel", cl_st)
	cols.add_child(chat_list)

	var cl_box := VBoxContainer.new()
	cl_box.add_theme_constant_override("separation", 6)
	chat_list.add_child(cl_box)

	var search_pill := PanelContainer.new()
	var sp_st := StyleBoxFlat.new()
	sp_st.bg_color = Color(0.145, 0.192, 0.247)
	sp_st.set_corner_radius_all(14)
	sp_st.content_margin_left = 10.0
	sp_st.content_margin_right = 10.0
	sp_st.content_margin_top = 5.0
	sp_st.content_margin_bottom = 5.0
	search_pill.add_theme_stylebox_override("panel", sp_st)
	cl_box.add_child(search_pill)

	var search_lbl := Label.new()
	search_lbl.text = "Поиск"
	search_lbl.add_theme_font_size_override("font_size", 12)
	search_lbl.add_theme_color_override("font_color", TG_MUTED)
	search_pill.add_child(search_lbl)

	# Активный чат: Администрация колледжа
	var active_row := PanelContainer.new()
	var ar_st := StyleBoxFlat.new()
	ar_st.bg_color = TG_ACCENT
	ar_st.set_corner_radius_all(6)
	ar_st.set_content_margin_all(7)
	active_row.add_theme_stylebox_override("panel", ar_st)
	cl_box.add_child(active_row)

	var ar_h := HBoxContainer.new()
	ar_h.add_theme_constant_override("separation", 8)
	active_row.add_child(ar_h)

	var av_panel := PanelContainer.new()
	av_panel.custom_minimum_size = Vector2(36.0, 36.0)
	_tg_avatar_style = StyleBoxFlat.new()
	_tg_avatar_style.bg_color = TG_BLUE
	_tg_avatar_style.set_corner_radius_all(18)
	av_panel.add_theme_stylebox_override("panel", _tg_avatar_style)
	ar_h.add_child(av_panel)

	var av_lbl := Label.new()
	av_lbl.text = "АК"
	av_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	av_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	av_lbl.add_theme_font_size_override("font_size", 13)
	av_lbl.add_theme_color_override("font_color", Color.WHITE)
	av_panel.add_child(av_lbl)

	var ar_v := VBoxContainer.new()
	ar_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ar_v.add_theme_constant_override("separation", 2)
	ar_h.add_child(ar_v)

	var ar_top := HBoxContainer.new()
	ar_v.add_child(ar_top)

	var ar_name := Label.new()
	ar_name.text = "Администрация"
	ar_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ar_name.add_theme_font_size_override("font_size", 12)
	ar_name.add_theme_color_override("font_color", Color.WHITE)
	ar_top.add_child(ar_name)

	var ar_time := Label.new()
	ar_time.text = "14:15"
	ar_time.add_theme_font_size_override("font_size", 10)
	ar_time.add_theme_color_override("font_color", Color(0.78, 0.88, 0.98))
	ar_top.add_child(ar_time)

	var ar_bot := HBoxContainer.new()
	ar_bot.add_theme_constant_override("separation", 4)
	ar_v.add_child(ar_bot)

	_tg_chat_preview_lbl = Label.new()
	_tg_chat_preview_lbl.text = "Итоги пары ПО-2409"
	_tg_chat_preview_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tg_chat_preview_lbl.clip_text = true
	_tg_chat_preview_lbl.add_theme_font_size_override("font_size", 11)
	_tg_chat_preview_lbl.add_theme_color_override("font_color", Color(0.82, 0.90, 0.98))
	ar_bot.add_child(_tg_chat_preview_lbl)

	_tg_unread_badge = PanelContainer.new()
	_tg_unread_badge.custom_minimum_size = Vector2(18.0, 18.0)
	var ub_st := StyleBoxFlat.new()
	ub_st.bg_color = TG_BLUE
	ub_st.set_corner_radius_all(9)
	_tg_unread_badge.add_theme_stylebox_override("panel", ub_st)
	ar_bot.add_child(_tg_unread_badge)

	_tg_unread_lbl = Label.new()
	_tg_unread_lbl.text = "1"
	_tg_unread_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tg_unread_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tg_unread_lbl.add_theme_font_size_override("font_size", 10)
	_tg_unread_lbl.add_theme_color_override("font_color", Color.WHITE)
	_tg_unread_badge.add_child(_tg_unread_lbl)

	var dummy_chats: Array = [
		{"init": "УЧ", "col": Color(0.28, 0.56, 0.44), "name": "Учебная часть", "msg": "Расписание на неделю", "time": "13:40"},
		{"init": "КИ", "col": Color(0.45, 0.36, 0.68), "name": "Кафедра ИТ", "msg": "Методичка по лабе №23", "time": "12:10"},
		{"init": "ПО", "col": Color(0.62, 0.46, 0.24), "name": "Куратор ПО-2409", "msg": "Посещаемость на 3 паре", "time": "Вчера"},
		{"init": "МС", "col": Color(0.32, 0.46, 0.62), "name": "Преподаватели", "msg": "Ок, коллеги", "time": "Пн"},
	]
	for dc in dummy_chats:
		var d_row := HBoxContainer.new()
		d_row.add_theme_constant_override("separation", 8)
		cl_box.add_child(d_row)

		var d_av := PanelContainer.new()
		d_av.custom_minimum_size = Vector2(32.0, 32.0)
		var dav_st := StyleBoxFlat.new()
		dav_st.bg_color = dc["col"]
		dav_st.set_corner_radius_all(16)
		d_av.add_theme_stylebox_override("panel", dav_st)
		d_row.add_child(d_av)

		var d_al := Label.new()
		d_al.text = str(dc["init"])
		d_al.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		d_al.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		d_al.add_theme_font_size_override("font_size", 11)
		d_al.add_theme_color_override("font_color", Color.WHITE)
		d_av.add_child(d_al)

		var d_v := VBoxContainer.new()
		d_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d_v.add_theme_constant_override("separation", 1)
		d_row.add_child(d_v)

		var dt := HBoxContainer.new()
		d_v.add_child(dt)
		var dn := Label.new()
		dn.text = str(dc["name"])
		dn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dn.add_theme_font_size_override("font_size", 11)
		dn.add_theme_color_override("font_color", TG_TEXT)
		dt.add_child(dn)
		var dtm := Label.new()
		dtm.text = str(dc["time"])
		dtm.add_theme_font_size_override("font_size", 10)
		dtm.add_theme_color_override("font_color", TG_MUTED)
		dt.add_child(dtm)

		var dm := Label.new()
		dm.text = str(dc["msg"])
		dm.clip_text = true
		dm.add_theme_font_size_override("font_size", 11)
		dm.add_theme_color_override("font_color", TG_MUTED)
		d_v.add_child(dm)

	# 3. Основная область переписки справа
	var chat_col := VBoxContainer.new()
	chat_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chat_col.add_theme_constant_override("separation", 0)
	cols.add_child(chat_col)

	var chat_head := PanelContainer.new()
	var ch_st := StyleBoxFlat.new()
	ch_st.bg_color = TG_BG_CHATS
	ch_st.border_color = TG_BORDER
	ch_st.border_width_bottom = 1
	ch_st.content_margin_left = 14.0
	ch_st.content_margin_right = 14.0
	ch_st.content_margin_top = 8.0
	ch_st.content_margin_bottom = 8.0
	chat_head.add_theme_stylebox_override("panel", ch_st)
	chat_col.add_child(chat_head)

	var ch_row := HBoxContainer.new()
	ch_row.add_theme_constant_override("separation", 10)
	chat_head.add_child(ch_row)

	var h_av := PanelContainer.new()
	h_av.custom_minimum_size = Vector2(32.0, 32.0)
	_tg_head_avatar_style = StyleBoxFlat.new()
	_tg_head_avatar_style.bg_color = TG_BLUE
	_tg_head_avatar_style.set_corner_radius_all(16)
	h_av.add_theme_stylebox_override("panel", _tg_head_avatar_style)
	ch_row.add_child(h_av)

	var h_avl := Label.new()
	h_avl.text = "АК"
	h_avl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h_avl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h_avl.add_theme_font_size_override("font_size", 11)
	h_avl.add_theme_color_override("font_color", Color.WHITE)
	h_av.add_child(h_avl)

	var ch_txt := VBoxContainer.new()
	ch_txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch_txt.add_theme_constant_override("separation", 1)
	ch_row.add_child(ch_txt)

	var ch_name := Label.new()
	ch_name.text = "Администрация колледжа"
	ch_name.add_theme_font_size_override("font_size", 13)
	ch_name.add_theme_color_override("font_color", TG_TEXT)
	ch_txt.add_child(ch_name)

	_tg_header_sub_lbl = Label.new()
	_tg_header_sub_lbl.text = "официальный канал · в сети"
	_tg_header_sub_lbl.add_theme_font_size_override("font_size", 11)
	_tg_header_sub_lbl.add_theme_color_override("font_color", TG_MUTED)
	ch_txt.add_child(_tg_header_sub_lbl)

	var ch_icons := Label.new()
	ch_icons.text = "🔍   ⋮"
	ch_icons.add_theme_font_size_override("font_size", 14)
	ch_icons.add_theme_color_override("font_color", TG_MUTED)
	ch_row.add_child(ch_icons)

	# Лента сообщений на ночном фоне Telegram
	var chat_bg := PanelContainer.new()
	chat_bg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var cbg_st := StyleBoxFlat.new()
	cbg_st.bg_color = TG_BG_CHAT
	cbg_st.set_content_margin_all(0)
	chat_bg.add_theme_stylebox_override("panel", cbg_st)
	chat_col.add_child(chat_bg)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	chat_bg.add_child(scroll)

	var feed_pad := MarginContainer.new()
	feed_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feed_pad.add_theme_constant_override("margin_left", 14)
	feed_pad.add_theme_constant_override("margin_top", 10)
	feed_pad.add_theme_constant_override("margin_right", 16)
	feed_pad.add_theme_constant_override("margin_bottom", 12)
	scroll.add_child(feed_pad)

	var feed := VBoxContainer.new()
	feed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feed.add_theme_constant_override("separation", 8)
	feed_pad.add_child(feed)

	var date_center := CenterContainer.new()
	feed.add_child(date_center)

	var date_pill := PanelContainer.new()
	var dp_st := StyleBoxFlat.new()
	dp_st.bg_color = Color(0.11, 0.16, 0.22, 0.85)
	dp_st.set_corner_radius_all(10)
	dp_st.content_margin_left = 12.0
	dp_st.content_margin_right = 12.0
	dp_st.content_margin_top = 3.0
	dp_st.content_margin_bottom = 3.0
	date_pill.add_theme_stylebox_override("panel", dp_st)
	date_center.add_child(date_pill)

	var date_lbl := Label.new()
	date_lbl.text = "Сегодня"
	date_lbl.add_theme_font_size_override("font_size", 11)
	date_lbl.add_theme_color_override("font_color", TG_TEXT)
	date_pill.add_child(date_lbl)

	var msg_row := HBoxContainer.new()
	msg_row.add_theme_constant_override("separation", 8)
	feed.add_child(msg_row)

	var av_col := VBoxContainer.new()
	av_col.alignment = BoxContainer.ALIGNMENT_END
	msg_row.add_child(av_col)

	var m_av := PanelContainer.new()
	m_av.custom_minimum_size = Vector2(28.0, 28.0)
	_tg_msg_avatar_style = StyleBoxFlat.new()
	_tg_msg_avatar_style.bg_color = TG_BLUE
	_tg_msg_avatar_style.set_corner_radius_all(14)
	m_av.add_theme_stylebox_override("panel", _tg_msg_avatar_style)
	av_col.add_child(m_av)

	var m_avl := Label.new()
	m_avl.text = "АК"
	m_avl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m_avl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	m_avl.add_theme_font_size_override("font_size", 10)
	m_avl.add_theme_color_override("font_color", Color.WHITE)
	m_av.add_child(m_avl)

	var bubbles_col := VBoxContainer.new()
	bubbles_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bubbles_col.add_theme_constant_override("separation", 6)
	msg_row.add_child(bubbles_col)

	# Пузырь 1: Заголовок письма
	var b1 := PanelContainer.new()
	var b1_st := StyleBoxFlat.new()
	b1_st.bg_color = TG_BUBBLE_IN
	b1_st.set_corner_radius_all(10)
	b1_st.corner_radius_bottom_left = 3
	b1_st.set_content_margin_all(10)
	b1.add_theme_stylebox_override("panel", b1_st)
	bubbles_col.add_child(b1)

	var b1_v := VBoxContainer.new()
	b1_v.add_theme_constant_override("separation", 3)
	b1.add_child(b1_v)

	_letter_title_lbl = Label.new()
	_letter_title_lbl.add_theme_font_size_override("font_size", 15)
	_letter_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b1_v.add_child(_letter_title_lbl)

	var b1_meta := Label.new()
	b1_meta.text = "14:15 ✓✓"
	b1_meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b1_meta.add_theme_font_size_override("font_size", 10)
	b1_meta.add_theme_color_override("font_color", TG_MUTED)
	b1_v.add_child(b1_meta)

	# Пузырь 2: Текст письма
	var b2 := PanelContainer.new()
	var b2_st := StyleBoxFlat.new()
	b2_st.bg_color = TG_BUBBLE_IN
	b2_st.set_corner_radius_all(10)
	b2_st.corner_radius_top_left = 3
	b2_st.corner_radius_bottom_left = 3
	b2_st.set_content_margin_all(10)
	b2.add_theme_stylebox_override("panel", b2_st)
	bubbles_col.add_child(b2)

	var b2_v := VBoxContainer.new()
	b2_v.add_theme_constant_override("separation", 4)
	b2.add_child(b2_v)

	_letter_body_lbl = Label.new()
	_letter_body_lbl.add_theme_font_size_override("font_size", 13)
	_letter_body_lbl.add_theme_color_override("font_color", TG_TEXT)
	_letter_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b2_v.add_child(_letter_body_lbl)

	var b2_meta := Label.new()
	b2_meta.text = "14:15 ✓✓"
	b2_meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b2_meta.add_theme_font_size_override("font_size", 10)
	b2_meta.add_theme_color_override("font_color", TG_MUTED)
	b2_v.add_child(b2_meta)

	# Пузырь 3: Вложение ведомости Excel
	var b_file := PanelContainer.new()
	var bf_st := StyleBoxFlat.new()
	bf_st.bg_color = TG_BUBBLE_IN
	bf_st.set_corner_radius_all(10)
	bf_st.corner_radius_top_left = 3
	bf_st.set_content_margin_all(9)
	b_file.add_theme_stylebox_override("panel", bf_st)
	bubbles_col.add_child(b_file)

	var bf_row := HBoxContainer.new()
	bf_row.add_theme_constant_override("separation", 10)
	b_file.add_child(bf_row)

	var f_ico := PanelContainer.new()
	f_ico.custom_minimum_size = Vector2(38.0, 38.0)
	var fi_st := StyleBoxFlat.new()
	fi_st.bg_color = EX_GREEN
	fi_st.set_corner_radius_all(8)
	f_ico.add_theme_stylebox_override("panel", fi_st)
	bf_row.add_child(f_ico)

	var fi_lbl := Label.new()
	fi_lbl.text = "XLS"
	fi_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fi_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fi_lbl.add_theme_font_size_override("font_size", 11)
	fi_lbl.add_theme_color_override("font_color", Color.WHITE)
	f_ico.add_child(fi_lbl)

	var f_info := VBoxContainer.new()
	f_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f_info.add_theme_constant_override("separation", 1)
	bf_row.add_child(f_info)

	var f_name := Label.new()
	f_name.text = "Ведомость_ПО-2409.xlsx"
	f_name.add_theme_font_size_override("font_size", 12)
	f_name.add_theme_color_override("font_color", TG_TEXT)
	f_info.add_child(f_name)

	var f_size := Label.new()
	f_size.text = "42.4 КБ · Итоговый отчёт Excel"
	f_size.add_theme_font_size_override("font_size", 10)
	f_size.add_theme_color_override("font_color", TG_MUTED)
	f_info.add_child(f_size)

	var f_open := Button.new()
	f_open.text = "Открыть"
	f_open.custom_minimum_size = Vector2(74.0, 26.0)
	f_open.focus_mode = Control.FOCUS_NONE
	f_open.pressed.connect(_close_letter)
	bf_row.add_child(f_open)

	# Пузырь 4: Замечания комиссии (скрыт при победе)
	_letter_tips_box = VBoxContainer.new()
	_letter_tips_box.add_theme_constant_override("separation", 4)
	_letter_tips_box.visible = false
	bubbles_col.add_child(_letter_tips_box)

	var b_tips := PanelContainer.new()
	var bt_st := StyleBoxFlat.new()
	bt_st.bg_color = Color(0.14, 0.13, 0.16)
	bt_st.border_color = Color(0.75, 0.45, 0.22, 0.7)
	bt_st.border_width_left = 3
	bt_st.set_corner_radius_all(8)
	bt_st.set_content_margin_all(10)
	b_tips.add_theme_stylebox_override("panel", bt_st)
	_letter_tips_box.add_child(b_tips)

	var bt_v := VBoxContainer.new()
	bt_v.add_theme_constant_override("separation", 4)
	b_tips.add_child(bt_v)

	var tips_head := Label.new()
	tips_head.text = "Замечания комиссии:"
	tips_head.add_theme_font_size_override("font_size", 13)
	tips_head.add_theme_color_override("font_color", Color(0.95, 0.82, 0.48))
	bt_v.add_child(tips_head)

	_letter_tips_lbl = Label.new()
	_letter_tips_lbl.add_theme_font_size_override("font_size", 12)
	_letter_tips_lbl.add_theme_color_override("font_color", TG_TEXT)
	_letter_tips_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bt_v.add_child(_letter_tips_lbl)

	# Нижняя панель Telegram и кнопки
	var bot_bar := PanelContainer.new()
	var bb_st := StyleBoxFlat.new()
	bb_st.bg_color = TG_BG_CHATS
	bb_st.border_color = TG_BORDER
	bb_st.border_width_top = 1
	bb_st.content_margin_left = 12.0
	bb_st.content_margin_right = 12.0
	bb_st.content_margin_top = 8.0
	bb_st.content_margin_bottom = 8.0
	bot_bar.add_theme_stylebox_override("panel", bb_st)
	chat_col.add_child(bot_bar)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	bot_bar.add_child(buttons)

	var muted_input := Label.new()
	muted_input.text = "Ответы в этом канале отключены"
	muted_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	muted_input.add_theme_font_size_override("font_size", 12)
	muted_input.add_theme_color_override("font_color", TG_MUTED)
	buttons.add_child(muted_input)

	var back_btn := Button.new()
	back_btn.text = "К ведомости"
	back_btn.custom_minimum_size = Vector2(118.0, 32.0)
	back_btn.focus_mode = Control.FOCUS_NONE
	back_btn.pressed.connect(_close_letter)
	buttons.add_child(back_btn)

	var menu_btn := Button.new()
	menu_btn.text = "В главное меню"
	menu_btn.custom_minimum_size = Vector2(132.0, 32.0)
	menu_btn.focus_mode = Control.FOCUS_NONE
	menu_btn.pressed.connect(_on_menu_pressed)
	buttons.add_child(menu_btn)

	var restart_btn := Button.new()
	restart_btn.text = "Заново"
	restart_btn.custom_minimum_size = Vector2(96.0, 32.0)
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


func _update_stars_view(stars_val: int, stars_lbl_txt: String, cheated_cnt: int) -> void:
	if _stars_title_lbl != null:
		var suffix: String = " (%d списало)" % cheated_cnt if stars_val < 5 and cheated_cnt > 0 else ""
		_stars_title_lbl.text = "Оценка: %d / 5  |  %s%s" % [stars_val, stars_lbl_txt, suffix]
		var txt_col := Color(0.98, 0.88, 0.42) if stars_val >= 4 else (Color(0.96, 0.72, 0.32) if stars_val == 3 else Color(0.98, 0.48, 0.44))
		_stars_title_lbl.add_theme_color_override("font_color", txt_col)

	for i in range(_star_labels.size()):
		var lbl: Label = _star_labels[i]
		lbl.text = "★" if i < stars_val else "☆"
		lbl.scale = Vector2.ONE
		lbl.add_theme_color_override("font_color", Color(0.32, 0.36, 0.42))


func _animate_stars(stars_val: int) -> void:
	for i in range(mini(stars_val, _star_labels.size())):
		var lbl: Label = _star_labels[i]
		lbl.scale = Vector2(0.4, 0.4)
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_interval(0.10 * float(i))
		tw.tween_callback(func() -> void:
			lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.16))
			var ui_fx := get_node_or_null("/root/UiFx")
			if ui_fx != null and ui_fx.has_method("play_click"):
				ui_fx.play_click()
		)
		tw.tween_property(lbl, "scale", Vector2(1.22, 1.22), 0.12)
		tw.tween_property(lbl, "scale", Vector2.ONE, 0.10)


func _reset_survey_ui() -> void:
	for b in _survey_btns:
		if b != null:
			b.disabled = false
	if _survey_status_lbl != null:
		_survey_status_lbl.text = ""


func _on_survey_rated(rating: int) -> void:
	var val: int = clampi(rating, 1, 5)
	if not bool(get_meta("skip_profile_save", false)):
		var data: Dictionary = SaveServiceScript.load_data()
		var upd: Dictionary = SaveServiceScript.record_survey_rating(data, val)
		SaveServiceScript.save_data(upd)
	for b in _survey_btns:
		if b != null:
			b.disabled = true
	if _survey_status_lbl != null:
		_survey_status_lbl.text = "Спасибо за оценку: %d/5!" % val
