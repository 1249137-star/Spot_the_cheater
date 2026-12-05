extends Panel

## Карточка ученика, на которого смотрит преподаватель.
## F — создать улику с комментарием, V — выдать дополнительный вариант.

const StudentStateScript = preload("res://scripts/students/student_state.gd")

const DIALOG_EVIDENCE := "evidence"
const DIALOG_VARIANT := "variant"

@onready var name_label: Label = $NameLabel
@onready var info_label: Label = $InfoLabel
@onready var action_label: Label = $ActionLabel

var _player: Node = null
var _dialog_open: bool = false
var _dialog_mode: String = DIALOG_EVIDENCE
var _dialog_place: String = ""
var _dialog_method: String = "observation"

var _dialog: Control
var _dialog_title: Label
var _dialog_hint: Label
var _dialog_input: LineEdit
var _dialog_status: Label


func _ready() -> void:
	add_to_group("student_card")
	visible = false
	_player = get_tree().get_first_node_in_group("player")
	_build_dialog()


func _process(_delta: float) -> void:
	if _dialog_open:
		return

	var session := get_tree().get_first_node_in_group("game_session")
	if session != null and not bool(session.get("lesson_started")):
		visible = false
		return

	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
		return

	var place: String = _aimed_place()
	if place.is_empty():
		visible = false
		return

	var manager := get_tree().get_first_node_in_group("student_manager")
	if manager == null:
		visible = false
		return

	var student = manager.by_place(place)
	if student == null:
		visible = false
		return

	var evidence_count := 0
	var store := get_tree().get_first_node_in_group("evidence_store")
	if store != null:
		evidence_count = store.count_for(place)

	var extra_suffix := ""
	var extras: Array = student.extra_variant_labels
	if not extras.is_empty():
		extra_suffix = " · доп: %s" % str(extras[extras.size() - 1])
		if extras.size() > 1:
			extra_suffix += " (+%d)" % (extras.size() - 1)

	name_label.text = "%s · %s" % [student.name, student.place]
	info_label.text = "Вариант %d · цель %d%% · Доска почета: %d%s" % [
		student.variant, int(student.lab_target), evidence_count, extra_suffix
	]
	if int(student.state) == StudentStateScript.State.SLEEP:
		action_label.text = "[E] Разбудить   [F] на Доску почета   [V] + вариант"
	else:
		action_label.text = "[F] на Доску почета     [V] + вариант"
	visible = true


func _unhandled_input(event: InputEvent) -> void:
	if _dialog_open:
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if _player == null or not bool(_player.get("_controls_enabled")):
		return

	var session := get_tree().get_first_node_in_group("game_session")
	if session != null and not bool(session.get("lesson_started")):
		return

	var place := _aimed_place()
	if place.is_empty():
		return

	if event.physical_keycode == KEY_F:
		_open_note(place)
		get_viewport().set_input_as_handled()
	elif event.physical_keycode == KEY_V:
		_open_variant(place)
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if _dialog_open and event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		_close_dialog()
		get_viewport().set_input_as_handled()


func _aimed_place() -> String:
	if _player != null and _player.has_method("get_aimed_student_id"):
		return _player.get_aimed_student_id()
	return ""


func _open_note(place: String) -> void:
	_open_dialog(place, DIALOG_EVIDENCE)


func _open_variant(place: String) -> void:
	var session := get_tree().get_first_node_in_group("game_session")
	if session != null and session.has_method("check_extra_variant_permission"):
		var perm: Dictionary = session.check_extra_variant_permission(place)
		if not bool(perm.get("allowed", false)):
			var fb := get_tree().get_first_node_in_group("action_feedback")
			if fb != null and fb.has_method("show_toast"):
				fb.show_toast("Нельзя выдать доп. вариант без записи на Доске почета!", "warn", 2.5)
			return
	_open_dialog(place, DIALOG_VARIANT)


func _open_dialog(place: String, mode: String) -> void:
	if _dialog == null:
		return
	if not _dialog.is_inside_tree():
		# Родитель ещё настраивает детей; повторим, когда дерево будет готово.
		_open_dialog.call_deferred(place, mode)
		return

	var manager := get_tree().get_first_node_in_group("student_manager")
	var student = manager.by_place(place) if manager != null else null
	_dialog_place = place
	_dialog_mode = mode
	_dialog_method = _method_for(student) if mode == DIALOG_EVIDENCE else "observation"
	_dialog_open = true
	_dialog_input.text = ""
	_dialog_status.text = ""

	if mode == DIALOG_VARIANT:
		_dialog_title.text = "Дополнительный вариант"
		_dialog_hint.text = "Впишите номер или название варианта для ученика"
		_dialog_input.placeholder_text = "Например: 17 или «Вариант Б»"
		_dialog_input.max_length = 60
	else:
		_dialog_title.text = "Запись на Доску почета"
		_dialog_hint.text = "Опишите, что именно увидели у ученика"
		_dialog_input.placeholder_text = "Например: открыт ChatGPT, текст вставлен целиком"
		_dialog_input.max_length = 240

	_dialog.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _player != null and _player.has_method("set_controls_enabled"):
		_player.set_controls_enabled(false)
	_dialog_input.call_deferred("grab_focus")


