extends CanvasLayer

## Меню паузы: плавное появление, полосы-кнопки в стиле карточки меню,
## звуки и плавный возврат в главное меню.

const SaveServiceScript := preload("res://scripts/core/save_service.gd")
const ScoringServiceScript := preload("res://scripts/core/scoring_service.gd")
const UiStyleScript := preload("res://scripts/ui/ui_style.gd")

@onready var overlay: ColorRect = $Overlay
@onready var play_button: Button = $Center/VBox/PlayButton
@onready var main_menu_button: Button = $Center/VBox/MainMenuButton
@onready var settings_button: Button = $Center/VBox/SettingsButton
@onready var status_label: Label = $Center/VBox/Status
@onready var title_label: Label = $Center/VBox/Title
@onready var main_vbox: VBoxContainer = $Center/VBox

var _card: PanelContainer = null
var _settings_box: VBoxContainer = null
var _guide_box: VBoxContainer = null
var _guide_btn: Button = null
var _sens_slider: HSlider = null
var _sens_value: Label = null
var _vol_slider: HSlider = null
var _vol_value: Label = null
var _fullscreen_check: CheckBox = null
var _ui_scale_slider: HSlider = null
var _ui_scale_value: Label = null
var _unlock_shop_btn: Button = null
var _colorblind_check: CheckBox = null
var _subtitles_check: CheckBox = null
var _highlight_check: CheckBox = null
var _new_year_check: CheckBox = null


func _ready() -> void:
	add_to_group("pause_menu")
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_apply_style()
	play_button.pressed.connect(_on_play_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	_build_settings_panel()
	_build_guide_panel()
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
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 24)
	title_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))

	play_button.text = "Продолжить"
	settings_button.text = "Настройки"
	main_menu_button.text = "Главное меню"

	_card = PanelContainer.new()
	var card_style := UiStyleScript.make_panel(
		Color(0.05, 0.05, 0.07, 0.96),
		Color(0.86, 0.16, 0.18, 0.48),
		12,
		1,
		16,
		22.0,
		20.0
	)
	_card.add_theme_stylebox_override("panel", card_style)

	$Center.remove_child(main_vbox)
	$Center.add_child(_card)
	main_vbox.add_theme_constant_override("separation", 10)
	main_vbox.custom_minimum_size = Vector2(360, 0)
	_card.add_child(main_vbox)

	_guide_btn = Button.new()
	_guide_btn.text = "Памятка по механикам"
	_guide_btn.pressed.connect(_on_guide_pressed)
	main_vbox.add_child(_guide_btn)
	main_vbox.move_child(_guide_btn, play_button.get_index() + 1)

	var btns := [play_button, _guide_btn, settings_button, main_menu_button]
	for i in range(btns.size()):
		var btn: Button = btns[i]
		btn.custom_minimum_size = Vector2(0, 48)
		btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.add_theme_font_size_override("font_size", 16)
		if i == 0:
			UiStyleScript.style_button(
				btn,
				UiStyleScript.FLUENT_ACCENT,
				UiStyleScript.FLUENT_ACCENT_LIGHT,
				Color("#005a9e"),
				Color(1.0, 1.0, 1.0, 0.22),
				Color.WHITE,
				10,
				16.0,
				10.0,
				6
			)
		elif i == btns.size() - 1:
			UiStyleScript.style_button(
				btn,
				Color(0.24, 0.11, 0.12, 0.95),
				Color(0.68, 0.22, 0.24, 0.98),
				Color(0.45, 0.14, 0.16, 1.0),
				Color(0.95, 0.45, 0.45, 0.35),
				Color(1.0, 0.90, 0.90),
				10,
				16.0,
				10.0,
				4
			)
		else:
			UiStyleScript.style_button(
				btn,
				Color(0.15, 0.17, 0.22, 0.95),
				Color(0.21, 0.24, 0.31, 0.98),
				Color(0.12, 0.13, 0.17, 1.0),
				Color(1.0, 1.0, 1.0, 0.12),
				Color(0.94, 0.96, 1.0),
				10,
				16.0,
				10.0,
				4
			)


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
	if _guide_box != null:
		_guide_box.visible = false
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
	if _guide_box != null:
		_guide_box.visible = false
	_settings_box.visible = true


