class_name ToolsHud
extends CanvasLayer

## Панель инструментов преподавателя, карточка активных событий Director и карманное зеркало.

const StudentStateScript := preload("res://scripts/students/student_state.gd")

const TOOL_SPECS: Array[Dictionary] = [
	{"id": "wifi_off", "key": "Z", "title": "Wi-Fi", "tip": "Отключить Wi-Fi на 20 с (-8 доверия): рвёт ChatGPT, Google, Classroom"},
	{"id": "strict_glare", "key": "X", "title": "Взгляд", "tip": "Строгий взгляд на ученика под прицелом: прячет нарушителя (+риск соседям)"},
	{"id": "bluff", "key": "B", "title": "Блеф", "tip": "Блеф (1 раз за пару): рисковые читеры выдают себя; без читеров -10 доверия"},
	{"id": "mirror", "key": "M", "title": "Зеркало", "tip": "Карманное зеркало на 5 с: показывает учеников за вашей спиной"},
]

var _bar_panel: PanelContainer = null
var _buttons: Dictionary = {}
var _event_panel: PanelContainer = null
var _event_lbl: Label = null
var _mirror_panel: PanelContainer = null
var _mirror_lbl: Label = null


func _ready() -> void:
	layer = 28
	add_to_group("tools_hud")
	_build_ui()


func _build_ui() -> void:
	_bar_panel = PanelContainer.new()
	_bar_panel.name = "ToolsBar"
	_bar_panel.visible = false
	_bar_panel.anchor_left = 0.0
	_bar_panel.anchor_top = 1.0
	_bar_panel.anchor_right = 0.0
	_bar_panel.anchor_bottom = 1.0
	_bar_panel.offset_left = 18.0
	_bar_panel.offset_top = -66.0
	_bar_panel.offset_right = 500.0
	_bar_panel.offset_bottom = -16.0
	var bar_st := StyleBoxFlat.new()
	bar_st.bg_color = Color(0.06, 0.09, 0.14, 0.88)
	bar_st.border_color = Color(0.28, 0.52, 0.85, 0.82)
	bar_st.set_border_width_all(1)
	bar_st.set_corner_radius_all(8)
	bar_st.set_content_margin_all(6)
	_bar_panel.add_theme_stylebox_override("panel", bar_st)
	add_child(_bar_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	_bar_panel.add_child(hbox)

	for spec in TOOL_SPECS:
		var tid: String = str(spec["id"])
		var btn := Button.new()
		btn.text = "[%s] %s" % [str(spec["key"]), str(spec["title"])]
		btn.tooltip_text = str(spec.get("tip", ""))
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.add_theme_font_size_override("font_size", 12)
		btn.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
		btn.add_theme_color_override("font_disabled_color", Color(0.56, 0.62, 0.70))

		var b_st := StyleBoxFlat.new()
		b_st.bg_color = Color(0.12, 0.17, 0.26, 0.95)
		b_st.border_color = Color(0.35, 0.58, 0.90, 0.75)
		b_st.set_border_width_all(1)
		b_st.set_corner_radius_all(5)
		b_st.content_margin_left = 8.0
		b_st.content_margin_right = 8.0

		var d_st := b_st.duplicate() as StyleBoxFlat
		d_st.bg_color = Color(0.09, 0.11, 0.15, 0.80)
		d_st.border_color = Color(0.24, 0.28, 0.34, 0.55)

		btn.add_theme_stylebox_override("normal", b_st)
		btn.add_theme_stylebox_override("disabled", d_st)
		btn.pressed.connect(_on_tool_btn_pressed.bind(tid))
		hbox.add_child(btn)
		_buttons[tid] = btn

	_event_panel = PanelContainer.new()
	_event_panel.name = "DirectorEventPanel"
	_event_panel.visible = false
	_event_panel.anchor_left = 1.0
	_event_panel.anchor_top = 0.0
	_event_panel.anchor_right = 1.0
	_event_panel.anchor_bottom = 0.0
	_event_panel.offset_left = -345.0
	_event_panel.offset_top = 74.0
	_event_panel.offset_right = -18.0
	_event_panel.offset_bottom = 148.0
	var ev_st := StyleBoxFlat.new()
	ev_st.bg_color = Color(0.16, 0.08, 0.08, 0.92)
	ev_st.border_color = Color(0.92, 0.42, 0.32, 0.9)
	ev_st.set_border_width_all(1)
	ev_st.border_width_left = 4
	ev_st.set_corner_radius_all(7)
	ev_st.set_content_margin_all(8)
	_event_panel.add_theme_stylebox_override("panel", ev_st)
	add_child(_event_panel)

	_event_lbl = Label.new()
	_event_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_event_lbl.add_theme_font_size_override("font_size", 13)
	_event_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.85))
	_event_panel.add_child(_event_lbl)

	_mirror_panel = PanelContainer.new()
	_mirror_panel.name = "MirrorPanel"
	_mirror_panel.visible = false
	_mirror_panel.anchor_left = 0.0
	_mirror_panel.anchor_top = 1.0
	_mirror_panel.anchor_right = 0.0
	_mirror_panel.anchor_bottom = 1.0
	_mirror_panel.offset_left = 18.0
	_mirror_panel.offset_top = -212.0
	_mirror_panel.offset_right = 340.0
	_mirror_panel.offset_bottom = -74.0
	var m_st := StyleBoxFlat.new()
	m_st.bg_color = Color(0.05, 0.11, 0.16, 0.92)
	m_st.border_color = Color(0.35, 0.82, 0.95, 0.90)
	m_st.set_border_width_all(2)
	m_st.set_corner_radius_all(8)
	m_st.set_content_margin_all(8)
	_mirror_panel.add_theme_stylebox_override("panel", m_st)
	add_child(_mirror_panel)

	_mirror_lbl = Label.new()
	_mirror_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mirror_lbl.add_theme_font_size_override("font_size", 12)
	_mirror_lbl.add_theme_color_override("font_color", Color(0.86, 0.96, 1.0))
	_mirror_panel.add_child(_mirror_lbl)