func close_if_open() -> void:
	if _dialog_open:
		_close_dialog()


func _close_dialog() -> void:
	_dialog_open = false
	_dialog.visible = false
	_dialog_place = ""
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _player != null and _player.has_method("set_controls_enabled"):
		_player.set_controls_enabled(true)


func _submit_dialog() -> void:
	if _dialog_mode == DIALOG_VARIANT:
		_save_variant()
	else:
		_save_note()


func _save_note() -> void:
	var note := _dialog_input.text.strip_edges()
	if note.is_empty():
		note = "Наблюдение"

	var store := get_tree().get_first_node_in_group("evidence_store")
	if store != null:
		var session := get_tree().get_first_node_in_group("game_session")
		var time_left: float = session.time_left if session != null else 0.0
		store.add(_dialog_place, _dialog_method, time_left, null, note, "observation")

	_close_dialog()


func _save_variant() -> void:
	var session := get_tree().get_first_node_in_group("game_session")
	var perm_reason := ""
	if session != null and session.has_method("check_extra_variant_permission"):
		var perm: Dictionary = session.check_extra_variant_permission(_dialog_place)
		if not bool(perm.get("allowed", false)):
			var fb := get_tree().get_first_node_in_group("action_feedback")
			if fb != null and fb.has_method("show_toast"):
				fb.show_toast("Нельзя выдать доп. вариант без улики!", "warn", 2.5)
			_close_dialog()
			return
		perm_reason = str(perm.get("reason", ""))

	var manager := get_tree().get_first_node_in_group("student_manager")
	var student = manager.by_place(_dialog_place) if manager != null else null
	if student != null:
		var was_cheating: bool = float(student.copied) > 0.0 or bool(student.is_cheating())
		student.apply_extra_variant(_dialog_input.text)
		if session != null and session.has_method("consume_extra_variant_permission"):
			session.consume_extra_variant_permission(_dialog_place, perm_reason)
		var emit_reason := "no_greeting" if perm_reason == "no_greeting" else ("valid" if was_cheating else "clean")
		var bus := get_node_or_null("/root/Bus")
		if bus != null:
			bus.emit_signal("sanction_applied", _dialog_place, "extra_variant", true, emit_reason)
			bus.emit_signal("variant_changed", _dialog_place)

	_close_dialog()


func _method_for(student) -> String:
	if student == null:
		return "observation"
	match student.state:
		StudentStateScript.State.CHEAT_GPT:
			return "gpt"
		StudentStateScript.State.CHEAT_SEARCH:
			return "google"
		StudentStateScript.State.CHEAT_CLASSROOM:
			return "classroom"
		StudentStateScript.State.CHEAT_PHONE:
			return "phone"
		_:
			return "observation"


func _build_dialog() -> void:
	var host := get_parent()
	if host == null:
		return

	_dialog = Control.new()
	_dialog.mouse_filter = Control.MOUSE_FILTER_STOP
	_dialog.visible = false
	# HUD в момент _ready() ещё настраивает детей, обычный add_child() падает.
	host.add_child.call_deferred(_dialog)
	_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.65)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_dim_gui_input)
	_dialog.add_child(dim)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = 0.0
	panel.offset_top = 0.0
	panel.offset_right = 0.0
	panel.offset_bottom = 0.0
	panel.grow_horizontal = 2
	panel.grow_vertical = 2
	panel.custom_minimum_size = Vector2(560.0, 0.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.09, 0.98)
	style.border_color = Color(0.3, 0.45, 0.55, 1.0)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	_dialog.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	_dialog_title = Label.new()
	_dialog_title.text = "Сообщение к улике"
	_dialog_title.add_theme_font_size_override("font_size", 20)
	_dialog_title.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	vbox.add_child(_dialog_title)

	_dialog_hint = Label.new()
	_dialog_hint.text = "Опишите, что именно увидели у ученика"
	_dialog_hint.add_theme_font_size_override("font_size", 11)
	_dialog_hint.add_theme_color_override("font_color", Color(0.55, 0.65, 0.72))
	vbox.add_child(_dialog_hint)

	_dialog_input = LineEdit.new()
	_dialog_input.placeholder_text = "Например: открыт ChatGPT, текст вставлен целиком"
	_dialog_input.custom_minimum_size = Vector2(0.0, 36.0)
	_dialog_input.max_length = 240
	_dialog_input.text_submitted.connect(func(_text: String) -> void: _submit_dialog())
	vbox.add_child(_dialog_input)

	_dialog_status = Label.new()
	_dialog_status.add_theme_font_size_override("font_size", 11)
	_dialog_status.add_theme_color_override("font_color", Color(0.85, 0.6, 0.4))
	vbox.add_child(_dialog_status)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 8)
	vbox.add_child(buttons)

	var cancel := Button.new()
	cancel.text = "Отмена"
	cancel.custom_minimum_size = Vector2(100.0, 32.0)
	cancel.pressed.connect(_close_dialog)
	buttons.add_child(cancel)

	var save := Button.new()
	save.text = "Сохранить"
	save.custom_minimum_size = Vector2(120.0, 32.0)
	save.pressed.connect(_submit_dialog)
	buttons.add_child(save)


func _on_dim_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_close_dialog()
