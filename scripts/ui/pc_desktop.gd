extends Control

## Рабочий стол ПК преподавателя в стиле Windows 10:
## ровные прозрачные иконки, панель задач в 1 строку, Veyon Master, Excel и тёмный ChatGPT.

signal app_changed(app: String)

const StudentRegistry = preload("res://scripts/students/student_registry.gd")
const StudentStateScript = preload("res://scripts/students/student_state.gd")

const APP_NONE := "none"
const APPS: PackedStringArray = ["cctv", "excel", "gpt", "google"]
const EXCEL_HEADERS: PackedStringArray = ["№", "Место", "Ученик", "Вариант", "Доска почета"]
const BOARD_HEADERS: PackedStringArray = ["№", "Место", "Ученик", "Причина", "Детали"]

const EX_GREEN := Color(0.129, 0.451, 0.275)
const EX_RIBBON := Color(0.953, 0.949, 0.945)
const EX_WHITE := Color(1.0, 1.0, 1.0)
const EX_GRID := Color(0.83, 0.83, 0.83)
const EX_HEAD_BG := Color(0.92, 0.93, 0.94)
const EX_SEL_BG := Color(0.85, 0.94, 0.88)
const EX_BLACK := Color(0.12, 0.12, 0.12)
const EX_ALERT := Color(0.78, 0.12, 0.12)
const EX_OK := Color(0.08, 0.48, 0.2)

const GPT_SIDEBAR := Color(0.09, 0.09, 0.09)
const GPT_MAIN := Color(0.129, 0.129, 0.129)
const GPT_INPUT := Color(0.184, 0.184, 0.184)
const GPT_BORDER := Color(0.26, 0.26, 0.26)
const GPT_TEXT := Color(0.92, 0.92, 0.92)

var windows: Dictionary = {}
var tabs: Dictionary = {}
var active_bars: Dictionary = {}
var icons: Dictionary = {}

var active_app: String = APP_NONE

var _tb_clock_lbl: Label = null
var _tb_date_lbl: Label = null
var _sound_btn: Button = null
var _is_muted: bool = false
var _start_search: LineEdit = null
var _start_list_btns: Array[Button] = []

var _shortcut_boxes: Dictionary = {}
var _shortcut_names: Dictionary = {}
var _selected_shortcut: String = ""
var _last_shortcut_click_app: String = ""
var _last_shortcut_click_ms: int = 0
var _row_needs_variant: Array[bool] = []

var _excel_rows: Array = []
var _selected_row: int = -1
var _excel_grid: GridContainer = null
var _excel_formula_lbl: Label = null
var _excel_info_lbl: Label = null
var _extra_btn: Button = null
var _preset_btn: OptionButton = null
var _shuffle_btn: Button = null
var _start_lesson_btn: Button = null
var _lesson_started: bool = false
var _excel_cells: Dictionary = {}
var _excel_sheet: int = 0
var _sheet_journal_btn: Button = null
var _sheet_board_btn: Button = null
var _variant_editor: LineEdit = null
var _variant_edit_row: int = -1

var _gpt_scroll: ScrollContainer = null
var _gpt_box: VBoxContainer = null
var _gpt_welcome: VBoxContainer = null
var _gpt_input: LineEdit = null
var _gpt_send_btn: Button = null

var _google_win: Panel = null
var _google_status_lbl: Label = null
var _google_send_btn: Button = null
var _google_hint_lbl: Label = null
var _google_icon_tex: Texture2D = null
var _photo_viewer: PanelContainer = null
var _photo_viewer_tex: TextureRect = null
var _photo_viewer_cap: Label = null

var _start_panel: Panel = null
var _start_menu: Panel = null


func _ready() -> void:
	add_to_group("pc_desktop")
	_google_icon_tex = _make_google_icon_tex()
	_create_google_desktop_nodes()
	windows = {
		"cctv": $CCTVWindow,
		"excel": $ExcelWindow,
		"gpt": $GptWindow,
		"google": _google_win,
	}
	tabs = {
		"cctv": $Taskbar/Apps/AppCCTV,
		"excel": $Taskbar/Apps/AppExcel,
		"gpt": $Taskbar/Apps/AppGPT,
		"google": $Taskbar/Apps/AppGoogle,
	}
	active_bars = {
		"cctv": $Taskbar/Apps/AppCCTV/Active,
		"excel": $Taskbar/Apps/AppExcel/Active,
		"gpt": $Taskbar/Apps/AppGPT/Active,
		"google": $Taskbar/Apps/AppGoogle/Active,
	}
	icons = {
		"cctv": $Icons/ShortcutCCTV/Icon,
		"excel": $Icons/ShortcutExcel/Icon,
		"gpt": $Icons/ShortcutGPT/Icon,
		"google": $Icons/ShortcutGoogle/Icon,
	}

	_start_panel = $Taskbar/Start
	_style_windows10_desktop()
	_style_veyon_window()
	_setup_start_menu()
	_excel_rows = _build_excel_rows()
	_setup_excel_ui()
	_setup_gpt_ui()
	_setup_google_ui()
	_connect_clicks()
	apply_app(APP_NONE)
	_update_clock()

	var feed := $CCTVWindow/Feed
	if feed != null and feed.has_signal("screenshot_to_gpt"):
		feed.screenshot_to_gpt.connect(_on_veyon_screenshot_to_gpt)

	var bus := get_node_or_null("/root/Bus")
	if bus != null:
		if bus.has_signal("variant_changed"):
			bus.variant_changed.connect(_on_bus_variant_changed)
		if bus.has_signal("evidence_added"):
			bus.evidence_added.connect(_on_bus_evidence_added)
		if bus.has_signal("sanction_applied"):
			bus.sanction_applied.connect(func(_p: String, _k: String, _ok: bool, _r: String) -> void: refresh_excel_state())

	if UiFx != null:
		UiFx.bind_controls(self)

	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(_update_clock)
	add_child(timer)


func apply_app(app: String) -> void:
	if app in APPS:
		active_app = app
	else:
		active_app = APP_NONE

	for key in APPS:
		windows[key].visible = key == active_app
		active_bars[key].visible = key == active_app

	if _start_menu != null:
		_start_menu.visible = false

	if active_app == "excel":
		refresh_excel_state()
	elif active_app == "google":
		_refresh_google_state()


# --- РАБОЧИЙ СТОЛ И ПАНЕЛЬ ЗАДАЧ WINDOWS 10 ---

func _style_windows10_desktop() -> void:
	$TopBar.visible = false

	var wp_tex := load("res://assets/ui/carpet_wallpaper.jpg") as Texture2D
	if wp_tex != null:
		$Wallpaper.texture = wp_tex

	# Ровный столбик иконок слева на заметных полупрозрачных плашках
	$Icons.offset_left = 10.0
	$Icons.offset_top = 12.0
	$Icons.offset_right = 102.0
	$Icons.offset_bottom = 426.0
	$Icons.add_theme_constant_override("separation", 8)

	_setup_desktop_shortcut($Icons/ShortcutCCTV, "Veyon", "res://assets/ui/veyon_icon.png")
	_setup_desktop_shortcut($Icons/ShortcutExcel, "Excel", "res://assets/ui/excel_icon.png")
	_setup_desktop_shortcut($Icons/ShortcutGPT, "ChatGPT", "res://assets/ui/gpt_icon.png")
	_setup_desktop_shortcut($Icons/ShortcutGoogle, "Google", "", _google_icon_tex)
	_shortcut_boxes = {
		"cctv": $Icons/ShortcutCCTV,
		"excel": $Icons/ShortcutExcel,
		"gpt": $Icons/ShortcutGPT,
		"google": $Icons/ShortcutGoogle,
	}
	_shortcut_names = {
		"cctv": $Icons/ShortcutCCTV/Name,
		"excel": $Icons/ShortcutExcel/Name,
		"gpt": $Icons/ShortcutGPT/Name,
		"google": $Icons/ShortcutGoogle/Name,
	}
	$Wallpaper.mouse_filter = Control.MOUSE_FILTER_PASS
	$Wallpaper.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
			_select_shortcut("")
	)

	for key in APPS:
		var win: Panel = windows[key]
		win.offset_left = 10.0
		win.offset_top = 8.0
		win.offset_right = 790.0
		win.offset_bottom = 434.0

	# Чёрная панель задач строго в 1 строку (высота 40 px)
	$Taskbar.offset_top = 440.0
	$Taskbar.offset_bottom = 480.0
	var tb_style := StyleBoxFlat.new()
	tb_style.bg_color = Color(0.04, 0.04, 0.05, 0.98)
	$Taskbar.add_theme_stylebox_override("panel", tb_style)
	$Taskbar/Hint.visible = false

	var tb_row := HBoxContainer.new()
	tb_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tb_row.offset_left = 4.0
	tb_row.offset_right = -8.0
	tb_row.add_theme_constant_override("separation", 6)
	$Taskbar.add_child(tb_row)

	# Переносим Start и Apps внутрь единой строки HBoxContainer
	var start_node: Panel = $Taskbar/Start
	var start_grid: GridContainer = $Taskbar/Start/StartGrid
	$Taskbar.remove_child(start_node)
	start_node.custom_minimum_size = Vector2(36, 36)
	start_node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var st_style := StyleBoxFlat.new()
	st_style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	start_node.add_theme_stylebox_override("panel", st_style)
	start_grid.offset_left = 9.0
	start_grid.offset_top = 9.0
	tb_row.add_child(start_node)

	var search_btn := Button.new()
	search_btn.text = ""
	var search_tex := load("res://assets/ui/search_icon.svg") as Texture2D
	if search_tex != null:
		search_btn.icon = search_tex
	search_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	search_btn.expand_icon = true
	search_btn.custom_minimum_size = Vector2(36, 34)
	search_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	search_btn.focus_mode = Control.FOCUS_NONE
	search_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var sr_norm := StyleBoxFlat.new()
	sr_norm.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	sr_norm.set_content_margin_all(8)
	var sr_hov := StyleBoxFlat.new()
	sr_hov.bg_color = Color(1.0, 1.0, 1.0, 0.14)
	sr_hov.set_corner_radius_all(3)
	sr_hov.set_content_margin_all(8)
	search_btn.add_theme_stylebox_override("normal", sr_norm)
	search_btn.add_theme_stylebox_override("hover", sr_hov)
	search_btn.add_theme_stylebox_override("pressed", sr_hov)
	search_btn.pressed.connect(_on_search_icon_pressed)
	tb_row.add_child(search_btn)

	var apps_node: HBoxContainer = $Taskbar/Apps
	var tab_cctv: Panel = $Taskbar/Apps/AppCCTV
	var lbl_cctv: Label = $Taskbar/Apps/AppCCTV/Label
	var tab_excel: Panel = $Taskbar/Apps/AppExcel
	var lbl_excel: Label = $Taskbar/Apps/AppExcel/Label
	var tab_gpt: Panel = $Taskbar/Apps/AppGPT
	var lbl_gpt: Label = $Taskbar/Apps/AppGPT/Label
	var tab_google: Panel = $Taskbar/Apps/AppGoogle
	var lbl_google: Label = $Taskbar/Apps/AppGoogle/Label

	$Taskbar.remove_child(apps_node)
	apps_node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	apps_node.add_theme_constant_override("separation", 4)
	tb_row.add_child(apps_node)

	_style_taskbar_tab(tab_cctv, lbl_cctv, "res://assets/ui/veyon_icon.png")
	_style_taskbar_tab(tab_excel, lbl_excel, "res://assets/ui/excel_icon.png")
	_style_taskbar_tab(tab_gpt, lbl_gpt, "res://assets/ui/gpt_icon.png")
	_style_taskbar_tab(tab_google, lbl_google, "", _google_icon_tex)

	# Распорка до правого трея
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tb_row.add_child(spacer)

	var net_lbl := Label.new()
	net_lbl.text = "🖧"
	net_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	net_lbl.add_theme_font_size_override("font_size", 13)
	net_lbl.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9))
	tb_row.add_child(net_lbl)

	_sound_btn = Button.new()
	_sound_btn.text = "🔊"
	_sound_btn.custom_minimum_size = Vector2(28, 30)
	_sound_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sound_btn.flat = true
	_sound_btn.focus_mode = Control.FOCUS_NONE
	_sound_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_sound_btn.pressed.connect(_on_sound_toggle)
	tb_row.add_child(_sound_btn)

	var lang_lbl := Label.new()
	lang_lbl.text = "РУС"
	lang_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lang_lbl.add_theme_font_size_override("font_size", 11)
	lang_lbl.add_theme_color_override("font_color", Color(0.92, 0.92, 0.92))
	tb_row.add_child(lang_lbl)

	var clock_box := VBoxContainer.new()
	clock_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	clock_box.add_theme_constant_override("separation", -2)
	tb_row.add_child(clock_box)

	_tb_clock_lbl = Label.new()
	_tb_clock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_tb_clock_lbl.add_theme_font_size_override("font_size", 11)
	_tb_clock_lbl.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95))
	clock_box.add_child(_tb_clock_lbl)

	_tb_date_lbl = Label.new()
	_tb_date_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_tb_date_lbl.add_theme_font_size_override("font_size", 10)
	_tb_date_lbl.add_theme_color_override("font_color", Color(0.82, 0.82, 0.82))
	clock_box.add_child(_tb_date_lbl)


