extends Control

## Veyon Master: сетка 5x3 на 15 экранов без скролла, отображающая
## те же живые экраны Visual Studio, что и 3D-мониторы учеников в кабинете.

signal screenshot_to_gpt(place: String, student_name: String, tex: Texture2D)

const STUDENTS: Array[Dictionary] = [
	{"place": "T1", "name": "Аня К."},
	{"place": "T3", "name": "Марк Т."},
	{"place": "L1", "name": "Лиза В."},
	{"place": "L2", "name": "Дима С."},
	{"place": "L3", "name": "Настя Р."},
	{"place": "L4", "name": "Артём Ж."},
	{"place": "R1", "name": "Соня Л."},
	{"place": "R2", "name": "Кирилл П."},
	{"place": "R3", "name": "Вера М."},
	{"place": "R4", "name": "Егор Н."},
	{"place": "C1", "name": "Полина Г."},
	{"place": "C2", "name": "Тимур А."},
	{"place": "C3", "name": "Даша Ф."},
	{"place": "C4", "name": "Максим И."},
	{"place": "C5", "name": "Оля Ш."},
]

const COL_TOOLBAR := Color(0.88, 0.89, 0.90)
const COL_BG := Color(0.94, 0.94, 0.95)
const COL_CARD := Color(1.0, 1.0, 1.0)
const COL_BORDER := Color(0.72, 0.74, 0.76)
const COL_ACCENT := Color(0.0, 0.47, 0.84)
const COL_TEXT := Color(0.12, 0.12, 0.14)

var _selected_idx: int = 0
var _single_view: bool = false
var _blocked: Dictionary = {}

var _cards: Array[PanelContainer] = []
var _card_textures: Array[TextureRect] = []
var _textures_bound: bool = false

var _grid_wrap: Control = null
var _single_wrap: PanelContainer = null
var _single_title: Label = null
var _single_tex: TextureRect = null

var _btn_monitor: Button = null
var _btn_view: Button = null
var _btn_lock: Button = null
var _btn_shot: Button = null
var _status_lbl: Label = null


func _ready() -> void:
	for child in get_children():
		child.queue_free()

	_build_ui()
	_bind_sim_textures.call_deferred()
	_refresh_selection()


func _process(_delta: float) -> void:
	if not _textures_bound:
		_bind_sim_textures()


func _get_screens_sim() -> Node:
	return get_tree().get_first_node_in_group("student_screens_sim")


func _bind_sim_textures() -> void:
	var sim := _get_screens_sim()
	if sim == null or not sim.has_method("get_screen_texture"):
		return

	var all_ready := true
	for i in range(STUDENTS.size()):
		var place: String = STUDENTS[i]["place"]
		var tex: Texture2D = sim.get_screen_texture(place)
		if tex != null:
			_card_textures[i].texture = tex
		else:
			all_ready = false

	_textures_bound = all_ready
	_refresh_selection()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = COL_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var toolbar_bg := Panel.new()
	toolbar_bg.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	toolbar_bg.offset_bottom = 38.0
	var tb_st := StyleBoxFlat.new()
	tb_st.bg_color = COL_TOOLBAR
	tb_st.border_color = COL_BORDER
	tb_st.border_width_bottom = 1
	toolbar_bg.add_theme_stylebox_override("panel", tb_st)
	add_child(toolbar_bg)

	var hbox := HBoxContainer.new()
	hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hbox.offset_left = 8.0
	hbox.offset_right = -8.0
	hbox.offset_top = 4.0
	hbox.offset_bottom = -4.0
	hbox.add_theme_constant_override("separation", 6)
	toolbar_bg.add_child(hbox)

	_btn_monitor = _make_tool_btn("Мониторинг")
	_btn_monitor.pressed.connect(_on_monitor_pressed)
	hbox.add_child(_btn_monitor)

	_btn_view = _make_tool_btn("Удалённый просмотр")
	_btn_view.pressed.connect(_on_view_pressed)
	hbox.add_child(_btn_view)

	_btn_lock = _make_tool_btn("Заблокировать")
	_btn_lock.pressed.connect(_on_lock_pressed)
	hbox.add_child(_btn_lock)

	_btn_shot = _make_tool_btn("Скрин → в GPT")
	_btn_shot.pressed.connect(_on_shot_pressed)
	hbox.add_child(_btn_shot)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(spacer)

	_status_lbl = Label.new()
	_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_font_size_override("font_size", 11)
	_status_lbl.add_theme_color_override("font_color", COL_TEXT)
	hbox.add_child(_status_lbl)

	_grid_wrap = Control.new()
	_grid_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_grid_wrap.offset_left = 6.0
	_grid_wrap.offset_top = 44.0
	_grid_wrap.offset_right = -6.0
	_grid_wrap.offset_bottom = -6.0
	add_child(_grid_wrap)

	var grid := GridContainer.new()
	grid.columns = 5
	grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	_grid_wrap.add_child(grid)

	for i in range(STUDENTS.size()):
		var card := _make_student_card(i)
		grid.add_child(card)
		_cards.append(card)

	_single_wrap = PanelContainer.new()
	_single_wrap.visible = false
	_single_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_single_wrap.offset_left = 10.0
	_single_wrap.offset_top = 46.0
	_single_wrap.offset_right = -10.0
	_single_wrap.offset_bottom = -10.0
	var sw_st := StyleBoxFlat.new()
	sw_st.bg_color = COL_CARD
	sw_st.border_color = COL_ACCENT
	sw_st.set_border_width_all(2)
	_single_wrap.add_theme_stylebox_override("panel", sw_st)
	add_child(_single_wrap)

	var svbox := VBoxContainer.new()
	svbox.add_theme_constant_override("separation", 4)
	_single_wrap.add_child(svbox)

	_single_title = Label.new()
	_single_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_single_title.add_theme_font_size_override("font_size", 13)
	_single_title.add_theme_color_override("font_color", COL_TEXT)
	svbox.add_child(_single_title)

	_single_tex = TextureRect.new()
	_single_tex.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_single_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_single_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	svbox.add_child(_single_tex)


