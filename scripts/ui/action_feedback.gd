extends CanvasLayer

## Лёгкий динамичный HUD: счётчик пойманных нарушений под FPS и короткие тосты событий.

const StudentStateScript = preload("res://scripts/students/student_state.gd")
const SaveServiceScript = preload("res://scripts/core/save_service.gd")

var caught_count: int = 0
var _colorblind_mode: bool = false
var _streak_count: int = 0
var _caught_lbl: Label = null
var _trust_lbl: Label = null
var _stage_panel: PanelContainer = null
var _stage_style: StyleBoxFlat = null
var _stage_lbl: Label = null
var _toast_panel: PanelContainer = null
var _toast_style: StyleBoxFlat = null
var _toast_lbl: Label = null
var _toast_timer: float = 0.0
var _toast_tween: Tween = null
var _hud_refresh_t: float = 0.0
var _last_trust_val: int = -1
var _last_stage_txt: String = ""
var _last_stage_vis: bool = false
var _last_stage_border: Color = Color.TRANSPARENT


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("action_feedback")
	_colorblind_mode = bool(SaveServiceScript.get_setting(SaveServiceScript.load_data(), "colorblind_mode", false))
	var bus := get_node_or_null("/root/Bus")
	if bus != null and bus.has_signal("setting_changed"):
		bus.setting_changed.connect(_on_setting_changed)
	_build_ui()
	_update_trust_label()
	_update_stage_banner()


func _on_setting_changed(key: String, value: Variant) -> void:
	if key == "colorblind_mode":
		_colorblind_mode = bool(value)
		_last_trust_val = -1
		_update_trust_label()
		_update_caught_label_color()


func _update_caught_label_color() -> void:
	if _caught_lbl == null:
		return
	if _colorblind_mode:
		_caught_lbl.add_theme_color_override("font_color", Color(0.35, 0.85, 1.0))
	else:
		_caught_lbl.add_theme_color_override("font_color", Color(0.45, 0.95, 0.66))


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer = maxf(_toast_timer - delta, 0.0)
		if _toast_timer <= 0.0:
			_toast_panel.visible = false
	_hud_refresh_t += delta
	if _hud_refresh_t >= 0.20:
		_hud_refresh_t = 0.0
		_update_trust_label()
		_update_stage_banner()


func _update_trust_label() -> void:
	if _trust_lbl == null:
		return
	var session := get_tree().get_first_node_in_group("game_session")
	var trust_val: int = 7
	if session != null and session.get("controller") != null:
		trust_val = int(session.get("controller").trust)
	if trust_val == _last_trust_val:
		return
	_last_trust_val = trust_val
	if _colorblind_mode:
		var tag: String = " [OK]" if trust_val >= 8 else (" [!]" if trust_val < 5 else "")
		_trust_lbl.text = "Доверие: %d/10%s" % [trust_val, tag]
		if trust_val >= 8:
			_trust_lbl.add_theme_color_override("font_color", Color(0.35, 0.85, 1.0))
		elif trust_val >= 5:
			_trust_lbl.add_theme_color_override("font_color", Color(0.92, 0.94, 0.98))
		else:
			_trust_lbl.add_theme_color_override("font_color", Color(1.0, 0.62, 0.14))
	else:
		_trust_lbl.text = "Доверие: %d/10" % trust_val
		if trust_val >= 8:
			_trust_lbl.add_theme_color_override("font_color", Color(0.55, 0.95, 0.68))
		elif trust_val >= 6:
			_trust_lbl.add_theme_color_override("font_color", Color(0.98, 0.82, 0.36))
		else:
			_trust_lbl.add_theme_color_override("font_color", Color(0.98, 0.42, 0.38))