func _setup_desktop_shortcut(box: VBoxContainer, title_text: String, tex_path: String, direct_tex: Texture2D = null) -> void:
	box.custom_minimum_size = Vector2(86, 0)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var icon_panel := box.get_node("Icon") as Panel
	icon_panel.custom_minimum_size = Vector2(46, 46)
	icon_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_apply_shortcut_visual(icon_panel, box.get_node("Name") as Label, false)

	var letter := icon_panel.get_node_or_null("Letter") as Label
	if letter != null:
		letter.visible = false

	var tex: Texture2D = direct_tex
	if tex == null and not tex_path.is_empty():
		tex = load(tex_path) as Texture2D
	if tex != null:
		var img := TextureRect.new()
		img.texture = tex
		img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		img.offset_left = 5.0
		img.offset_top = 5.0
		img.offset_right = -5.0
		img.offset_bottom = -5.0
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_panel.add_child(img)

	var name_lbl := box.get_node("Name") as Label
	name_lbl.text = title_text
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.add_theme_font_size_override("font_size", 12)
	name_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	name_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	name_lbl.add_theme_constant_override("outline_size", 4)


func _apply_shortcut_visual(icon_panel: Panel, name_lbl: Label, selected: bool) -> void:
	if icon_panel != null:
		var st := StyleBoxFlat.new()
		if selected:
			st.bg_color = Color(0.18, 0.48, 0.90, 0.56)
			st.border_color = Color(0.50, 0.80, 1.0, 0.95)
			st.set_border_width_all(2)
		else:
			st.bg_color = Color(0.05, 0.06, 0.09, 0.80)
			st.border_color = Color(1.0, 1.0, 1.0, 0.28)
			st.set_border_width_all(1)
		st.set_corner_radius_all(8)
		icon_panel.add_theme_stylebox_override("panel", st)

	if name_lbl != null:
		var lbl_bg := StyleBoxFlat.new()
		if selected:
			lbl_bg.bg_color = Color(0.16, 0.46, 0.88, 0.92)
			lbl_bg.border_color = Color(0.55, 0.84, 1.0, 0.95)
		else:
			lbl_bg.bg_color = Color(0.03, 0.04, 0.07, 0.88)
			lbl_bg.border_color = Color(1.0, 1.0, 1.0, 0.18)
		lbl_bg.set_border_width_all(1)
		lbl_bg.set_corner_radius_all(4)
		lbl_bg.content_margin_left = 6.0
		lbl_bg.content_margin_right = 6.0
		lbl_bg.content_margin_top = 2.0
		lbl_bg.content_margin_bottom = 2.0
		name_lbl.add_theme_stylebox_override("normal", lbl_bg)


func _select_shortcut(app: String) -> void:
	_selected_shortcut = app
	for k in _shortcut_boxes:
		var ic := icons.get(k) as Panel
		var nm := _shortcut_names.get(k) as Label
		_apply_shortcut_visual(ic, nm, str(k) == app)


func _style_taskbar_tab(tab_panel: Panel, tab_lbl: Label, tex_path: String, direct_tex: Texture2D = null) -> void:
	tab_panel.custom_minimum_size = Vector2(38, 34)
	tab_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	tab_panel.add_theme_stylebox_override("panel", st)
	tab_lbl.visible = false

	var tex: Texture2D = direct_tex
	if tex == null and not tex_path.is_empty():
		tex = load(tex_path) as Texture2D
	if tex == null:
		return
	var img := TextureRect.new()
	img.texture = tex
	img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	img.offset_left = 7.0
	img.offset_top = 5.0
	img.offset_right = -7.0
	img.offset_bottom = -7.0
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab_panel.add_child(img)


func _on_sound_toggle() -> void:
	_is_muted = not _is_muted
	AudioServer.set_bus_mute(0, _is_muted)
	if _is_muted:
		_sound_btn.text = "🔇"
	else:
		_sound_btn.text = "🔊"


func _on_search_icon_pressed() -> void:
	if _start_menu != null:
		_start_menu.visible = true
		if _start_search != null:
			_start_search.grab_focus()


func _style_veyon_window() -> void:
	var win: Panel = $CCTVWindow
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.94, 0.95, 0.97)
	st.border_color = Color(0.28, 0.34, 0.42)
	st.set_border_width_all(1)
	st.set_corner_radius_all(6)
	win.add_theme_stylebox_override("panel", st)

	$CCTVWindow/TitleBar.color = Color(0.20, 0.23, 0.28)
	$CCTVWindow/TitleBar.offset_right = 779.0
	$CCTVWindow/Title.text = "Veyon Master"
	$CCTVWindow/Title.add_theme_color_override("font_color", EX_WHITE)
	$CCTVWindow/TitleHint.visible = false
	_style_window_close_button($CCTVWindow/CloseButton)

	var feed: Control = $CCTVWindow/Feed
	feed.offset_left = 4.0
	feed.offset_top = 34.0
	feed.offset_right = -4.0
	feed.offset_bottom = -4.0


func _style_window_close_button(btn: Button) -> void:
	if btn == null:
		return
	btn.anchor_left = 1.0
	btn.anchor_right = 1.0
	btn.anchor_top = 0.0
	btn.anchor_bottom = 0.0
	btn.offset_left = -40.0
	btn.offset_top = 2.0
	btn.offset_right = -2.0
	btn.offset_bottom = 29.0
	btn.text = "×"
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 16)
	btn.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)

	var norm := StyleBoxFlat.new()
	norm.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	norm.set_corner_radius_all(4)
	norm.content_margin_left = 0.0
	norm.content_margin_right = 0.0
	norm.content_margin_top = 0.0
	norm.content_margin_bottom = 1.0

	var hov := norm.duplicate() as StyleBoxFlat
	hov.bg_color = Color(0.84, 0.14, 0.18, 1.0)
	var prs := norm.duplicate() as StyleBoxFlat
	prs.bg_color = Color(0.66, 0.10, 0.14, 1.0)

	btn.add_theme_stylebox_override("normal", norm)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", prs)


func _connect_clicks() -> void:
	for app in APPS:
		tabs[app].gui_input.connect(_on_app_click.bind(app))
		var sc_box := _shortcut_boxes.get(app) as Control
		if sc_box != null:
			sc_box.gui_input.connect(_on_shortcut_gui_input.bind(app))
		var close_button: Button = windows[app].get_node("CloseButton")
		close_button.pressed.connect(_on_close_pressed)

	_start_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_start_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_start_panel.gui_input.connect(_on_start_click)


