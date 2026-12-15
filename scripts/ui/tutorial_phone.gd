extends CanvasLayer

## Окно обучения в стиле рабочего чата на телефоне преподавателя.
## Показывается перед входом в кабинет (если включён tutorial_enabled) и из меню паузы.

signal tutorial_finished(dont_show_again: bool)

const ConfigLoaderScript = preload("res://scripts/core/config_loader.gd")
const SaveServiceScript = preload("res://scripts/core/save_service.gd")
const TUTORIAL_PATH := "res://data/tutorial.json"

var is_open: bool = false
var _reason: String = "auto"
var _slides: Array = []
var _index: int = 0

var _root: Control = null
var _dim: ColorRect = null
var _phone: PanelContainer = null
var _counter_lbl: Label = null
var _preview_tex: TextureRect = null
var _placeholder_box: PanelContainer = null
var _placeholder_lbl: Label = null
var _title_lbl: Label = null
var _text_lbl: Label = null
var _dots_box: HBoxContainer = null
var _dont_show_check: CheckBox = null
var _prev_btn: Button = null
var _next_btn: Button = null


func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	add_to_group("tutorial_phone")
	_load_slides()
	_build_ui()

	var bus := get_node_or_null("/root/Bus")
	if bus != null and bus.has_signal("setting_changed"):
		bus.setting_changed.connect(_on_setting_changed)


func _load_slides() -> void:
	var data: Dictionary = ConfigLoaderScript.load_json(TUTORIAL_PATH, {"slides": []})
	var raw_slides: Variant = data.get("slides", [])
	if typeof(raw_slides) == TYPE_ARRAY and not (raw_slides as Array).is_empty():
		_slides = (raw_slides as Array).duplicate(true)
	else:
		_slides = [{
			"id": "fallback",
			"level": 1,
			"title": "Обучение",
			"text": "Следите за 15 студентами через Veyon (C) и при обходе класса. Создавайте улики (F) и выдавайте доп. вариант (V).",
			"image": "",
			"hint_tag": "Краткая памятка",
		}]


func open(reason: String = "auto") -> void:
	if is_open:
		return
	_reason = reason
	_index = 0
	is_open = true
	visible = true

	var save_data := SaveServiceScript.load_data()
	var enabled := bool(SaveServiceScript.get_setting(save_data, "tutorial_enabled", true))
	_dont_show_check.set_pressed_no_signal(not enabled)

	_render_slide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var bus := get_node_or_null("/root/Bus")
	if bus != null:
		bus.emit_signal("tutorial_requested", reason)


func close(reason: String = "done") -> void:
	if not is_open:
		return
	is_open = false
	visible = false

	var dont_show := _dont_show_check.button_pressed
	if reason == "skip" and not dont_show:
		# Закрытие без галочки считается пропуском только на этот раз.
		pass
	else:
		_persist_tutorial_flag(not dont_show)

	var bus := get_node_or_null("/root/Bus")
	if bus != null:
		bus.emit_signal("tutorial_closed", reason, dont_show)

	tutorial_finished.emit(dont_show)


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return

	var code: int = event.physical_keycode
	if code == KEY_ESCAPE:
		close("skip")
		get_viewport().set_input_as_handled()
	elif code == KEY_LEFT or code == KEY_A:
		_on_prev_pressed()
		get_viewport().set_input_as_handled()
	elif code == KEY_RIGHT or code == KEY_D:
		_on_next_pressed()
		get_viewport().set_input_as_handled()
	elif code == KEY_ENTER or code == KEY_KP_ENTER:
		_on_next_pressed()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	_dim = ColorRect.new()
	_dim.color = Color(0.0, 0.0, 0.0, 0.72)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	_phone = PanelContainer.new()
	_phone.custom_minimum_size = Vector2(460.0, 0.0)
	var phone_style := StyleBoxFlat.new()
	phone_style.bg_color = Color(0.045, 0.065, 0.085, 0.98)
	phone_style.border_color = Color(0.3, 0.45, 0.55, 1.0)
	phone_style.set_border_width_all(3)
	phone_style.set_corner_radius_all(22)
	phone_style.set_content_margin_all(18)
	_phone.add_theme_stylebox_override("panel", phone_style)
	center.add_child(_phone)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	_phone.add_child(vbox)

	# Шапка чата деканата в телефоне
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	vbox.add_child(top_bar)

	var chat_lbl := Label.new()
	chat_lbl.text = "Деканат - Инструкция"
	chat_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_lbl.add_theme_font_size_override("font_size", 13)
	chat_lbl.add_theme_color_override("font_color", Color(0.55, 0.78, 0.95))
	top_bar.add_child(chat_lbl)

	_counter_lbl = Label.new()
	_counter_lbl.add_theme_font_size_override("font_size", 12)
	_counter_lbl.add_theme_color_override("font_color", Color(0.65, 0.72, 0.78))
	top_bar.add_child(_counter_lbl)

	var skip_btn := Button.new()
	skip_btn.text = "Пропустить"
	skip_btn.focus_mode = Control.FOCUS_NONE
	skip_btn.pressed.connect(func() -> void: close("skip"))
	top_bar.add_child(skip_btn)

	# Область скриншота
	_preview_tex = TextureRect.new()
	_preview_tex.custom_minimum_size = Vector2(420.0, 236.0)
	_preview_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	vbox.add_child(_preview_tex)

	_placeholder_box = PanelContainer.new()
	_placeholder_box.custom_minimum_size = Vector2(420.0, 236.0)
	var ph_style := StyleBoxFlat.new()
	ph_style.bg_color = Color(0.08, 0.12, 0.17, 1.0)
	ph_style.border_color = Color(0.24, 0.36, 0.46, 1.0)
	ph_style.set_border_width_all(1)
	ph_style.set_corner_radius_all(8)
	_placeholder_box.add_theme_stylebox_override("panel", ph_style)
	vbox.add_child(_placeholder_box)

	_placeholder_lbl = Label.new()
	_placeholder_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_placeholder_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_placeholder_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_placeholder_lbl.add_theme_font_size_override("font_size", 14)
	_placeholder_lbl.add_theme_color_override("font_color", Color(0.68, 0.82, 0.94))
	_placeholder_box.add_child(_placeholder_lbl)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 19)
	_title_lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_title_lbl)

	_text_lbl = Label.new()
	_text_lbl.custom_minimum_size = Vector2(0.0, 66.0)
	_text_lbl.add_theme_font_size_override("font_size", 14)
	_text_lbl.add_theme_color_override("font_color", Color(0.84, 0.89, 0.94))
	_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_text_lbl)

	_dots_box = HBoxContainer.new()
	_dots_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_dots_box.add_theme_constant_override("separation", 6)
	vbox.add_child(_dots_box)

	vbox.add_child(HSeparator.new())

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	vbox.add_child(footer)

	_dont_show_check = CheckBox.new()
	_dont_show_check.text = "Больше не показывать"
	_dont_show_check.focus_mode = Control.FOCUS_NONE
	_dont_show_check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dont_show_check.toggled.connect(_on_dont_show_toggled)
	footer.add_child(_dont_show_check)

	_prev_btn = Button.new()
	_prev_btn.text = "Назад"
	_prev_btn.custom_minimum_size = Vector2(86.0, 36.0)
	_prev_btn.focus_mode = Control.FOCUS_NONE
	_prev_btn.pressed.connect(_on_prev_pressed)
	footer.add_child(_prev_btn)

	_next_btn = Button.new()
	_next_btn.text = "Далее"
	_next_btn.custom_minimum_size = Vector2(138.0, 36.0)
	_next_btn.focus_mode = Control.FOCUS_NONE
	_next_btn.pressed.connect(_on_next_pressed)
	footer.add_child(_next_btn)

	var ui_fx := get_node_or_null("/root/UiFx")
	if ui_fx != null and ui_fx.has_method("bind_controls"):
		ui_fx.bind_controls(self)