func _update_stage_banner() -> void:
	if _stage_panel == null or _stage_lbl == null:
		return
	var tut := get_tree().get_first_node_in_group("interactive_tutorial")
	var session := get_tree().get_first_node_in_group("game_session")
	if tut != null and bool(tut.get("active")):
		if _last_stage_vis:
			_last_stage_vis = false
			_stage_panel.visible = false
		return
	if session != null and bool(session.get("finished")):
		if bool(session.get("awaiting_pc_result")):
			var ov := get_tree().get_first_node_in_group("cctv_overlay")
			if ov != null and bool(ov.get("is_open")):
				if _last_stage_vis:
					_last_stage_vis = false
					_stage_panel.visible = false
			else:
				var end_txt := "Пара окончена! Подойдите к своему ПК (C / ПКМ) и откройте итоги пары"
				if _last_stage_txt != end_txt:
					_last_stage_txt = end_txt
					_stage_lbl.text = end_txt
				if not _last_stage_vis:
					_last_stage_vis = true
					_stage_panel.visible = true
		else:
			if _last_stage_vis:
				_last_stage_vis = false
				_stage_panel.visible = false
		return

	var overlay := get_tree().get_first_node_in_group("cctv_overlay")
	var pc_on: bool = overlay != null and bool(overlay.get("pc_powered_on"))
	var started: bool = session != null and bool(session.get("lesson_started"))
	var box := get_tree().get_first_node_in_group("phone_box")
	var phones_ok: bool = box != null and box.has_method("is_inspection_done") and bool(box.is_inspection_done())
	var published: bool = session != null and bool(session.get("lab_published"))

	var txt := ""
	var border_col := Color(0.32, 0.58, 0.92, 0.88)
	if not pc_on:
		txt = "Этап 1/4: Откройте компьютер у стола (C / ПКМ) и включите ПК"
	elif not started:
		txt = "Этап 1/4: Откройте Excel на ПК, выберите уровень пары и нажмите Начать урок"
	elif not phones_ok:
		txt = "Этап 2/4: Соберите, пересчитайте и проверьте телефоны в коробке (E)"
	elif not published:
		txt = "Этап 3/4: Откройте Google на ПК и отправьте ЛР №23 (запустится таймер)"
	else:
		var done_cnt: int = 0
		var sleeper_place: String = ""
		var question_place: String = ""
		var pending_variants: int = 0
		var manager = session.get("student_manager") if session != null else null
		if manager != null:
			for st in manager.students:
				if int(st.state) == StudentStateScript.State.DONE:
					done_cnt += 1
				if int(st.state) == StudentStateScript.State.SLEEP and sleeper_place.is_empty():
					sleeper_place = str(st.place)
				if int(st.state) == StudentStateScript.State.QUESTION and question_place.is_empty():
					question_place = str(st.place)
				if session != null and session.has_method("check_extra_variant_permission"):
					var perm: Dictionary = session.check_extra_variant_permission(str(st.place))
					if bool(perm.get("allowed", false)):
						pending_variants += 1

		var active_lab = session.get("_active_lab_student") if session != null else null
		var lab_dlg := get_tree().get_first_node_in_group("lab_check_dialog")
		if active_lab != null and lab_dlg != null and bool(lab_dlg.get("_prompt_visible")):
			txt = "К столу подошёл %s (%s) сдавать лабу · [Y] проверить  [N] отказать" % [str(active_lab.name), str(active_lab.place)]
			border_col = Color(0.26, 0.78, 0.96, 0.95)
		elif not sleeper_place.is_empty():
			txt = "Кто-то уснул на паре (%s)! Найдите облачко Zzz и разбудите [E]" % sleeper_place
			border_col = Color(0.62, 0.44, 0.96, 0.95)
		elif not question_place.is_empty():
			txt = "Ученик %s просит помощи · подойдите к парте и нажмите [E]" % question_place
			border_col = Color(0.24, 0.72, 0.96, 0.95)
		elif pending_variants > 0:
			txt = "Нарушители ждут +вариант (%d) · подойдите [V] или откройте Excel [C]" % pending_variants
			border_col = Color(0.96, 0.42, 0.24, 0.95)
		elif session != null and float(session.get("time_left")) <= 60.0:
			txt = "Финальная минута! Сдали: %d/15 · Поймано: %d · Следите за классом и Veyon [C]" % [done_cnt, caught_count]
			border_col = Color(0.95, 0.68, 0.20, 0.95)
		else:
			txt = "Пара идёт · Сдали: %d/15 · Поймано: %d · Проверяйте Veyon [C] и обходите ряды" % [done_cnt, caught_count]

	if _stage_style != null and _last_stage_border != border_col:
		_last_stage_border = border_col
		_stage_style.border_color = border_col
	if _last_stage_txt != txt:
		_last_stage_txt = txt
		_stage_lbl.text = txt
	if not _last_stage_vis:
		_last_stage_vis = true
		_stage_panel.visible = true


## Увеличивает счётчик пойманных нарушений на единицу.
func add_caught() -> void:
	caught_count += 1
	_refresh_caught_label()


## Обновляет серию поимок и её отображение.
func set_streak(val: int) -> void:
	_streak_count = maxi(val, 0)
	_refresh_caught_label()


func _refresh_caught_label() -> void:
	if _caught_lbl == null:
		return
	if _streak_count >= 2:
		_caught_lbl.text = "Поймано: %d · Серия x%d" % [caught_count, _streak_count]
	else:
		_caught_lbl.text = "Поймано: %d" % caught_count


