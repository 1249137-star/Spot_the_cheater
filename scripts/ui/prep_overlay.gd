extends CanvasLayer

## Экран брифинга уровня и фазы подготовки (90 с) с расстановкой вариантов в Excel.

signal tutorial_requested
signal pair_started(assignments: Dictionary, preset: String, had_empty_penalty: bool)

const ConfigLoaderScript = preload("res://scripts/core/config_loader.gd")
const SaveServiceScript = preload("res://scripts/core/save_service.gd")
const StudentRegistry = preload("res://scripts/students/student_registry.gd")

const MODE_BRIEFING := 0
const MODE_PREP := 1

var is_open: bool = false
var _mode: int = MODE_BRIEFING
var _prep_left: float = 90.0
var _preset: String = "normal"

var _students: Array = []
var _spinners: Array[SpinBox] = []
var _row_panels: Array[PanelContainer] = []

var _root: Control = null
var _panel: PanelContainer = null
var _briefing_box: VBoxContainer = null
var _prep_box: VBoxContainer = null
var _prep_timer_lbl: Label = null
var _prep_status_lbl: Label = null
var _preset_buttons: Dictionary = {}


func _ready() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	add_to_group("prep_overlay")
	_students = StudentRegistry.all()
	_build_ui()


static func validate_variants(variants: Array) -> Dictionary:
	var counts: Dictionary = {}
	var empty_indices: Array = []
	var duplicate_indices: Array = []

	for i in range(variants.size()):
		var v := int(variants[i])
		if v <= 0:
			empty_indices.append(i)
		else:
			counts[v] = int(counts.get(v, 0)) + 1

	for i in range(variants.size()):
		var v := int(variants[i])
		if v > 0 and int(counts.get(v, 0)) > 1:
			duplicate_indices.append(i)

	return {
		"empty_indices": empty_indices,
		"duplicate_indices": duplicate_indices,
		"all_valid": empty_indices.is_empty() and duplicate_indices.is_empty(),
	}


func show_briefing() -> void:
	var save_data := SaveServiceScript.load_data()
	_preset = str(SaveServiceScript.get_setting(save_data, "difficulty_preset", "normal"))
	_refresh_preset_buttons()

	_mode = MODE_BRIEFING
	_briefing_box.visible = true
	_prep_box.visible = false
	is_open = true
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func show_prep() -> void:
	var balance := ConfigLoaderScript.load_balance()
	_prep_left = float(balance.get("prep_duration_seconds", 90.0))
	_mode = MODE_PREP
	_briefing_box.visible = false
	_prep_box.visible = true
	is_open = true
	visible = true
	_load_initial_variants()
	_refresh_validation()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func hide_overlay() -> void:
	is_open = false
	visible = false


func _process(delta: float) -> void:
	if not is_open or _mode != MODE_PREP:
		return
	# Пока открыт телефон обучения или пауза, таймер подготовки ждёт.
	var tut := get_tree().get_first_node_in_group("tutorial_phone")
	if tut != null and bool(tut.get("is_open")):
		return
	if get_tree().paused:
		return

	_prep_left = maxf(_prep_left - delta, 0.0)
	_prep_timer_lbl.text = "Подготовка: %s" % _format_time(_prep_left)
	if _prep_left <= 0.0:
		_finish_on_timeout()


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.68)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(780.0, 0.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.065, 0.085, 0.98)
	style.border_color = Color(0.3, 0.45, 0.55, 1.0)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(22)
	_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_panel)

	_build_briefing_box()
	_build_prep_box()

	var ui_fx := get_node_or_null("/root/UiFx")
	if ui_fx != null and ui_fx.has_method("bind_controls"):
		ui_fx.bind_controls(self)