func _on_tool_btn_pressed(tool_id: String) -> void:
	var session := get_tree().get_first_node_in_group("game_session")
	if session != null and session.has_method("use_teacher_tool"):
		session.use_teacher_tool(tool_id)


func _is_gameplay_input_free(session: Node) -> bool:
	if session == null or not bool(session.get("lesson_started")) or bool(session.get("finished")):
		return false
	if get_tree().paused:
		return false
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return false
	var overlay := get_tree().get_first_node_in_group("cctv_overlay")
	if overlay != null and bool(overlay.get("is_open")):
		return false
	var q_dlg := get_tree().get_first_node_in_group("question_dialog")
	if q_dlg != null and q_dlg.has_method("is_open") and bool(q_dlg.call("is_open")):
		return false
	var journal := get_tree().get_first_node_in_group("evidence_journal")
	if journal != null and bool(journal.get("visible")):
		return false
	return true


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var session := get_tree().get_first_node_in_group("game_session")
	if not _is_gameplay_input_free(session):
		return

	var key_event := event as InputEventKey
	var code: int = key_event.physical_keycode
	if code == KEY_Z:
		session.call("use_teacher_tool", "wifi_off")
		get_viewport().set_input_as_handled()
	elif code == KEY_X:
		session.call("use_teacher_tool", "strict_glare")
		get_viewport().set_input_as_handled()
	elif code == KEY_B:
		session.call("use_teacher_tool", "bluff")
		get_viewport().set_input_as_handled()
	elif code == KEY_M:
		session.call("use_teacher_tool", "mirror")
		get_viewport().set_input_as_handled()
	elif code == KEY_K:
		if bool(session.call("dismiss_teacher_call")):
			get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	var session := get_tree().get_first_node_in_group("game_session")
	if session == null or not bool(session.get("lesson_started")) or bool(session.get("finished")) or not bool(session.get("lab_published")):
		_bar_panel.visible = false
		_event_panel.visible = false
		_mirror_panel.visible = false
		return

	var overlay := get_tree().get_first_node_in_group("cctv_overlay")
	var pc_open: bool = overlay != null and bool(overlay.get("is_open"))

	var ts = session.get("tool_service")
	var visible_cnt: int = 0
	if ts != null:
		var allowed: Array = ts.get("allowed_tools")
		var bluff_used: bool = bool(ts.get("bluff_used"))
		for spec in TOOL_SPECS:
			var tid: String = str(spec["id"])
			var btn: Button = _buttons.get(tid, null)
			if btn == null:
				continue
			if not allowed.has(tid):
				btn.visible = false
				continue
			btn.visible = true
			visible_cnt += 1
			var base_txt: String = "[%s] %s" % [str(spec["key"]), str(spec["title"])]
			if bool(ts.call("is_active", tid)):
				var left_s: int = ceili(float(ts.call("get_active_left", tid)))
				btn.text = "%s (%dс)" % [str(spec["title"]), left_s]
				btn.disabled = true
			elif tid == "bluff" and bluff_used:
				btn.text = "[B] Исп."
				btn.disabled = true
			elif float(ts.call("get_cooldown", tid)) > 0.0:
				var cd_s: int = ceili(float(ts.call("get_cooldown", tid)))
				btn.text = "%s %dс" % [base_txt, cd_s]
				btn.disabled = true
			else:
				btn.text = base_txt
				btn.disabled = false
	_bar_panel.offset_right = 18.0 + float(maxi(visible_cnt, 1)) * 118.0
	_bar_panel.visible = (not pc_open) and (visible_cnt > 0)

	var dir = session.get("director")
	if dir != null:
		var ev_list: Array = dir.call("active_events_list")
		if ev_list.is_empty():
			_event_panel.visible = false
		else:
			var lines: Array[String] = []
			for eid_v in ev_list:
				var eid: String = str(eid_v)
				var title: String = str(dir.call("get_event_title", eid))
				var sec_left: int = ceili(float(dir.call("get_event_time_left", eid)))
				var row_str: String = "%s (%d с)" % [title, sec_left]
				if eid == "teacher_call":
					row_str += "\nНажмите [K], чтобы сбросить звонок"
				lines.append(row_str)
			_event_lbl.text = "\n".join(lines)
			_event_panel.visible = true
	else:
		_event_panel.visible = false

	if ts != null and bool(ts.call("is_mirror_active")):
		_mirror_panel.visible = true
		_mirror_lbl.text = _build_mirror_text(session)
	else:
		_mirror_panel.visible = false


