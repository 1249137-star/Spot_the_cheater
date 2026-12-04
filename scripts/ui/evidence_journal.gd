extends CanvasLayer

## Блокнот улик: кнопка слева и окно со списком по ученикам.
## Открывается и закрывается клавишей Q.

const StudentRegistry = preload("res://scripts/students/student_registry.gd")
const NotebookButtonScript = preload("res://scripts/ui/notebook_button.gd")

var _is_open: bool = false
var _player: Node = null
var _store: Node = null

var _root: Control
var _dim: ColorRect
var _panel: PanelContainer
var _list: VBoxContainer
var _summary: Label
var _button: Control


func _ready() -> void:
	_build()
	_player = get_tree().get_first_node_in_group("player")
	_connect_store()


func _process(_delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
	if _store == null:
		_connect_store()


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_dim = ColorRect.new()
	_dim.color = Color(0.0, 0.0, 0.0, 0.65)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.visible = false
	_dim.gui_input.connect(_on_dim_gui_input)
	_root.add_child(_dim)

	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -380.0
	_panel.offset_top = -240.0
	_panel.offset_right = 380.0
	_panel.offset_bottom = 240.0
	_panel.grow_horizontal = 2
	_panel.grow_vertical = 2
	_panel.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.065, 0.085, 0.98)
	style.border_color = Color(0.3, 0.45, 0.55, 1.0)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(16)
	_panel.add_theme_stylebox_override("panel", style)
	_root.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_panel.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	vbox.add_child(header)

	var title := Label.new()
	title.text = "БЛОКНОТ УЛИК"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	header.add_child(title)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)

	var close_button := Button.new()
	close_button.text = "×"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.custom_minimum_size = Vector2(36, 30)
	close_button.add_theme_font_size_override("font_size", 18)
	close_button.pressed.connect(close)
	header.add_child(close_button)

	var hint := Label.new()
	hint.text = "Q — закрыть · улики собираются из Veyon и наблюдения"
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(0.55, 0.65, 0.72))
	vbox.add_child(hint)

	_summary = Label.new()
	_summary.add_theme_font_size_override("font_size", 12)
	_summary.add_theme_color_override("font_color", Color(0.65, 0.78, 0.85))
	vbox.add_child(_summary)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)

	_button = NotebookButtonScript.new()
	_button.anchor_left = 0.0
	_button.anchor_top = 0.5
	_button.anchor_right = 0.0
	_button.anchor_bottom = 0.5
	_button.offset_left = 14.0
	_button.offset_top = -36.0
	_button.offset_right = 72.0
	_button.offset_bottom = 36.0
	_button.pressed.connect(_toggle)
	_root.add_child(_button)


func _connect_store() -> void:
	_store = get_tree().get_first_node_in_group("evidence_store")
	if _store == null:
		return
	if not _store.evidence_added.is_connected(_on_evidence_added):
		_store.evidence_added.connect(_on_evidence_added)
	_refresh_count()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_Q:
			# Не перехватываем Q, пока игрок печатает комментарий к улике.
			var focus_owner := get_viewport().gui_get_focus_owner()
			if focus_owner is LineEdit or focus_owner is TextEdit:
				return
			if _is_open:
				close()
			else:
				open()
			get_viewport().set_input_as_handled()
			return

	if _is_open and event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()


func _toggle() -> void:
	if _is_open:
		close()
	else:
		open()


func open() -> void:
	if _is_open or get_tree().paused:
		return

	var overlay := get_tree().get_first_node_in_group("cctv_overlay")
	if overlay != null and overlay.is_open:
		return
	if _player != null and not bool(_player.get("_controls_enabled")):
		return

	_is_open = true
	_dim.visible = true
	_panel.visible = true
	_button.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if _player != null and _player.has_method("set_controls_enabled"):
		_player.set_controls_enabled(false)

	_rebuild()


func close() -> void:
	if not _is_open:
		return

	_is_open = false
	_dim.visible = false
	_panel.visible = false
	_button.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if _player != null and _player.has_method("set_controls_enabled"):
		_player.set_controls_enabled(true)


func _on_dim_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		close()


func _on_evidence_added(_entry: Dictionary) -> void:
	_refresh_count()
	if _is_open:
		_rebuild()


func _refresh_count() -> void:
	if _button == null:
		return
	var total := 0
	if _store != null:
		total = _store.entries.size()
	_button.set_count(total)


func _rebuild() -> void:
	for child in _list.get_children():
		child.queue_free()
	_list.add_child(HSeparator.new())

	var groups := {}
	var total := 0
	if _store != null:
		for entry in _store.entries:
			var place: String = entry["student_id"]
			if not groups.has(place):
				groups[place] = []
			groups[place].append(entry)
			total += 1

	_summary.text = "Всего улик: %d" % total

	for data in StudentRegistry.all():
		var place: String = data["place"]
		var entries: Array = groups.get(place, [])

		var header := Label.new()
		header.text = "%s · %s   ·   улик: %d" % [data["name"], place, entries.size()]
		header.add_theme_font_size_override("font_size", 15)
		header.add_theme_color_override("font_color",
			Color(0.75, 0.9, 1.0) if entries.size() > 0 else Color(0.5, 0.58, 0.64))
		_list.add_child(header)

		if entries.is_empty():
			var empty := Label.new()
			empty.text = "нет улик"
			empty.add_theme_font_size_override("font_size", 11)
			empty.add_theme_color_override("font_color", Color(0.4, 0.47, 0.52))
			_list.add_child(empty)
		else:
			for entry in entries:
				_list.add_child(_make_entry_row(entry))

		_list.add_child(HSeparator.new())


func _make_entry_row(entry: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)

	var texture: Texture2D = entry.get("texture", null)
	if texture != null:
		var preview := TextureRect.new()
		preview.texture = texture
		preview.custom_minimum_size = Vector2(96.0, 54.0)
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		row.add_child(preview)
	else:
		var placeholder := Label.new()
		placeholder.text = "без\nскриншота"
		placeholder.custom_minimum_size = Vector2(96.0, 54.0)
		placeholder.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		placeholder.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		placeholder.add_theme_font_size_override("font_size", 10)
		placeholder.add_theme_color_override("font_color", Color(0.45, 0.52, 0.58))
		row.add_child(placeholder)

	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)

	var method := Label.new()
	method.text = "%s · %s" % [_method_title(str(entry.get("method", ""))), _format_time(float(entry.get("time_left", 0.0)))]
	method.add_theme_font_size_override("font_size", 13)
	method.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	info.add_child(method)

	var source := Label.new()
	var source_name := "наблюдение" if entry.get("source", "screenshot") == "observation" else "Veyon, скриншот"
	source.text = "источник: " + source_name
	source.add_theme_font_size_override("font_size", 10)
	source.add_theme_color_override("font_color", Color(0.55, 0.65, 0.72))
	info.add_child(source)

	var note := str(entry.get("note", "")).strip_edges()
	if not note.is_empty():
		var note_label := Label.new()
		note_label.text = note
		note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note_label.add_theme_font_size_override("font_size", 11)
		note_label.add_theme_color_override("font_color", Color(0.85, 0.82, 0.65))
		info.add_child(note_label)

	return row


func _method_title(method: String) -> String:
	match method:
		"gpt":
			return "GPT"
		"google":
			return "поиск"
		"classroom":
			return "Classroom"
		"phone":
			return "телефон"
		"observation":
			return "наблюдение"
		_:
			return method


func _format_time(seconds_left: float) -> String:
	var total := int(ceil(maxf(seconds_left, 0.0)))
	return "%02d:%02d" % [int(total / 60.0), total % 60]