func _build_briefing_box() -> void:
	_briefing_box = VBoxContainer.new()
	_briefing_box.add_theme_constant_override("separation", 14)
	_panel.add_child(_briefing_box)

	var title := Label.new()
	title.text = "ПАРА 1 - БРИФИНГ"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	_briefing_box.add_child(title)

	var desc := Label.new()
	desc.text = "В аудитории 15 студентов. Длительность пары 10:00.\nВаша задача - следить за экранами через Veyon и обходить ряды, чтобы никто не сдал списанную работу.\nПеред звонком у вас есть 90 секунд на раздачу вариантов в журнале."
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 14)
	desc.add_theme_color_override("font_color", Color(0.8, 0.86, 0.92))
	_briefing_box.add_child(desc)

	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 8)
	_briefing_box.add_child(preset_row)

	var preset_lbl := Label.new()
	preset_lbl.text = "Сложность:"
	preset_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preset_lbl.add_theme_font_size_override("font_size", 14)
	preset_row.add_child(preset_lbl)

	for item in [["calm", "Спокойно"], ["normal", "Обычно"], ["hard", "Жёстко"]]:
		var btn := Button.new()
		btn.text = item[1]
		btn.custom_minimum_size = Vector2(115.0, 34.0)
		btn.focus_mode = Control.FOCUS_NONE
		var key: String = item[0]
		btn.pressed.connect(func() -> void: _select_preset(key))
		preset_row.add_child(btn)
		_preset_buttons[key] = btn

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_END
	btns.add_theme_constant_override("separation", 10)
	_briefing_box.add_child(btns)

	var tut_btn := Button.new()
	tut_btn.text = "Инструкция (телефон)"
	tut_btn.custom_minimum_size = Vector2(180.0, 40.0)
	tut_btn.focus_mode = Control.FOCUS_NONE
	tut_btn.pressed.connect(func() -> void: tutorial_requested.emit())
	btns.add_child(tut_btn)

	var to_prep_btn := Button.new()
	to_prep_btn.text = "Перейти к подготовке"
	to_prep_btn.custom_minimum_size = Vector2(200.0, 40.0)
	to_prep_btn.focus_mode = Control.FOCUS_NONE
	to_prep_btn.pressed.connect(show_prep)
	btns.add_child(to_prep_btn)


func _build_prep_box() -> void:
	_prep_box = VBoxContainer.new()
	_prep_box.add_theme_constant_override("separation", 12)
	_prep_box.visible = false
	_panel.add_child(_prep_box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	_prep_box.add_child(header)

	var title := Label.new()
	title.text = "ПОДГОТОВКА: РАССТАНОВКА ВАРИАНТОВ"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	header.add_child(title)

	_prep_timer_lbl = Label.new()
	_prep_timer_lbl.text = "Подготовка: 01:30"
	_prep_timer_lbl.add_theme_font_size_override("font_size", 18)
	_prep_timer_lbl.add_theme_color_override("font_color", Color(0.95, 0.82, 0.45))
	header.add_child(_prep_timer_lbl)

	var legend := Label.new()
	legend.text = "Зелёный: все уникальны   |   Жёлтый: пусто (0)   |   Красный: дубликат (усиливает списывание)"
	legend.add_theme_font_size_override("font_size", 12)
	legend.add_theme_color_override("font_color", Color(0.62, 0.72, 0.8))
	_prep_box.add_child(legend)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	_prep_box.add_child(grid)

	_spinners.clear()
	_row_panels.clear()
	for i in range(_students.size()):
		var st: Dictionary = _students[i]
		var cell := PanelContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cell_style := StyleBoxFlat.new()
		cell_style.bg_color = Color(0.08, 0.11, 0.14, 1.0)
		cell_style.border_color = Color(0.25, 0.35, 0.42, 1.0)
		cell_style.set_border_width_all(2)
		cell_style.set_corner_radius_all(4)
		cell_style.set_content_margin_all(6)
		cell.add_theme_stylebox_override("panel", cell_style)
		grid.add_child(cell)
		_row_panels.append(cell)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		cell.add_child(row)

		var lbl := Label.new()
		lbl.text = "%s %s" % [str(st.get("place", "")), str(st.get("name", ""))]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 12)
		row.add_child(lbl)

		var spin := SpinBox.new()
		spin.min_value = 0
		spin.max_value = 15
		spin.step = 1
		spin.value = int(st.get("variant", i + 1))
		spin.custom_minimum_size = Vector2(72.0, 26.0)
		spin.value_changed.connect(func(_v: float) -> void: _refresh_validation())
		row.add_child(spin)
		_spinners.append(spin)

	_prep_status_lbl = Label.new()
	_prep_status_lbl.add_theme_font_size_override("font_size", 13)
	_prep_box.add_child(_prep_status_lbl)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	_prep_box.add_child(footer)

	var auto_btn := Button.new()
	auto_btn.text = "Автозаполнить (1-15)"
	auto_btn.focus_mode = Control.FOCUS_NONE
	auto_btn.pressed.connect(_on_autofill_pressed)
	footer.add_child(auto_btn)

	var shuffle_btn := Button.new()
	shuffle_btn.text = "Перемешать"
	shuffle_btn.focus_mode = Control.FOCUS_NONE
	shuffle_btn.pressed.connect(_on_shuffle_pressed)
	footer.add_child(shuffle_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)

	var start_btn := Button.new()
	start_btn.text = "Начать пару"
	start_btn.custom_minimum_size = Vector2(150.0, 38.0)
	start_btn.focus_mode = Control.FOCUS_NONE
	start_btn.pressed.connect(_on_start_pair_pressed)
	footer.add_child(start_btn)


