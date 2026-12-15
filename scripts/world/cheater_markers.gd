class_name CheaterMarkers
extends Node3D

## Показывает над партами учеников заметные 3D-индикаторы:
## - красный маркер для пойманных через Veyon, пока не выдан доп. вариант;
## - комикс-облачко с телефоном, когда ученик списывает со второго телефона;
## - комикс-облачко Zzz, когда ученик спит на парте.

const StudentStateScript = preload("res://scripts/students/student_state.gd")
const SaveServiceScript = preload("res://scripts/core/save_service.gd")

var _labels: Dictionary = {}
var _tell_markers: Dictionary = {}
var _phone_bubbles: Dictionary = {}
var _sleep_bubbles: Dictionary = {}
var _question_bubbles: Dictionary = {}
var _base_y: Dictionary = {}
var _t: float = 0.0
var _highlight_tells: bool = true
var _colorblind_mode: bool = false
var _phone_tex: Texture2D = null
var _zzz_tex: Texture2D = null
var _question_tex: Texture2D = null


func _ready() -> void:
	add_to_group("cheater_markers")
	var save_data: Dictionary = SaveServiceScript.load_data()
	_highlight_tells = bool(SaveServiceScript.get_setting(save_data, "highlight_tells", true))
	_colorblind_mode = bool(SaveServiceScript.get_setting(save_data, "colorblind_mode", false))
	_phone_tex = _build_phone_bubble_tex()
	_zzz_tex = _build_zzz_bubble_tex()
	_question_tex = _build_question_bubble_tex()
	var bus := get_node_or_null("/root/Bus")
	if bus != null:
		if bus.has_signal("evidence_added"):
			bus.evidence_added.connect(_on_bus_event)
		if bus.has_signal("variant_changed"):
			bus.variant_changed.connect(_on_bus_event_str)
		if bus.has_signal("sanction_applied"):
			bus.sanction_applied.connect(_on_sanction_event)
		if bus.has_signal("setting_changed"):
			bus.setting_changed.connect(_on_setting_changed)
	_setup_labels.call_deferred()


func refresh_accessibility_settings(highlight: bool, colorblind: bool) -> void:
	_highlight_tells = highlight
	_colorblind_mode = colorblind


func _on_setting_changed(key: String, value: Variant) -> void:
	if key == "highlight_tells":
		_highlight_tells = bool(value)
	elif key == "colorblind_mode":
		_colorblind_mode = bool(value)


func _process(delta: float) -> void:
	_t += delta
	var pulse: float = 0.78 + 0.22 * sin(_t * 4.5)
	var manager := get_tree().get_first_node_in_group("student_manager")
	var session := get_tree().get_first_node_in_group("game_session")
	var show_live: bool = session != null and bool(session.get("lesson_started")) and not bool(session.get("finished"))

	for place in _labels:
		var lbl: Label3D = _labels[place]
		if lbl.visible:
			if _colorblind_mode:
				lbl.modulate = Color(1.0, 0.70, 0.10, pulse)
			else:
				lbl.modulate = Color(1.0, 0.34, 0.22, pulse)

		var st = manager.by_place(str(place)) if manager != null else null
		var base_pos: Vector3 = _base_y.get(place, Vector3.ZERO)
		var tell_lbl := _tell_markers.get(place) as Label3D
		if tell_lbl != null:
			var st_val: int = int(st.state) if st != null else -1
			var is_tell: bool = show_live and _highlight_tells and st != null and st_val in [
				StudentStateScript.State.CHEAT_GPT,
				StudentStateScript.State.CHEAT_SEARCH,
				StudentStateScript.State.CHEAT_CLASSROOM,
			]
			tell_lbl.visible = is_tell
			if is_tell:
				if st_val == StudentStateScript.State.CHEAT_GPT:
					tell_lbl.text = "⚠ ИИ на экране"
				elif st_val == StudentStateScript.State.CHEAT_SEARCH:
					tell_lbl.text = "🔍 Гуглит ответ"
				else:
					tell_lbl.text = "📋 Списывает файл"
				tell_lbl.modulate = Color(0.25, 0.88, 1.0, pulse) if _colorblind_mode else Color(1.0, 0.84, 0.24, pulse)
		var ph_sp := _phone_bubbles.get(place) as Sprite3D
		if ph_sp != null:
			var is_ph: bool = show_live and st != null and int(st.state) == StudentStateScript.State.CHEAT_PHONE
			ph_sp.visible = is_ph
			if is_ph:
				ph_sp.global_position = base_pos + Vector3(0.0, 1.38 + sin(_t * 3.8) * 0.04, 0.0)

		var sl_sp := _sleep_bubbles.get(place) as Sprite3D
		if sl_sp != null:
			var is_sl: bool = show_live and st != null and int(st.state) == StudentStateScript.State.SLEEP
			sl_sp.visible = is_sl
			if is_sl:
				sl_sp.global_position = base_pos + Vector3(0.0, 1.34 + sin(_t * 2.2) * 0.05, 0.0)

		var q_sp := _question_bubbles.get(place) as Sprite3D
		if q_sp != null:
			var is_q: bool = show_live and st != null and int(st.state) == StudentStateScript.State.QUESTION
			q_sp.visible = is_q
			if is_q:
				q_sp.global_position = base_pos + Vector3(0.0, 1.44 + sin(_t * 4.2) * 0.05, 0.0)