## Показывает короткий тост события с цветом по типу kind.
func show_toast(text: String, kind: String = "info", duration: float = 3.0) -> void:
	if _toast_lbl == null:
		return
	_toast_lbl.text = text
	match kind:
		"good":
			if _colorblind_mode:
				_toast_style.border_color = Color(0.28, 0.78, 1.0, 1.0)
				_toast_lbl.add_theme_color_override("font_color", Color(0.76, 0.94, 1.0))
			else:
				_toast_style.border_color = Color(0.28, 0.82, 0.46, 1.0)
				_toast_lbl.add_theme_color_override("font_color", Color(0.75, 0.98, 0.82))
		"warn":
			_toast_style.border_color = Color(1.0, 0.62, 0.14, 1.0) if _colorblind_mode else Color(0.95, 0.52, 0.22, 1.0)
			_toast_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.65) if _colorblind_mode else Color(1.0, 0.86, 0.72))
		_:
			_toast_style.border_color = Color(0.32, 0.56, 0.78, 1.0)
			_toast_lbl.add_theme_color_override("font_color", Color(0.9, 0.94, 0.98))

	_toast_panel.visible = true
	_toast_timer = duration
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_panel.modulate.a = 0.0
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.18)


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var stats_panel := PanelContainer.new()
	stats_panel.offset_left = 16.0
	stats_panel.offset_top = 42.0
	stats_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stats_st := StyleBoxFlat.new()
	stats_st.bg_color = Color(0.08, 0.09, 0.12, 0.82)
	stats_st.border_color = Color(1.0, 1.0, 1.0, 0.14)
	stats_st.set_border_width_all(1)
	stats_st.set_corner_radius_all(10)
	stats_st.shadow_color = Color(0.0, 0.0, 0.0, 0.32)
	stats_st.shadow_size = 8
	stats_st.shadow_offset = Vector2(0.0, 2.0)
	stats_st.content_margin_left = 12.0
	stats_st.content_margin_right = 12.0
	stats_st.content_margin_top = 7.0
	stats_st.content_margin_bottom = 7.0
	stats_panel.add_theme_stylebox_override("panel", stats_st)
	root.add_child(stats_panel)

	var stats_vbox := VBoxContainer.new()
	stats_vbox.add_theme_constant_override("separation", 2)
	stats_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_panel.add_child(stats_vbox)

	_caught_lbl = Label.new()
	_caught_lbl.text = "Поймано: 0"
	_caught_lbl.add_theme_font_size_override("font_size", 15)
	_update_caught_label_color()
	_caught_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_vbox.add_child(_caught_lbl)

	_trust_lbl = Label.new()
	_trust_lbl.text = "Доверие: 70%"
	_trust_lbl.add_theme_font_size_override("font_size", 13)
	_trust_lbl.add_theme_color_override("font_color", Color(0.84, 0.90, 0.98))
	_trust_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_vbox.add_child(_trust_lbl)

	var stage_center := CenterContainer.new()
	stage_center.anchor_left = 0.0
	stage_center.anchor_top = 0.0
	stage_center.anchor_right = 1.0
	stage_center.anchor_bottom = 0.0
	stage_center.offset_top = 12.0
	stage_center.offset_bottom = 50.0
	stage_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(stage_center)

	_stage_panel = PanelContainer.new()
	_stage_panel.visible = false
	_stage_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st_st := StyleBoxFlat.new()
	st_st.bg_color = Color(0.05, 0.05, 0.07, 0.90)
	st_st.border_color = Color(0.86, 0.16, 0.18, 0.72)
	st_st.set_border_width_all(1)
	st_st.set_corner_radius_all(8)
	st_st.shadow_color = Color(0.0, 0.0, 0.0, 0.40)
	st_st.shadow_size = 8
	st_st.shadow_offset = Vector2(0.0, 2.0)
	st_st.content_margin_left = 18.0
	st_st.content_margin_right = 18.0
	st_st.content_margin_top = 7.0
	st_st.content_margin_bottom = 7.0
	_stage_style = st_st
	_stage_panel.add_theme_stylebox_override("panel", st_st)
	stage_center.add_child(_stage_panel)

	_stage_lbl = Label.new()
	_stage_lbl.add_theme_font_size_override("font_size", 13)
	_stage_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	_stage_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_panel.add_child(_stage_lbl)

	var top_center := CenterContainer.new()
	top_center.anchor_left = 0.0
	top_center.anchor_top = 0.0
	top_center.anchor_right = 1.0
	top_center.anchor_bottom = 0.0
	top_center.offset_top = 106.0
	top_center.offset_bottom = 162.0
	top_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_center)

	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_style = StyleBoxFlat.new()
	_toast_style.bg_color = Color(0.05, 0.05, 0.07, 0.94)
	_toast_style.border_color = Color(0.86, 0.16, 0.18, 0.85)
	_toast_style.set_border_width_all(1)
	_toast_style.set_corner_radius_all(8)
	_toast_style.shadow_color = Color(0.0, 0.0, 0.0, 0.40)
	_toast_style.shadow_size = 8
	_toast_style.shadow_offset = Vector2(0.0, 2.0)
	_toast_style.content_margin_left = 14.0
	_toast_style.content_margin_right = 14.0
	_toast_style.content_margin_top = 8.0
	_toast_style.content_margin_bottom = 8.0
	_toast_panel.add_theme_stylebox_override("panel", _toast_style)
	top_center.add_child(_toast_panel)

	_toast_lbl = Label.new()
	_toast_lbl.add_theme_font_size_override("font_size", 14)
	_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_child(_toast_lbl)
