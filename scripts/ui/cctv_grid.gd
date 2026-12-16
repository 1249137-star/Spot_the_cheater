extends Control

## Veyon Master: сетка 5x3 на 15 экранов без скролла, отображающая
## те же живые экраны Visual Studio, что и 3D-мониторы учеников в кабинете.

signal screenshot_to_gpt(place: String, student_name: String, tex: Texture2D)

const StudentRegistry = preload("res://scripts/students/student_registry.gd")
const StudentStateScript = preload("res://scripts/students/student_state.gd")
const UiStyleScript = preload("res://scripts/ui/ui_style.gd")

var STUDENTS: Array[Dictionary] = []

const COL_TOOLBAR := Color("#f0f0f0")
const COL_BG := Color("#ffffff")
const COL_CARD := Color("#ffffff")
const COL_BEZEL := Color("#1f2937")
const COL_BORDER := Color("#d0d7de")
const COL_ACCENT := Color("#0078d4")
const COL_ACCENT_SOFT := Color("#cce8ff")
const COL_TEXT := Color("#24292f")

var _selected_idx: int = 0
var _single_view: bool = false

var _cards: Array[PanelContainer] = []
var _card_labels: Array[Label] = []
var _card_textures: Array[TextureRect] = []
var _textures_bound: bool = false

var _grid_wrap: Control = null
var _single_wrap: PanelContainer = null
var _single_title: Label = null
var _single_tex: TextureRect = null

var _btn_monitor: Button = null
var _btn_view: Button = null
var _btn_shot: Button = null
var _btn_answer_gpt: Button = null
var _status_lbl: Label = null
var _outage_panel: Panel = null
var _outage_lbl: Label = null
var _cooldown_active: bool = false
var _cooldown_sec: float = 0.0
var _locked_by_upgrade: bool = false


# --- Жизненный цикл и статусы ---
func _ready() -> void:
	STUDENTS = StudentRegistry.all()
	for child in get_children():
		child.queue_free()

	_build_ui()
	_bind_sim_textures.call_deferred()
	_refresh_selection()


func _process(_delta: float) -> void:
	if not _textures_bound:
		_bind_sim_textures()
	_refresh_question_indicators()
	_refresh_overlay_panel()


## Показывает или скрывает плашку блокировки Veyon (нет доступа).
func set_locked_status(locked: bool) -> void:
	_locked_by_upgrade = locked
	_refresh_overlay_panel()


## Показывает оставшееся время кулдауна Veyon.
func set_cooldown_status(_active: bool, _seconds_left: float = 0.0) -> void:
	_cooldown_active = false
	_cooldown_sec = 0.0
	_refresh_overlay_panel()


func _refresh_overlay_panel() -> void:
	if _outage_panel == null:
		return
	if _locked_by_upgrade:
		_outage_panel.visible = true
		if _outage_lbl != null:
			_outage_lbl.text = "VEYON MASTER НЕ УСТАНОВЛЕН\nПройдите пару на сложности «Жёстко» и получите доступ в Магазине на ПК!\nПока ловите нарушителей, обходя аудиторию лично."
	else:
		_outage_panel.visible = false


# --- Привязка экранов учеников ---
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


# --- Сборка сетки 5x3 ---
func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = COL_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var toolbar_bg := Panel.new()
	toolbar_bg.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	toolbar_bg.offset_bottom = 42.0
	var tb_st := StyleBoxFlat.new()
	tb_st.bg_color = COL_TOOLBAR
	tb_st.border_color = COL_BORDER
	tb_st.border_width_bottom = 1
	toolbar_bg.add_theme_stylebox_override("panel", tb_st)
	add_child(toolbar_bg)

	var hbox := HBoxContainer.new()
	hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hbox.offset_left = 10.0
	hbox.offset_right = -10.0
	hbox.offset_top = 5.0
	hbox.offset_bottom = -5.0
	hbox.add_theme_constant_override("separation", 8)
	toolbar_bg.add_child(hbox)

	_btn_monitor = _make_tool_btn("Мониторинг")
	_btn_monitor.pressed.connect(_on_monitor_pressed)
	hbox.add_child(_btn_monitor)

	_btn_view = _make_tool_btn("Удалённый просмотр")
	_btn_view.pressed.connect(_on_view_pressed)
	hbox.add_child(_btn_view)

	_btn_shot = _make_tool_btn("Скрин -> в GPT")
	var cam_tex := load("res://assets/ui/icons/camera.svg") as Texture2D
	if cam_tex != null:
		_btn_shot.icon = cam_tex
		_btn_shot.expand_icon = true
	UiStyleScript.style_button(_btn_shot, Color("#0078d4"), Color("#1a88e0"), Color("#005a9e"), Color(1, 1, 1, 0.2), Color.WHITE, 6, 12.0, 4.0, 2)
	_btn_shot.pressed.connect(_on_shot_pressed)
	hbox.add_child(_btn_shot)

	_btn_answer_gpt = _make_tool_btn("Помощь [E] в классе")
	_btn_answer_gpt.visible = false
	_btn_answer_gpt.disabled = true
	_btn_answer_gpt.pressed.connect(_on_answer_gpt_pressed)
	hbox.add_child(_btn_answer_gpt)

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

	_outage_panel = Panel.new()
	_outage_panel.name = "NetworkOutagePanel"
	_outage_panel.visible = false
	_outage_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_outage_panel.offset_top = 42.0
	var out_st := StyleBoxFlat.new()
	out_st.bg_color = Color(0.11, 0.12, 0.15, 0.96)
	out_st.border_color = Color(0.75, 0.25, 0.25, 0.90)
	out_st.set_border_width_all(2)
	_outage_panel.add_theme_stylebox_override("panel", out_st)
	add_child(_outage_panel)

	_outage_lbl = Label.new()
	_outage_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_outage_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_outage_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_outage_lbl.text = "СБОЙ СЕТИ · НЕТ СИГНАЛА VEYON\nПроверьте аудиторию лично"
	_outage_lbl.add_theme_font_size_override("font_size", 18)
	_outage_lbl.add_theme_color_override("font_color", Color(0.95, 0.80, 0.78))
	_outage_panel.add_child(_outage_lbl)


