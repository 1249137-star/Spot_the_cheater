extends Control

## Рабочий стол ПК преподавателя в стиле Windows 10:
## ровные прозрачные иконки, панель задач в 1 строку, Veyon Master, Excel и тёмный ChatGPT.

signal app_changed(app: String)

const StudentRegistry = preload("res://scripts/students/student_registry.gd")
const StudentStateScript = preload("res://scripts/students/student_state.gd")
const ConfigLoaderScript = preload("res://scripts/core/config_loader.gd")
const SaveServiceScript = preload("res://scripts/core/save_service.gd")
const ScoringServiceScript = preload("res://scripts/core/scoring_service.gd")
const UiStyleScript = preload("res://scripts/ui/ui_style.gd")
const FishingMinigameScript = preload("res://scripts/ui/fishing_minigame.gd")

const APP_NONE := "none"
const APPS: PackedStringArray = ["cctv", "excel", "gpt", "google", "telegram", "shop", "fishing"]
const EXCEL_HEADERS: PackedStringArray = ["№", "Место", "Ученик", "Вариант", "Доска почета"]
const BOARD_HEADERS: PackedStringArray = ["№", "Место", "Ученик", "Причина", "Детали"]

const EX_GREEN := Color("#107c41")
const EX_RIBBON := Color("#f5f5f5")
const EX_WHITE := Color("#ffffff")
const EX_GRID := Color("#e0e0e0")
const EX_HEAD_BG := Color("#fafafa")
const EX_SEL_BG := Color(0.85, 0.94, 0.88)
const EX_BLACK := Color("#242424")
const EX_ALERT := Color(0.78, 0.12, 0.12)
const EX_OK := Color(0.08, 0.48, 0.2)

const GPT_SIDEBAR := Color("#171717")
const GPT_MAIN := Color("#212121")
const GPT_INPUT := Color("#2f2f2f")
const GPT_BORDER := Color("#3f3f46")
const GPT_TEXT := Color("#ececec")

var windows: Dictionary = {}
var tabs: Dictionary = {}
var active_bars: Dictionary = {}
var icons: Dictionary = {}

var active_app: String = APP_NONE
var _colorblind_mode: bool = false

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
var _level_btn: OptionButton = null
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

var _icons_col2: VBoxContainer = null
var _telegram_win: Panel = null
var _shop_win: Panel = null
var _fishing_win: Panel = null
var _fishing_game: FishingMinigame = null
var _tg_feed_box: VBoxContainer = null
var _tg_scroll: ScrollContainer = null
var _tg_reply_input: LineEdit = null
var _tg_badge: PanelContainer = null
var _tg_badge_lbl: Label = null
var _shop_status_lbl: Label = null
var _shop_diffs_lbl: Label = null
var _shop_cards: Dictionary = {}
var _start_fishing_btn: Button = null

var _start_panel: Panel = null
var _start_menu: Panel = null


func _ready() -> void:
	add_to_group("pc_desktop")
	_google_icon_tex = _make_google_icon_tex()
	_create_google_desktop_nodes()
	_create_extra_desktop_nodes()
	windows = {
		"cctv": $CCTVWindow,
		"excel": $ExcelWindow,
		"gpt": $GptWindow,
		"google": _google_win,
		"telegram": _telegram_win,
		"shop": _shop_win,
		"fishing": _fishing_win,
	}
	tabs = {
		"cctv": $Taskbar/Apps/AppCCTV,
		"excel": $Taskbar/Apps/AppExcel,
		"gpt": $Taskbar/Apps/AppGPT,
		"google": $Taskbar/Apps/AppGoogle,
		"telegram": $Taskbar/Apps/AppTelegram,
		"shop": $Taskbar/Apps/AppShop,
		"fishing": $Taskbar/Apps/AppFishing,
	}
	active_bars = {
		"cctv": $Taskbar/Apps/AppCCTV/Active,
		"excel": $Taskbar/Apps/AppExcel/Active,
		"gpt": $Taskbar/Apps/AppGPT/Active,
		"google": $Taskbar/Apps/AppGoogle/Active,
		"telegram": $Taskbar/Apps/AppTelegram/Active,
		"shop": $Taskbar/Apps/AppShop/Active,
		"fishing": $Taskbar/Apps/AppFishing/Active,
	}
	icons = {
		"cctv": $Icons/ShortcutCCTV/Icon,
		"excel": $Icons/ShortcutExcel/Icon,
		"gpt": $Icons/ShortcutGPT/Icon,
		"google": $Icons/ShortcutGoogle/Icon,
		"telegram": _icons_col2.get_node("ShortcutTelegram/Icon"),
		"shop": _icons_col2.get_node("ShortcutShop/Icon"),
		"fishing": _icons_col2.get_node("ShortcutFishing/Icon"),
	}

	_start_panel = $Taskbar/Start
	_style_windows10_desktop()
	_colorblind_mode = bool(SaveServiceScript.get_setting(SaveServiceScript.load_data(), "colorblind_mode", false))
	var bus := get_node_or_null("/root/Bus")
	if bus != null and bus.has_signal("setting_changed"):
		bus.setting_changed.connect(_on_pc_setting_changed)
	_style_veyon_window()
	_setup_start_menu()
	_excel_rows = _build_excel_rows()
	_setup_excel_ui()
	_setup_gpt_ui()
	_setup_google_ui()
	_setup_telegram_ui()
	_setup_shop_ui()
	_setup_fishing_ui()
	_refresh_desktop_unlocks()
	_connect_clicks()
	apply_app(APP_NONE)
	_update_clock()

	var feed := $CCTVWindow/Feed
	if feed != null and feed.has_signal("screenshot_to_gpt"):
		feed.screenshot_to_gpt.connect(_on_veyon_screenshot_to_gpt)


func _on_pc_setting_changed(key: String, value: Variant) -> void:
	if key == "colorblind_mode":
		_colorblind_mode = bool(value)
		_update_sheet_tabs_style()
		refresh_excel_state()

	var bus := get_node_or_null("/root/Bus")
	if bus != null:
		if bus.has_signal("variant_changed"):
			bus.variant_changed.connect(_on_bus_variant_changed)
		if bus.has_signal("evidence_added"):
			bus.evidence_added.connect(_on_bus_evidence_added)
		if bus.has_signal("sanction_applied"):
			bus.sanction_applied.connect(func(_p: String, _k: String, _ok: bool, _r: String) -> void: refresh_excel_state())
		if bus.has_signal("setting_changed"):
			bus.setting_changed.connect(func(k: String, _v: Variant) -> void:
				if k == "new_year_mode":
					_refresh_wallpaper()
			)

	if UiFx != null:
		UiFx.bind_controls(self)

	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(_update_clock)
	add_child(timer)


func _process(_delta: float) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var session := tree.get_first_node_in_group("game_session")
	if session == null:
		return
	var sm = session.get("student_manager")
	var is_tut: bool = sm != null and bool(sm.get("tutorial_mode"))
	var has_veyon: bool = true
	if not is_tut and session.has_method("has_veyon_access"):
		has_veyon = bool(session.has_veyon_access())
	_update_veyon_ui_status(not has_veyon)


func _update_veyon_ui_status(locked_upgrade: bool = false) -> void:
	var title_lbl := get_node_or_null("CCTVWindow/Title") as Label
	if title_lbl != null:
		if locked_upgrade:
			title_lbl.text = "Veyon Master · Нужна победа на «Обычно»"
		else:
			title_lbl.text = "Veyon Master · Все экраны 5x3 (безлимит)"
	var feed := get_node_or_null("CCTVWindow/Feed")
	if feed != null:
		if feed.has_method("set_locked_status"):
			feed.set_locked_status(locked_upgrade)
		if feed.has_method("set_cooldown_status"):
			feed.set_cooldown_status(false, 0.0)


func apply_app(app: String) -> void:
	if app == "fishing" and not ScoringServiceScript.has_upgrade(SaveServiceScript.load_data(), "fishing_game"):
		app = APP_NONE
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
	elif active_app == "telegram":
		_refresh_telegram_ui(true)
	elif active_app == "shop":
		_refresh_shop_ui()
	elif active_app == "fishing" and _fishing_game != null:
		_fishing_game.reset_view()


# --- РАБОЧИЙ СТОЛ И ПАНЕЛЬ ЗАДАЧ WINDOWS 10 ---

func _refresh_wallpaper() -> void:
	# Классические обои с ковром для учительского ПК
	var wp_tex := load("res://assets/ui/carpet_wallpaper.jpg") as Texture2D
	if wp_tex == null:
		wp_tex = load("res://assets/ui/wallpaper_win11.png") as Texture2D
	if wp_tex != null:
		$Wallpaper.texture = wp_tex