func _make_tool_btn(title: String) -> Button:
	var btn := Button.new()
	btn.text = title
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_color_override("font_color", COL_TEXT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)

	var norm := StyleBoxFlat.new()
	norm.bg_color = COL_CARD
	norm.border_color = COL_BORDER
	norm.set_border_width_all(1)
	norm.set_corner_radius_all(3)
	norm.content_margin_left = 10.0
	norm.content_margin_right = 10.0

	var hov := norm.duplicate() as StyleBoxFlat
	hov.bg_color = COL_ACCENT
	hov.border_color = COL_ACCENT

	btn.add_theme_stylebox_override("normal", norm)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov)
	return btn


func _make_student_card(idx: int) -> PanelContainer:
	var info := STUDENTS[idx]
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.gui_input.connect(_on_card_gui_input.bind(idx))

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 2)
	card.add_child(vbox)

	var header := Label.new()
	header.text = "%s · %s" % [info["place"], info["name"]]
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_font_size_override("font_size", 11)
	header.add_theme_color_override("font_color", COL_TEXT)
	vbox.add_child(header)

	var tex_rect := TextureRect.new()
	tex_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(tex_rect)
	_card_textures.append(tex_rect)

	return card


func _on_card_gui_input(event: InputEvent, idx: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_selected_idx = idx
		_refresh_selection()
		if event.double_click:
			_on_view_pressed()
		accept_event()


func _refresh_selection() -> void:
	var info := STUDENTS[_selected_idx]
	var place: String = info["place"]
	var is_locked: bool = _blocked.get(place, false)

	for i in range(_cards.size()):
		var st := StyleBoxFlat.new()
		st.bg_color = COL_CARD
		if i == _selected_idx:
			st.border_color = COL_ACCENT
			st.set_border_width_all(2)
		else:
			st.border_color = COL_BORDER
			st.set_border_width_all(1)
		_cards[i].add_theme_stylebox_override("panel", st)

	_btn_lock.text = "Разблокировать" if is_locked else "Заблокировать"
	_status_lbl.text = "Выбран: %s (%s)" % [info["name"], place]

	if _single_view:
		_single_title.text = "Удалённый просмотр — %s (%s)" % [info["name"], place]
		_single_tex.texture = _card_textures[_selected_idx].texture


func _on_monitor_pressed() -> void:
	_single_view = false
	_grid_wrap.visible = true
	_single_wrap.visible = false
	_refresh_selection()


func _on_view_pressed() -> void:
	_single_view = true
	_grid_wrap.visible = false
	_single_wrap.visible = true
	_refresh_selection()


func _on_lock_pressed() -> void:
	var place: String = STUDENTS[_selected_idx]["place"]
	var next_state := not bool(_blocked.get(place, false))
	_blocked[place] = next_state

	var sim := _get_screens_sim()
	if sim != null and sim.has_method("set_locked"):
		sim.set_locked(place, next_state)

	_refresh_selection()


func _on_shot_pressed() -> void:
	var info := STUDENTS[_selected_idx]
	var place: String = info["place"]
	var student_name: String = info["name"]
	var live_tex: Texture2D = _card_textures[_selected_idx].texture
	var snapshot: Texture2D = live_tex

	if live_tex != null:
		var img := live_tex.get_image()
		if img != null and not img.is_empty():
			snapshot = ImageTexture.create_from_image(img)

	screenshot_to_gpt.emit(place, student_name, snapshot)


func is_place_blocked(place: String) -> bool:
	return bool(_blocked.get(place, false))