func _select_preset(key: String) -> void:
	_preset = key
	_refresh_preset_buttons()
	var bus := get_node_or_null("/root/Bus")
	var data := SaveServiceScript.load_data()
	var updated := SaveServiceScript.set_setting(data, "difficulty_preset", key, bus)
	SaveServiceScript.save_data(updated)


func _refresh_preset_buttons() -> void:
	for key in _preset_buttons:
		var btn: Button = _preset_buttons[key]
		if key == _preset:
			btn.add_theme_color_override("font_color", Color(0.45, 0.92, 0.6))
		else:
			btn.remove_theme_color_override("font_color")


func _load_initial_variants() -> void:
	for i in range(_spinners.size()):
		if i < _students.size():
			_spinners[i].set_value_no_signal(int(_students[i].get("variant", i + 1)))


func _current_variants() -> Array:
	var res: Array = []
	for spin in _spinners:
		res.append(int(spin.value))
	return res


func _refresh_validation() -> Dictionary:
	var val := validate_variants(_current_variants())
	var empty_idx: Array = val["empty_indices"]
	var dup_idx: Array = val["duplicate_indices"]

	for i in range(_row_panels.size()):
		var style := _row_panels[i].get_theme_stylebox("panel") as StyleBoxFlat
		if i in empty_idx:
			style.border_color = Color(0.9, 0.75, 0.2, 1.0)
		elif i in dup_idx:
			style.border_color = Color(0.88, 0.28, 0.28, 1.0)
		else:
			style.border_color = Color(0.24, 0.72, 0.42, 1.0)

	if val["all_valid"]:
		_prep_status_lbl.text = "Готово: все 15 вариантов уникальны."
		_prep_status_lbl.add_theme_color_override("font_color", Color(0.45, 0.92, 0.6))
	elif not empty_idx.is_empty():
		_prep_status_lbl.text = "Есть пустые ячейки (%d). Заполните вручную или нажмите Автозаполнить." % empty_idx.size()
		_prep_status_lbl.add_theme_color_override("font_color", Color(0.95, 0.82, 0.35))
	else:
		_prep_status_lbl.text = "Внимание: есть дубликаты вариантов (%d), списывание будет быстрее." % dup_idx.size()
		_prep_status_lbl.add_theme_color_override("font_color", Color(0.95, 0.48, 0.42))
	return val


func _on_autofill_pressed() -> void:
	for i in range(_spinners.size()):
		_spinners[i].set_value_no_signal(i + 1)
	_refresh_validation()


func _on_shuffle_pressed() -> void:
	var pool: Array[int] = []
	for i in range(1, _spinners.size() + 1):
		pool.append(i)
	pool.shuffle()
	for i in range(_spinners.size()):
		_spinners[i].set_value_no_signal(pool[i])
	_refresh_validation()


func _on_start_pair_pressed() -> void:
	var val := _refresh_validation()
	if not (val["empty_indices"] as Array).is_empty():
		_prep_status_lbl.text = "Нельзя начать с пустыми ячейками - нажмите Автозаполнить или укажите номера 1-15."
		return
	_emit_start(false)


func _finish_on_timeout() -> void:
	var val := _refresh_validation()
	var empty_idx: Array = val["empty_indices"]
	var had_empty := not empty_idx.is_empty()
	if had_empty:
		# По GDD при истечении 90 с пустые ячейки заполняются случайными с дубликатами.
		for idx in empty_idx:
			_spinners[int(idx)].set_value_no_signal(randi_range(1, 5))
		_refresh_validation()
	_emit_start(had_empty)


func _emit_start(had_empty_penalty: bool) -> void:
	var assignments: Dictionary = {}
	for i in range(_students.size()):
		var place := str(_students[i].get("place", ""))
		assignments[place] = int(_spinners[i].value)
	hide_overlay()
	pair_started.emit(assignments, _preset, had_empty_penalty)


func _format_time(seconds_left: float) -> String:
	var total := int(ceil(maxf(seconds_left, 0.0)))
	return "%02d:%02d" % [int(total / 60.0), total % 60]