func _style_windows10_desktop() -> void:
	$TopBar.visible = false
	_refresh_wallpaper()

	# Ровный столбик иконок слева
	$Icons.offset_left = 12.0
	$Icons.offset_top = 14.0
	$Icons.offset_right = 104.0
	$Icons.offset_bottom = 426.0
	$Icons.add_theme_constant_override("separation", 10)

	_setup_desktop_shortcut($Icons/ShortcutCCTV, "Veyon", "res://assets/ui/icons/veyon.svg")
	_setup_desktop_shortcut($Icons/ShortcutExcel, "Excel", "res://assets/ui/icons/excel.svg")
	_setup_desktop_shortcut($Icons/ShortcutGPT, "ChatGPT", "res://assets/ui/icons/chatgpt.svg")
	_setup_desktop_shortcut($Icons/ShortcutGoogle, "Google Класс", "res://assets/ui/icons/classroom.svg", _google_icon_tex)
	_setup_desktop_shortcut(_icons_col2.get_node("ShortcutTelegram") as VBoxContainer, "Telegram", "res://assets/ui/icons/telegram.png")
	_setup_desktop_shortcut(_icons_col2.get_node("ShortcutShop") as VBoxContainer, "Магазин", "res://assets/ui/icons/shop.png")
	_setup_desktop_shortcut(_icons_col2.get_node("ShortcutFishing") as VBoxContainer, "Рыбалка 2D", "res://assets/ui/icons/fishing.png")
	_shortcut_boxes = {
		"cctv": $Icons/ShortcutCCTV,
		"excel": $Icons/ShortcutExcel,
		"gpt": $Icons/ShortcutGPT,
		"google": $Icons/ShortcutGoogle,
		"telegram": _icons_col2.get_node("ShortcutTelegram"),
		"shop": _icons_col2.get_node("ShortcutShop"),
		"fishing": _icons_col2.get_node("ShortcutFishing"),
	}
	_shortcut_names = {
		"cctv": $Icons/ShortcutCCTV/Name,
		"excel": $Icons/ShortcutExcel/Name,
		"gpt": $Icons/ShortcutGPT/Name,
		"google": $Icons/ShortcutGoogle/Name,
		"telegram": _icons_col2.get_node("ShortcutTelegram/Name"),
		"shop": _icons_col2.get_node("ShortcutShop/Name"),
		"fishing": _icons_col2.get_node("ShortcutFishing/Name"),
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
		win.offset_bottom = 428.0

	# Панель задач Windows 11 (высота 44 px, полупрозрачный акрил + верхний блик 1 px)
	$Taskbar.offset_top = 436.0
	$Taskbar.offset_bottom = 480.0
	var tb_style := StyleBoxFlat.new()
	tb_style.bg_color = Color(0.075, 0.088, 0.120, 0.90)
	tb_style.border_color = Color(1.0, 1.0, 1.0, 0.14)
	tb_style.border_width_top = 1
	$Taskbar.add_theme_stylebox_override("panel", tb_style)
	$Taskbar/Hint.visible = false

	var tb_row := HBoxContainer.new()
	tb_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tb_row.offset_left = 8.0
	tb_row.offset_right = -10.0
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
	st_style.set_corner_radius_all(6)
	start_node.add_theme_stylebox_override("panel", st_style)
	start_grid.visible = false
	var win11_tex := load("res://assets/ui/icons/win11.svg") as Texture2D
	if win11_tex != null:
		var win_ic := TextureRect.new()
		win_ic.texture = win11_tex
		win_ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		win_ic.offset_left = 7.0
		win_ic.offset_top = 7.0
		win_ic.offset_right = -7.0
		win_ic.offset_bottom = -7.0
		win_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		win_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		win_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		start_node.add_child(win_ic)
	else:
		start_grid.visible = true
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
	UiStyleScript.style_button(search_btn, Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0.2), Color(1, 1, 1, 0.1), Color.WHITE, 16, 8.0, 6.0, 0)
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
	apps_node.add_theme_constant_override("separation", 6)
	tb_row.add_child(apps_node)

	_style_taskbar_tab(tab_cctv, lbl_cctv, "res://assets/ui/icons/veyon.svg")
	_style_taskbar_tab(tab_excel, lbl_excel, "res://assets/ui/icons/excel.svg")
	_style_taskbar_tab(tab_gpt, lbl_gpt, "res://assets/ui/icons/chatgpt.svg")
	_style_taskbar_tab(tab_google, lbl_google, "res://assets/ui/icons/classroom.svg", _google_icon_tex)
	_style_taskbar_tab(apps_node.get_node("AppTelegram") as Panel, apps_node.get_node("AppTelegram/Label") as Label, "res://assets/ui/icons/telegram.png")
	_style_taskbar_tab(apps_node.get_node("AppShop") as Panel, apps_node.get_node("AppShop/Label") as Label, "res://assets/ui/icons/shop.png")
	_style_taskbar_tab(apps_node.get_node("AppFishing") as Panel, apps_node.get_node("AppFishing/Label") as Label, "res://assets/ui/icons/fishing.png")
	if _tg_badge != null:
		_tg_badge.move_to_front()

	# Распорка до правого трея
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tb_row.add_child(spacer)

	var net_tex := load("res://assets/ui/icons/tray_net.svg") as Texture2D
	if net_tex != null:
		var net_ic := TextureRect.new()
		net_ic.texture = net_tex
		net_ic.custom_minimum_size = Vector2(18, 18)
		net_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		net_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		net_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tb_row.add_child(net_ic)

	_sound_btn = Button.new()
	_sound_btn.text = ""
	var snd_tex := load("res://assets/ui/icons/tray_sound.svg") as Texture2D
	if snd_tex != null:
		_sound_btn.icon = snd_tex
		_sound_btn.expand_icon = true
	else:
		_sound_btn.text = "Зв"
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
			st.bg_color = Color(0.18, 0.54, 0.96, 0.45)
			st.border_color = Color(0.55, 0.84, 1.0, 0.95)
			st.set_border_width_all(1)
		else:
			st.bg_color = Color(0.08, 0.11, 0.16, 0.42)
			st.border_color = Color(1.0, 1.0, 1.0, 0.16)
			st.set_border_width_all(1)
		st.set_corner_radius_all(10)
		st.shadow_color = Color(0.0, 0.0, 0.0, 0.25)
		st.shadow_size = 6
		icon_panel.add_theme_stylebox_override("panel", st)

	if name_lbl != null:
		var lbl_bg := StyleBoxFlat.new()
		if selected:
			lbl_bg.bg_color = Color(0.09, 0.44, 0.88, 0.88)
			lbl_bg.border_color = Color(0.55, 0.84, 1.0, 0.85)
			lbl_bg.set_border_width_all(1)
		else:
			lbl_bg.bg_color = Color(0.04, 0.06, 0.10, 0.50)
			lbl_bg.set_border_width_all(0)
		lbl_bg.set_corner_radius_all(5)
		lbl_bg.content_margin_left = 6.0
		lbl_bg.content_margin_right = 6.0
		lbl_bg.content_margin_top = 1.0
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
	var ic_path: String = "res://assets/ui/icons/tray_sound_mute.svg" if _is_muted else "res://assets/ui/icons/tray_sound.svg"
	var snd_tex := load(ic_path) as Texture2D
	if snd_tex != null:
		_sound_btn.icon = snd_tex
		_sound_btn.text = ""
	else:
		_sound_btn.text = "Выкл" if _is_muted else "Зв"


func _on_search_icon_pressed() -> void:
	if _start_menu != null:
		_start_menu.visible = true
		if _start_search != null:
			_start_search.grab_focus()