func _on_settings_back() -> void:
	_settings_box.visible = false
	main_vbox.visible = true


func _on_guide_pressed() -> void:
	main_vbox.visible = false
	if _settings_box != null:
		_settings_box.visible = false
	if _guide_box != null:
		_guide_box.visible = true


func _on_guide_back() -> void:
	if _guide_box != null:
		_guide_box.visible = false
	main_vbox.visible = true


func _build_guide_panel() -> void:
	_guide_box = VBoxContainer.new()
	_guide_box.custom_minimum_size = Vector2(460, 0)
	_guide_box.visible = false
	_guide_box.add_theme_constant_override("separation", 10)
	_card.add_child(_guide_box)

	var title := Label.new()
	title.text = "ПАМЯТКА ПО МЕХАНИКАМ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1, 1, 1))
	_guide_box.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(440, 330)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_guide_box.add_child(scroll)

	var body := Label.new()
	body.custom_minimum_size = Vector2(416, 0)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 13)
	body.add_theme_color_override("font_color", Color(0.88, 0.92, 0.96))
	body.text = "\n".join([
		"1. Основные этапы пары:",
		"   Подойдите к столу ([C] или ПКМ) -> включите ПК -> откройте Excel, выберите сложность (Спокойно / Обычно / Жёстко) и нажмите Начать урок -> соберите и проверьте 15 телефонов в коробке ([E], выключайте режим полёта и ищите муляжи) -> откройте Google и отправьте ЛР №23, после чего запустится таймер.",
		"",
		"2. Магазин на ПК и бонусы за победы:",
		"   На рабочем столе перед уроком доступны Telegram и Магазин. За прохождение обучения открывается «Рыбалка 2D», за победу на «Спокойно» - Коробка для телефонов, за «Обычно» - постоянный Veyon Master. Пока коробки нет, все нарушители могут списывать с телефонов!",
		"",
		"3. Санкции, обыск и Доверие класса (1..10):",
		"   При наведении на ученика: [V] Поймать с поличным / выдать +вариант и [3] Обыскать парту (разрешение доступно с начала игры, но обыск без причины снижает доверие!). Стартовое доверие 7/10: для победы оно должно быть выше 5, а при падении до 1 наступает автопоражение.",
		"",
		"4. Сон, помощь ученику и защита ЛР:",
		"   Облачко Zzz: разбудите [E]. Поднятая рука ('?'): подойдите к парте и помогите ученику кнопкой [E] (+1 доверия). Когда ученик подходит к столу сдавать лабу ([Y] / [N]), проверьте код через ИИ (по условию ли) и задайте 3 вопроса на завал.",
		"",
		"5. Итоги пары:",
		"   После звонка откройте ПК для просмотра итоговой ведомости Excel и сообщения от администрации в Telegram."
	])
	scroll.add_child(body)

	var back_btn := Button.new()
	back_btn.text = "Назад"
	back_btn.custom_minimum_size = Vector2(0, 44)
	back_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyleScript.style_button(back_btn, Color(0.16, 0.18, 0.24), Color(0.24, 0.28, 0.36), Color(0.12, 0.14, 0.18), Color(1, 1, 1, 0.14), Color.WHITE, 10, 14.0, 8.0, 4)
	back_btn.pressed.connect(_on_guide_back)
	_guide_box.add_child(back_btn)


