extends CanvasLayer

## Меню паузы: плавное появление, полосы-кнопки в стиле карточки меню,
## звуки и плавный возврат в главное меню.

@onready var overlay: ColorRect = $Overlay
@onready var play_button: Button = $Center/VBox/PlayButton
@onready var main_menu_button: Button = $Center/VBox/MainMenuButton
@onready var settings_button: Button = $Center/VBox/SettingsButton
@onready var status_label: Label = $Center/VBox/Status
@onready var title_label: Label = $Center/VBox/Title
@onready var main_vbox: VBoxContainer = $Center/VBox

var _card: PanelContainer = null
var _settings_box: VBoxContainer = null
var _sens_slider: HSlider = null
var _sens_value: Label = null
var _fullscreen_check: CheckBox = null


func _ready() -> void:
	add_to_group("pause_menu")
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_apply_style()
	play_button.pressed.connect(_on_play_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	_build_settings_panel()
	if UiFx != null:
		UiFx.bind_controls(self)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		var tut := get_tree().get_first_node_in_group("tutorial_phone")
		if tut != null and bool(tut.get("is_open")):
			return
		var prep := get_tree().get_first_node_in_group("prep_overlay")
		if prep != null and bool(prep.get("is_open")):
			return
		if get_tree().paused:
			_resume()
		else:
			_pause()
		get_viewport().set_input_as_handled()


func _apply_style() -> void:
	status_label.visible = false
	title_label.text = "ПАУЗА"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	title_label.add_theme_font_size_override("font_size", 26)
	title_label.add_theme_color_override("font_color", Color(1, 1, 1))

	play_button.text = "Продолжить"
	settings_button.text = "Настройки"
	main_menu_button.text = "Главное меню"

	_card = PanelContainer.new()
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.14, 0.13, 0.14, 0.98)
	card_style.border_color = Color(0.08, 0.08, 0.09, 1.0)
	card_style.set_border_width_all(4)
	card_style.content_margin_left = 0.0
	card_style.content_margin_top = 12.0
	card_style.content_margin_right = 0.0
	card_style.content_margin_bottom = 0.0
	_card.add_theme_stylebox_override("panel", card_style)

	$Center.remove_child(main_vbox)
	$Center.add_child(_card)
	main_vbox.add_theme_constant_override("separation", 0)
	main_vbox.custom_minimum_size = Vector2(360, 0)
	_card.add_child(main_vbox)

	var btn_light := StyleBoxFlat.new()
	btn_light.bg_color = Color(0.92, 0.92, 0.92, 1.0)
	btn_light.border_color = Color(0.68, 0.68, 0.68, 1.0)
	btn_light.border_width_bottom = 2
	btn_light.content_margin_left = 18.0
	btn_light.content_margin_right = 18.0

	var btn_alt := StyleBoxFlat.new()
	btn_alt.bg_color = Color(0.84, 0.84, 0.85, 1.0)
	btn_alt.border_color = Color(0.62, 0.62, 0.64, 1.0)
	btn_alt.border_width_bottom = 2
	btn_alt.content_margin_left = 18.0
	btn_alt.content_margin_right = 18.0

	var btn_orange := StyleBoxFlat.new()
	btn_orange.bg_color = Color(0.86, 0.34, 0.12, 1.0)
	btn_orange.border_color = Color(1.0, 0.56, 0.25, 1.0)
	btn_orange.border_width_top = 2
	btn_orange.border_width_bottom = 2
	btn_orange.content_margin_left = 18.0
	btn_orange.content_margin_right = 18.0

	var btns := [play_button, settings_button, main_menu_button]
	for i in range(btns.size()):
		var btn: Button = btns[i]
		btn.custom_minimum_size = Vector2(0, 54)
		btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if i % 2 == 0:
			btn.add_theme_stylebox_override("normal", btn_light)
		else:
			btn.add_theme_stylebox_override("normal", btn_alt)
		btn.add_theme_stylebox_override("hover", btn_orange)
		btn.add_theme_stylebox_override("pressed", btn_orange)
		btn.add_theme_color_override("font_color", Color(0.12, 0.12, 0.12))
		btn.add_theme_color_override("font_hover_color", Color(1, 1, 1))
		btn.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
		btn.add_theme_font_size_override("font_size", 18)


func open_pause() -> void:
	if not get_tree().paused:
		_pause()


func _pause() -> void:
	get_tree().paused = true
	var session := get_tree().get_first_node_in_group("game_session")
	if session != null and session.has_method("set_paused"):
		session.set_paused(true)
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	main_vbox.visible = true
	if _settings_box != null:
		_settings_box.visible = false
	_sync_settings_ui()

	overlay.modulate.a = 0.0
	_card.modulate.a = 0.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(overlay, "modulate:a", 1.0, 0.18)
	tw.tween_property(_card, "modulate:a", 1.0, 0.18)


func _resume() -> void:
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(overlay, "modulate:a", 0.0, 0.14)
	tw.tween_property(_card, "modulate:a", 0.0, 0.14)
	await tw.finished

	get_tree().paused = false
	var session := get_tree().get_first_node_in_group("game_session")
	if session != null and session.has_method("set_paused"):
		session.set_paused(false)
	visible = false
	var overlay := get_tree().get_first_node_in_group("cctv_overlay")
	if overlay != null and bool(overlay.get("is_open")):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_play_pressed() -> void:
	_resume()