func _on_shortcut_gui_input(event: InputEvent, app: String) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		return
	var now_ms: int = Time.get_ticks_msec()
	var is_double: bool = bool(event.double_click) or (_last_shortcut_click_app == app and (now_ms - _last_shortcut_click_ms) <= 450)
	_select_shortcut(app)
	if is_double:
		_last_shortcut_click_app = ""
		_last_shortcut_click_ms = 0
		apply_app(app)
		app_changed.emit(active_app)
	else:
		_last_shortcut_click_app = app
		_last_shortcut_click_ms = now_ms
	accept_event()


func _on_app_click(event: InputEvent, app: String) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if active_app == app:
			apply_app(APP_NONE)
		else:
			apply_app(app)
		app_changed.emit(active_app)
		accept_event()


func _on_close_pressed() -> void:
	if active_app == APP_NONE:
		return
	apply_app(APP_NONE)
	app_changed.emit(APP_NONE)


func _on_start_click(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if _start_menu != null:
			_start_menu.visible = not _start_menu.visible
		accept_event()


func _setup_start_menu() -> void:
	_start_menu = Panel.new()
	_start_menu.visible = false
	_start_menu.offset_left = 4.0
	_start_menu.offset_top = 196.0
	_start_menu.offset_right = 376.0
	_start_menu.offset_bottom = 438.0

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.11, 0.12, 0.14, 0.98)
	style.border_color = Color(0.24, 0.28, 0.34)
	style.set_border_width_all(1)
	_start_menu.add_theme_stylebox_override("panel", style)
	add_child(_start_menu)

	var left_col := VBoxContainer.new()
	left_col.offset_left = 10.0
	left_col.offset_top = 10.0
	left_col.offset_right = 185.0
	left_col.offset_bottom = 232.0
	left_col.add_theme_constant_override("separation", 6)
	_start_menu.add_child(left_col)

	_start_search = LineEdit.new()
	_start_search.placeholder_text = "Поиск программ..."
	_start_search.text_changed.connect(_on_start_search_changed)
	left_col.add_child(_start_search)

	var items := [
		["Veyon Master", "cctv"],
		["Microsoft Excel", "excel"],
		["ChatGPT", "gpt"],
		["Google Класс", "google"],
		["Свернуть все окна", APP_NONE],
	]
	for item in items:
		var btn := Button.new()
		btn.text = item[0]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.pressed.connect(_on_start_item_pressed.bind(item[1]))
		left_col.add_child(btn)
		_start_list_btns.append(btn)

	var tiles_lbl := Label.new()
	tiles_lbl.text = "Быстрый запуск"
	tiles_lbl.offset_left = 198.0
	tiles_lbl.offset_top = 12.0
	tiles_lbl.add_theme_font_size_override("font_size", 11)
	tiles_lbl.add_theme_color_override("font_color", Color(0.75, 0.78, 0.82))
	_start_menu.add_child(tiles_lbl)

	var tile_grid := GridContainer.new()
	tile_grid.columns = 2
	tile_grid.offset_left = 198.0
	tile_grid.offset_top = 36.0
	tile_grid.offset_right = 366.0
	tile_grid.offset_bottom = 232.0
	tile_grid.add_theme_constant_override("h_separation", 8)
	tile_grid.add_theme_constant_override("v_separation", 8)
	_start_menu.add_child(tile_grid)

	var tiles := [
		["Veyon", "cctv", Color(0.0, 0.45, 0.78)],
		["Excel", "excel", Color(0.13, 0.45, 0.27)],
		["ChatGPT", "gpt", Color(0.16, 0.18, 0.21)],
		["Google", "google", Color(0.12, 0.56, 0.32)],
	]
	for tl in tiles:
		var tbtn := Button.new()
		tbtn.text = tl[0]
		tbtn.custom_minimum_size = Vector2(78, 66)
		tbtn.focus_mode = Control.FOCUS_NONE
		tbtn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var tst := StyleBoxFlat.new()
		tst.bg_color = tl[2]
		tbtn.add_theme_stylebox_override("normal", tst)
		tbtn.pressed.connect(_on_start_item_pressed.bind(tl[1]))
		tile_grid.add_child(tbtn)


func _on_start_search_changed(text: String) -> void:
	var q := text.strip_edges().to_lower()
	for btn in _start_list_btns:
		btn.visible = (q == "" or btn.text.to_lower().contains(q))


func _on_start_item_pressed(app_name: String) -> void:
	apply_app(app_name)
	app_changed.emit(active_app)


func _update_clock() -> void:
	var now := Time.get_time_dict_from_system()
	var today := Time.get_date_dict_from_system()
	if _tb_clock_lbl != null:
		_tb_clock_lbl.text = "%02d:%02d" % [now.hour, now.minute]
	if _tb_date_lbl != null:
		_tb_date_lbl.text = "%02d.%02d.%04d" % [today.day, today.month, today.year]


# --- EXCEL: ТОЛЬКО НЕОБХОДИМОЕ, ЧИТАЕМЫЕ КНОПКИ ---

func _setup_excel_ui() -> void:
	var win: Panel = $ExcelWindow
	var win_style := StyleBoxFlat.new()
	win_style.bg_color = EX_WHITE
	win_style.border_color = EX_GREEN
	win_style.set_border_width_all(1)
	win_style.set_corner_radius_all(6)
	win.add_theme_stylebox_override("panel", win_style)

	$ExcelWindow/TitleBar.color = EX_GREEN
	$ExcelWindow/TitleBar.offset_right = 779.0
	$ExcelWindow/Title.text = "Книга1 - Ведомость группы.xlsx · Excel"
	$ExcelWindow/Title.add_theme_color_override("font_color", EX_WHITE)
	_style_window_close_button($ExcelWindow/CloseButton)

	var fx_bar := ColorRect.new()
	fx_bar.color = EX_RIBBON
	fx_bar.offset_left = 1.0
	fx_bar.offset_top = 31.0
	fx_bar.offset_right = 779.0
	fx_bar.offset_bottom = 58.0
	win.add_child(fx_bar)

	_excel_formula_lbl = Label.new()
	_excel_formula_lbl.text = "A1   |   fx   Ведомость группы"
	_excel_formula_lbl.offset_left = 12.0
	_excel_formula_lbl.offset_top = 36.0
	_excel_formula_lbl.add_theme_font_size_override("font_size", 11)
	_excel_formula_lbl.add_theme_color_override("font_color", EX_BLACK)
	win.add_child(_excel_formula_lbl)

	var sheet: Control = $ExcelWindow/Sheet
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	sheet.offset_left = 8.0
	sheet.offset_top = 62.0
	sheet.offset_right = 772.0
	sheet.offset_bottom = 358.0

	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sheet.add_child(scroll)

	_excel_grid = GridContainer.new()
	_excel_grid.columns = EXCEL_HEADERS.size()
	_excel_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_excel_grid.add_theme_constant_override("h_separation", 0)
	_excel_grid.add_theme_constant_override("v_separation", 0)
	scroll.add_child(_excel_grid)

	var sheet_tabs := HBoxContainer.new()
	sheet_tabs.offset_left = 8.0
	sheet_tabs.offset_top = 360.0
	sheet_tabs.offset_right = 420.0
	sheet_tabs.offset_bottom = 382.0
	sheet_tabs.add_theme_constant_override("separation", 4)
	win.add_child(sheet_tabs)

	_sheet_journal_btn = Button.new()
	_sheet_journal_btn.text = "Лист 1: Журнал"
	_sheet_journal_btn.focus_mode = Control.FOCUS_NONE
	_sheet_journal_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_sheet_journal_btn.add_theme_font_size_override("font_size", 11)
	_sheet_journal_btn.pressed.connect(_switch_excel_sheet.bind(0))
	sheet_tabs.add_child(_sheet_journal_btn)

	_sheet_board_btn = Button.new()
	_sheet_board_btn.text = "Лист 2: Доска почета"
	_sheet_board_btn.focus_mode = Control.FOCUS_NONE
	_sheet_board_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_sheet_board_btn.add_theme_font_size_override("font_size", 11)
	_sheet_board_btn.pressed.connect(_switch_excel_sheet.bind(1))
	sheet_tabs.add_child(_sheet_board_btn)
	_update_sheet_tabs_style()

	var bottom_bg := ColorRect.new()
	bottom_bg.color = EX_RIBBON
	bottom_bg.offset_left = 1.0
	bottom_bg.offset_top = 384.0
	bottom_bg.offset_right = 779.0
	bottom_bg.offset_bottom = 425.0
	win.add_child(bottom_bg)

	var footer := HBoxContainer.new()
	footer.offset_left = 10.0
	footer.offset_top = 389.0
	footer.offset_right = 770.0
	footer.offset_bottom = 419.0
	footer.add_theme_constant_override("separation", 8)
	win.add_child(footer)

	_excel_info_lbl = Label.new()
	_excel_info_lbl.text = "Настройте варианты и сложность, затем Начать урок"
	_excel_info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_excel_info_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_excel_info_lbl.add_theme_font_size_override("font_size", 11)
	_excel_info_lbl.add_theme_color_override("font_color", EX_BLACK)
	footer.add_child(_excel_info_lbl)

	var btn_st := StyleBoxFlat.new()
	btn_st.bg_color = EX_WHITE
	btn_st.border_color = EX_GREEN
	btn_st.set_border_width_all(1)
	btn_st.set_corner_radius_all(3)
	btn_st.content_margin_left = 10.0
	btn_st.content_margin_right = 10.0

	_preset_btn = OptionButton.new()
	_preset_btn.add_item("Спокойно", 0)
	_preset_btn.add_item("Обычно", 1)
	_preset_btn.add_item("Жёстко", 2)
	_preset_btn.selected = 1
	_preset_btn.focus_mode = Control.FOCUS_NONE
	_preset_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	footer.add_child(_preset_btn)

	_shuffle_btn = Button.new()
	_shuffle_btn.text = "Случайно"
	_shuffle_btn.focus_mode = Control.FOCUS_NONE
	_shuffle_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_shuffle_btn.add_theme_stylebox_override("normal", btn_st)
	_shuffle_btn.add_theme_color_override("font_color", EX_BLACK)
	_shuffle_btn.pressed.connect(_on_shuffle_variants_pressed)
	footer.add_child(_shuffle_btn)

	var start_st := StyleBoxFlat.new()
	start_st.bg_color = EX_GREEN
	start_st.border_color = EX_GREEN
	start_st.set_border_width_all(1)
	start_st.set_corner_radius_all(3)
	start_st.content_margin_left = 12.0
	start_st.content_margin_right = 12.0

	_start_lesson_btn = Button.new()
	_start_lesson_btn.text = "Начать урок"
	_start_lesson_btn.focus_mode = Control.FOCUS_NONE
	_start_lesson_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_start_lesson_btn.add_theme_stylebox_override("normal", start_st)
	_start_lesson_btn.add_theme_color_override("font_color", EX_WHITE)
	_start_lesson_btn.pressed.connect(_on_start_lesson_pressed)
	footer.add_child(_start_lesson_btn)

	_extra_btn = Button.new()
	_extra_btn.text = "+ Доп. вариант"
	_extra_btn.disabled = true
	_extra_btn.visible = false
	_extra_btn.focus_mode = Control.FOCUS_NONE
	_extra_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_extra_btn.add_theme_stylebox_override("normal", btn_st)
	_extra_btn.add_theme_stylebox_override("disabled", btn_st)
	_extra_btn.add_theme_color_override("font_color", EX_GREEN)
	_extra_btn.add_theme_color_override("font_disabled_color", Color(0.55, 0.55, 0.55))
	_extra_btn.pressed.connect(_on_add_extra_variant)
	footer.add_child(_extra_btn)

	var session := get_tree().get_first_node_in_group("game_session")
	if session != null and bool(session.get("lesson_started")):
		set_lesson_started(true)
	_rebuild_excel_rows()