func _render_slide() -> void:
	if _slides.is_empty():
		return
	_index = clampi(_index, 0, _slides.size() - 1)
	var slide: Dictionary = _slides[_index]

	_counter_lbl.text = "%d / %d" % [_index + 1, _slides.size()]
	_title_lbl.text = str(slide.get("title", ""))
	_text_lbl.text = _format_keys(str(slide.get("text", "")))

	var img_path := str(slide.get("image", ""))
	var loaded_tex: Texture2D = null
	if not img_path.is_empty() and ResourceLoader.exists(img_path):
		loaded_tex = load(img_path) as Texture2D

	if loaded_tex != null:
		_preview_tex.texture = loaded_tex
		_preview_tex.visible = true
		_placeholder_box.visible = false
	else:
		_preview_tex.visible = false
		_placeholder_box.visible = true
		var hint_tag := str(slide.get("hint_tag", _title_lbl.text))
		_placeholder_lbl.text = "[ %s ]" % hint_tag

	_prev_btn.disabled = (_index == 0)
	if _index == _slides.size() - 1:
		_next_btn.text = "Закрыть" if _reason == "manual" else "Войти в кабинет"
	else:
		_next_btn.text = "Далее"

	_rebuild_dots()


func _rebuild_dots() -> void:
	for child in _dots_box.get_children():
		child.queue_free()
	for i in range(_slides.size()):
		var dot := Label.new()
		dot.text = "●" if i == _index else "○"
		dot.add_theme_font_size_override("font_size", 12)
		dot.add_theme_color_override("font_color", Color(0.42, 0.78, 0.98) if i == _index else Color(0.35, 0.42, 0.48))
		_dots_box.add_child(dot)


func _on_prev_pressed() -> void:
	if _index > 0:
		_index -= 1
		_render_slide()


func _on_next_pressed() -> void:
	if _index < _slides.size() - 1:
		_index += 1
		_render_slide()
	else:
		close("done")


func _on_dont_show_toggled(pressed: bool) -> void:
	_persist_tutorial_flag(not pressed)


func _persist_tutorial_flag(enabled: bool) -> void:
	var bus := get_node_or_null("/root/Bus")
	var data := SaveServiceScript.load_data()
	var updated := SaveServiceScript.set_setting(data, "tutorial_enabled", enabled, bus)
	SaveServiceScript.save_data(updated)


func _on_setting_changed(key: String, value: Variant) -> void:
	if key == "tutorial_enabled" and _dont_show_check != null:
		_dont_show_check.set_pressed_no_signal(not bool(value))


func _format_keys(raw_text: String) -> String:
	var result := raw_text
	result = result.replace("{toggle_cctv}", _action_key("toggle_cctv", "C"))
	result = result.replace("{notebook}", "Q")
	return result


func _action_key(action_name: String, fallback: String) -> String:
	if not InputMap.has_action(action_name):
		return fallback
	var events := InputMap.action_get_events(action_name)
	for ev in events:
		if ev is InputEventKey:
			var code: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
			if code != 0:
				return OS.get_keycode_string(code)
	return fallback