func _build_mirror_text(session: Node) -> String:
	var lines: Array[String] = ["Карманное зеркало (вид сзади):"]
	var sm = session.get("student_manager")
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if sm == null or player == null:
		lines.append("Нет обзора")
		return "\n".join(lines)

	var cam := player.get_node_or_null("Camera3D") as Camera3D
	var origin: Vector3 = cam.global_position if cam != null else (player.global_position + Vector3(0.0, 1.6, 0.0))
	var fwd: Vector3 = (-cam.global_transform.basis.z).normalized() if cam != null else (-player.global_transform.basis.z).normalized()
	var desks: Dictionary = sm.get("_desk_positions")
	var students_arr: Array = sm.get("students")

	var priority_rows: Array[String] = []
	var calm_rows: Array[String] = []
	for st in students_arr:
		if st == null:
			continue
		var pl: String = str(st.place)
		var pos_v = desks.get(pl, Vector3.ZERO)
		if not (pos_v is Vector3) or (pos_v as Vector3) == Vector3.ZERO:
			continue
		var dir_vec: Vector3 = ((pos_v as Vector3) - origin).normalized()
		if fwd.dot(dir_vec) < -0.15:
			if st.is_cheating():
				priority_rows.append("%s (%s): СПИСЫВАЕТ!" % [pl, str(st.name)])
			elif int(st.state) == StudentStateScript.State.QUESTION:
				priority_rows.append("%s (%s): поднял руку" % [pl, str(st.name)])
			elif int(st.state) == StudentStateScript.State.SLEEP:
				priority_rows.append("%s (%s): спит" % [pl, str(st.name)])
			else:
				calm_rows.append("%s (%s): работает" % [pl, str(st.name)])

	var combined: Array[String] = []
	for r in priority_rows:
		combined.append(r)
	for r in calm_rows:
		if combined.size() >= 4:
			break
		combined.append(r)

	if combined.is_empty():
		lines.append("За спиной никого не видно")
	else:
		for r in combined:
			lines.append(r)
	return "\n".join(lines)