func set_lesson_started(started: bool) -> void:
	_lesson_started = started
	if _preset_btn != null:
		_preset_btn.visible = not started
	if _shuffle_btn != null:
		_shuffle_btn.visible = not started
	if _start_lesson_btn != null:
		_start_lesson_btn.visible = not started
	if _extra_btn != null:
		_extra_btn.visible = started
	if _excel_info_lbl != null:
		_excel_info_lbl.text = "Выберите ученика для + Доп. варианта или просмотра Доски почета" if started else "Настройте варианты и сложность, затем Начать урок"


func _build_excel_rows() -> Array:
	var rows: Array = []
	var index := 1
	for student in StudentRegistry.all():
		rows.append([
			str(index),
			str(student.get("place", "")),
			str(student.get("name", "")),
			str(student.get("variant", 0)),
			"0",
		])
		index += 1
	return rows


func get_excel_sheet() -> int:
	return _excel_sheet


func _switch_excel_sheet(sheet_idx: int) -> void:
	_excel_sheet = sheet_idx
	if _variant_editor != null:
		_cancel_variant_edit()
	_update_sheet_tabs_style()
	refresh_excel_state()


func _update_sheet_tabs_style() -> void:
	var active_st := StyleBoxFlat.new()
	active_st.bg_color = EX_WHITE
	active_st.border_color = EX_GREEN
	active_st.border_width_bottom = 2
	active_st.content_margin_left = 10.0
	active_st.content_margin_right = 10.0

	var idle_st := StyleBoxFlat.new()
	idle_st.bg_color = EX_HEAD_BG
	idle_st.border_color = EX_GRID
	idle_st.set_border_width_all(1)
	idle_st.content_margin_left = 10.0
	idle_st.content_margin_right = 10.0

	if _sheet_journal_btn != null:
		_sheet_journal_btn.add_theme_stylebox_override("normal", active_st if _excel_sheet == 0 else idle_st)
		_sheet_journal_btn.add_theme_color_override("font_color", EX_GREEN if _excel_sheet == 0 else EX_BLACK)
	if _sheet_board_btn != null:
		_sheet_board_btn.add_theme_stylebox_override("normal", active_st if _excel_sheet == 1 else idle_st)
		_sheet_board_btn.add_theme_color_override("font_color", EX_GREEN if _excel_sheet == 1 else EX_BLACK)


func refresh_excel_state() -> void:
	var store := get_tree().get_first_node_in_group("evidence_store")
	var manager := get_tree().get_first_node_in_group("student_manager")
	var session := get_tree().get_first_node_in_group("game_session")
	_row_needs_variant.resize(_excel_rows.size())
	for i in range(_excel_rows.size()):
		var row: Array = _excel_rows[i]
		var place := str(row[1])
		var cnt: int = 0
		var last_m: String = ""
		if store != null:
			for e in store.entries:
				if str(e.get("student_id", "")) == place:
					cnt += 1
					last_m = str(e.get("method", ""))

		var no_greet: bool = false
		if manager != null:
			var st = manager.by_place(place)
			if st != null:
				no_greet = float(st.entered_at) >= 0.0 and not bool(st.greeted_teacher)
				var var_text: String = str(st.variant)
				for extra in st.extra_variant_labels:
					var_text += "+" + str(extra)
				row[3] = var_text

		var needs_var: bool = false
		if session != null and session.has_method("check_extra_variant_permission"):
			var perm: Dictionary = session.check_extra_variant_permission(place)
			needs_var = bool(perm.get("allowed", false))
		_row_needs_variant[i] = needs_var

		if cnt == 0 and not no_greet:
			row[4] = "0"
		elif cnt == 0 and no_greet:
			row[4] = "без приветствия"
		elif no_greet:
			row[4] = "%d (%s), без прив." % [cnt, _method_title(last_m)]
		else:
			row[4] = "%d (%s)" % [cnt, _method_title(last_m)]

	_rebuild_excel_rows()


func _rebuild_excel_rows() -> void:
	for child in _excel_grid.get_children():
		child.queue_free()
	_excel_cells.clear()

	for letter in ["A", "B", "C", "D", "E"]:
		_excel_grid.add_child(_make_excel_cell(letter, 2, false, -1, -1))

	if _excel_sheet == 1:
		for header in BOARD_HEADERS:
			_excel_grid.add_child(_make_excel_cell(header, 1, false, -1, -1))
		_build_honor_board_rows()
		return

	for header in EXCEL_HEADERS:
		_excel_grid.add_child(_make_excel_cell(header, 1, false, -1, -1))

	for i in range(_excel_rows.size()):
		var row: Array = _excel_rows[i]
		var ev_text := str(row[4])
		var has_ev := ev_text != "0" and not ev_text.is_empty()
		var needs_v: bool = i < _row_needs_variant.size() and bool(_row_needs_variant[i])
		for col_idx in range(row.size()):
			var value: String = str(row[col_idx])
			var cell := _make_excel_cell(value, 0, needs_v or (has_ev and col_idx == 4), i, col_idx, needs_v)
			_excel_cells["%d:%d" % [i, col_idx]] = cell
			_excel_grid.add_child(cell)


func _build_honor_board_rows() -> void:
	var store := get_tree().get_first_node_in_group("evidence_store")
	var manager := get_tree().get_first_node_in_group("student_manager")
	var names_map := StudentRegistry.names()
	var idx: int = 1
	var any_added: bool = false

	if store != null:
		for entry in store.entries:
			var pl := str(entry.get("student_id", ""))
			var st_name := str(names_map.get(pl, pl))
			var method_raw := str(entry.get("method", ""))
			var method := _method_title(method_raw)
			var note := str(entry.get("note", ""))
			if note.is_empty():
				note = "Зафиксировано (%s)" % method
			var ev_tex := entry.get("texture") as Texture2D
			var row_vals := [str(idx), pl, st_name, method, note]
			for col_idx in range(row_vals.size()):
				if col_idx == 4 and method_raw == "gpt" and ev_tex != null:
					_excel_grid.add_child(_make_excel_photo_cell(ev_tex, "%s (%s) · %s" % [st_name, pl, method]))
				else:
					_excel_grid.add_child(_make_excel_cell(row_vals[col_idx], 0, col_idx == 3, -1, col_idx))
			idx += 1
			any_added = true

	if manager != null:
		for st in manager.students:
			if float(st.entered_at) >= 0.0 and not bool(st.greeted_teacher):
				var detail := "Выдан доп. вариант" if bool(st.greeting_penalty_used) else "Не поздоровался (доп. вариант 30 с)"
				var row_vals := [str(idx), str(st.place), str(st.name), "Без приветствия", detail]
				for col_idx in range(row_vals.size()):
					_excel_grid.add_child(_make_excel_cell(row_vals[col_idx], 0, col_idx == 3, -1, col_idx))
				idx += 1
				any_added = true

	if not any_added:
		var empty_vals := ["-", "-", "Записей пока нет", "-", "Нарушений не зафиксировано"]
		for col_idx in range(empty_vals.size()):
			_excel_grid.add_child(_make_excel_cell(empty_vals[col_idx], 0, false, -1, col_idx))