func _build_settings_panel() -> void:
	_settings_box = VBoxContainer.new()
	_settings_box.custom_minimum_size = Vector2(360, 0)
	_settings_box.visible = false
	_settings_box.add_theme_constant_override("separation", 7)
	_card.add_child(_settings_box)

	var title := Label.new()
	title.text = "НАСТРОЙКИ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(1, 1, 1))
	_settings_box.add_child(title)

	var vol_row := HBoxContainer.new()
	_settings_box.add_child(vol_row)

	var vol_lbl := Label.new()
	vol_lbl.text = "  Громкость звука:"
	vol_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vol_row.add_child(vol_lbl)

	_vol_value = Label.new()
	_vol_value.text = "100%  "
	vol_row.add_child(_vol_value)

	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.0
	_vol_slider.max_value = 100.0
	_vol_slider.step = 2.0
	_vol_slider.value = 100.0
	_vol_slider.value_changed.connect(_on_vol_changed)
	_settings_box.add_child(_vol_slider)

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

	var scale_row := HBoxContainer.new()
	_settings_box.add_child(scale_row)

	var scale_lbl := Label.new()
	scale_lbl.text = "  Масштаб UI:"
	scale_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scale_row.add_child(scale_lbl)

	_ui_scale_value = Label.new()
	_ui_scale_value.text = "100%  "
	scale_row.add_child(_ui_scale_value)

	_ui_scale_slider = HSlider.new()
	_ui_scale_slider.min_value = 80.0
	_ui_scale_slider.max_value = 150.0
	_ui_scale_slider.step = 5.0
	_ui_scale_slider.value = 100.0
	_ui_scale_slider.value_changed.connect(_on_ui_scale_changed)
	_settings_box.add_child(_ui_scale_slider)

	_colorblind_check = CheckBox.new()
	_colorblind_check.text = " Режим для дальтоников"
	_colorblind_check.focus_mode = Control.FOCUS_NONE
	_colorblind_check.toggled.connect(_on_accessibility_toggled.bind("colorblind_mode"))
	_settings_box.add_child(_colorblind_check)

	_subtitles_check = CheckBox.new()
	_subtitles_check.text = " Субтитры звуков"
	_subtitles_check.focus_mode = Control.FOCUS_NONE
	_subtitles_check.toggled.connect(_on_accessibility_toggled.bind("sound_subtitles"))
	_settings_box.add_child(_subtitles_check)

	_highlight_check = CheckBox.new()
	_highlight_check.text = " Подсветка нарушений (помощь)"
	_highlight_check.focus_mode = Control.FOCUS_NONE
	_highlight_check.toggled.connect(_on_accessibility_toggled.bind("highlight_tells"))
	_settings_box.add_child(_highlight_check)

	var back_btn := Button.new()
	back_btn.text = "Назад"
	back_btn.custom_minimum_size = Vector2(0, 44)
	back_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyleScript.style_button(back_btn, Color(0.16, 0.18, 0.24), Color(0.24, 0.28, 0.36), Color(0.12, 0.14, 0.18), Color(1, 1, 1, 0.14), Color.WHITE, 10, 14.0, 8.0, 4)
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
	_refresh_unlock_shop_btn()

	var save_data: Dictionary = SaveServiceScript.load_data()
	var vol_pct: float = clampf(float(SaveServiceScript.get_setting(save_data, "sound_volume", 1.0)) * 100.0, 0.0, 100.0)
	if _vol_slider != null:
		_vol_slider.set_value_no_signal(vol_pct)
	if _vol_value != null:
		_vol_value.text = "%d%%  " % int(roundf(vol_pct))
	var sc_pct: float = clampf(float(SaveServiceScript.get_setting(save_data, "ui_scale", 1.0)) * 100.0, 80.0, 150.0)
	if _ui_scale_slider != null:
		_ui_scale_slider.set_value_no_signal(sc_pct)
	if _ui_scale_value != null:
		_ui_scale_value.text = "%d%%  " % int(roundf(sc_pct))
	if _colorblind_check != null:
		_colorblind_check.set_pressed_no_signal(bool(SaveServiceScript.get_setting(save_data, "colorblind_mode", false)))
	if _subtitles_check != null:
		_subtitles_check.set_pressed_no_signal(bool(SaveServiceScript.get_setting(save_data, "sound_subtitles", false)))
	if _highlight_check != null:
		_highlight_check.set_pressed_no_signal(bool(SaveServiceScript.get_setting(save_data, "highlight_tells", true)))


