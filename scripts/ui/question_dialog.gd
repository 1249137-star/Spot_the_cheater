class_name QuestionDialog
extends CanvasLayer

## Диалог ручного ответа на вопрос ученика (клавиши 1-5 или клик).
## Время симуляции продолжает идти, пока преподаватель выбирает ответ.

var _place: String = ""
var _open: bool = false

var _panel: PanelContainer = null
var _title_lbl: Label = null
var _question_lbl: Label = null
var _opt_buttons: Array[Button] = []


func _ready() -> void:
	layer = 70
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("question_dialog")
	_build_ui()


func is_open() -> bool:
	return _open


func open_for(place: String) -> void:
	var session := get_tree().get_first_node_in_group("game_session")
	if session == null or session.get("question_service") == null:
		return
	var q_svc = session.get("question_service")
	if not bool(q_svc.has_question(place)):
		return
	var entry: Dictionary = q_svc.get_question(place)
	if entry.is_empty():
		return

	_place = place
	_open = true
	var q: Dictionary = entry.get("question", {})
	var opts: Array = q.get("options", [])

	_title_lbl.text = "Вопрос от %s (%s) · осталось %d с" % [
		str(entry.get("student_name", place)), place, int(ceil(float(entry.get("time_left", 45.0))))
	]
	_question_lbl.text = str(q.get("text", ""))
	for i in range(_opt_buttons.size()):
		if i < opts.size():
			var opt: Dictionary = opts[i]
			_opt_buttons[i].text = "[%d] %s" % [i + 1, str(opt.get("text", ""))]
			_opt_buttons[i].visible = true
		else:
			_opt_buttons[i].visible = false

	_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("set_controls_enabled"):
		player.set_controls_enabled(false)


func close() -> void:
	if not _open:
		return
	_open = false
	_place = ""
	if _panel != null:
		_panel.visible = false
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("set_controls_enabled"):
		player.set_controls_enabled(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(_delta: float) -> void:
	if not _open:
		return
	var session := get_tree().get_first_node_in_group("game_session")
	if session == null or session.get("question_service") == null or bool(session.get("finished")):
		close()
		return
	var q_svc = session.get("question_service")
	if not bool(q_svc.has_question(_place)):
		close()
		return
	var entry: Dictionary = q_svc.get_question(_place)
	_title_lbl.text = "Вопрос от %s (%s) · осталось %d с" % [
		str(entry.get("student_name", _place)), _place, int(ceil(maxf(float(entry.get("time_left", 0.0)), 0.0)))
	]


func _input(event: InputEvent) -> void:
	if not _open or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := (event as InputEventKey).physical_keycode
	if key == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
		return
	var num_keys := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5]
	for i in range(num_keys.size()):
		if key == num_keys[i] and i < _opt_buttons.size() and _opt_buttons[i].visible:
			_on_option_pressed(i)
			get_viewport().set_input_as_handled()
			return


func _on_option_pressed(idx: int) -> void:
	if not _open or _place.is_empty():
		return
	var place := _place
	close()
	var session := get_tree().get_first_node_in_group("game_session")
	if session != null and session.has_method("answer_student_question_manual"):
		session.answer_student_question_manual(place, idx)


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)

	_panel = PanelContainer.new()
	_panel.visible = false
	_panel.custom_minimum_size = Vector2(620.0, 0.0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.085, 0.13, 0.96)
	st.border_color = Color(0.32, 0.62, 0.95, 1.0)
	st.set_border_width_all(2)
	st.set_corner_radius_all(8)
	st.set_content_margin_all(18)
	_panel.add_theme_stylebox_override("panel", st)
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_panel.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 14)
	_title_lbl.add_theme_color_override("font_color", Color(0.58, 0.84, 1.0))
	vbox.add_child(_title_lbl)

	_question_lbl = Label.new()
	_question_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_question_lbl.add_theme_font_size_override("font_size", 16)
	_question_lbl.add_theme_color_override("font_color", Color(0.96, 0.97, 1.0))
	vbox.add_child(_question_lbl)

	var hint_lbl := Label.new()
	hint_lbl.text = "Выберите ответ (1-5) или ответьте быстрее через ChatGPT в Veyon:"
	hint_lbl.add_theme_font_size_override("font_size", 12)
	hint_lbl.add_theme_color_override("font_color", Color(0.72, 0.78, 0.86))
	vbox.add_child(hint_lbl)

	for i in range(5):
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.custom_minimum_size = Vector2(0.0, 38.0)
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.add_theme_font_size_override("font_size", 13)
		btn.pressed.connect(_on_option_pressed.bind(i))
		vbox.add_child(btn)
		_opt_buttons.append(btn)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	vbox.add_child(foot)

	var close_btn := Button.new()
	close_btn.text = "Отойти [Esc]"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.pressed.connect(close)
	foot.add_child(close_btn)