func _make_excel_cell(text: String, kind: int, alert: bool, row_idx: int, col_idx: int, highlight_row: bool = false) -> Control:
	var cell := Panel.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.custom_minimum_size = Vector2(0.0, 22.0)

	if row_idx >= 0:
		cell.mouse_filter = Control.MOUSE_FILTER_STOP
		cell.mouse_default_cursor_shape = (
			Control.CURSOR_IBEAM if (col_idx == 3 and not _lesson_started) else Control.CURSOR_POINTING_HAND
		)
		cell.gui_input.connect(_on_excel_cell_click.bind(row_idx, col_idx))
	else:
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style := StyleBoxFlat.new()
	if kind == 1 or kind == 2:
		style.bg_color = EX_HEAD_BG
	elif highlight_row and row_idx == _selected_row:
		style.bg_color = Color(1.0, 0.74, 0.74)
	elif highlight_row:
		style.bg_color = Color(1.0, 0.87, 0.87)
	elif row_idx == _selected_row:
		style.bg_color = EX_SEL_BG
	else:
		style.bg_color = EX_WHITE

	if highlight_row:
		style.border_color = Color(0.86, 0.22, 0.22)
	elif row_idx == _selected_row and row_idx >= 0:
		style.border_color = EX_GREEN
	else:
		style.border_color = EX_GRID
	style.set_border_width_all(1)
	cell.add_theme_stylebox_override("panel", style)

	var label := Label.new()
	label.text = text
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.offset_left = 6.0
	label.offset_right = -4.0
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 12)
	if alert:
		label.add_theme_color_override("font_color", EX_ALERT)
	elif kind == 2:
		label.add_theme_color_override("font_color", Color(0.4, 0.4, 0.4))
	else:
		label.add_theme_color_override("font_color", EX_BLACK)
	cell.add_child(label)
	return cell


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode != KEY_ESCAPE:
		return

	if _variant_editor != null:
		_cancel_variant_edit()
		get_viewport().set_input_as_handled()


func is_editing() -> bool:
	return _variant_editor != null


func _on_excel_cell_click(event: InputEvent, row_idx: int, col_idx: int) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		return

	if _variant_editor != null and _variant_edit_row >= 0:
		_commit_variant_edit(_variant_edit_row, _variant_editor)

	_select_excel_row(row_idx)

	if col_idx == 3 and not _lesson_started:
		_start_variant_edit.call_deferred(row_idx)
	accept_event()


func _select_excel_row(row_idx: int) -> void:
	if row_idx < 0 or row_idx >= _excel_rows.size():
		return
	_selected_row = row_idx
	var row: Array = _excel_rows[row_idx]
	var place := str(row[1])
	_excel_formula_lbl.text = "C%d   |   fx   %s · Вариант %s · Доска почета: %s" % [row_idx + 2, row[2], row[3], row[4]]

	if _lesson_started:
		_excel_info_lbl.text = _evidence_summary_for(place, str(row[2]))
		_extra_btn.disabled = false
	else:
		_excel_info_lbl.text = "%s (%s) · клик по Варианту чтобы изменить" % [row[2], place]
		_extra_btn.disabled = true
	_rebuild_excel_rows()


func _evidence_summary_for(place: String, student_name: String) -> String:
	var store := get_tree().get_first_node_in_group("evidence_store")
	if store == null:
		return "%s (%s): записей нет" % [student_name, place]
	var count := 0
	var last_note := ""
	var last_method := ""
	for entry in store.entries:
		if str(entry.get("student_id", "")) == place:
			count += 1
			last_method = str(entry.get("method", ""))
			last_note = str(entry.get("note", ""))
	if count == 0:
		return "%s (%s): на Доске почета записей нет" % [student_name, place]
	var tail := last_note if not last_note.is_empty() else _method_title(last_method)
	return "%s (%s): на Доске почета %d (%s)" % [student_name, place, count, tail]


func _start_variant_edit(row_idx: int) -> void:
	var cell := _excel_cells.get("%d:3" % row_idx) as Control
	if cell == null:
		return

	if _variant_editor != null and is_instance_valid(_variant_editor):
		_variant_editor.queue_free()
		_variant_editor = null
	_variant_edit_row = -1

	var editor := LineEdit.new()
	editor.text = str(_excel_rows[row_idx][3])
	editor.max_length = 12
	editor.add_theme_font_size_override("font_size", 12)
	editor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	editor.offset_left = 2.0
	editor.offset_right = -2.0
	editor.offset_top = 1.0
	editor.offset_bottom = -1.0
	editor.text_submitted.connect(func(_text: String) -> void: _commit_variant_edit(row_idx, editor))
	editor.focus_exited.connect(func() -> void: _commit_variant_edit(row_idx, editor))
	cell.add_child(editor)
	_variant_editor = editor
	_variant_edit_row = row_idx
	editor.grab_focus()
	editor.select_all()


func _commit_variant_edit(row_idx: int, editor: LineEdit) -> void:
	if _variant_editor != editor:
		return

	_variant_editor = null
	_variant_edit_row = -1
	var value := editor.text.strip_edges()
	if value.is_empty() or not value.is_valid_int():
		editor.queue_free()
		return

	var num := clampi(int(value), 1, 99)
	_excel_rows[row_idx][3] = str(num)
	var student = _student_for_row(row_idx)
	if student != null:
		student.variant = num
	_excel_formula_lbl.text = "D%d   |   fx   %d" % [row_idx + 2, num]
	_excel_info_lbl.text = "%s: вариант %d" % [_excel_rows[row_idx][2], num]
	_rebuild_excel_rows()


func _cancel_variant_edit() -> void:
	if _variant_editor == null:
		return
	var editor := _variant_editor
	_variant_editor = null
	_variant_edit_row = -1
	editor.queue_free()


func _on_shuffle_variants_pressed() -> void:
	var pool: Array[int] = []
	for i in range(1, _excel_rows.size() + 1):
		pool.append(i)
	pool.shuffle()
	for i in range(_excel_rows.size()):
		_excel_rows[i][3] = str(pool[i])
		var st = _student_for_row(i)
		if st != null:
			st.variant = pool[i]
	_excel_info_lbl.text = "Варианты перемешаны случайно (1-15)"
	_rebuild_excel_rows()


func _on_start_lesson_pressed() -> void:
	if _variant_editor != null and _variant_edit_row >= 0:
		_commit_variant_edit(_variant_edit_row, _variant_editor)

	var manager := get_tree().get_first_node_in_group("student_manager")
	if manager != null:
		for row in _excel_rows:
			var st = manager.by_place(str(row[1]))
			if st != null and str(row[3]).is_valid_int():
				st.variant = int(row[3])

	var presets := ["calm", "normal", "hard"]
	var idx := _preset_btn.selected if _preset_btn != null else 1
	var chosen: String = str(presets[clampi(idx, 0, presets.size() - 1)])

	var bus := get_node_or_null("/root/Bus")
	if bus != null:
		bus.emit_signal("variant_changed", "")

	var session := get_tree().get_first_node_in_group("game_session")
	if session != null and session.has_method("begin_lesson_with_fade"):
		session.begin_lesson_with_fade(chosen)


func _student_for_row(row_idx: int):
	if row_idx < 0 or row_idx >= _excel_rows.size():
		return null
	var manager := get_tree().get_first_node_in_group("student_manager")
	if manager == null:
		return null
	return manager.by_place(str(_excel_rows[row_idx][1]))


func _on_add_extra_variant() -> void:
	if not _lesson_started or _selected_row < 0 or _selected_row >= _excel_rows.size():
		return

	var row: Array = _excel_rows[_selected_row]
	var place := str(row[1])
	var session := get_tree().get_first_node_in_group("game_session")
	var perm_reason := ""
	if session != null and session.has_method("check_extra_variant_permission"):
		var perm: Dictionary = session.check_extra_variant_permission(place)
		if not bool(perm.get("allowed", false)):
			_excel_info_lbl.text = "Нужна запись на Доске почета для доп. варианта"
			var fb := get_tree().get_first_node_in_group("action_feedback")
			if fb != null and fb.has_method("show_toast"):
				fb.show_toast("Нельзя выдать доп. вариант без записи на Доске почета!", "warn", 2.5)
			return
		perm_reason = str(perm.get("reason", ""))

	var current_var := str(row[3])
	var parts := current_var.split("+")
	if parts.size() >= 11:
		_excel_info_lbl.text = "Достигнут лимит (+10)"
		return

	var last_part := str(parts[parts.size() - 1]).strip_edges()
	var base_num := last_part.to_int() if last_part.is_valid_int() else 0
	var next_num := ((base_num + 3) % 15) + 1
	row[3] = current_var + "+" + str(next_num)
	var student = _student_for_row(_selected_row)
	var was_cheating := false
	if student != null:
		was_cheating = float(student.copied) > 0.0 or bool(student.is_cheating())
		student.apply_extra_variant(str(next_num))
	if session != null and session.has_method("consume_extra_variant_permission"):
		session.consume_extra_variant_permission(place, perm_reason)
	_excel_info_lbl.text = "Назначен доп. вариант %d" % next_num
	refresh_excel_state()

	var emit_reason := "no_greeting" if perm_reason == "no_greeting" else ("valid" if was_cheating else "clean")
	var bus := get_node_or_null("/root/Bus")
	if bus != null:
		bus.emit_signal("sanction_applied", place, "extra_variant", true, emit_reason)
		bus.emit_signal("variant_changed", place)


func _on_bus_variant_changed(_place: String) -> void:
	refresh_excel_state()


func _on_bus_evidence_added(_entry: Dictionary) -> void:
	refresh_excel_state()


# --- CHATGPT В ТЁМНОЙ ТЕМЕ (РОВНАЯ ВЁРСТКА БЕЗ ЗАПЛЫВОВ) ---