# --- Строка ученика и действия ---
func _make_tool_btn(title: String) -> Button:
	var btn := Button.new()
	btn.text = title
	btn.add_theme_font_size_override("font_size", 12)
	UiStyleScript.style_button(btn, Color("#ffffff"), Color("#e8f3fc"), COL_ACCENT_SOFT, COL_BORDER, COL_TEXT, 6, 12.0, 4.0, 0)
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
	vbox.add_theme_constant_override("separation", 4)
	card.add_child(vbox)

	var bezel := PanelContainer.new()
	bezel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bezel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bz_st := UiStyleScript.make_panel(COL_BEZEL, Color("#374151"), 5, 1, 4, 3.0, 3.0)
	bezel.add_theme_stylebox_override("panel", bz_st)
	vbox.add_child(bezel)

	var tex_rect := TextureRect.new()
	tex_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bezel.add_child(tex_rect)
	_card_textures.append(tex_rect)

	var header := Label.new()
	header.text = "%s · %s" % [info["place"], info["name"]]
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_font_size_override("font_size", 11)
	header.add_theme_color_override("font_color", COL_TEXT)
	vbox.add_child(header)
	_card_labels.append(header)

	return card
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(tex_rect)
	_card_textures.append(tex_rect)

	return card


# --- Выбор и обновление карточек ---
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

	for i in range(_cards.size()):
		var st := UiStyleScript.make_panel(
			COL_ACCENT_SOFT if i == _selected_idx else COL_CARD,
			COL_ACCENT if i == _selected_idx else COL_BORDER,
			8,
			2 if i == _selected_idx else 1,
			4 if i == _selected_idx else 2,
			5.0,
			5.0
		)
		_cards[i].add_theme_stylebox_override("panel", st)

	if _btn_monitor != null and _btn_view != null:
		UiStyleScript.style_button(_btn_monitor, COL_CARD if _single_view else COL_ACCENT_SOFT, Color("#e8f3fc"), COL_ACCENT_SOFT, COL_BORDER if _single_view else COL_ACCENT, COL_TEXT, 6, 12.0, 4.0, 0)
		UiStyleScript.style_button(_btn_view, COL_ACCENT_SOFT if _single_view else COL_CARD, Color("#e8f3fc"), COL_ACCENT_SOFT, COL_ACCENT if _single_view else COL_BORDER, COL_TEXT, 6, 12.0, 4.0, 0)

	_status_lbl.text = "Выбран: %s (%s)" % [info["name"], place]

	if _single_view:
		_single_title.text = "Удалённый просмотр · %s (%s)" % [info["name"], place]
		_single_tex.texture = _card_textures[_selected_idx].texture
	_refresh_question_indicators()


func _refresh_question_indicators() -> void:
	var manager := get_tree().get_first_node_in_group("student_manager") if is_inside_tree() else null
	var sel_has_q: bool = false
	for i in range(mini(_card_labels.size(), STUDENTS.size())):
		var info: Dictionary = STUDENTS[i]
		var pl: String = str(info["place"])
		var st = manager.by_place(pl) if manager != null else null
		var has_q: bool = st != null and int(st.state) == StudentStateScript.State.QUESTION
		var lbl: Label = _card_labels[i]
		if has_q:
			lbl.text = "[?] %s · %s" % [pl, info["name"]]
			lbl.add_theme_color_override("font_color", Color(0.84, 0.36, 0.02))
			if i == _selected_idx:
				sel_has_q = true
		else:
			lbl.text = "%s · %s" % [pl, info["name"]]
			lbl.add_theme_color_override("font_color", COL_TEXT)
	if _btn_answer_gpt != null:
		_btn_answer_gpt.disabled = not sel_has_q


func _on_answer_gpt_pressed() -> void:
	var info: Dictionary = STUDENTS[_selected_idx]
	var place: String = str(info["place"])
	var session := get_tree().get_first_node_in_group("game_session")
	if session != null and session.has_method("answer_student_question_via_gpt"):
		session.answer_student_question_via_gpt(place)
		_refresh_question_indicators()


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