func _style_veyon_window() -> void:
	var win: Panel = $CCTVWindow
	var st := UiStyleScript.make_panel(Color("#f6f8fa"), Color("#d0d7de"), 10, 1, 16, 0.0, 0.0)
	win.add_theme_stylebox_override("panel", st)

	$CCTVWindow/TitleBar.color = Color("#1f242c")
	$CCTVWindow/TitleBar.offset_right = 779.0
	$CCTVWindow/Title.text = "Veyon Master · Мониторинг класса"
	$CCTVWindow/Title.add_theme_color_override("font_color", EX_WHITE)
	$CCTVWindow/TitleHint.visible = false
	_style_window_close_button($CCTVWindow/CloseButton)

	var feed: Control = $CCTVWindow/Feed
	feed.offset_left = 4.0
	feed.offset_top = 64.0
	feed.offset_right = -4.0
	feed.offset_bottom = -4.0

	# Панель инструментов в стиле оригинального Veyon Master
	var v_toolbar := PanelContainer.new()
	v_toolbar.offset_left = 1.0
	v_toolbar.offset_top = 31.0
	v_toolbar.offset_right = 779.0
	v_toolbar.offset_bottom = 62.0
	var vt_st := StyleBoxFlat.new()
	vt_st.bg_color = Color("#eef1f5")
	vt_st.border_color = Color("#cfd6df")
	vt_st.border_width_bottom = 1
	vt_st.content_margin_left = 8.0
	vt_st.content_margin_right = 8.0
	vt_st.content_margin_top = 3.0
	vt_st.content_margin_bottom = 3.0
	v_toolbar.add_theme_stylebox_override("panel", vt_st)
	win.add_child(v_toolbar)

	var vt_row := HBoxContainer.new()
	vt_row.add_theme_constant_override("separation", 10)
	v_toolbar.add_child(vt_row)

	for vt_item in [
		["👁 Мониторинг", true],
		["🔒 Блокировка", false],
		["📷 Скриншот", false],
		["📍 Кабинет ИТ-23 (15 ПК)", false],
	]:
		var pill := PanelContainer.new()
		var pst := StyleBoxFlat.new()
		pst.bg_color = Color("#dce6f2") if bool(vt_item[1]) else Color("#ffffff")
		pst.border_color = Color("#4a90d9") if bool(vt_item[1]) else Color("#d0d7de")
		pst.set_border_width_all(1)
		pst.set_corner_radius_all(4)
		pst.content_margin_left = 8.0
		pst.content_margin_right = 8.0
		pst.content_margin_top = 2.0
		pst.content_margin_bottom = 2.0
		pill.add_theme_stylebox_override("panel", pst)
		var pl := Label.new()
		pl.text = str(vt_item[0])
		pl.add_theme_font_size_override("font_size", 11)
		pl.add_theme_color_override("font_color", Color("#1f2328"))
		pill.add_child(pl)
		vt_row.add_child(pill)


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
	_start_menu.offset_left = 8.0
	_start_menu.offset_top = 136.0
	_start_menu.offset_right = 396.0
	_start_menu.offset_bottom = 428.0

	var style := UiStyleScript.make_panel(Color(0.11, 0.13, 0.17, 0.96), Color(1.0, 1.0, 1.0, 0.16), 12, 1, 18, 0.0, 0.0)
	_start_menu.add_theme_stylebox_override("panel", style)
	add_child(_start_menu)

	var left_col := VBoxContainer.new()
	left_col.offset_left = 12.0
	left_col.offset_top = 10.0
	left_col.offset_right = 194.0
	left_col.offset_bottom = 282.0
	left_col.add_theme_constant_override("separation", 3)
	_start_menu.add_child(left_col)

	_start_search = LineEdit.new()
	_start_search.placeholder_text = "Поиск приложений..."
	_start_search.text_changed.connect(_on_start_search_changed)
	left_col.add_child(_start_search)

	var items := [
		["Veyon Master", "cctv"],
		["Microsoft Excel", "excel"],
		["ChatGPT", "gpt"],
		["Google Класс", "google"],
		["Telegram", "telegram"],
		["Магазин бонусов", "shop"],
		["Рыбалка 2D", "fishing"],
		["Свернуть все окна", APP_NONE],
	]
	for item in items:
		var btn := Button.new()
		btn.text = item[0]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UiStyleScript.style_button(btn, Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.14), Color(0.0, 0.47, 0.83, 0.4), Color(1, 1, 1, 0.08), Color(0.95, 0.96, 0.98), 6, 10.0, 5.0, 0)
		btn.pressed.connect(_on_start_item_pressed.bind(item[1]))
		left_col.add_child(btn)
		_start_list_btns.append(btn)
		if str(item[1]) == "fishing":
			_start_fishing_btn = btn

	var tiles_lbl := Label.new()
	tiles_lbl.text = "Закреплено"
	tiles_lbl.offset_left = 204.0
	tiles_lbl.offset_top = 14.0
	tiles_lbl.add_theme_font_size_override("font_size", 11)
	tiles_lbl.add_theme_color_override("font_color", Color(0.75, 0.80, 0.88))
	_start_menu.add_child(tiles_lbl)

	var tile_grid := GridContainer.new()
	tile_grid.columns = 2
	tile_grid.offset_left = 204.0
	tile_grid.offset_top = 38.0
	tile_grid.offset_right = 374.0
	tile_grid.offset_bottom = 228.0
	tile_grid.add_theme_constant_override("h_separation", 8)
	tile_grid.add_theme_constant_override("v_separation", 8)
	_start_menu.add_child(tile_grid)

	var tiles := [
		["Veyon", "cctv", Color("#0078d4"), "res://assets/ui/icons/veyon.svg"],
		["Excel", "excel", Color("#107c41"), "res://assets/ui/icons/excel.svg"],
		["ChatGPT", "gpt", Color("#171717"), "res://assets/ui/icons/chatgpt.svg"],
		["Класс", "google", Color("#0f9d58"), "res://assets/ui/icons/classroom.svg"],
	]
	for tl in tiles:
		var tbtn := Button.new()
		tbtn.text = tl[0]
		var ic_t := load(str(tl[3])) as Texture2D
		if ic_t != null:
			tbtn.icon = ic_t
			tbtn.expand_icon = true
		tbtn.custom_minimum_size = Vector2(80, 68)
		var base_c: Color = tl[2]
		UiStyleScript.style_button(tbtn, base_c, base_c.lightened(0.14), base_c.darkened(0.14), Color(1, 1, 1, 0.2), Color.WHITE, 8, 8.0, 6.0, 4)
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
	var win_style := UiStyleScript.make_panel(EX_WHITE, Color("#d1d5db"), 10, 1, 16, 0.0, 0.0)
	win.add_theme_stylebox_override("panel", win_style)

	$ExcelWindow/TitleBar.color = EX_GREEN
	$ExcelWindow/TitleBar.offset_right = 779.0
	$ExcelWindow/Title.text = "Книга1 - Ведомость группы ПО-2409.xlsx · Excel 365"
	$ExcelWindow/Title.add_theme_color_override("font_color", EX_WHITE)
	_style_window_close_button($ExcelWindow/CloseButton)

	var ribbon := ColorRect.new()
	ribbon.color = Color("#f3f3f3")
	ribbon.offset_left = 1.0
	ribbon.offset_top = 31.0
	ribbon.offset_right = 779.0
	ribbon.offset_bottom = 55.0
	win.add_child(ribbon)

	var rib_tabs := HBoxContainer.new()
	rib_tabs.offset_left = 8.0
	rib_tabs.offset_top = 33.0
	rib_tabs.offset_right = 600.0
	rib_tabs.offset_bottom = 53.0
	rib_tabs.add_theme_constant_override("separation", 12)
	win.add_child(rib_tabs)

	for rtab in ["Файл", "Главная", "Вставка", "Разметка страницы", "Формулы", "Данные", "Вид"]:
		var rl := Label.new()
		rl.text = rtab
		rl.add_theme_font_size_override("font_size", 11)
		if rtab == "Главная":
			rl.add_theme_color_override("font_color", EX_GREEN)
		elif rtab == "Файл":
			rl.add_theme_color_override("font_color", Color("#0b5c2e"))
		else:
			rl.add_theme_color_override("font_color", Color("#444444"))
		rib_tabs.add_child(rl)

	var fx_bar := ColorRect.new()
	fx_bar.color = EX_WHITE
	fx_bar.offset_left = 1.0
	fx_bar.offset_top = 55.0
	fx_bar.offset_right = 779.0
	fx_bar.offset_bottom = 78.0
	win.add_child(fx_bar)

	_excel_formula_lbl = Label.new()
	_excel_formula_lbl.text = "A1   |   fx   Ведомость группы ПО-2409"
	_excel_formula_lbl.offset_left = 12.0
	_excel_formula_lbl.offset_top = 58.0
	_excel_formula_lbl.add_theme_font_size_override("font_size", 11)
	_excel_formula_lbl.add_theme_color_override("font_color", EX_BLACK)
	win.add_child(_excel_formula_lbl)

	var sheet: Control = $ExcelWindow/Sheet
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	sheet.offset_left = 8.0
	sheet.offset_top = 82.0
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

	_level_btn = OptionButton.new()
	_level_btn.add_item("Контрольная пара · Группа ПО-2409", 1)
	_level_btn.selected = 0
	_level_btn.visible = false
	_level_btn.focus_mode = Control.FOCUS_NONE
	footer.add_child(_level_btn)

	_preset_btn = OptionButton.new()
	_preset_btn.add_item("Спокойно", 0)
	_preset_btn.add_item("Обычно", 1)
	_preset_btn.add_item("Жёстко", 2)
	var saved_preset: String = str(SaveServiceScript.get_setting(SaveServiceScript.load_data(), "difficulty_preset", "normal"))
	_preset_btn.selected = 0 if saved_preset == "calm" else (2 if saved_preset == "hard" else 1)
	_preset_btn.visible = true
	_preset_btn.focus_mode = Control.FOCUS_NONE
	_preset_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_preset_btn.item_selected.connect(_on_preset_selected)
	footer.add_child(_preset_btn)

	_shuffle_btn = Button.new()
	_shuffle_btn.text = "Случайно"
	UiStyleScript.style_button(_shuffle_btn, EX_WHITE, Color("#edf7f0"), Color("#d6efe0"), EX_GREEN, EX_BLACK, 6, 12.0, 5.0, 0)
	_shuffle_btn.pressed.connect(_on_shuffle_variants_pressed)
	footer.add_child(_shuffle_btn)

	_start_lesson_btn = Button.new()
	_start_lesson_btn.text = "Начать урок"
	UiStyleScript.style_button(_start_lesson_btn, EX_GREEN, Color("#15944e"), Color("#0c5c30"), Color(1, 1, 1, 0.2), EX_WHITE, 6, 14.0, 5.0, 2)
	_start_lesson_btn.pressed.connect(_on_start_lesson_pressed)
	footer.add_child(_start_lesson_btn)

	_extra_btn = Button.new()
	_extra_btn.text = "+ Доп. вариант"
	_extra_btn.disabled = true
	_extra_btn.visible = false
	UiStyleScript.style_button(_extra_btn, EX_WHITE, Color("#edf7f0"), Color("#d6efe0"), EX_GREEN, EX_GREEN, 6, 12.0, 5.0, 0)
	_extra_btn.pressed.connect(_on_add_extra_variant)
	footer.add_child(_extra_btn)

	var session := get_tree().get_first_node_in_group("game_session")
	if session != null and bool(session.get("lesson_started")):
		set_lesson_started(true)
	else:
		_on_preset_selected(_preset_btn.selected if _preset_btn != null else 1)
	_rebuild_excel_rows()


func set_lesson_started(started: bool) -> void:
	_lesson_started = started
	if _level_btn != null:
		_level_btn.visible = false
	if _preset_btn != null:
		_preset_btn.visible = not started
	if _shuffle_btn != null:
		_shuffle_btn.visible = not started
	if _start_lesson_btn != null:
		_start_lesson_btn.visible = not started
	if _extra_btn != null:
		_extra_btn.visible = started
	if _excel_info_lbl != null:
		if started:
			_excel_info_lbl.text = "Выберите ученика для + Доп. варианта или просмотра Доски почета"
		else:
			_on_preset_selected(_preset_btn.selected if _preset_btn != null else 1)
	_refresh_shop_ui()


func _preset_id_from_btn() -> String:
	if _preset_btn == null:
		return "normal"
	match _preset_btn.selected:
		0:
			return "calm"
		2:
			return "hard"
		_:
			return "normal"


func _on_preset_selected(_idx: int) -> void:
	if _excel_info_lbl == null or _lesson_started:
		return
	var preset: String = _preset_id_from_btn()
	var save_data: Dictionary = SaveServiceScript.load_data()
	var updated := SaveServiceScript.set_setting(save_data, "difficulty_preset", preset, get_node_or_null("/root/Bus"))
	SaveServiceScript.save_data(updated)
	var presets: Dictionary = ConfigLoaderScript.load_balance().get("presets", {})
	var p_cfg: Dictionary = presets.get(preset, {})
	var sum_txt: String = str(p_cfg.get("summary", ""))
	if not sum_txt.is_empty():
		_excel_info_lbl.text = sum_txt
	else:
		_excel_info_lbl.text = "Выберите сложность, проверьте варианты и нажмите Начать урок"


func _on_level_selected(_idx: int) -> void:
	_on_preset_selected(_preset_btn.selected if _preset_btn != null else 1)