func _setup_gpt_ui() -> void:
	var win: Panel = $GptWindow
	var win_style := StyleBoxFlat.new()
	win_style.bg_color = GPT_MAIN
	win_style.border_color = GPT_BORDER
	win_style.set_border_width_all(1)
	win_style.set_corner_radius_all(6)
	win.add_theme_stylebox_override("panel", win_style)

	$GptWindow/TitleBar.color = GPT_MAIN
	$GptWindow/TitleBar.offset_right = 779.0
	$GptWindow/Title.text = "ChatGPT · Проверка работ"
	$GptWindow/Title.offset_left = 172.0
	_style_window_close_button($GptWindow/CloseButton)
	$GptWindow/Messages.visible = false
	$GptWindow/InputBar.visible = false

	var sidebar := ColorRect.new()
	sidebar.color = GPT_SIDEBAR
	sidebar.offset_left = 1.0
	sidebar.offset_top = 1.0
	sidebar.offset_right = 156.0
	sidebar.offset_bottom = 425.0
	win.add_child(sidebar)

	var new_chat_btn := Button.new()
	new_chat_btn.text = "✎  Очистить чат"
	new_chat_btn.offset_left = 10.0
	new_chat_btn.offset_top = 12.0
	new_chat_btn.offset_right = 146.0
	new_chat_btn.offset_bottom = 44.0
	new_chat_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	new_chat_btn.focus_mode = Control.FOCUS_NONE
	new_chat_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	new_chat_btn.pressed.connect(_on_gpt_new_chat)
	win.add_child(new_chat_btn)

	_gpt_welcome = VBoxContainer.new()
	_gpt_welcome.offset_left = 174.0
	_gpt_welcome.offset_top = 112.0
	_gpt_welcome.offset_right = 762.0
	_gpt_welcome.offset_bottom = 266.0
	_gpt_welcome.add_theme_constant_override("separation", 12)
	win.add_child(_gpt_welcome)

	var hello_lbl := Label.new()
	hello_lbl.text = "ChatGPT закрыт для свободного чата"
	hello_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hello_lbl.add_theme_font_size_override("font_size", 20)
	hello_lbl.add_theme_color_override("font_color", GPT_TEXT)
	_gpt_welcome.add_child(hello_lbl)

	var lock_hint := Label.new()
	lock_hint.text = "Отправьте скриншот из Veyon Master\nили проверьте работу при очной сдаче лабораторной."
	lock_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lock_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lock_hint.add_theme_font_size_override("font_size", 13)
	lock_hint.add_theme_color_override("font_color", Color(0.68, 0.72, 0.78))
	_gpt_welcome.add_child(lock_hint)

	_gpt_scroll = ScrollContainer.new()
	_gpt_scroll.offset_left = 174.0
	_gpt_scroll.offset_top = 40.0
	_gpt_scroll.offset_right = 764.0
	_gpt_scroll.offset_bottom = 350.0
	_gpt_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	win.add_child(_gpt_scroll)

	_gpt_box = VBoxContainer.new()
	_gpt_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gpt_box.add_theme_constant_override("separation", 10)
	_gpt_scroll.add_child(_gpt_box)

	var input_pill := Panel.new()
	input_pill.offset_left = 186.0
	input_pill.offset_top = 358.0
	input_pill.offset_right = 756.0
	input_pill.offset_bottom = 412.0

	var pill_style := StyleBoxFlat.new()
	pill_style.bg_color = GPT_INPUT
	pill_style.border_color = GPT_BORDER
	pill_style.set_border_width_all(1)
	pill_style.set_corner_radius_all(18)
	input_pill.add_theme_stylebox_override("panel", pill_style)
	win.add_child(input_pill)

	_gpt_input = LineEdit.new()
	_gpt_input.placeholder_text = "Только после скриншота из Veyon или при проверке лабы"
	_gpt_input.editable = false
	_gpt_input.offset_left = 16.0
	_gpt_input.offset_top = 9.0
	_gpt_input.offset_right = 514.0
	_gpt_input.offset_bottom = 45.0
	_gpt_input.flat = true
	_gpt_input.text_submitted.connect(_on_gpt_submit)
	input_pill.add_child(_gpt_input)

	_gpt_send_btn = Button.new()
	_gpt_send_btn.text = "↑"
	_gpt_send_btn.disabled = true
	_gpt_send_btn.offset_left = 522.0
	_gpt_send_btn.offset_top = 9.0
	_gpt_send_btn.offset_right = 558.0
	_gpt_send_btn.offset_bottom = 45.0
	_gpt_send_btn.focus_mode = Control.FOCUS_NONE
	_gpt_send_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_gpt_send_btn.pressed.connect(_on_gpt_send_pressed)
	input_pill.add_child(_gpt_send_btn)


func _on_gpt_new_chat() -> void:
	for child in _gpt_box.get_children():
		child.queue_free()
	_gpt_welcome.visible = true


func _on_gpt_send_pressed() -> void:
	_on_gpt_submit(_gpt_input.text)


func _on_gpt_submit(raw_text: String) -> void:
	if _gpt_input == null or not _gpt_input.editable:
		return
	var query := raw_text.strip_edges()
	if query == "":
		return

	_gpt_welcome.visible = false
	_gpt_input.text = ""
	_gpt_box.add_child(_make_bubble("user", query))
	_gpt_box.add_child(_make_bubble("gpt", _generate_gpt_reply(query)))
	_scroll_gpt_bottom.call_deferred()


func _scroll_gpt_bottom() -> void:
	if _gpt_scroll != null:
		_gpt_scroll.scroll_vertical = int(_gpt_scroll.get_v_scroll_bar().max_value)


func _on_veyon_screenshot_to_gpt(place: String, student_name: String, tex: Texture2D) -> void:
	var saved_tex: Texture2D = tex
	if tex != null:
		var img: Image = tex.get_image()
		if img != null and not img.is_empty():
			saved_tex = ImageTexture.create_from_image(img)

	var method := _evidence_method(place)
	if method != "":
		var store := get_tree().get_first_node_in_group("evidence_store")
		if store != null:
			var session := get_tree().get_first_node_in_group("game_session")
			var time_left: float = session.time_left if session != null else 0.0
			store.add(place, method, time_left, saved_tex)

	apply_app("gpt")
	app_changed.emit("gpt")
	_gpt_welcome.visible = false

	var shot_card := PanelContainer.new()
	shot_card.size_flags_horizontal = Control.SIZE_SHRINK_END
	var sc_style := StyleBoxFlat.new()
	sc_style.bg_color = GPT_INPUT
	sc_style.set_corner_radius_all(10)
	sc_style.content_margin_left = 8.0
	sc_style.content_margin_top = 8.0
	sc_style.content_margin_right = 8.0
	sc_style.content_margin_bottom = 8.0
	shot_card.add_theme_stylebox_override("panel", sc_style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	shot_card.add_child(vbox)

	if tex != null:
		var preview := TextureRect.new()
		preview.texture = tex
		preview.custom_minimum_size = Vector2(240.0, 135.0)
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		vbox.add_child(preview)

	var cap := Label.new()
	cap.text = "Скриншот: %s (%s) · улика: %s" % [student_name, place, _method_title(_evidence_method(place))]
	cap.add_theme_font_size_override("font_size", 12)
	cap.add_theme_color_override("font_color", GPT_TEXT)
	vbox.add_child(cap)

	_gpt_box.add_child(shot_card)

	var session := get_tree().get_first_node_in_group("game_session")
	var time_str: String = "?"
	if session != null:
		time_str = session.format_time()
	var verdict := ""
	if method != "":
		verdict = "Улика сохранена: %s (%s).\nМетод: %s.\nОсталось пары: %s." % [student_name, place, _method_title(method), time_str]
	else:
		verdict = "Нарушений не видно: %s (%s) сейчас работает в редакторе.\nСкриншот сохранён для истории, но уликой не является." % [student_name, place]

	_gpt_box.add_child(_make_bubble("gpt", verdict))
	_scroll_gpt_bottom.call_deferred()


func append_lab_questions(place: String, student_name: String, tex: Texture2D, questions: Array) -> void:
	if _gpt_box == null:
		return
	if _gpt_welcome != null:
		_gpt_welcome.visible = false

	var shot_card := PanelContainer.new()
	shot_card.size_flags_horizontal = Control.SIZE_SHRINK_END
	var sc_style := StyleBoxFlat.new()
	sc_style.bg_color = GPT_INPUT
	sc_style.set_corner_radius_all(10)
	sc_style.set_content_margin_all(8)
	shot_card.add_theme_stylebox_override("panel", sc_style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	shot_card.add_child(vbox)

	if tex != null:
		var preview := TextureRect.new()
		preview.texture = tex
		preview.custom_minimum_size = Vector2(220.0, 124.0)
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		vbox.add_child(preview)

	var cap := Label.new()
	cap.text = "Защита работы: %s (%s)" % [student_name, place]
	cap.add_theme_font_size_override("font_size", 12)
	cap.add_theme_color_override("font_color", GPT_TEXT)
	vbox.add_child(cap)
	_gpt_box.add_child(shot_card)

	var q_lines: String = "Вопросы для проверки кода %s (%s):" % [student_name, place]
	for i in range(questions.size()):
		q_lines += "\n%d. %s" % [i + 1, str(questions[i])]
	_gpt_box.add_child(_make_bubble("gpt", q_lines))
	_scroll_gpt_bottom.call_deferred()


func _evidence_method(place: String) -> String:
	var manager := get_tree().get_first_node_in_group("student_manager")
	if manager == null:
		return ""
	var student = manager.by_place(place)
	if student == null or not student.is_cheating():
		return ""
	match student.state:
		StudentStateScript.State.CHEAT_GPT:
			return "gpt"
		StudentStateScript.State.CHEAT_SEARCH:
			return "google"
		StudentStateScript.State.CHEAT_CLASSROOM:
			return "classroom"
		_:
			# Телефон и другие состояния в CCTV не считаются уликой.
			return ""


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
		"fake_phone":
			return "муляж тел."
		"sleep":
			return "сон"
		"lab_check":
			return "защита лабы"
		"observation":
			return "наблюдение"
		_:
			return "нет"


func _generate_gpt_reply(query: String) -> String:
	var low := query.to_lower()
	if low.contains("завал") or low.contains("вопрос") or low.contains("студент"):
		return "Вопросы по C#, чтобы завалить студента:\n1. Чем List<T> отличается от массива T[] по памяти?\n2. Что случится в рекурсии без условия выхода?\n3. Почему string неизменяемый и зачем StringBuilder?\n4. В чём разница между ref и out?"
	if low.contains("ии") or low.contains("провер") or low.contains("сделан"):
		return "Откройте Veyon Master, выберите ученика и нажмите «Скрин → в GPT» - я проверю, написан код ИИ или нет."
	return "Спросите «Как завалить студента?» или отправьте скрин из Veyon на проверку ИИ."


func _make_bubble(author: String, text: String) -> Control:
	var is_user := author == "user"

	var bubble := PanelContainer.new()
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_user:
		bubble.size_flags_horizontal = Control.SIZE_SHRINK_END
	else:
		bubble.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

	var style := StyleBoxFlat.new()
	if is_user:
		style.bg_color = GPT_INPUT
	else:
		style.bg_color = Color(0.16, 0.16, 0.16, 0.0)
	style.set_corner_radius_all(12)
	style.content_margin_left = 12.0
	style.content_margin_top = 8.0
	style.content_margin_right = 12.0
	style.content_margin_bottom = 8.0
	bubble.add_theme_stylebox_override("panel", style)

	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if is_user:
		label.custom_minimum_size = Vector2(280.0, 0.0)
	else:
		label.custom_minimum_size = Vector2(460.0, 0.0)
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", GPT_TEXT)
	bubble.add_child(label)

	return bubble


# --- ДОСКА ПОЧЕТА: ПРОСМОТР ФОТО ИЗ CHATGPT ---

func _make_excel_photo_cell(tex: Texture2D, caption: String) -> Control:
	var cell := Panel.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.custom_minimum_size = Vector2(0.0, 28.0)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(1.0, 0.96, 0.96)
	style.border_color = EX_GRID
	style.set_border_width_all(1)
	cell.add_theme_stylebox_override("panel", style)

	var hbox := HBoxContainer.new()
	hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hbox.offset_left = 4.0
	hbox.offset_right = -4.0
	hbox.offset_top = 2.0
	hbox.offset_bottom = -2.0
	hbox.add_theme_constant_override("separation", 6)
	cell.add_child(hbox)

	var thumb := TextureRect.new()
	thumb.texture = tex
	thumb.custom_minimum_size = Vector2(40.0, 22.0)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hbox.add_child(thumb)

	var btn := Button.new()
	btn.text = "Фото"
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 11)
	btn.add_theme_color_override("font_color", EX_ALERT)
	btn.pressed.connect(_open_photo_viewer.bind(tex, caption))
	hbox.add_child(btn)

	return cell


func _open_photo_viewer(tex: Texture2D, caption: String) -> void:
	if _photo_viewer == null:
		var excel_win: Panel = $ExcelWindow
		_photo_viewer = PanelContainer.new()
		_photo_viewer.offset_left = 110.0
		_photo_viewer.offset_top = 42.0
		_photo_viewer.offset_right = 670.0
		_photo_viewer.offset_bottom = 382.0

		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.10, 0.12, 0.16, 0.98)
		st.border_color = Color(0.24, 0.65, 0.38)
		st.set_border_width_all(2)
		st.set_corner_radius_all(8)
		st.set_content_margin_all(12)
		_photo_viewer.add_theme_stylebox_override("panel", st)
		excel_win.add_child(_photo_viewer)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 8)
		_photo_viewer.add_child(vb)

		var top := HBoxContainer.new()
		vb.add_child(top)

		_photo_viewer_cap = Label.new()
		_photo_viewer_cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_photo_viewer_cap.add_theme_font_size_override("font_size", 13)
		_photo_viewer_cap.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
		top.add_child(_photo_viewer_cap)

		var close_p := Button.new()
		close_p.text = "Закрыть"
		close_p.focus_mode = Control.FOCUS_NONE
		close_p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		close_p.pressed.connect(func() -> void: _photo_viewer.visible = false)
		top.add_child(close_p)

		_photo_viewer_tex = TextureRect.new()
		_photo_viewer_tex.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_photo_viewer_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_photo_viewer_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		vb.add_child(_photo_viewer_tex)

	_photo_viewer_cap.text = caption
	_photo_viewer_tex.texture = tex
	_photo_viewer.visible = true