func _setup_labels() -> void:
	var manager := get_tree().get_first_node_in_group("student_manager")
	var scene_root: Node = get_tree().current_scene
	if scene_root == null:
		scene_root = get_parent()
	var classroom: Node3D = null
	if scene_root != null:
		classroom = scene_root.find_child("Classroom", true, false) as Node3D
	if manager == null or classroom == null:
		return

	for st in manager.students:
		var place: String = str(st.place)
		var desk := classroom.find_child("DeskTop_" + place, true, false) as Node3D
		if desk == null:
			continue
		_base_y[place] = desk.global_position

		var lbl := Label3D.new()
		lbl.name = "CheaterMarker_" + place
		lbl.text = "! %s (%s)\nСпален - выдайте +вариант" % [str(st.name), place]
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.font_size = 32
		lbl.pixel_size = 0.0042
		lbl.outline_size = 8
		lbl.modulate = Color(1.0, 0.34, 0.22, 1.0)
		lbl.outline_modulate = Color(0.05, 0.02, 0.02, 1.0)
		lbl.visible = false
		add_child(lbl)
		lbl.global_position = desk.global_position + Vector3(0.0, 1.55, 0.0)
		_labels[place] = lbl

		var tell := Label3D.new()
		tell.name = "TellHighlight_" + place
		tell.text = "⚠ Списывает"
		tell.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tell.no_depth_test = true
		tell.font_size = 26
		tell.pixel_size = 0.0044
		tell.outline_size = 6
		tell.modulate = Color(1.0, 0.84, 0.24, 1.0)
		tell.outline_modulate = Color(0.05, 0.04, 0.02, 1.0)
		tell.visible = false
		add_child(tell)
		tell.global_position = desk.global_position + Vector3(0.0, 1.30, 0.0)
		_tell_markers[place] = tell

		var ph_sp := Sprite3D.new()
		ph_sp.name = "PhoneBubble_" + place
		ph_sp.texture = _phone_tex
		ph_sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		ph_sp.no_depth_test = true
		ph_sp.pixel_size = 0.0048
		ph_sp.visible = false
		add_child(ph_sp)
		ph_sp.global_position = desk.global_position + Vector3(0.0, 1.38, 0.0)
		_phone_bubbles[place] = ph_sp

		var sl_sp := Sprite3D.new()
		sl_sp.name = "SleepBubble_" + place
		sl_sp.texture = _zzz_tex
		sl_sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sl_sp.no_depth_test = true
		sl_sp.pixel_size = 0.0048
		sl_sp.visible = false
		add_child(sl_sp)
		sl_sp.global_position = desk.global_position + Vector3(0.0, 1.34, 0.0)
		_sleep_bubbles[place] = sl_sp

		var q_sp := Sprite3D.new()
		q_sp.name = "QuestionBubble_" + place
		q_sp.texture = _question_tex
		q_sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		q_sp.no_depth_test = true
		q_sp.pixel_size = 0.0048
		q_sp.visible = false
		add_child(q_sp)
		q_sp.global_position = desk.global_position + Vector3(0.0, 1.44, 0.0)
		_question_bubbles[place] = q_sp

	refresh()


func refresh() -> void:
	var manager := get_tree().get_first_node_in_group("student_manager")
	var store := get_tree().get_first_node_in_group("evidence_store")
	var session := get_tree().get_first_node_in_group("game_session")
	var finished_flag: bool = session != null and bool(session.get("finished"))

	for place in _labels:
		var lbl: Label3D = _labels[place]
		if finished_flag or manager == null or store == null:
			lbl.visible = false
			continue
		var st = manager.by_place(str(place))
		if st == null:
			lbl.visible = false
			continue
		var ev_count: int = store.count_for(str(place))
		lbl.visible = ev_count > int(st.evidence_variants_given)


func hide_all() -> void:
	for place in _labels:
		(_labels[place] as Label3D).visible = false
	for place in _tell_markers:
		(_tell_markers[place] as Label3D).visible = false
	for place in _phone_bubbles:
		(_phone_bubbles[place] as Sprite3D).visible = false
	for place in _sleep_bubbles:
		(_sleep_bubbles[place] as Sprite3D).visible = false
	for place in _question_bubbles:
		(_question_bubbles[place] as Sprite3D).visible = false


func _on_bus_event(_arg = null) -> void:
	refresh()


func _on_bus_event_str(_place: String = "") -> void:
	refresh()


func _on_sanction_event(_p: String, _k: String, _ok: bool, _r: String) -> void:
	refresh()


