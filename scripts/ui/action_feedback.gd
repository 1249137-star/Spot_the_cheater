extends CanvasLayer

## Лёгкий динамичный HUD: счётчик пойманных нарушений под FPS и короткие тосты событий.

const StudentStateScript = preload("res://scripts/students/student_state.gd")

var caught_count: int = 0
var _caught_lbl: Label = null
var _stage_panel: PanelContainer = null
var _stage_style: StyleBoxFlat = null
var _stage_lbl: Label = null
var _toast_panel: PanelContainer = null
var _toast_style: StyleBoxFlat = null
var _toast_lbl: Label = null
var _toast_timer: float = 0.0
var _toast_tween: Tween = null


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("action_feedback")
	_build_ui()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer = maxf(_toast_timer - delta, 0.0)
		if _toast_timer <= 0.0:
			_toast_panel.visible = false
	_update_stage_banner()


func _update_stage_banner() -> void:
	if _stage_panel == null or _stage_lbl == null:
		return
	var tut := get_tree().get_first_node_in_group("interactive_tutorial")
	var session := get_tree().get_first_node_in_group("game_session")
	if tut != null and bool(tut.get("active")):
		_stage_panel.visible = false
		return
	if session != null and bool(session.get("finished")):
		if bool(session.get("awaiting_pc_result")):
			var ov := get_tree().get_first_node_in_group("cctv_overlay")
			if ov != null and bool(ov.get("is_open")):
				_stage_panel.visible = false
			else:
				_stage_lbl.text = "Пара окончена! Подойдите к своему ПК (C / ПКМ) и откройте итоги пары"
				_stage_panel.visible = true
		else:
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
		txt = "Этап 1/4: Откройте Excel на ПК, выберите сложность и нажмите Начать урок"
	elif not phones_ok:
		txt = "Этап 2/4: Соберите, пересчитайте и проверьте телефоны в коробке (E)"
	elif not published:
		txt = "Этап 3/4: Откройте Google на ПК и отправьте ЛР №23 (запустится таймер)"
	else:
		var done_cnt: int = 0
		var sleeper_place: String = ""
		var pending_variants: int = 0
		var manager = session.get("student_manager") if session != null else null
		if manager != null:
			for st in manager.students:
				if int(st.state) == StudentStateScript.State.DONE:
					done_cnt += 1
				if int(st.state) == StudentStateScript.State.SLEEP and sleeper_place.is_empty():
					sleeper_place = str(st.place)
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
		elif pending_variants > 0:
			txt = "Нарушители ждут +вариант (%d) · подойдите [V] или откройте Excel [C]" % pending_variants
			border_col = Color(0.96, 0.42, 0.24, 0.95)
		elif session != null and float(session.get("time_left")) <= 60.0:
			txt = "Финальная минута! Сдали: %d/15 · Поймано: %d · Следите за классом и Veyon [C]" % [done_cnt, caught_count]
			border_col = Color(0.95, 0.68, 0.20, 0.95)
		else:
			txt = "Пара идёт · Сдали: %d/15 · Поймано: %d · Проверяйте Veyon [C] и обходите ряды" % [done_cnt, caught_count]

	if _stage_style != null:
		_stage_style.border_color = border_col
	_stage_lbl.text = txt
	_stage_panel.visible = true


func add_caught() -> void:
	caught_count += 1
	_caught_lbl.text = "Поймано: %d" % caught_count


func show_toast(text: String, kind: String = "info", duration: float = 3.0) -> void:
	if _toast_lbl == null:
		return
	_toast_lbl.text = text
	match kind:
		"good":
			_toast_style.border_color = Color(0.28, 0.82, 0.46, 1.0)
			_toast_lbl.add_theme_color_override("font_color", Color(0.75, 0.98, 0.82))
		"warn":
			_toast_style.border_color = Color(0.95, 0.52, 0.22, 1.0)
			_toast_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.72))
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

	_caught_lbl = Label.new()
	_caught_lbl.text = "Поймано: 0"
	_caught_lbl.offset_left = 16.0
	_caught_lbl.offset_top = 40.0
	_caught_lbl.offset_right = 220.0
	_caught_lbl.offset_bottom = 68.0
	_caught_lbl.add_theme_font_size_override("font_size", 18)
	_caught_lbl.add_theme_color_override("font_color", Color(0.55, 0.95, 0.68))
	_caught_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	_caught_lbl.add_theme_constant_override("outline_size", 4)
	_caught_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_caught_lbl)

	var stage_center := CenterContainer.new()
	stage_center.anchor_left = 0.0
	stage_center.anchor_top = 0.0
	stage_center.anchor_right = 1.0
	stage_center.anchor_bottom = 0.0
	stage_center.offset_top = 10.0
	stage_center.offset_bottom = 44.0
	stage_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(stage_center)

	_stage_panel = PanelContainer.new()
	_stage_panel.visible = false
	_stage_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st_st := StyleBoxFlat.new()
	st_st.bg_color = Color(0.05, 0.08, 0.13, 0.90)
	st_st.border_color = Color(0.32, 0.58, 0.92, 0.88)
	st_st.set_border_width_all(1)
	st_st.border_width_left = 4
	st_st.set_corner_radius_all(8)
	st_st.content_margin_left = 14.0
	st_st.content_margin_right = 14.0
	st_st.content_margin_top = 5.0
	st_st.content_margin_bottom = 5.0
	_stage_style = st_st
	_stage_panel.add_theme_stylebox_override("panel", st_st)
	stage_center.add_child(_stage_panel)

	_stage_lbl = Label.new()
	_stage_lbl.add_theme_font_size_override("font_size", 13)
	_stage_lbl.add_theme_color_override("font_color", Color(0.88, 0.94, 1.0))
	_stage_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_panel.add_child(_stage_lbl)

	var top_center := CenterContainer.new()
	top_center.anchor_left = 0.0
	top_center.anchor_top = 0.0
	top_center.anchor_right = 1.0
	top_center.anchor_bottom = 0.0
	top_center.offset_top = 104.0
	top_center.offset_bottom = 154.0
	top_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_center)

	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_style = StyleBoxFlat.new()
	_toast_style.bg_color = Color(0.045, 0.065, 0.085, 0.92)
	_toast_style.border_color = Color(0.32, 0.56, 0.78, 1.0)
	_toast_style.set_border_width_all(2)
	_toast_style.set_corner_radius_all(6)
	_toast_style.set_content_margin_all(8)
	_toast_panel.add_theme_stylebox_override("panel", _toast_style)
	top_center.add_child(_toast_panel)

	_toast_lbl = Label.new()
	_toast_lbl.add_theme_font_size_override("font_size", 14)
	_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_child(_toast_lbl)