# --- ПРИЛОЖЕНИЕ GOOGLE (GOOGLE КЛАСС) ---

func _make_google_icon_tex() -> Texture2D:
	var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	var border_col := Color(0.96, 0.72, 0.14, 1.0)
	var board_col := Color(0.08, 0.54, 0.30, 1.0)
	var head_col := Color(1.0, 1.0, 1.0, 1.0)
	for y in range(48):
		for x in range(48):
			if x < 4 or x >= 44 or y < 6 or y >= 42:
				img.set_pixel(x, y, border_col)
			else:
				img.set_pixel(x, y, board_col)
	# Силуэты людей в классе
	for y in range(18, 26):
		for x in range(20, 28):
			if Vector2(x - 24, y - 22).length() <= 3.6:
				img.set_pixel(x, y, head_col)
	for y in range(27, 36):
		for x in range(16, 32):
			img.set_pixel(x, y, head_col)
	return ImageTexture.create_from_image(img)


func _create_google_desktop_nodes() -> void:
	# Ярлык на рабочем столе
	var sc := VBoxContainer.new()
	sc.name = "ShortcutGoogle"
	sc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Icons.add_child(sc)

	var icon_p := Panel.new()
	icon_p.name = "Icon"
	icon_p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	sc.add_child(icon_p)

	var name_l := Label.new()
	name_l.name = "Name"
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_l.text = "Google"
	sc.add_child(name_l)

	# Вкладка в панели задач
	var tab := Panel.new()
	tab.name = "AppGoogle"
	tab.custom_minimum_size = Vector2(38, 34)
	tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	$Taskbar/Apps.add_child(tab)

	var tab_lbl := Label.new()
	tab_lbl.name = "Label"
	tab_lbl.text = "Google"
	tab.add_child(tab_lbl)

	var act := ColorRect.new()
	act.name = "Active"
	act.visible = false
	act.anchor_top = 1.0
	act.anchor_right = 1.0
	act.anchor_bottom = 1.0
	act.offset_left = 8.0
	act.offset_top = -3.0
	act.offset_right = -8.0
	act.offset_bottom = -1.0
	act.mouse_filter = Control.MOUSE_FILTER_IGNORE
	act.color = Color(0.29, 0.64, 1.0, 1.0)
	tab.add_child(act)

	# Окно Google Класс
	_google_win = Panel.new()
	_google_win.name = "GoogleWindow"
	_google_win.visible = false
	_google_win.offset_left = 10.0
	_google_win.offset_top = 8.0
	_google_win.offset_right = 790.0
	_google_win.offset_bottom = 434.0
	add_child(_google_win)