func _build_excel_rows() -> Array:
	var rows: Array = []
	var index := 1
	for student in StudentRegistry.all():
		rows.append([
			str(index),
			str(student.get("place", "")),
			str(student.get("name", "")),
			str(student.get("variant", 0)),
			"",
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
	active_st.border_color = Color("#0b6bcb") if _colorblind_mode else EX_GREEN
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

		var is_absent := false
		if manager != null:
			var st = manager.by_place(place)
			if st != null:
				is_absent = bool(st.absent)
				if is_absent:
					row[3] = "н"
				else:
					var var_text: String = str(st.variant)
					for extra in st.extra_variant_labels:
						var_text += "+" + str(extra)
					row[3] = var_text

		var needs_var: bool = false
		if not is_absent and session != null and session.has_method("check_extra_variant_permission"):
			var perm: Dictionary = session.check_extra_variant_permission(place)
			needs_var = bool(perm.get("allowed", false))
		_row_needs_variant[i] = needs_var

		if is_absent or cnt == 0:
			row[4] = ""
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
		var has_ev := not ev_text.is_empty() and ev_text != "0"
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
			var is_valid: bool = bool(entry.get("valid", true))
			var method := _method_title(method_raw)
			if not is_valid:
				method = "пусто (чист)"
			var note := str(entry.get("note", ""))
			if note.is_empty():
				note = "Зафиксировано (%s)" % method
			var ev_tex := entry.get("texture") as Texture2D
			var row_vals := [str(idx), pl, st_name, method, note]
			for col_idx in range(row_vals.size()):
				if col_idx == 4 and method_raw == "gpt" and ev_tex != null:
					_excel_grid.add_child(_make_excel_photo_cell(ev_tex, "%s (%s) · %s" % [st_name, pl, method]))
				else:
					_excel_grid.add_child(_make_excel_cell(row_vals[col_idx], 0, col_idx == 3 and is_valid, -1, col_idx))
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
		style.bg_color = Color(1.0, 0.80, 0.45) if _colorblind_mode else Color(1.0, 0.74, 0.74)
	elif highlight_row:
		style.bg_color = Color(1.0, 0.90, 0.70) if _colorblind_mode else Color(1.0, 0.87, 0.87)
	elif row_idx == _selected_row:
		style.bg_color = Color(0.84, 0.92, 1.0) if _colorblind_mode else EX_SEL_BG
	else:
		style.bg_color = EX_WHITE

	if highlight_row:
		style.border_color = Color(0.88, 0.45, 0.04) if _colorblind_mode else Color(0.86, 0.22, 0.22)
	elif row_idx == _selected_row and row_idx >= 0:
		style.border_color = Color("#0b6bcb") if _colorblind_mode else EX_GREEN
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
		label.add_theme_color_override("font_color", Color(0.76, 0.34, 0.02) if _colorblind_mode else EX_ALERT)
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

	var place := str((_excel_rows[row_idx] as Array)[1])
	var manager := get_tree().get_first_node_in_group("student_manager")
	var st = manager.by_place(place) if manager != null else null
	if st != null and bool(st.absent):
		accept_event()
		return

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

	var manager := get_tree().get_first_node_in_group("student_manager")
	var st = manager.by_place(place) if manager != null else null
	var is_absent := st != null and bool(st.absent)
	if is_absent:
		_excel_info_lbl.text = "%s (%s) · отсутствует на паре (н)" % [row[2], place]
		_extra_btn.disabled = true
	elif _lesson_started:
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

	var chosen: String = _preset_id_from_btn()
	var save_data: Dictionary = SaveServiceScript.load_data()
	SaveServiceScript.save_data(SaveServiceScript.set_setting(save_data, "difficulty_preset", chosen, get_node_or_null("/root/Bus")))

	var bus := get_node_or_null("/root/Bus")
	if bus != null:
		bus.emit_signal("variant_changed", "")

	var session := get_tree().get_first_node_in_group("game_session")
	if session != null:
		if session.has_method("select_level"):
			session.select_level(1, false)
		if session.has_method("begin_lesson_with_fade"):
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
	var current_var := str(row[3])
	var parts := current_var.split("+")
	if parts.size() >= 11:
		_excel_info_lbl.text = "Достигнут лимит (+10)"
		return

	var last_part := str(parts[parts.size() - 1]).strip_edges()
	var base_num := last_part.to_int() if last_part.is_valid_int() else 0
	var next_num := ((base_num + 3) % 15) + 1

	var session := get_tree().get_first_node_in_group("game_session")
	if session != null and session.has_method("apply_player_sanction"):
		var res: Dictionary = session.apply_player_sanction(place, "extra_variant", str(next_num))
		if not bool(res.get("ok", false)):
			_excel_info_lbl.text = str(res.get("reason", "Недоступно"))
			return
		row[3] = current_var + "+" + str(next_num)
		_excel_info_lbl.text = "Назначен доп. вариант %d" % next_num
		refresh_excel_state()
		return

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
	var win_style := UiStyleScript.make_panel(GPT_MAIN, GPT_BORDER, 10, 1, 16, 0.0, 0.0)
	win.add_theme_stylebox_override("panel", win_style)

	$GptWindow/TitleBar.color = GPT_MAIN
	$GptWindow/TitleBar.offset_right = 779.0
	$GptWindow/Title.text = "ChatGPT 4o · Проверка работ"
	$GptWindow/Title.offset_left = 172.0
	_style_window_close_button($GptWindow/CloseButton)
	$GptWindow/Messages.visible = false
	$GptWindow/InputBar.visible = false

	var sidebar := ColorRect.new()
	sidebar.color = GPT_SIDEBAR
	sidebar.offset_left = 1.0
	sidebar.offset_top = 1.0
	sidebar.offset_right = 156.0
	sidebar.offset_bottom = 419.0
	win.add_child(sidebar)

	var new_chat_btn := Button.new()
	new_chat_btn.text = "Очистить чат"
	new_chat_btn.offset_left = 12.0
	new_chat_btn.offset_top = 14.0
	new_chat_btn.offset_right = 144.0
	new_chat_btn.offset_bottom = 44.0
	new_chat_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyleScript.style_button(new_chat_btn, Color("#242424"), Color("#303030"), Color("#1a1a1a"), Color(1, 1, 1, 0.12), GPT_TEXT, 8, 10.0, 6.0, 0)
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

	var pill_style := UiStyleScript.make_panel(GPT_INPUT, Color(1.0, 1.0, 1.0, 0.12), 22, 1, 6, 0.0, 0.0)
	input_pill.add_theme_stylebox_override("panel", pill_style)
	win.add_child(input_pill)

	_gpt_input = LineEdit.new()
	_gpt_input.placeholder_text = "Только после скриншота из Veyon или при проверке лабы"
	_gpt_input.editable = false
	_gpt_input.offset_left = 18.0
	_gpt_input.offset_top = 9.0
	_gpt_input.offset_right = 514.0
	_gpt_input.offset_bottom = 45.0
	_gpt_input.flat = true
	_gpt_input.text_submitted.connect(_on_gpt_submit)
	input_pill.add_child(_gpt_input)

	_gpt_send_btn = Button.new()
	_gpt_send_btn.text = "↑"
	_gpt_send_btn.disabled = true
	_gpt_send_btn.offset_left = 524.0
	_gpt_send_btn.offset_top = 9.0
	_gpt_send_btn.offset_right = 560.0
	_gpt_send_btn.offset_bottom = 45.0
	UiStyleScript.style_button(_gpt_send_btn, Color.WHITE, Color(0.9, 0.9, 0.9), Color(0.8, 0.8, 0.8), Color(1, 1, 1, 0.2), Color("#171717"), 18, 0.0, 0.0, 0)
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
	var store := get_tree().get_first_node_in_group("evidence_store")
	if store != null:
		var session := get_tree().get_first_node_in_group("game_session")
		var time_left: float = session.time_left if session != null else 0.0
		if method != "":
			store.add(place, method, time_left, saved_tex, "", "screenshot", true)
		else:
			store.add(place, "clean", time_left, saved_tex, "Нарушений не обнаружено (пусто)", "screenshot", false)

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


func append_question_answer(place: String, student_name: String, question_text: String, answer_text: String) -> void:
	if _gpt_box == null:
		return
	if _gpt_welcome != null:
		_gpt_welcome.visible = false
	_gpt_box.add_child(_make_bubble("user", "Помоги ответить ученику %s (%s):\n%s" % [student_name, place, question_text]))
	_gpt_box.add_child(_make_bubble("gpt", "Подсказка для %s (%s):\n%s" % [student_name, place, answer_text]))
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
		"clean":
			return "пусто (чист)"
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
	var svg := load("res://assets/ui/icons/classroom.svg") as Texture2D
	if svg != null:
		return svg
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
	var win_st := UiStyleScript.make_panel(UiStyleScript.CLS_SHELL, Color("#cbd5e1"), 10, 1, 16, 0.0, 0.0)
	win.add_theme_stylebox_override("panel", win_st)

	# Полоса браузера Chrome/Edge сверху
	var browser_bar := ColorRect.new()
	browser_bar.color = Color("#1f242c")
	browser_bar.offset_left = 1.0
	browser_bar.offset_top = 1.0
	browser_bar.offset_right = 779.0
	browser_bar.offset_bottom = 34.0
	win.add_child(browser_bar)

	var url_pill := Panel.new()
	url_pill.offset_left = 16.0
	url_pill.offset_top = 5.0
	url_pill.offset_right = 720.0
	url_pill.offset_bottom = 29.0
	var url_st := UiStyleScript.make_panel(Color("#2b313b"), Color(1, 1, 1, 0.08), 12, 1, 0, 8.0, 2.0)
	url_pill.add_theme_stylebox_override("panel", url_st)
	win.add_child(url_pill)

	var url_lbl := Label.new()
	url_lbl.text = "  https://classroom.google.com/c/po-2409   ·   ЛР № 23 (шаблоны)"
	url_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	url_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	url_lbl.add_theme_font_size_override("font_size", 11)
	url_lbl.add_theme_color_override("font_color", Color(0.88, 0.92, 0.98))
	url_pill.add_child(url_lbl)

	var close_btn := Button.new()
	close_btn.name = "CloseButton"
	win.add_child(close_btn)
	_style_window_close_button(close_btn)

	# Шапка Google Класс в стиле оригинала (белая панель с вкладками курса)
	var hdr := ColorRect.new()
	hdr.color = UiStyleScript.CLS_WHITE
	hdr.offset_left = 1.0
	hdr.offset_top = 34.0
	hdr.offset_right = 779.0
	hdr.offset_bottom = 76.0
	win.add_child(hdr)

	var hdr_line := ColorRect.new()
	hdr_line.color = UiStyleScript.CLS_BORDER
	hdr_line.offset_left = 1.0
	hdr_line.offset_top = 75.0
	hdr_line.offset_right = 779.0
	hdr_line.offset_bottom = 76.0
	win.add_child(hdr_line)

	var burger := Label.new()
	burger.text = "≡"
	burger.offset_left = 12.0
	burger.offset_top = 41.0
	burger.add_theme_font_size_override("font_size", 20)
	burger.add_theme_color_override("font_color", Color("#5f6368"))
	win.add_child(burger)

	if _google_icon_tex != null:
		var logo_rect := TextureRect.new()
		logo_rect.texture = _google_icon_tex
		logo_rect.offset_left = 36.0
		logo_rect.offset_top = 42.0
		logo_rect.offset_right = 60.0
		logo_rect.offset_bottom = 66.0
		logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		win.add_child(logo_rect)

	var crumb := Label.new()
	crumb.text = "ТРПО · Группа ПО-2409"
	crumb.offset_left = 68.0
	crumb.offset_top = 45.0
	crumb.add_theme_font_size_override("font_size", 14)
	crumb.add_theme_color_override("font_color", Color("#3c4043"))
	win.add_child(crumb)

	var gc_tabs := HBoxContainer.new()
	gc_tabs.offset_left = 330.0
	gc_tabs.offset_top = 42.0
	gc_tabs.offset_right = 690.0
	gc_tabs.offset_bottom = 74.0
	gc_tabs.add_theme_constant_override("separation", 22)
	win.add_child(gc_tabs)

	for gtab in ["Лента", "Задания", "Пользователи", "Оценки"]:
		var gtl := Label.new()
		gtl.text = gtab
		gtl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		gtl.add_theme_font_size_override("font_size", 13)
		gtl.add_theme_color_override("font_color", Color("#1a73e8") if gtab == "Задания" else Color("#5f6368"))
		gc_tabs.add_child(gtl)

	var active_bar_gc := ColorRect.new()
	active_bar_gc.color = Color("#1a73e8")
	active_bar_gc.offset_left = 392.0
	active_bar_gc.offset_top = 73.0
	active_bar_gc.offset_right = 454.0
	active_bar_gc.offset_bottom = 76.0
	win.add_child(active_bar_gc)

	# Левый блок навигации (Nav Rail M3)
	var nav := VBoxContainer.new()
	nav.offset_left = 12.0
	nav.offset_top = 86.0
	nav.offset_right = 114.0
	nav.offset_bottom = 410.0
	nav.add_theme_constant_override("separation", 6)
	win.add_child(nav)
	for nav_txt in ["Главная", "Календарь", "Задания", "Курсы", "Настройки"]:
		var item_p := PanelContainer.new()
		var is_act: bool = (nav_txt == "Задания")
		item_p.add_theme_stylebox_override("panel", UiStyleScript.make_panel(
			UiStyleScript.CLS_BLUE_SOFT if is_act else Color(0, 0, 0, 0),
			Color(0, 0, 0, 0),
			14, 0, 0, 10.0, 5.0
		))
		var nl := Label.new()
		nl.text = nav_txt
		nl.add_theme_font_size_override("font_size", 12)
		nl.add_theme_color_override("font_color", UiStyleScript.CLS_BLUE_TEXT if is_act else Color("#444746"))
		item_p.add_child(nl)
		nav.add_child(item_p)

	# Белая рабочая поверхность M3 (скруглённый внутренний лист)
	var surface_panel := Panel.new()
	surface_panel.offset_left = 122.0
	surface_panel.offset_top = 78.0
	surface_panel.offset_right = 768.0
	surface_panel.offset_bottom = 416.0
	surface_panel.add_theme_stylebox_override("panel", UiStyleScript.make_panel(UiStyleScript.CLS_WHITE, UiStyleScript.CLS_BORDER, 16, 1, 2, 0.0, 0.0))
	win.add_child(surface_panel)

	# Цветной баннер курса сверху внутри белого листа
	var course_banner := PanelContainer.new()
	course_banner.offset_left = 136.0
	course_banner.offset_top = 92.0
	course_banner.offset_right = 754.0
	course_banner.offset_bottom = 160.0
	course_banner.add_theme_stylebox_override("panel", UiStyleScript.make_panel(UiStyleScript.CLS_GREEN, Color(0, 0, 0, 0), 12, 0, 0, 16.0, 10.0))
	win.add_child(course_banner)

	var banner_vb := VBoxContainer.new()
	banner_vb.add_theme_constant_override("separation", 2)
	course_banner.add_child(banner_vb)

	var lab_title := Label.new()
	lab_title.text = "ЛР № 23: Порождающие и структурные шаблоны"
	lab_title.add_theme_font_size_override("font_size", 18)
	lab_title.add_theme_color_override("font_color", Color.WHITE)
	banner_vb.add_child(lab_title)

	var sub_lbl := Label.new()
	sub_lbl.text = "Группа ПО-2409 · 100 баллов · ТРПО"
	sub_lbl.add_theme_font_size_override("font_size", 12)
	sub_lbl.add_theme_color_override("font_color", Color(0.88, 0.98, 0.92))
	banner_vb.add_child(sub_lbl)

	# Левая колонка: материалы и подсказка
	var main_box := VBoxContainer.new()
	main_box.offset_left = 138.0
	main_box.offset_top = 172.0
	main_box.offset_right = 496.0
	main_box.offset_bottom = 402.0
	main_box.add_theme_constant_override("separation", 10)
	win.add_child(main_box)

	var doc_card := PanelContainer.new()
	doc_card.add_theme_stylebox_override("panel", UiStyleScript.make_panel(Color("#f8fafd"), UiStyleScript.CLS_BORDER, 12, 1, 0, 12.0, 10.0))
	main_box.add_child(doc_card)

	var doc_vb := VBoxContainer.new()
	doc_vb.add_theme_constant_override("separation", 2)
	doc_card.add_child(doc_vb)

	var doc_name := Label.new()
	doc_name.text = "лр 23 порожд структ паттерны.docx"
	doc_name.add_theme_font_size_override("font_size", 13)
	doc_name.add_theme_color_override("font_color", Color("#1f1f1f"))
	doc_vb.add_child(doc_name)

	var doc_type := Label.new()
	doc_type.text = "Документ Word · Методические указания"
	doc_type.add_theme_font_size_override("font_size", 11)
	doc_type.add_theme_color_override("font_color", Color("#5f6368"))
	doc_vb.add_child(doc_type)

	_google_hint_lbl = Label.new()
	_google_hint_lbl.text = "Перед отправкой соберите и проверьте все телефоны у группы."
	_google_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_google_hint_lbl.add_theme_font_size_override("font_size", 12)
	_google_hint_lbl.add_theme_color_override("font_color", Color(0.55, 0.35, 0.08))
	main_box.add_child(_google_hint_lbl)

	# Правая карточка управления выдачей задания (M3 Outlined Card)
	var side_card := PanelContainer.new()
	side_card.offset_left = 510.0
	side_card.offset_top = 172.0
	side_card.offset_right = 754.0
	side_card.offset_bottom = 398.0
	side_card.add_theme_stylebox_override("panel", UiStyleScript.make_panel(UiStyleScript.CLS_WHITE, UiStyleScript.CLS_BORDER, 12, 1, 4, 14.0, 12.0))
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
	_google_send_btn.custom_minimum_size = Vector2(0.0, 40.0)
	UiStyleScript.style_button(_google_send_btn, UiStyleScript.CLS_BLUE, Color("#1b6ef3"), Color("#0842a0"), Color(0, 0, 0, 0), Color.WHITE, 20, 14.0, 8.0, 2)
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
	var box_needed: bool = session == null or not session.has_method("has_phone_box_access") or bool(session.has_phone_box_access())
	var phones_ok: bool = (not box_needed) or (phone_box != null and bool(phone_box.call("is_inspection_done")))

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
			if box_needed:
				_google_hint_lbl.text = "Все телефоны проверены. Нажмите кнопку справа, чтобы выдать задание и запустить таймер."
			else:
				_google_hint_lbl.text = "Коробки телефонов нет (нужна победа на «Спокойно»). Все нарушители могут списывать с телефонов!"
			_google_hint_lbl.add_theme_color_override("font_color", Color(0.12, 0.40, 0.72))


func _on_google_send_lab_pressed() -> void:
	var session := get_tree().get_first_node_in_group("game_session")
	var phone_box := get_tree().get_first_node_in_group("phone_box")
	var fb := get_tree().get_first_node_in_group("action_feedback")

	if session == null or not bool(session.get("lesson_started")):
		if fb != null and fb.has_method("show_toast"):
			fb.show_toast("Сначала начните урок в Excel!", "warn", 2.5)
		return

	var box_needed: bool = not session.has_method("has_phone_box_access") or bool(session.has_phone_box_access())
	if box_needed and phone_box != null and not bool(phone_box.call("is_inspection_done")):
		if fb != null and fb.has_method("show_toast"):
			fb.show_toast("Сначала соберите и проверьте все телефоны в коробке!", "warn", 3.0)
		_refresh_google_state()
		return

	if session.has_method("publish_lab_assignment"):
		session.call("publish_lab_assignment")
	_refresh_google_state()


# --- ВТОРАЯ КОЛОНКА ЯРЛЫКОВ, TELEGRAM, МАГАЗИН БОНУСОВ И РЫБАЛКА 2D ---

func _create_extra_desktop_nodes() -> void:
	_icons_col2 = VBoxContainer.new()
	_icons_col2.name = "IconsCol2"
	_icons_col2.offset_left = 112.0
	_icons_col2.offset_top = 14.0
	_icons_col2.offset_right = 204.0
	_icons_col2.offset_bottom = 426.0
	_icons_col2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icons_col2.add_theme_constant_override("separation", 10)
	add_child(_icons_col2)
	move_child(_icons_col2, $Icons.get_index() + 1)

	for sc_def in [
		["ShortcutTelegram", "Telegram"],
		["ShortcutShop", "Магазин"],
		["ShortcutFishing", "Рыбалка 2D"],
	]:
		var sc := VBoxContainer.new()
		sc.name = sc_def[0]
		sc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_icons_col2.add_child(sc)

		var icon_p := Panel.new()
		icon_p.name = "Icon"
		icon_p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		sc.add_child(icon_p)

		var name_l := Label.new()
		name_l.name = "Name"
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_l.text = sc_def[1]
		sc.add_child(name_l)

	for tab_def in [
		["AppTelegram", "TG", Color("#2aabee")],
		["AppShop", "Маг", Color("#238636")],
		["AppFishing", "Рыб", Color("#1d70b8")],
	]:
		var tab := Panel.new()
		tab.name = tab_def[0]
		tab.custom_minimum_size = Vector2(38, 34)
		tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		$Taskbar/Apps.add_child(tab)

		var tab_lbl := Label.new()
		tab_lbl.name = "Label"
		tab_lbl.text = tab_def[1]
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
		act.color = tab_def[2]
		tab.add_child(act)

		if str(tab_def[0]) == "AppTelegram":
			_tg_badge = PanelContainer.new()
			_tg_badge.custom_minimum_size = Vector2(15, 15)
			_tg_badge.offset_left = 22.0
			_tg_badge.offset_top = 2.0
			_tg_badge.offset_right = 37.0
			_tg_badge.offset_bottom = 17.0
			_tg_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_tg_badge.visible = false
			var b_st := StyleBoxFlat.new()
			b_st.bg_color = Color("#2aabee")
			b_st.set_corner_radius_all(8)
			_tg_badge.add_theme_stylebox_override("panel", b_st)
			tab.add_child(_tg_badge)

			_tg_badge_lbl = Label.new()
			_tg_badge_lbl.text = "1"
			_tg_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_tg_badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_tg_badge_lbl.add_theme_font_size_override("font_size", 9)
			_tg_badge_lbl.add_theme_color_override("font_color", Color.WHITE)
			_tg_badge.add_child(_tg_badge_lbl)

	_telegram_win = Panel.new()
	_telegram_win.name = "TelegramWindow"
	_telegram_win.visible = false
	add_child(_telegram_win)

	_shop_win = Panel.new()
	_shop_win.name = "ShopWindow"
	_shop_win.visible = false
	add_child(_shop_win)

	_fishing_win = Panel.new()
	_fishing_win.name = "FishingWindow"
	_fishing_win.visible = false
	add_child(_fishing_win)


func _build_desktop_win_chrome(win: Panel, bg: Color, border: Color, title_txt: String, header_bg: Color, icon_path: String) -> Control:
	var win_st := UiStyleScript.make_panel(bg, border, 10, 1, 16, 0.0, 0.0)
	win.add_theme_stylebox_override("panel", win_st)

	var bar := ColorRect.new()
	bar.color = header_bg
	bar.anchor_right = 1.0
	bar.offset_left = 1.0
	bar.offset_top = 1.0
	bar.offset_right = -1.0
	bar.offset_bottom = 32.0
	win.add_child(bar)

	var bar_row := HBoxContainer.new()
	bar_row.offset_left = 10.0
	bar_row.offset_top = 4.0
	bar_row.offset_right = 720.0
	bar_row.offset_bottom = 28.0
	bar_row.add_theme_constant_override("separation", 8)
	win.add_child(bar_row)

	var ic_tex := load(icon_path) as Texture2D
	if ic_tex != null:
		var ic := TextureRect.new()
		ic.texture = ic_tex
		ic.custom_minimum_size = Vector2(18, 18)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		bar_row.add_child(ic)

	var ttl := Label.new()
	ttl.text = title_txt
	ttl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ttl.add_theme_font_size_override("font_size", 12)
	ttl.add_theme_color_override("font_color", Color("#f5f5f5"))
	bar_row.add_child(ttl)

	var close_btn := Button.new()
	close_btn.name = "CloseButton"
	win.add_child(close_btn)
	_style_window_close_button(close_btn)

	var body := Control.new()
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.offset_left = 1.0
	body.offset_top = 32.0
	body.offset_right = -1.0
	body.offset_bottom = -1.0
	win.add_child(body)
	return body


func _setup_telegram_ui() -> void:
	var body := _build_desktop_win_chrome(
		_telegram_win,
		UiStyleScript.TG_CHAT_BG,
		UiStyleScript.TG_BORDER,
		"Telegram Desktop · ПК преподавателя",
		UiStyleScript.TG_SIDEBAR,
		"res://assets/ui/icons/telegram.png"
	)

	var split := HBoxContainer.new()
	split.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	split.add_theme_constant_override("separation", 0)
	body.add_child(split)

	# Узкая левая панель папок Telegram Desktop (как на оригинальном скриншоте)
	var folders_bar := PanelContainer.new()
	folders_bar.custom_minimum_size = Vector2(52.0, 0.0)
	var fb_st := StyleBoxFlat.new()
	fb_st.bg_color = Color("#0e1621")
	fb_st.border_color = UiStyleScript.TG_BORDER
	fb_st.border_width_right = 1
	fb_st.set_content_margin_all(6)
	folders_bar.add_theme_stylebox_override("panel", fb_st)
	split.add_child(folders_bar)

	var fb_v := VBoxContainer.new()
	fb_v.add_theme_constant_override("separation", 10)
	folders_bar.add_child(fb_v)

	for f_item in [
		["≡", "", false],
		["💬", "Все", true],
		["👤", "ЛС", false],
		["📢", "Каналы", false],
		["⚙", "Ред.", false],
	]:
		var fv := VBoxContainer.new()
		fv.add_theme_constant_override("separation", 1)
		var fi := Label.new()
		fi.text = str(f_item[0])
		fi.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fi.add_theme_font_size_override("font_size", 15)
		fi.add_theme_color_override("font_color", Color.WHITE if bool(f_item[2]) else UiStyleScript.TG_MUTED)
		fv.add_child(fi)
		if not str(f_item[1]).is_empty():
			var ft := Label.new()
			ft.text = str(f_item[1])
			ft.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			ft.add_theme_font_size_override("font_size", 8)
			ft.add_theme_color_override("font_color", Color("#6ab2f2") if bool(f_item[2]) else UiStyleScript.TG_MUTED)
			fv.add_child(ft)
		fb_v.add_child(fv)

	# Левый сайдбар чатов в цветах Telegram Desktop Night
	var sidebar := PanelContainer.new()
	sidebar.custom_minimum_size = Vector2(215.0, 0.0)
	var sb_st := StyleBoxFlat.new()
	sb_st.bg_color = UiStyleScript.TG_SIDEBAR
	sb_st.border_color = UiStyleScript.TG_BORDER
	sb_st.border_width_right = 1
	sb_st.set_content_margin_all(8)
	sidebar.add_theme_stylebox_override("panel", sb_st)
	split.add_child(sidebar)

	var sb_v := VBoxContainer.new()
	sb_v.add_theme_constant_override("separation", 6)
	sidebar.add_child(sb_v)

	var search_pill := PanelContainer.new()
	var sp_st := StyleBoxFlat.new()
	sp_st.bg_color = Color("#242f3d")
	sp_st.set_corner_radius_all(14)
	sp_st.content_margin_left = 10.0
	sp_st.content_margin_right = 10.0
	sp_st.content_margin_top = 5.0
	sp_st.content_margin_bottom = 5.0
	search_pill.add_theme_stylebox_override("panel", sp_st)
	sb_v.add_child(search_pill)

	var search_lbl := Label.new()
	search_lbl.text = "Поиск"
	search_lbl.add_theme_font_size_override("font_size", 11)
	search_lbl.add_theme_color_override("font_color", UiStyleScript.TG_MUTED)
	search_pill.add_child(search_lbl)

	# Активный чат: Администрация и Сисадмин
	var act_chat := PanelContainer.new()
	var ac_st := StyleBoxFlat.new()
	ac_st.bg_color = UiStyleScript.TG_SELECT
	ac_st.set_corner_radius_all(8)
	ac_st.set_content_margin_all(7)
	act_chat.add_theme_stylebox_override("panel", ac_st)
	sb_v.add_child(act_chat)

	var ac_h := HBoxContainer.new()
	ac_h.add_theme_constant_override("separation", 8)
	act_chat.add_child(ac_h)

	var av := PanelContainer.new()
	av.custom_minimum_size = Vector2(34.0, 34.0)
	var av_st := StyleBoxFlat.new()
	av_st.bg_color = UiStyleScript.TG_BLUE
	av_st.set_corner_radius_all(17)
	av.add_theme_stylebox_override("panel", av_st)
	ac_h.add_child(av)

	var avl := Label.new()
	avl.text = "АК"
	avl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	avl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	avl.add_theme_font_size_override("font_size", 11)
	avl.add_theme_color_override("font_color", Color.WHITE)
	av.add_child(avl)

	var ac_tx := VBoxContainer.new()
	ac_tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ac_tx.add_theme_constant_override("separation", 2)
	ac_h.add_child(ac_tx)

	var ac_name := Label.new()
	ac_name.text = "Администрация и ИТ"
	ac_name.add_theme_font_size_override("font_size", 12)
	ac_name.add_theme_color_override("font_color", Color.WHITE)
	ac_tx.add_child(ac_name)

	var ac_sub := Label.new()
	ac_sub.text = "Приказы и уведомления"
	ac_sub.clip_text = true
	ac_sub.add_theme_font_size_override("font_size", 10)
	ac_sub.add_theme_color_override("font_color", Color(0.84, 0.92, 1.0))
	ac_tx.add_child(ac_sub)

	for dummy in [
		["УЧ", Color(0.25, 0.52, 0.42), "Учебная часть", "Пара ПО-2409 по расписанию", "12:52", "2"],
		["КИ", Color(0.44, 0.35, 0.66), "Кафедра ИТ", "ЛР №23 · шаблоны готовы", "11:40", ""],
		["ПО", Color(0.58, 0.42, 0.24), "Куратор ПО-2409", "Проверяйте телефоны на входе", "09:15", "4"],
		["МК", Color(0.20, 0.48, 0.72), "МКП. Твой колледж", "Новости семестра", "08:50", "12"],
	]:
		var d_row := HBoxContainer.new()
		d_row.add_theme_constant_override("separation", 8)
		sb_v.add_child(d_row)

		var dav := PanelContainer.new()
		dav.custom_minimum_size = Vector2(30.0, 30.0)
		var dst := StyleBoxFlat.new()
		dst.bg_color = dummy[1]
		dst.set_corner_radius_all(15)
		dav.add_theme_stylebox_override("panel", dst)
		d_row.add_child(dav)

		var davl := Label.new()
		davl.text = dummy[0]
		davl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		davl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		davl.add_theme_font_size_override("font_size", 10)
		davl.add_theme_color_override("font_color", Color.WHITE)
		dav.add_child(davl)

		var dv := VBoxContainer.new()
		dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dv.add_theme_constant_override("separation", 1)
		d_row.add_child(dv)

		var d_top := HBoxContainer.new()
		dv.add_child(d_top)
		var dn := Label.new()
		dn.text = dummy[2]
		dn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dn.add_theme_font_size_override("font_size", 11)
		dn.add_theme_color_override("font_color", UiStyleScript.TG_TEXT)
		d_top.add_child(dn)

		var d_time := Label.new()
		d_time.text = dummy[4]
		d_time.add_theme_font_size_override("font_size", 9)
		d_time.add_theme_color_override("font_color", UiStyleScript.TG_MUTED)
		d_top.add_child(d_time)

		var d_bot := HBoxContainer.new()
		dv.add_child(d_bot)
		var dm := Label.new()
		dm.text = dummy[3]
		dm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dm.clip_text = true
		dm.add_theme_font_size_override("font_size", 10)
		dm.add_theme_color_override("font_color", UiStyleScript.TG_MUTED)
		d_bot.add_child(dm)

		if not str(dummy[5]).is_empty():
			var ub := PanelContainer.new()
			var ub_st := StyleBoxFlat.new()
			ub_st.bg_color = Color("#3e546a")
			ub_st.set_corner_radius_all(8)
			ub_st.content_margin_left = 5.0
			ub_st.content_margin_right = 5.0
			ub.add_theme_stylebox_override("panel", ub_st)
			var ul := Label.new()
			ul.text = str(dummy[5])
			ul.add_theme_font_size_override("font_size", 9)
			ul.add_theme_color_override("font_color", Color.WHITE)
			ub.add_child(ul)
			d_bot.add_child(ub)

	# Правая область переписки Telegram
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 0)
	split.add_child(right_col)

	var chat_head := PanelContainer.new()
	var ch_st := StyleBoxFlat.new()
	ch_st.bg_color = UiStyleScript.TG_SIDEBAR
	ch_st.border_color = UiStyleScript.TG_BORDER
	ch_st.border_width_bottom = 1
	ch_st.content_margin_left = 12.0
	ch_st.content_margin_right = 12.0
	ch_st.content_margin_top = 6.0
	ch_st.content_margin_bottom = 6.0
	chat_head.add_theme_stylebox_override("panel", ch_st)
	right_col.add_child(chat_head)

	var ch_v := VBoxContainer.new()
	ch_v.add_theme_constant_override("separation", 1)
	chat_head.add_child(ch_v)

	var ch_ttl := Label.new()
	ch_ttl.text = "Администрация и ИТ-служба"
	ch_ttl.add_theme_font_size_override("font_size", 13)
	ch_ttl.add_theme_color_override("font_color", UiStyleScript.TG_TEXT)
	ch_v.add_child(ch_ttl)

	var ch_sub := Label.new()
	ch_sub.text = "в сети · официальные уведомления"
	ch_sub.add_theme_font_size_override("font_size", 10)
	ch_sub.add_theme_color_override("font_color", UiStyleScript.TG_ONLINE)
	ch_v.add_child(ch_sub)

	var chat_bg_wrap := Control.new()
	chat_bg_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_bg_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chat_bg_wrap.clip_contents = true
	right_col.add_child(chat_bg_wrap)

	var tg_bg_tex := load("res://assets/ui/phone_wallpapers/wall_5.jpg") as Texture2D
	if tg_bg_tex != null:
		var tg_wp := TextureRect.new()
		tg_wp.texture = tg_bg_tex
		tg_wp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tg_wp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tg_wp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tg_wp.modulate = Color(0.18, 0.20, 0.24, 0.72)
		tg_wp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chat_bg_wrap.add_child(tg_wp)

	_tg_scroll = ScrollContainer.new()
	_tg_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tg_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	chat_bg_wrap.add_child(_tg_scroll)

	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.set("theme_override_constants/margin_left", 14)
	pad.set("theme_override_constants/margin_top", 10)
	pad.set("theme_override_constants/margin_right", 14)
	pad.set("theme_override_constants/margin_bottom", 10)
	_tg_scroll.add_child(pad)

	_tg_feed_box = VBoxContainer.new()
	_tg_feed_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tg_feed_box.add_theme_constant_override("separation", 8)
	pad.add_child(_tg_feed_box)

	var comp_bar := PanelContainer.new()
	var cb_st := StyleBoxFlat.new()
	cb_st.bg_color = UiStyleScript.TG_SIDEBAR
	cb_st.border_color = UiStyleScript.TG_BORDER
	cb_st.border_width_top = 1
	cb_st.content_margin_left = 10.0
	cb_st.content_margin_right = 10.0
	cb_st.content_margin_top = 6.0
	cb_st.content_margin_bottom = 6.0
	comp_bar.add_theme_stylebox_override("panel", cb_st)
	right_col.add_child(comp_bar)

	var comp_row := HBoxContainer.new()
	comp_row.add_theme_constant_override("separation", 8)
	comp_bar.add_child(comp_row)

	var clip_lbl := Label.new()
	clip_lbl.text = "📎"
	clip_lbl.add_theme_font_size_override("font_size", 14)
	clip_lbl.add_theme_color_override("font_color", UiStyleScript.TG_MUTED)
	comp_row.add_child(clip_lbl)

	_tg_reply_input = LineEdit.new()
	_tg_reply_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tg_reply_input.placeholder_text = "Написать сообщение..."
	_tg_reply_input.text_submitted.connect(func(_t: String) -> void: _on_tg_send_pressed())
	comp_row.add_child(_tg_reply_input)

	var emoji_lbl := Label.new()
	emoji_lbl.text = "☺"
	emoji_lbl.add_theme_font_size_override("font_size", 15)
	emoji_lbl.add_theme_color_override("font_color", UiStyleScript.TG_MUTED)
	comp_row.add_child(emoji_lbl)

	var send_b := Button.new()
	send_b.text = "Отправить"
	send_b.custom_minimum_size = Vector2(90.0, 28.0)
	UiStyleScript.style_button(send_b, UiStyleScript.TG_BLUE, Color("#40b8f5"), Color("#1e90d2"), Color(1, 1, 1, 0.14), Color.WHITE, 6, 10.0, 4.0, 0)
	send_b.pressed.connect(_on_tg_send_pressed)
	comp_row.add_child(send_b)

	_refresh_telegram_ui(false)


func _on_tg_send_pressed() -> void:
	if _tg_reply_input == null:
		return
	var txt := _tg_reply_input.text.strip_edges()
	if txt.is_empty():
		return
	_tg_reply_input.text = ""
	var d: Dictionary = SaveServiceScript.load_data()
	d = SaveServiceScript.append_telegram_message(d, "Вы", "", txt, "out_%d" % Time.get_ticks_msec())
	var prof: Dictionary = d.get("profile", {})
	var msgs: Array = prof.get("telegram_messages", [])
	if not msgs.is_empty() and msgs[msgs.size() - 1] is Dictionary:
		(msgs[msgs.size() - 1] as Dictionary)["unread"] = false
	SaveServiceScript.save_data(d)
	_refresh_telegram_ui(true)


func _refresh_telegram_ui(mark_read: bool = false) -> void:
	if _tg_feed_box == null:
		return
	var d: Dictionary = SaveServiceScript.load_data()
	if mark_read:
		d = SaveServiceScript.mark_telegram_all_read(d)
		SaveServiceScript.save_data(d)
	var prof: Dictionary = SaveServiceScript.get_profile(d)
	var msgs: Array = prof.get("telegram_messages", [])

	for ch in _tg_feed_box.get_children():
		ch.queue_free()

	for m_v in msgs:
		if not (m_v is Dictionary):
			continue
		var m: Dictionary = m_v
		var sender: String = str(m.get("sender", "Администрация"))
		var is_out: bool = sender == "Вы"

		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tg_feed_box.add_child(row)

		if is_out:
			var sp := Control.new()
			sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(sp)

		var bubble := PanelContainer.new()
		bubble.custom_minimum_size = Vector2(280.0, 0.0)
		var b_st := StyleBoxFlat.new()
		b_st.bg_color = UiStyleScript.TG_BUBBLE_OUT if is_out else UiStyleScript.TG_BUBBLE_IN
		b_st.set_corner_radius_all(10)
		b_st.content_margin_left = 10.0
		b_st.content_margin_right = 10.0
		b_st.content_margin_top = 7.0
		b_st.content_margin_bottom = 7.0
		bubble.add_theme_stylebox_override("panel", b_st)
		row.add_child(bubble)

		if not is_out:
			var sp2 := Control.new()
			sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(sp2)

		var bv := VBoxContainer.new()
		bv.add_theme_constant_override("separation", 3)
		bubble.add_child(bv)

		if not is_out:
			var s_lbl := Label.new()
			s_lbl.text = sender
			s_lbl.add_theme_font_size_override("font_size", 11)
			s_lbl.add_theme_color_override("font_color", UiStyleScript.TG_BLUE)
			bv.add_child(s_lbl)

		var title_s: String = str(m.get("title", ""))
		if not title_s.is_empty():
			var t_lbl := Label.new()
			t_lbl.text = title_s
			t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			t_lbl.add_theme_font_size_override("font_size", 12)
			t_lbl.add_theme_color_override("font_color", Color.WHITE)
			bv.add_child(t_lbl)

		var body_lbl := Label.new()
		body_lbl.text = str(m.get("body", ""))
		body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body_lbl.add_theme_font_size_override("font_size", 11)
		body_lbl.add_theme_color_override("font_color", UiStyleScript.TG_TEXT)
		bv.add_child(body_lbl)

		var tm_lbl := Label.new()
		tm_lbl.text = str(m.get("time", "08:30"))
		tm_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tm_lbl.add_theme_font_size_override("font_size", 9)
		tm_lbl.add_theme_color_override("font_color", UiStyleScript.TG_MUTED)
		bv.add_child(tm_lbl)

	_refresh_desktop_unlocks()
	if _tg_scroll != null:
		(_tg_scroll as ScrollContainer).set_deferred("scroll_vertical", 99999)


func _setup_shop_ui() -> void:
	var body := _build_desktop_win_chrome(
		_shop_win,
		Color("#111318"),
		Color("#282c36"),
		"Store · Магазин программ и инструментов",
		Color("#181b22"),
		"res://assets/ui/icons/shop.png"
	)

	var shop_split := HBoxContainer.new()
	shop_split.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shop_split.add_theme_constant_override("separation", 0)
	body.add_child(shop_split)

	var shop_nav := PanelContainer.new()
	shop_nav.custom_minimum_size = Vector2(142.0, 0.0)
	var sn_st := StyleBoxFlat.new()
	sn_st.bg_color = Color("#161920")
	sn_st.border_color = Color("#262a34")
	sn_st.border_width_right = 1
	sn_st.set_content_margin_all(10)
	shop_nav.add_theme_stylebox_override("panel", sn_st)
	shop_split.add_child(shop_nav)

	var sn_v := VBoxContainer.new()
	sn_v.add_theme_constant_override("separation", 6)
	shop_nav.add_child(sn_v)

	var sn_hdr := Label.new()
	sn_hdr.text = "КАТАЛОГ"
	sn_hdr.add_theme_font_size_override("font_size", 10)
	sn_hdr.add_theme_color_override("font_color", Color("#7d8590"))
	sn_v.add_child(sn_hdr)

	for s_cat in [
		["★ Витрина", true],
		["🎮 Мини-игры", false],
		["🛡 Инструменты", false],
		["📦 Библиотека", false],
	]:
		var cp := PanelContainer.new()
		var cp_st := StyleBoxFlat.new()
		cp_st.bg_color = Color("#242a35") if bool(s_cat[1]) else Color(0, 0, 0, 0)
		cp_st.set_corner_radius_all(6)
		cp_st.content_margin_left = 8.0
		cp_st.content_margin_right = 8.0
		cp_st.content_margin_top = 5.0
		cp_st.content_margin_bottom = 5.0
		cp.add_theme_stylebox_override("panel", cp_st)
		var cl := Label.new()
		cl.text = str(s_cat[0])
		cl.add_theme_font_size_override("font_size", 11)
		cl.add_theme_color_override("font_color", Color.WHITE if bool(s_cat[1]) else Color("#9aa4b2"))
		cp.add_child(cl)
		sn_v.add_child(cp)

	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.set("theme_override_constants/margin_left", 14)
	pad.set("theme_override_constants/margin_top", 10)
	pad.set("theme_override_constants/margin_right", 14)
	pad.set("theme_override_constants/margin_bottom", 10)
	shop_split.add_child(pad)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	pad.add_child(vbox)

	var banner := PanelContainer.new()
	var ban_st := UiStyleScript.make_panel(Color("#1e2734"), Color("#388bfd"), 8, 1, 0, 10.0, 6.0)
	banner.add_theme_stylebox_override("panel", ban_st)
	vbox.add_child(banner)

	var ban_v := VBoxContainer.new()
	ban_v.add_theme_constant_override("separation", 2)
	banner.add_child(ban_v)

	_shop_status_lbl = Label.new()
	_shop_status_lbl.add_theme_font_size_override("font_size", 12)
	ban_v.add_child(_shop_status_lbl)

	_shop_diffs_lbl = Label.new()
	_shop_diffs_lbl.add_theme_font_size_override("font_size", 11)
	_shop_diffs_lbl.add_theme_color_override("font_color", Color("#9db1c8"))
	ban_v.add_child(_shop_diffs_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	var cards_box := VBoxContainer.new()
	cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_box.add_theme_constant_override("separation", 8)
	scroll.add_child(cards_box)

	var bonus_defs := [
		{"id": "fishing_game", "icon": "res://assets/ui/icons/fishing.png", "accent": Color("#2b7de9")},
		{"id": "phone_box_access", "icon": "res://assets/ui/icons/shop.png", "accent": Color("#2ea043")},
		{"id": "veyon_access", "icon": "res://assets/ui/icons/veyon.svg", "accent": Color("#238636")},
	]
	for bdef in bonus_defs:
		var bid: String = str(bdef["id"])
		var cfg: Dictionary = ScoringServiceScript.UPGRADES.get(bid, {})

		var card := PanelContainer.new()
		var c_st := UiStyleScript.make_panel(Color("#21262d"), Color("#30363d"), 8, 1, 0, 10.0, 8.0)
		card.add_theme_stylebox_override("panel", c_st)
		cards_box.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var ic := TextureRect.new()
		ic.texture = load(str(bdef["icon"])) as Texture2D
		ic.custom_minimum_size = Vector2(36.0, 36.0)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(ic)

		var txt_v := VBoxContainer.new()
		txt_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt_v.add_theme_constant_override("separation", 2)
		row.add_child(txt_v)

		var t_lbl := Label.new()
		t_lbl.text = "%s  ·  Награда за: %s" % [str(cfg.get("title", bid)), str(cfg.get("difficulty_label", ""))]
		t_lbl.add_theme_font_size_override("font_size", 13)
		t_lbl.add_theme_color_override("font_color", Color.WHITE)
		txt_v.add_child(t_lbl)

		var d_lbl := Label.new()
		d_lbl.text = str(cfg.get("desc", ""))
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_lbl.add_theme_font_size_override("font_size", 11)
		d_lbl.add_theme_color_override("font_color", Color("#9db1c8"))
		txt_v.add_child(d_lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(142.0, 34.0)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.pressed.connect(_on_shop_claim_pressed.bind(bid))
		row.add_child(btn)
		_shop_cards[bid] = {"btn": btn, "accent": bdef["accent"]}

	_refresh_shop_ui()


func _refresh_shop_ui() -> void:
	if _shop_status_lbl == null:
		return
	var d: Dictionary = SaveServiceScript.load_data()
	var can_buy_now: bool = not _lesson_started
	if can_buy_now:
		_shop_status_lbl.text = "Доступно сейчас! Получите открытые бонусы до нажатия «Начать урок» в Excel."
		_shop_status_lbl.add_theme_color_override("font_color", Color("#56d364"))
	else:
		_shop_status_lbl.text = "Урок уже запущен! Получение бонусов будет доступно перед следующей парой."
		_shop_status_lbl.add_theme_color_override("font_color", Color("#f0b44b"))

	var t_ok: bool = ScoringServiceScript.has_completed_difficulty(d, "tutorial")
	var c_ok: bool = ScoringServiceScript.has_completed_difficulty(d, "calm")
	var n_ok: bool = ScoringServiceScript.has_completed_difficulty(d, "normal")
	var h_ok: bool = ScoringServiceScript.has_completed_difficulty(d, "hard")
	if _shop_diffs_lbl != null:
		_shop_diffs_lbl.text = "Прогресс:  Обучение [%s]   Спокойно [%s]   Обычно [%s]   Жёстко [%s]" % [
			"✓" if t_ok else "нет",
			"✓" if c_ok else "нет",
			"✓" if n_ok else "нет",
			"✓" if h_ok else "нет",
		]

	for bid in _shop_cards:
		var info: Dictionary = _shop_cards[bid]
		var btn := info["btn"] as Button
		var accent: Color = info["accent"]
		var owned: bool = ScoringServiceScript.has_upgrade(d, bid)
		var cfg: Dictionary = ScoringServiceScript.UPGRADES.get(bid, {})
		var req_d: String = str(cfg.get("required_difficulty", ""))
		var diff_ok: bool = req_d.is_empty() or ScoringServiceScript.has_completed_difficulty(d, req_d)
		if owned:
			btn.text = "Получено ✓"
			btn.disabled = true
			UiStyleScript.style_button(btn, Color("#21262d"), Color("#21262d"), Color("#21262d"), Color("#30363d"), Color("#56d364"), 6, 10.0, 5.0, 1)
		elif not diff_ok:
			btn.text = "Пройдите обучение" if req_d == "tutorial" else "Нужна победа"
			btn.disabled = true
			UiStyleScript.style_button(btn, Color("#21262d"), Color("#21262d"), Color("#21262d"), Color("#30363d"), Color("#8b949e"), 6, 10.0, 5.0, 1)
		elif not can_buy_now:
			btn.text = "До урока"
			btn.disabled = true
			UiStyleScript.style_button(btn, Color("#21262d"), Color("#21262d"), Color("#21262d"), Color("#30363d"), Color("#f0b44b"), 6, 10.0, 5.0, 1)
		else:
			btn.text = "Получить"
			btn.disabled = false
			UiStyleScript.style_button(btn, accent, accent.lightened(0.14), accent.darkened(0.14), Color(1, 1, 1, 0.2), Color.WHITE, 6, 10.0, 5.0, 1)


func _on_shop_claim_pressed(bonus_id: String) -> void:
	if _lesson_started:
		return
	var d: Dictionary = SaveServiceScript.load_data()
	var res: Dictionary = ScoringServiceScript.claim_shop_bonus(d, bonus_id)
	var fb := get_tree().get_first_node_in_group("action_feedback")
	if bool(res.get("ok", false)):
		var new_data: Dictionary = res.get("data", d)
		SaveServiceScript.save_data(new_data)
		_refresh_shop_ui()
		_refresh_telegram_ui(false)
		_refresh_desktop_unlocks()
		var session := get_tree().get_first_node_in_group("game_session")
		if session != null and session.has_method("refresh_phone_box_access"):
			session.refresh_phone_box_access()
		_refresh_google_state()
		if fb != null and fb.has_method("show_toast"):
			var cfg: Dictionary = ScoringServiceScript.UPGRADES.get(bonus_id, {})
			fb.show_toast("Получено: %s! Проверьте новое сообщение в Telegram." % str(cfg.get("title", bonus_id)), "good", 3.4)
	elif fb != null and fb.has_method("show_toast"):
		fb.show_toast(str(res.get("reason", "Недоступно")), "warn", 2.8)


func _setup_fishing_ui() -> void:
	var body := _build_desktop_win_chrome(
		_fishing_win,
		Color("#0f1924"),
		Color("#25415c"),
		"Рыбалка 2D · Тихое озеро",
		Color("#172638"),
		"res://assets/ui/icons/fishing.png"
	)
	var pad := MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.set("theme_override_constants/margin_left", 8)
	pad.set("theme_override_constants/margin_top", 6)
	pad.set("theme_override_constants/margin_right", 8)
	pad.set("theme_override_constants/margin_bottom", 6)
	body.add_child(pad)

	_fishing_game = FishingMinigameScript.new()
	_fishing_game.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fishing_game.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.add_child(_fishing_game)


func _refresh_desktop_unlocks() -> void:
	var d: Dictionary = SaveServiceScript.load_data()
	var has_fish: bool = ScoringServiceScript.has_upgrade(d, "fishing_game")
	var sc_fish := _shortcut_boxes.get("fishing") as Control
	if sc_fish != null:
		sc_fish.visible = has_fish
	var tab_fish := tabs.get("fishing") as Control
	if tab_fish != null:
		tab_fish.visible = has_fish
	if _start_fishing_btn != null:
		_start_fishing_btn.visible = has_fish

	var prof: Dictionary = SaveServiceScript.get_profile(d)
	var unread_cnt: int = 0
	for m in (prof.get("telegram_messages", []) as Array):
		if m is Dictionary and bool((m as Dictionary).get("unread", false)):
			unread_cnt += 1
	if _tg_badge != null:
		_tg_badge.visible = unread_cnt > 0
		if _tg_badge_lbl != null:
			_tg_badge_lbl.text = str(mini(unread_cnt, 9))