func _on_main_menu_pressed() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if UiFx != null:
		UiFx.fade_to_scene("res://scenes/ui/main_menu.tscn")
	else:
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


func _on_settings_pressed() -> void:
	_sync_settings_ui()
	main_vbox.visible = false
	_settings_box.visible = true


func _on_settings_back() -> void:
	_settings_box.visible = false
	main_vbox.visible = true


func _build_settings_panel() -> void:
	_settings_box = VBoxContainer.new()
	_settings_box.custom_minimum_size = Vector2(360, 0)
	_settings_box.visible = false
	_settings_box.add_theme_constant_override("separation", 12)
	_card.add_child(_settings_box)

	var title := Label.new()
	title.text = "НАСТРОЙКИ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(1, 1, 1))
	_settings_box.add_child(title)

	var sens_row := HBoxContainer.new()
	_settings_box.add_child(sens_row)

	var sens_lbl := Label.new()
	sens_lbl.text = "  Чувствительность:"
	sens_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sens_row.add_child(sens_lbl)

	_sens_value = Label.new()
	_sens_value.text = "2.0  "
	sens_row.add_child(_sens_value)

	_sens_slider = HSlider.new()
	_sens_slider.min_value = 0.5
	_sens_slider.max_value = 6.0
	_sens_slider.step = 0.1
	_sens_slider.value = 2.0
	_sens_slider.value_changed.connect(_on_sens_changed)
	_settings_box.add_child(_sens_slider)

	_fullscreen_check = CheckBox.new()
	_fullscreen_check.text = " Полный экран"
	_fullscreen_check.focus_mode = Control.FOCUS_NONE
	_fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	_settings_box.add_child(_fullscreen_check)

	var sep := HSeparator.new()
	_settings_box.add_child(sep)

	var debug_lbl := Label.new()
	debug_lbl.text = "  Отладка (временно):"
	debug_lbl.add_theme_font_size_override("font_size", 14)
	debug_lbl.add_theme_color_override("font_color", Color(0.78, 0.84, 0.92))
	_settings_box.add_child(debug_lbl)

	var time_row := HBoxContainer.new()
	time_row.add_theme_constant_override("separation", 8)
	_settings_box.add_child(time_row)

	var skip_btn := Button.new()
	skip_btn.text = "Промотать -60 сек"
	skip_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skip_btn.custom_minimum_size = Vector2(0, 38)
	skip_btn.focus_mode = Control.FOCUS_NONE
	skip_btn.pressed.connect(_on_debug_skip_60)
	time_row.add_child(skip_btn)

	var near_end_btn := Button.new()
	near_end_btn.text = "До конца (0:05)"
	near_end_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	near_end_btn.custom_minimum_size = Vector2(0, 38)
	near_end_btn.focus_mode = Control.FOCUS_NONE
	near_end_btn.pressed.connect(_on_debug_near_end)
	time_row.add_child(near_end_btn)

	var result_row := HBoxContainer.new()
	result_row.add_theme_constant_override("separation", 8)
	_settings_box.add_child(result_row)

	var win_btn := Button.new()
	win_btn.text = "Тест: Победа"
	win_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	win_btn.custom_minimum_size = Vector2(0, 38)
	win_btn.focus_mode = Control.FOCUS_NONE
	win_btn.pressed.connect(_on_debug_force_result.bind(true))
	result_row.add_child(win_btn)

	var lose_btn := Button.new()
	lose_btn.text = "Тест: Поражение"
	lose_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lose_btn.custom_minimum_size = Vector2(0, 38)
	lose_btn.focus_mode = Control.FOCUS_NONE
	lose_btn.pressed.connect(_on_debug_force_result.bind(false))
	result_row.add_child(lose_btn)

	var back_btn := Button.new()
	back_btn.text = "Назад"
	back_btn.custom_minimum_size = Vector2(0, 50)
	back_btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	back_btn.focus_mode = Control.FOCUS_NONE
	back_btn.pressed.connect(_on_settings_back)
	_settings_box.add_child(back_btn)


func _sync_settings_ui() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player != null and "mouse_sensitivity" in player:
		var scaled: float = player.mouse_sensitivity * 1000.0
		_sens_slider.set_value_no_signal(scaled)
		_sens_value.text = "%.1f  " % scaled

	var is_full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	_fullscreen_check.set_pressed_no_signal(is_full)


func _on_sens_changed(val: float) -> void:
	_sens_value.text = "%.1f  " % val
	var player := get_tree().get_first_node_in_group("player")
	if player != null and "mouse_sensitivity" in player:
		player.mouse_sensitivity = val / 1000.0


func _on_fullscreen_toggled(pressed: bool) -> void:
	if pressed:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


func _on_debug_skip_60() -> void:
	var session := get_tree().get_first_node_in_group("game_session")
	if session != null and session.has_method("debug_skip_time"):
		session.debug_skip_time(60.0)
	_resume()


func _on_debug_near_end() -> void:
	var session := get_tree().get_first_node_in_group("game_session")
	if session != null and session.has_method("debug_set_time_left"):
		session.debug_set_time_left(5.0)
	_resume()


func _on_debug_force_result(win: bool) -> void:
	get_tree().paused = false
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var session := get_tree().get_first_node_in_group("game_session")
	if session != null and session.has_method("debug_force_result"):
		session.debug_force_result(win)