func _setup_google_ui() -> void:
	var win := _google_win
	var win_st := StyleBoxFlat.new()
	win_st.bg_color = Color(1.0, 1.0, 1.0, 1.0)
	win_st.border_color = Color(0.55, 0.60, 0.68, 1.0)
	win_st.set_border_width_all(1)
	win_st.set_corner_radius_all(6)
	win.add_theme_stylebox_override("panel", win_st)

	# Полоса браузера сверху
	var browser_bar := ColorRect.new()
	browser_bar.color = Color(0.14, 0.16, 0.20, 1.0)
	browser_bar.offset_left = 1.0
	browser_bar.offset_top = 1.0
	browser_bar.offset_right = 779.0
	browser_bar.offset_bottom = 32.0
	win.add_child(browser_bar)

	var url_pill := Panel.new()
	url_pill.offset_left = 14.0
	url_pill.offset_top = 5.0
	url_pill.offset_right = 720.0
	url_pill.offset_bottom = 27.0
	var url_st := StyleBoxFlat.new()
	url_st.bg_color = Color(0.22, 0.24, 0.29, 1.0)
	url_st.set_corner_radius_all(10)
	url_pill.add_theme_stylebox_override("panel", url_st)
	win.add_child(url_pill)

	var url_lbl := Label.new()
	url_lbl.text = "  https://classroom.google.com  |  ЛР № 23 ( шаблоны ) - Класс"
	url_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	url_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	url_lbl.add_theme_font_size_override("font_size", 11)
	url_lbl.add_theme_color_override("font_color", Color(0.88, 0.91, 0.96))
	url_pill.add_child(url_lbl)

	var close_btn := Button.new()
	close_btn.name = "CloseButton"
	win.add_child(close_btn)
	_style_window_close_button(close_btn)

	# Шапка Google Класс
	var hdr := ColorRect.new()
	hdr.color = Color(0.98, 0.985, 0.99, 1.0)
	hdr.offset_left = 1.0
	hdr.offset_top = 32.0
	hdr.offset_right = 779.0
	hdr.offset_bottom = 78.0
	win.add_child(hdr)

	var hdr_line := ColorRect.new()
	hdr_line.color = Color(0.86, 0.88, 0.90, 1.0)
	hdr_line.offset_left = 1.0
	hdr_line.offset_top = 77.0
	hdr_line.offset_right = 779.0
	hdr_line.offset_bottom = 78.0
	win.add_child(hdr_line)

	if _google_icon_tex != null:
		var logo_rect := TextureRect.new()
		logo_rect.texture = _google_icon_tex
		logo_rect.offset_left = 20.0
		logo_rect.offset_top = 42.0
		logo_rect.offset_right = 46.0
		logo_rect.offset_bottom = 68.0
		logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		win.add_child(logo_rect)

	var crumb := Label.new()
	crumb.text = "Класс  >  ТРПО ПО-2409"
	crumb.offset_left = 56.0
	crumb.offset_top = 43.0
	crumb.add_theme_font_size_override("font_size", 16)
	crumb.add_theme_color_override("font_color", Color(0.24, 0.26, 0.29))
	win.add_child(crumb)

	# Левое мини-меню
	var nav := VBoxContainer.new()
	nav.offset_left = 14.0
	nav.offset_top = 96.0
	nav.offset_right = 112.0
	nav.offset_bottom = 410.0
	nav.add_theme_constant_override("separation", 10)
	win.add_child(nav)
	for nav_txt in ["Главная", "Календарь", "Задания", "Курсы", "Настройки"]:
		var nl := Label.new()
		nl.text = nav_txt
		nl.add_theme_font_size_override("font_size", 12)
		nl.add_theme_color_override("font_color", Color(0.11, 0.42, 0.85) if nav_txt == "Задания" else Color(0.38, 0.40, 0.44))
		nav.add_child(nl)

	# Центральная карточка задания (ЛР № 23)
	var main_box := VBoxContainer.new()
	main_box.offset_left = 128.0
	main_box.offset_top = 96.0
	main_box.offset_right = 510.0
	main_box.offset_bottom = 410.0
	main_box.add_theme_constant_override("separation", 10)
	win.add_child(main_box)

	var lab_title := Label.new()
	lab_title.text = "ЛР № 23 ( шаблоны )"
	lab_title.add_theme_font_size_override("font_size", 22)
	lab_title.add_theme_color_override("font_color", Color(0.15, 0.17, 0.20))
	main_box.add_child(lab_title)

	var sub_lbl := Label.new()
	sub_lbl.text = "Преподаватель · 100 баллов · Группа ПО-2409"
	sub_lbl.add_theme_font_size_override("font_size", 12)
	sub_lbl.add_theme_color_override("font_color", Color(0.42, 0.45, 0.50))
	main_box.add_child(sub_lbl)

	var sep := ColorRect.new()
	sep.color = Color(0.84, 0.86, 0.89, 1.0)
	sep.custom_minimum_size = Vector2(0.0, 1.0)
	main_box.add_child(sep)

	var doc_card := PanelContainer.new()
	var doc_st := StyleBoxFlat.new()
	doc_st.bg_color = Color(0.98, 0.99, 1.0, 1.0)
	doc_st.border_color = Color(0.82, 0.85, 0.89, 1.0)
	doc_st.set_border_width_all(1)
	doc_st.set_corner_radius_all(8)
	doc_st.set_content_margin_all(12)
	doc_card.add_theme_stylebox_override("panel", doc_st)
	main_box.add_child(doc_card)

	var doc_vb := VBoxContainer.new()
	doc_vb.add_theme_constant_override("separation", 2)
	doc_card.add_child(doc_vb)

	var doc_name := Label.new()
	doc_name.text = "лр 23 порожд структ паттерны.docx"
	doc_name.add_theme_font_size_override("font_size", 13)
	doc_name.add_theme_color_override("font_color", Color(0.14, 0.16, 0.20))
	doc_vb.add_child(doc_name)

	var doc_type := Label.new()
	doc_type.text = "Microsoft Word · Методические указания по ТРПО"
	doc_type.add_theme_font_size_override("font_size", 11)
	doc_type.add_theme_color_override("font_color", Color(0.45, 0.48, 0.52))
	doc_vb.add_child(doc_type)

	_google_hint_lbl = Label.new()
	_google_hint_lbl.text = "Перед отправкой соберите и проверьте все телефоны у группы."
	_google_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_google_hint_lbl.add_theme_font_size_override("font_size", 12)
	_google_hint_lbl.add_theme_color_override("font_color", Color(0.55, 0.35, 0.08))
	main_box.add_child(_google_hint_lbl)

	# Правая карточка управления выдачей задания
	var side_card := PanelContainer.new()
	side_card.offset_left = 528.0
	side_card.offset_top = 96.0
	side_card.offset_right = 762.0
	side_card.offset_bottom = 326.0
	var side_st := StyleBoxFlat.new()
	side_st.bg_color = Color(1.0, 1.0, 1.0, 1.0)
	side_st.border_color = Color(0.84, 0.86, 0.89, 1.0)
	side_st.set_border_width_all(1)
	side_st.set_corner_radius_all(10)
	side_st.set_content_margin_all(14)
	side_card.add_theme_stylebox_override("panel", side_st)
	win.add_child(side_card)

	var side_vb := VBoxContainer.new()
	side_vb.add_theme_constant_override("separation", 10)
	side_card.add_child(side_vb)

	var side_top := HBoxContainer.new()
	side_vb.add_child(side_top)

	var side_title := Label.new()
	side_title.text = "Задание группе"
	side_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_title.add_theme_font_size_override("font_size", 15)
	side_title.add_theme_color_override("font_color", Color(0.15, 0.17, 0.20))
	side_top.add_child(side_title)

	_google_status_lbl = Label.new()
	_google_status_lbl.text = "Не отправлено"
	_google_status_lbl.add_theme_font_size_override("font_size", 12)
	_google_status_lbl.add_theme_color_override("font_color", Color(0.75, 0.32, 0.10))
	side_top.add_child(_google_status_lbl)

	var file_box := PanelContainer.new()
	var file_st := StyleBoxFlat.new()
	file_st.bg_color = Color(0.96, 0.97, 0.98, 1.0)
	file_st.border_color = Color(0.84, 0.86, 0.89, 1.0)
	file_st.set_border_width_all(1)
	file_st.set_corner_radius_all(6)
	file_st.set_content_margin_all(8)
	file_box.add_theme_stylebox_override("panel", file_st)
	side_vb.add_child(file_box)

	var file_lbl := Label.new()
	file_lbl.text = "ЛР23_ТРПО.docx\nMicrosoft Word"
	file_lbl.add_theme_font_size_override("font_size", 12)
	file_lbl.add_theme_color_override("font_color", Color(0.20, 0.22, 0.26))
	file_box.add_child(file_lbl)

	_google_send_btn = Button.new()
	_google_send_btn.text = "Отправить лабораторную"
	_google_send_btn.custom_minimum_size = Vector2(0.0, 42.0)
	_google_send_btn.focus_mode = Control.FOCUS_NONE
	_google_send_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var sbtn_st := StyleBoxFlat.new()
	sbtn_st.bg_color = Color(0.10, 0.45, 0.91, 1.0)
	sbtn_st.set_corner_radius_all(6)
	_google_send_btn.add_theme_stylebox_override("normal", sbtn_st)
	var sbtn_dis := StyleBoxFlat.new()
	sbtn_dis.bg_color = Color(0.82, 0.85, 0.89, 1.0)
	sbtn_dis.set_corner_radius_all(6)
	_google_send_btn.add_theme_stylebox_override("disabled", sbtn_dis)
	_google_send_btn.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	_google_send_btn.add_theme_color_override("font_disabled_color", Color(0.35, 0.38, 0.44))
	_google_send_btn.pressed.connect(_on_google_send_lab_pressed)
	side_vb.add_child(_google_send_btn)

	_refresh_google_state()


func _refresh_google_state() -> void:
	if _google_send_btn == null or _google_status_lbl == null:
		return
	var session := get_tree().get_first_node_in_group("game_session")
	var phone_box := get_tree().get_first_node_in_group("phone_box")
	var started: bool = session != null and bool(session.get("lesson_started"))
	var published: bool = session != null and bool(session.get("lab_published"))
	var phones_ok: bool = phone_box != null and bool(phone_box.call("is_inspection_done"))

	if published:
		_google_status_lbl.text = "Сдано / Выдано"
		_google_status_lbl.add_theme_color_override("font_color", EX_OK)
		_google_send_btn.text = "Лабораторная отправлена"
		_google_send_btn.disabled = true
		if _google_hint_lbl != null:
			_google_hint_lbl.text = "Задание открыто для группы ПО-2409. Отсчёт времени пары запущен!"
			_google_hint_lbl.add_theme_color_override("font_color", EX_OK)
	elif not started:
		_google_status_lbl.text = "Ожидание урока"
		_google_status_lbl.add_theme_color_override("font_color", Color(0.45, 0.48, 0.52))
		_google_send_btn.text = "Отправить лабораторную"
		_google_send_btn.disabled = true
		if _google_hint_lbl != null:
			_google_hint_lbl.text = "Сначала начните пару в Excel."
			_google_hint_lbl.add_theme_color_override("font_color", Color(0.55, 0.35, 0.08))
	elif not phones_ok:
		_google_status_lbl.text = "Не отправлено"
		_google_status_lbl.add_theme_color_override("font_color", Color(0.75, 0.32, 0.10))
		_google_send_btn.text = "Отправить лабораторную"
		_google_send_btn.disabled = false
		if _google_hint_lbl != null:
			_google_hint_lbl.text = "Сначала соберите и проверьте все телефоны в коробке на столе!"
			_google_hint_lbl.add_theme_color_override("font_color", Color(0.75, 0.25, 0.10))
	else:
		_google_status_lbl.text = "Готово к отправке"
		_google_status_lbl.add_theme_color_override("font_color", Color(0.10, 0.45, 0.91))
		_google_send_btn.text = "Отправить лабораторную"
		_google_send_btn.disabled = false
		if _google_hint_lbl != null:
			_google_hint_lbl.text = "Все телефоны проверены. Нажмите кнопку справа, чтобы выдать задание и запустить таймер."
			_google_hint_lbl.add_theme_color_override("font_color", Color(0.12, 0.40, 0.72))


func _on_google_send_lab_pressed() -> void:
	var session := get_tree().get_first_node_in_group("game_session")
	var phone_box := get_tree().get_first_node_in_group("phone_box")
	var fb := get_tree().get_first_node_in_group("action_feedback")

	if session == null or not bool(session.get("lesson_started")):
		if fb != null and fb.has_method("show_toast"):
			fb.show_toast("Сначала начните урок в Excel!", "warn", 2.5)
		return

	if phone_box != null and not bool(phone_box.call("is_inspection_done")):
		if fb != null and fb.has_method("show_toast"):
			fb.show_toast("Сначала соберите и проверьте все телефоны в коробке!", "warn", 3.0)
		_refresh_google_state()
		return

	if session.has_method("publish_lab_assignment"):
		session.call("publish_lab_assignment")
	_refresh_google_state()
