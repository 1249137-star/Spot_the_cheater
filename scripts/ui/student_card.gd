extends Panel

## Карточка ученика, на которого смотрит преподаватель.
## F — создать улику с комментарием, V — выдать дополнительный вариант.

const StudentStateScript = preload("res://scripts/students/student_state.gd")

@onready var name_label: Label = $NameLabel
@onready var info_label: Label = $InfoLabel
@onready var action_label: Label = $ActionLabel

var _player: Node = null
var _note_open: bool = false
var _note_place: String = ""
var _note_method: String = "observation"

var _dialog: Control
var _note_input: LineEdit
var _note_status: Label


func _ready() -> void:
	visible = false
	_player = get_tree().get_first_node_in_group("player")
	_build_note_dialog()


func _process(_delta: float) -> void:
	if _note_open:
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

	name_label.text = "%s · %s" % [student.name, student.place]
	info_label.text = "Вариант %d · цель %d%% · улики: %d" % [
		student.variant, int(student.lab_target), evidence_count
	]
	action_label.text = "[F] создать улику     [V] + вариант"
	visible = true


func _unhandled_input(event: InputEvent) -> void:
	if _note_open:
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if _player == null or not bool(_player.get("_controls_enabled")):
		return

	var place := _aimed_place()
	if place.is_empty():
		return

	if event.physical_keycode == KEY_F:
		_open_note(place)
		get_viewport().set_input_as_handled()
	elif event.physical_keycode == KEY_V:
		_give_extra_variant(place)
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if _note_open and event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		_close_note()
		get_viewport().set_input_as_handled()


func _aimed_place() -> String:
	if _player != null and _player.has_method("get_aimed_student_id"):
		return _player.get_aimed_student_id()
	return ""


func _open_note(place: String) -> void:
	if _dialog == null:
		return
	if not _dialog.is_inside_tree():
		# Родитель ещё настраивает детей; повторим, когда дерево будет готово.
		_open_note.call_deferred(place)
		return

	var manager := get_tree().get_first_node_in_group("student_manager")
	var student = manager.by_place(place) if manager != null else null
	_note_place = place
	_note_method = _method_for(student)
	_note_open = true
	_note_input.text = ""
	_note_status.text = ""
	_dialog.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _player != null and _player.has_method("set_controls_enabled"):
		_player.set_controls_enabled(false)
	_note_input.call_deferred("grab_focus")


func _close_note() -> void:
	_note_open = false
	_dialog.visible = false
	_note_place = ""
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _player != null and _player.has_method("set_controls_enabled"):
		_player.set_controls_enabled(true)


func _save_note() -> void:
	var note := _note_input.text.strip_edges()
	if note.is_empty():
		note = "Наблюдение"

	var store := get_tree().get_first_node_in_group("evidence_store")
	if store != null:
		var session := get_tree().get_first_node_in_group("game_session")
		var time_left: float = session.time_left if session != null else 0.0
		store.add(_note_place, _note_method, time_left, null, note, "observation")

	_close_note()


func _give_extra_variant(place: String) -> void:
	var manager := get_tree().get_first_node_in_group("student_manager")
	if manager == null:
		return
	var student = manager.by_place(place)
	if student == null:
		return
	student.apply_extra_variant()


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


func _build_note_dialog() -> void:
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

	var title := Label.new()
	title.text = "Сообщение к улике"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	vbox.add_child(title)

	var hint := Label.new()
	hint.text = "Опишите, что именно увидели у ученика"
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(0.55, 0.65, 0.72))
	vbox.add_child(hint)

	_note_input = LineEdit.new()
	_note_input.placeholder_text = "Например: открыт ChatGPT, текст вставлен целиком"
	_note_input.custom_minimum_size = Vector2(0.0, 36.0)
	_note_input.max_length = 240
	_note_input.text_submitted.connect(func(_text: String) -> void: _save_note())
	vbox.add_child(_note_input)

	_note_status = Label.new()
	_note_status.add_theme_font_size_override("font_size", 11)
	_note_status.add_theme_color_override("font_color", Color(0.85, 0.6, 0.4))
	vbox.add_child(_note_status)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 8)
	vbox.add_child(buttons)

	var cancel := Button.new()
	cancel.text = "Отмена"
	cancel.custom_minimum_size = Vector2(100.0, 32.0)
	cancel.pressed.connect(_close_note)
	buttons.add_child(cancel)

	var save := Button.new()
	save.text = "Сохранить"
	save.custom_minimum_size = Vector2(120.0, 32.0)
	save.pressed.connect(_save_note)
	buttons.add_child(save)