func _create_comic_bubble_image(w: int, h: int, fill_col: Color) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var cx: float = float(w) * 0.5
	var cy: float = float(h) * 0.42
	var rx: float = float(w) * 0.44
	var ry: float = float(h) * 0.36
	var border_col := Color(0.10, 0.12, 0.16, 1.0)

	for y in range(h):
		for x in range(w):
			var dx: float = (float(x) - cx) / rx
			var dy: float = (float(y) - cy) / ry
			var d: float = dx * dx + dy * dy
			var in_tail: bool = (
				y >= int(h * 0.68) and y < h - 4
				and absf(float(x) - (cx - float(y - int(h * 0.68)) * 0.45)) < float(h - 4 - y) * 0.55
			)
			if d <= 1.0 or in_tail:
				if (d > 0.84 and not in_tail) or y >= h - 6:
					img.set_pixel(x, y, border_col)
				else:
					img.set_pixel(x, y, fill_col)
	return img


func _draw_thick_line(img: Image, x0: int, y0: int, x1: int, y1: int, radius: int, col: Color) -> void:
	var steps: int = maxi(absi(x1 - x0), absi(y1 - y0))
	if steps == 0:
		steps = 1
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var px: int = roundi(lerpf(float(x0), float(x1), t))
		var py: int = roundi(lerpf(float(y0), float(y1), t))
		for oy in range(-radius, radius + 1):
			for ox in range(-radius, radius + 1):
				if ox * ox + oy * oy <= radius * radius:
					var xx: int = px + ox
					var yy: int = py + oy
					if xx >= 0 and xx < img.get_width() and yy >= 0 and yy < img.get_height():
						img.set_pixel(xx, yy, col)


func _build_phone_bubble_tex() -> Texture2D:
	var w: int = 96
	var h: int = 84
	var img := _create_comic_bubble_image(w, h, Color(1.0, 0.98, 0.94, 0.98))
	# Корпус смартфона по центру облачка
	var px0: int = 36
	var px1: int = 60
	var py0: int = 13
	var py1: int = 55
	for y in range(py0, py1):
		for x in range(px0, px1):
			var is_border: bool = x < px0 + 2 or x >= px1 - 2 or y < py0 + 3 or y >= py1 - 4
			if is_border:
				img.set_pixel(x, y, Color(0.12, 0.14, 0.18, 1.0))
			else:
				var glow: float = float(y - py0) / float(py1 - py0)
				img.set_pixel(x, y, Color(0.16, 0.56 + glow * 0.2, 0.95, 1.0))
	# Иконка сообщения / экрана и кнопка снизу
	for y in range(23, 30):
		for x in range(40, 56):
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.92))
	img.set_pixel(48, 52, Color(0.75, 0.80, 0.86, 1.0))
	img.set_pixel(47, 52, Color(0.75, 0.80, 0.86, 1.0))
	return ImageTexture.create_from_image(img)


func _build_zzz_bubble_tex() -> Texture2D:
	var w: int = 96
	var h: int = 84
	var img := _create_comic_bubble_image(w, h, Color(0.93, 0.97, 1.0, 0.98))
	var z_col := Color(0.11, 0.38, 0.82, 1.0)
	# Первая крупная Z
	_draw_thick_line(img, 21, 18, 37, 18, 2, z_col)
	_draw_thick_line(img, 37, 18, 21, 40, 2, z_col)
	_draw_thick_line(img, 21, 40, 37, 40, 2, z_col)
	# Вторая средняя z
	_draw_thick_line(img, 42, 24, 55, 24, 2, z_col)
	_draw_thick_line(img, 55, 24, 42, 40, 2, z_col)
	_draw_thick_line(img, 42, 40, 55, 40, 2, z_col)
	# Третья маленькая z
	_draw_thick_line(img, 61, 29, 71, 29, 1, z_col)
	_draw_thick_line(img, 71, 29, 61, 40, 1, z_col)
	_draw_thick_line(img, 61, 40, 71, 40, 1, z_col)
	return ImageTexture.create_from_image(img)


func _build_question_bubble_tex() -> Texture2D:
	var w: int = 96
	var h: int = 84
	var img := _create_comic_bubble_image(w, h, Color(1.0, 0.96, 0.80, 0.98))
	var q_col := Color(0.08, 0.36, 0.78, 1.0)
	# Знак вопроса в центре облачка
	_draw_thick_line(img, 39, 19, 48, 13, 3, q_col)
	_draw_thick_line(img, 48, 13, 57, 19, 3, q_col)
	_draw_thick_line(img, 57, 19, 55, 29, 3, q_col)
	_draw_thick_line(img, 55, 29, 48, 36, 3, q_col)
	_draw_thick_line(img, 48, 36, 48, 44, 3, q_col)
	_draw_thick_line(img, 48, 52, 48, 53, 3, q_col)
	return ImageTexture.create_from_image(img)