func _on_ui_scale_changed(val: float) -> void:
	if _ui_scale_value != null:
		_ui_scale_value.text = "%d%%  " % int(roundf(val))
	var factor: float = clampf(val / 100.0, 0.8, 1.5)
	var bus := get_node_or_null("/root/Bus")
	var upd: Dictionary = SaveServiceScript.set_setting(SaveServiceScript.load_data(), "ui_scale", factor, bus)
	SaveServiceScript.save_data(upd)
	var ui_fx := get_node_or_null("/root/UiFx")
	if ui_fx != null and ui_fx.has_method("apply_ui_scale"):
		ui_fx.apply_ui_scale(factor)


func _on_accessibility_toggled(pressed: bool, key: String) -> void:
	var bus := get_node_or_null("/root/Bus")
	var upd: Dictionary = SaveServiceScript.set_setting(SaveServiceScript.load_data(), key, pressed, bus)
	SaveServiceScript.save_data(upd)


func _on_vol_changed(val: float) -> void:
	if _vol_value != null:
		_vol_value.text = "%d%%  " % int(roundf(val))
	var lin: float = clampf(val / 100.0, 0.0, 1.0)
	var bus := get_node_or_null("/root/Bus")
	var upd: Dictionary = SaveServiceScript.set_setting(SaveServiceScript.load_data(), "sound_volume", lin, bus)
	SaveServiceScript.save_data(upd)
	var ui_fx := get_node_or_null("/root/UiFx")
	if ui_fx != null and ui_fx.has_method("apply_sound_volume"):
		ui_fx.apply_sound_volume(lin)


func _on_sens_changed(val: float) -> void:
	_sens_value.text = "%.1f  " % val
	var player := get_tree().get_first_node_in_group("player")
	if player != null and "mouse_sensitivity" in player:
		player.mouse_sensitivity = val / 1000.0
	var bus := get_node_or_null("/root/Bus")
	var upd: Dictionary = SaveServiceScript.set_setting(SaveServiceScript.load_data(), "mouse_sensitivity", val, bus)
	SaveServiceScript.save_data(upd)


func _on_fullscreen_toggled(pressed: bool) -> void:
	if pressed:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var bus := get_node_or_null("/root/Bus")
	var upd: Dictionary = SaveServiceScript.set_setting(SaveServiceScript.load_data(), "fullscreen", pressed, bus)
	SaveServiceScript.save_data(upd)


func _refresh_unlock_shop_btn() -> void:
	if _unlock_shop_btn == null:
		return
	var unlocked: bool = ScoringServiceScript.are_all_shop_bonuses_unlocked(SaveServiceScript.load_data())
	_unlock_shop_btn.disabled = unlocked
	_unlock_shop_btn.text = "Весь магазин открыт ✓" if unlocked else "Разблокировать весь магазин"


func _on_unlock_all_shop_pressed() -> void:
	var cur: Dictionary = SaveServiceScript.load_data()
	var upd: Dictionary = ScoringServiceScript.unlock_all_shop(cur)
	SaveServiceScript.save_data(upd)
	_refresh_unlock_shop_btn()

	var session := get_tree().get_first_node_in_group("game_session")
	if session != null and session.has_method("refresh_phone_box_access"):
		session.refresh_phone_box_access()

	for pc in get_tree().get_nodes_in_group("pc_desktop"):
		if pc.has_method("_refresh_shop_ui"):
			pc._refresh_shop_ui()
		if pc.has_method("_refresh_desktop_unlocks"):
			pc._refresh_desktop_unlocks()
		if pc.has_method("_refresh_telegram_ui"):
			pc._refresh_telegram_ui(false)
		if pc.has_method("_refresh_google_state"):
			pc._refresh_google_state()

	var fb := get_tree().get_first_node_in_group("action_feedback")
	if fb != null and fb.has_method("show_toast"):
		fb.show_toast("Весь магазин разблокирован! Коробка телефонов, Veyon и Рыбалка активны.", "good", 3.5)
