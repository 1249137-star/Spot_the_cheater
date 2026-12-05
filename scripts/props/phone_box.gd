class_name PhoneBox
extends StaticBody3D

## Деревянный органайзер для телефонов на 15 ячеек на столе преподавателя.
## Позволяет собрать телефоны, пересчитать, пригрозить за несдачу,
## визуально проверить каждый смартфон кнопкой питания и выявить муляж.

const NpcWalkerScript = preload("res://scripts/characters/npc_walker.gd")

enum BoxState {
	IDLE,
	COLLECTING,
	COLLECTED_UNCOUNTED,
	MISSING_FOUND,
	READY_TO_INSPECT,
	INSPECTED,
}

const BOX_TABLE_POS := Vector3(0.72, 0.745, 1.92)
const DROP_POINT := Vector3(1.55, 0.0, 1.92)

var _state: int = BoxState.IDLE
var _phone_meshes: Array[MeshInstance3D] = []
var _dummy_phone_mesh: Node3D = null
var _filled_count: int = 0
var _missing_places: Array[String] = []
var _prompt_layer: CanvasLayer = null
var _prompt_panel: PanelContainer = null
var _prompt_lbl: Label = null
var _rng := RandomNumberGenerator.new()

var _inspect_layer: CanvasLayer = null
var _inspect_root: Control = null
var _inspect_title: Label = null
var _inspect_status: Label = null
var _dots_box: HBoxContainer = null
var _dot_buttons: Array[Button] = []
var _phone_screen: Panel = null
var _screen_idle_lbl: Label = null
var _screen_on_box: Control = null
var _screen_dead_lbl: Label = null
var _power_phone_btn: Button = null
var _prev_btn: Button = null
var _next_btn: Button = null
var _ask_btn: Button = null

var _inspect_open: bool = false
var _inspection_done: bool = false
var _slot_data: Array = []
var _current_slot: int = 0
var _culprit_scene_active: bool = false


func _ready() -> void:
	add_to_group("phone_box")
	collision_layer = 1
	collision_mask = 0
	position = BOX_TABLE_POS
	_rng.randomize()
	_build_box_mesh()
	_build_collision()
	_build_prompt_ui()
	_build_inspect_ui()


func _process(_delta: float) -> void:
	if _prompt_panel == null:
		return
	var player := get_tree().get_first_node_in_group("player")
	var overlay := get_tree().get_first_node_in_group("cctv_overlay")
	if player == null or (overlay != null and bool(overlay.get("is_open"))):
		_prompt_panel.visible = false
		return
	if not bool(player.get("_controls_enabled")):
		_prompt_panel.visible = false
		return

	if _inspect_open or _culprit_scene_active:
		_prompt_panel.visible = false
		return

	var ray := player.get_node_or_null("Camera3D/RayCast3D") as RayCast3D
	var aimed: bool = ray != null and ray.is_colliding() and ray.get_collider() == self
	if aimed:
		_prompt_lbl.text = _current_prompt_text()
		_prompt_panel.visible = true
	else:
		_prompt_panel.visible = false


func _find_classroom() -> Node3D:
	var scene_root: Node = get_tree().current_scene
	if scene_root == null:
		scene_root = get_parent()
	if scene_root == null:
		return null
	return scene_root.find_child("Classroom", true, false) as Node3D


func interact() -> void:
	var session := get_tree().get_first_node_in_group("game_session")
	if session == null or not bool(session.get("lesson_started")):
		_toast("Сначала начните урок", "warn", 2.5)
		return
	if _culprit_scene_active:
		_toast("Ученик как раз несёт настоящий телефон...", "info", 2.0)
		return

	match _state:
		BoxState.IDLE:
			_start_initial_collection()
		BoxState.COLLECTING:
			_toast("Ученики ещё несут телефоны в коробку...", "info", 2.0)
		BoxState.COLLECTED_UNCOUNTED:
			_recount_phones()
		BoxState.MISSING_FOUND:
			_order_remaining_phones()
		BoxState.READY_TO_INSPECT, BoxState.INSPECTED:
			_open_inspect_ui()


func _start_initial_collection() -> void:
	var manager := get_tree().get_first_node_in_group("student_manager")
	if manager == null:
		return

	_toast("Преподаватель: Сдаём все телефоны в коробку!", "info", 3.5)
	_play_voice("teacher_phones_collect")
	_state = BoxState.COLLECTING
	_missing_places.clear()

	var all_students: Array = (manager.students as Array).duplicate()
	var non_submit_count: int = 0
	if bool(manager.get("tutorial_mode")):
		non_submit_count = mini(2, all_students.size())
	elif _rng.randf() >= 0.35:
		non_submit_count = _rng.randi_range(1, mini(4, all_students.size()))

	var phone_lovers: Array = []
	var others: Array = []
	for st in all_students:
		if "phone" in (st.methods as Array):
			phone_lovers.append(st)
		else:
			others.append(st)
	_shuffle_array(phone_lovers)
	_shuffle_array(others)

	var candidates: Array = []
	candidates.append_array(phone_lovers)
	candidates.append_array(others)

	var missing_set: Dictionary = {}
	for i in range(mini(non_submit_count, candidates.size())):
		var st = candidates[i]
		missing_set[str(st.place)] = true
		_missing_places.append(str(st.place))

	var submitted_places: Array[String] = []
	for st in all_students:
		var pl := str(st.place)
		if missing_set.has(pl):
			st.phone_surrendered = false
		else:
			st.phone_surrendered = true
			submitted_places.append(pl)

	_run_collection_wave(submitted_places, BoxState.COLLECTED_UNCOUNTED)


func _recount_phones() -> void:
	if _filled_count >= 15 and _missing_places.is_empty():
		_state = BoxState.READY_TO_INSPECT
		_toast("Пересчёт: 15 из 15 телефонов. Теперь проверьте каждый телефон [E]!", "good", 4.0)
	else:
		_state = BoxState.MISSING_FOUND
		_toast("Пересчёт: %d из 15 телефонов! Кто-то не сдал." % _filled_count, "warn", 4.0)


func _order_remaining_phones() -> void:
	var manager := get_tree().get_first_node_in_group("student_manager")
	if manager == null:
		return

	_toast("Если сейчас не досдадите, всем поставлю по доп. варианту!", "warn", 4.0)
	_play_voice("teacher_phones_threat")
	_state = BoxState.COLLECTING

	var to_bring: Array[String] = _missing_places.duplicate()
	_missing_places.clear()
	for pl in to_bring:
		var st = manager.by_place(pl)
		if st != null:
			st.phone_surrendered = true

	await _run_collection_wave_async(to_bring, BoxState.READY_TO_INSPECT)
	if is_inside_tree():
		_toast("Все 15 телефонов сданы! Нажмите E и проверьте каждый", "good", 4.0)


func _run_collection_wave(places_to_add: Array[String], next_state: int) -> void:
	_run_collection_wave_async(places_to_add, next_state)


func _run_collection_wave_async(places_to_add: Array[String], next_state: int) -> void:
	var target_total: int = mini(_filled_count + places_to_add.size(), _phone_meshes.size())
	if places_to_add.is_empty():
		_set_filled_count(target_total)
		_state = next_state
		return

	var reps: Array[String] = []
	var max_reps: int = mini(4, places_to_add.size())
	for i in range(max_reps):
		reps.append(places_to_add[i])

	var classroom := _find_classroom()
	var manager := get_tree().get_first_node_in_group("student_manager")
	var pending: Array[int] = [reps.size()]
	var step_chunk: int = maxi(1, int(ceil(float(places_to_add.size()) / float(reps.size()))))

	for i in range(reps.size()):
		if not is_inside_tree():
			return
		var pl: String = reps[i]
		_send_one_student(classroom, manager, pl, step_chunk, target_total, pending)
		if i < reps.size() - 1:
			var t: float = 0.0
			while t < 0.38 and is_inside_tree():
				await get_tree().process_frame
				t += get_process_delta_time()

	while pending[0] > 0 and is_inside_tree():
		await get_tree().process_frame

	if is_inside_tree():
		_set_filled_count(target_total)
		_state = next_state


func _send_one_student(classroom: Node3D, manager: Node, place: String, chunk: int, target_total: int, pending: Array[int]) -> void:
	var st = manager.by_place(place) if manager != null else null
	var was_awaiting: bool = st != null and bool(st.awaiting_lab_check)
	if not was_awaiting:
		NpcWalkerScript.set_seated_student_visible(classroom, place, false)

	var walker := NpcWalkerScript.new()
	walker.name = "PhoneWalk_" + place
	get_parent().add_child(walker)
	var label_str: String = "%s (%s)" % [str(st.name), place] if st != null else place
	walker.setup_model(NpcWalkerScript.model_for_place(place), label_str)

	var route_to: Array[Vector3] = NpcWalkerScript.build_desk_to_point_route(classroom, place, DROP_POINT)
	await walker.walk_route(route_to, 2.0)

	if is_inside_tree():
		walker.play_nod()
		_set_filled_count(mini(_filled_count + chunk, target_total))

	var route_back: Array[Vector3] = NpcWalkerScript.reverse_route(route_to)
	await walker.walk_route(route_back, 2.0)

	if is_instance_valid(walker):
		walker.queue_free()
	if not was_awaiting and (st == null or not bool(st.awaiting_lab_check)):
		NpcWalkerScript.set_seated_student_visible(classroom, place, true)

	pending[0] -= 1


func _set_filled_count(count: int) -> void:
	_filled_count = clampi(count, 0, _phone_meshes.size())
	for i in range(_phone_meshes.size()):
		_phone_meshes[i].visible = i < _filled_count


func get_box_state() -> int:
	return _state


func is_inspection_done() -> bool:
	return _inspection_done


func is_inspect_open() -> bool:
	return _inspect_open


func force_close() -> void:
	if _inspect_open:
		_close_inspect_ui()


func _current_prompt_text() -> String:
	match _state:
		BoxState.IDLE:
			return "[E] Попросить сдать телефоны"
		BoxState.COLLECTING:
			return "Ученики несут телефоны..."
		BoxState.COLLECTED_UNCOUNTED:
			return "[E] Пересчитать телефоны"
		BoxState.MISSING_FOUND:
			return "[E] Пригрозить +вариантом и досдать (%d/15)" % _filled_count
		BoxState.READY_TO_INSPECT:
			return "[E] Проверить включение телефонов (%d/15)" % _filled_count
		BoxState.INSPECTED:
			return "[E] Коробка проверена (осмотреть снова)"
	return "[E] Коробка для телефонов"


func _play_voice(key: String) -> void:
	var vm := get_tree().get_first_node_in_group("voice_manager")
	if vm != null and vm.has_method("play_voice"):
		vm.play_voice(key, 1.0, "dialogue")


func _input(event: InputEvent) -> void:
	if not _inspect_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			_close_inspect_ui()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_LEFT or event.physical_keycode == KEY_A:
			_on_prev_phone()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_RIGHT or event.physical_keycode == KEY_D:
			_on_next_phone()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_SPACE:
			_on_power_phone_pressed()
			get_viewport().set_input_as_handled()


func _open_inspect_ui() -> void:
	if _inspect_open:
		return
	if _slot_data.is_empty():
		_init_inspect_slots()

	# Автоматически ставим фокус на первый ещё не проверенный или проблемный слот
	for i in range(_slot_data.size()):
		var sl: Dictionary = _slot_data[i]
		if not bool(sl["checked"]) or (bool(sl["dead"]) and not bool(sl["claimed"])):
			_current_slot = i
			break

	_inspect_open = true
	_inspect_root.visible = true
	var overlay := get_tree().get_first_node_in_group("cctv_overlay")
	if overlay != null and bool(overlay.get("is_open")) and overlay.has_method("close"):
		overlay.close()
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("set_controls_enabled"):
		player.set_controls_enabled(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_inspect_view()


func _close_inspect_ui() -> void:
	_inspect_open = false
	_inspect_root.visible = false
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("set_controls_enabled"):
		player.set_controls_enabled(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_check_inspection_complete()


func _init_inspect_slots() -> void:
	_slot_data.clear()
	_current_slot = 0
	var manager := get_tree().get_first_node_in_group("student_manager")
	if manager == null:
		return

	var students: Array = (manager.students as Array).duplicate()
	var dead_places: Dictionary = {}
	if bool(manager.get("tutorial_mode")):
		dead_places["R4"] = true
	else:
		var cand: Array = students.duplicate()
		_shuffle_array(cand)
		var dead_cnt: int = 1
		if cand.size() >= 2 and _rng.randf() < 0.35:
			dead_cnt = 2
		for i in range(mini(dead_cnt, cand.size())):
			dead_places[str(cand[i].place)] = true

	_shuffle_array(students)
	for i in range(students.size()):
		var st = students[i]
		var pl := str(st.place)
		_slot_data.append({
			"idx": i,
			"place": pl,
			"name": str(st.name),
			"dead": dead_places.has(pl),
			"checked": false,
			"claimed": false,
		})


func _on_slot_pressed(idx: int) -> void:
	if idx < 0 or idx >= _slot_data.size():
		return
	_current_slot = idx
	_refresh_inspect_view()


func _on_prev_phone() -> void:
	if _slot_data.is_empty():
		return
	_current_slot = (_current_slot - 1 + _slot_data.size()) % _slot_data.size()
	_refresh_inspect_view()


func _on_next_phone() -> void:
	if _slot_data.is_empty():
		return
	_current_slot = (_current_slot + 1) % _slot_data.size()
	_refresh_inspect_view()


func _on_power_phone_pressed() -> void:
	if _current_slot < 0 or _current_slot >= _slot_data.size():
		return
	var slot: Dictionary = _slot_data[_current_slot]
	slot["checked"] = true
	var ui_fx := get_node_or_null("/root/UiFx")
	if ui_fx != null and ui_fx.has_method("play_click"):
		ui_fx.play_click()
	_check_inspection_complete()
	_refresh_inspect_view()


func _on_check_all_pressed() -> void:
	for i in range(_slot_data.size()):
		_slot_data[i]["checked"] = true
	_check_inspection_complete()
	_refresh_inspect_view()


func _on_ask_whose_pressed() -> void:
	if _current_slot < 0 or _current_slot >= _slot_data.size():
		return
	var slot: Dictionary = _slot_data[_current_slot]
	if not bool(slot["dead"]) or bool(slot["claimed"]):
		return

	slot["claimed"] = true
	var pl: String = str(slot["place"])
	var st_name: String = str(slot["name"])

	_close_inspect_ui()
	_play_voice("teacher_phone_whose")
	_toast("Преподаватель: Чей это неработающий муляж?!", "warn", 3.2)

	var manager := get_tree().get_first_node_in_group("student_manager")
	var st = manager.by_place(pl) if manager != null else null
	if st != null:
		st.fake_phone_caught = true

	if _dummy_phone_mesh != null:
		_dummy_phone_mesh.visible = true

	var store := get_tree().get_first_node_in_group("evidence_store")
	var session := get_tree().get_first_node_in_group("game_session")
	var t_left: float = float(session.time_left) if session != null else 0.0
	if store != null:
		store.add(pl, "fake_phone", t_left, null, "Сдал муляж телефона (настоящий донесён)", "phone_box")

	_check_inspection_complete()
	_play_fake_phone_culprit_scene(pl, st_name)


func _play_fake_phone_culprit_scene(place: String, student_name: String) -> void:
	if not is_inside_tree():
		return
	_culprit_scene_active = true
	var classroom := _find_classroom()
	var manager := get_tree().get_first_node_in_group("student_manager")
	var st = manager.by_place(place) if manager != null else null

	await get_tree().create_timer(1.0, true).timeout
	if not is_inside_tree():
		_culprit_scene_active = false
		return

	if classroom != null:
		NpcWalkerScript.set_seated_student_visible(classroom, place, false)

	var walker := NpcWalkerScript.new()
	walker.name = "FakePhoneCulprit_" + place
	get_parent().add_child(walker)
	walker.setup_model(NpcWalkerScript.model_for_place(place), "%s (%s)" % [student_name, place])

	var seat_pos: Vector3 = NpcWalkerScript.get_seat_pos(classroom, place)
	walker.global_position = seat_pos
	walker.look_at(Vector3(0.0, 0.0, 2.2), Vector3.UP)
	walker.play_nod()

	_play_voice("student_phone_mine")
	_toast("%s (%s) встал: «Извините, это мой... Сейчас сдам настоящий!»" % [student_name, place], "info", 3.5)

	await get_tree().create_timer(1.25, true).timeout
	if not is_inside_tree():
		if is_instance_valid(walker):
			walker.queue_free()
		_culprit_scene_active = false
		return

	var route_to: Array[Vector3] = NpcWalkerScript.build_desk_to_point_route(classroom, place, DROP_POINT)
	await walker.walk_route(route_to, 1.95)

	if is_inside_tree():
		walker.play_nod()
		_toast("Муляж остался на столе! %s (%s) отмечен в Excel, выдайте +вариант вручную" % [student_name, place], "good", 4.5)

	var route_back: Array[Vector3] = NpcWalkerScript.reverse_route(route_to)
	await walker.walk_route(route_back, 1.95)

	if is_instance_valid(walker):
		walker.queue_free()
	if is_inside_tree() and (st == null or not bool(st.awaiting_lab_check)):
		NpcWalkerScript.set_seated_student_visible(classroom, place, true)

	_culprit_scene_active = false
	_check_inspection_complete()


func _refresh_inspect_view() -> void:
	if _slot_data.is_empty():
		return

	var checked_cnt: int = 0
	for i in range(_slot_data.size()):
		var sl: Dictionary = _slot_data[i]
		if bool(sl["checked"]):
			checked_cnt += 1
		if i < _dot_buttons.size():
			var db: Button = _dot_buttons[i]
			var bg := Color(0.20, 0.24, 0.30)
			var brd := Color(0.40, 0.46, 0.55)
			if bool(sl["checked"]):
				if bool(sl["dead"]):
					bg = Color(0.68, 0.16, 0.16)
					brd = Color(1.0, 0.42, 0.38)
				else:
					bg = Color(0.14, 0.52, 0.28)
					brd = Color(0.38, 0.88, 0.52)
			if i == _current_slot:
				brd = Color(1.0, 0.96, 0.65)
			_style_dot_btn(db, bg, brd, i == _current_slot)

	_inspect_title.text = "Телефон %d из %d  (проверено: %d / %d)" % [_current_slot + 1, _slot_data.size(), checked_cnt, _slot_data.size()]

	var cur: Dictionary = _slot_data[_current_slot]
	var is_checked: bool = bool(cur["checked"])
	var is_dead: bool = bool(cur["dead"])
	var is_claimed: bool = bool(cur["claimed"])

	var scr_st := StyleBoxFlat.new()
	scr_st.set_corner_radius_all(14)
	scr_st.set_border_width_all(2)

	if not is_checked:
		scr_st.bg_color = Color(0.06, 0.06, 0.08)
		scr_st.border_color = Color(0.22, 0.26, 0.32)
		_screen_idle_lbl.visible = true
		_screen_on_box.visible = false
		_screen_dead_lbl.visible = false
		_power_phone_btn.disabled = false
		_power_phone_btn.text = "⏻ Нажать питание\n(проверить экран)"
		_ask_btn.disabled = true
		_inspect_status.text = "Нажмите кнопку питания справа (или Пробел), чтобы проверить этот телефон."
		_inspect_status.add_theme_color_override("font_color", Color(0.84, 0.88, 0.95))
	elif is_dead:
		scr_st.bg_color = Color(0.015, 0.015, 0.02)
		scr_st.border_color = Color(0.92, 0.28, 0.24)
		_screen_idle_lbl.visible = false
		_screen_on_box.visible = false
		_screen_dead_lbl.visible = true
		_power_phone_btn.disabled = true
		_power_phone_btn.text = "⏻ Питание (нет ответа)"
		_ask_btn.disabled = is_claimed
		if is_claimed:
			_inspect_status.text = "Муляж опознан: %s (%s). Не забудьте выдать ему +вариант!" % [str(cur["name"]), str(cur["place"])]
			_inspect_status.add_theme_color_override("font_color", Color(0.95, 0.72, 0.35))
		else:
			_inspect_status.text = "Экран вообще не загорается, это муляж! Нажмите «Спросить: Чей это телефон?»"
			_inspect_status.add_theme_color_override("font_color", Color(0.98, 0.42, 0.38))
	else:
		scr_st.bg_color = Color(0.09, 0.30, 0.56)
		scr_st.border_color = Color(0.32, 0.85, 0.52)
		_screen_idle_lbl.visible = false
		_screen_on_box.visible = true
		_screen_dead_lbl.visible = false
		_power_phone_btn.disabled = true
		_power_phone_btn.text = "⏻ Телефон включён"
		_ask_btn.disabled = true
		if _inspection_done:
			_inspect_status.text = "Все 15 телефонов проверены! Закройте окно и отправьте ЛР в Google Класс."
		else:
			_inspect_status.text = "Экран включился, смартфон рабочий! Переходите к следующему телефону."
		_inspect_status.add_theme_color_override("font_color", Color(0.45, 0.92, 0.60))

	_phone_screen.add_theme_stylebox_override("panel", scr_st)


func _style_dot_btn(btn: Button, bg: Color, border: Color, current: bool) -> void:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(3 if current else 1)
	st.set_corner_radius_all(6)
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", st)
	btn.add_theme_stylebox_override("pressed", st)


func _check_inspection_complete() -> void:
	if _slot_data.is_empty():
		return
	var all_checked: bool = true
	var all_dead_claimed: bool = true
	for slot in _slot_data:
		if not bool(slot["checked"]):
			all_checked = false
		if bool(slot["dead"]) and not bool(slot["claimed"]):
			all_dead_claimed = false
	if all_checked and all_dead_claimed and not _inspection_done:
		_inspection_done = true
		_state = BoxState.INSPECTED
		_toast("Все телефоны проверены! Откройте ПК -> Google и отправьте лабораторную!", "good", 4.5)


func _build_inspect_ui() -> void:
	_inspect_layer = CanvasLayer.new()
	_inspect_layer.layer = 70
	add_child(_inspect_layer)

	_inspect_root = Control.new()
	_inspect_root.visible = false
	_inspect_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_inspect_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_inspect_layer.add_child(_inspect_root)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_inspect_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_inspect_root.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(720.0, 520.0)
	var c_st := StyleBoxFlat.new()
	c_st.bg_color = Color(0.06, 0.08, 0.11, 0.98)
	c_st.border_color = Color(0.32, 0.56, 0.78, 1.0)
	c_st.set_border_width_all(2)
	c_st.set_corner_radius_all(10)
	c_st.set_content_margin_all(16)
	card.add_theme_stylebox_override("panel", c_st)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	card.add_child(vbox)

	_inspect_title = Label.new()
	_inspect_title.text = "Телефон 1 из 15"
	_inspect_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_inspect_title.add_theme_font_size_override("font_size", 18)
	_inspect_title.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	vbox.add_child(_inspect_title)

	_dots_box = HBoxContainer.new()
	_dots_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_dots_box.add_theme_constant_override("separation", 6)
	vbox.add_child(_dots_box)

	_dot_buttons.clear()
	for i in range(15):
		var db := Button.new()
		db.text = str(i + 1)
		db.custom_minimum_size = Vector2(36.0, 28.0)
		db.focus_mode = Control.FOCUS_NONE
		db.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		db.add_theme_font_size_override("font_size", 11)
		db.add_theme_color_override("font_color", Color.WHITE)
		db.pressed.connect(_on_slot_pressed.bind(i))
		_dots_box.add_child(db)
		_dot_buttons.append(db)

	# Центр: реальный смартфон + справа кнопки питания и перелистывания
	var mid_row := HBoxContainer.new()
	mid_row.alignment = BoxContainer.ALIGNMENT_CENTER
	mid_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_row.add_theme_constant_override("separation", 22)
	vbox.add_child(mid_row)

	var body_panel := PanelContainer.new()
	body_panel.custom_minimum_size = Vector2(216.0, 354.0)
	var body_st := StyleBoxFlat.new()
	body_st.bg_color = Color(0.11, 0.12, 0.15)
	body_st.border_color = Color(0.38, 0.42, 0.48)
	body_st.set_border_width_all(3)
	body_st.set_corner_radius_all(24)
	body_st.set_content_margin_all(12)
	body_panel.add_theme_stylebox_override("panel", body_st)
	mid_row.add_child(body_panel)

	var body_vb := VBoxContainer.new()
	body_vb.add_theme_constant_override("separation", 6)
	body_panel.add_child(body_vb)

	var speaker := ColorRect.new()
	speaker.color = Color(0.28, 0.30, 0.35)
	speaker.custom_minimum_size = Vector2(48.0, 4.0)
	speaker.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body_vb.add_child(speaker)

	_phone_screen = Panel.new()
	_phone_screen.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_vb.add_child(_phone_screen)

	_screen_idle_lbl = Label.new()
	_screen_idle_lbl.text = "Экран выключен\n\nНажмите кнопку\nпитания справа"
	_screen_idle_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen_idle_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_screen_idle_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_screen_idle_lbl.add_theme_font_size_override("font_size", 13)
	_screen_idle_lbl.add_theme_color_override("font_color", Color(0.55, 0.60, 0.68))
	_phone_screen.add_child(_screen_idle_lbl)

	_screen_dead_lbl = Label.new()
	_screen_dead_lbl.text = "НЕ ВКЛЮЧАЕТСЯ\n\n(Чёрный экран,\nвозможно муляж!)"
	_screen_dead_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen_dead_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_screen_dead_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_screen_dead_lbl.visible = false
	_screen_dead_lbl.add_theme_font_size_override("font_size", 13)
	_screen_dead_lbl.add_theme_color_override("font_color", Color(0.95, 0.32, 0.28))
	_phone_screen.add_child(_screen_dead_lbl)

	_screen_on_box = VBoxContainer.new()
	_screen_on_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen_on_box.offset_left = 10.0
	_screen_on_box.offset_top = 12.0
	_screen_on_box.offset_right = -10.0
	_screen_on_box.offset_bottom = -12.0
	_screen_on_box.visible = false
	_screen_on_box.add_theme_constant_override("separation", 10)
	_phone_screen.add_child(_screen_on_box)

	var top_bar := Label.new()
	top_bar.text = "LTE  100%  🔋"
	top_bar.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top_bar.add_theme_font_size_override("font_size", 11)
	top_bar.add_theme_color_override("font_color", Color(0.90, 0.96, 1.0))
	_screen_on_box.add_child(top_bar)

	var clock_lbl := Label.new()
	clock_lbl.text = "09:41"
	clock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock_lbl.add_theme_font_size_override("font_size", 42)
	clock_lbl.add_theme_color_override("font_color", Color.WHITE)
	_screen_on_box.add_child(clock_lbl)

	var lock_lbl := Label.new()
	lock_lbl.text = "Экран блокировки\nУведомления скрыты\n\n[Телефон работает]"
	lock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lock_lbl.add_theme_font_size_override("font_size", 12)
	lock_lbl.add_theme_color_override("font_color", Color(0.84, 0.94, 1.0))
	_screen_on_box.add_child(lock_lbl)

	# Панель управления сбоку от смартфона
	var ctrl_col := VBoxContainer.new()
	ctrl_col.alignment = BoxContainer.ALIGNMENT_CENTER
	ctrl_col.custom_minimum_size = Vector2(240.0, 0.0)
	ctrl_col.add_theme_constant_override("separation", 12)
	mid_row.add_child(ctrl_col)

	_power_phone_btn = Button.new()
	_power_phone_btn.text = "⏻ Нажать питание"
	_power_phone_btn.custom_minimum_size = Vector2(230.0, 64.0)
	_power_phone_btn.focus_mode = Control.FOCUS_NONE
	_power_phone_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_power_phone_btn.pressed.connect(_on_power_phone_pressed)
	ctrl_col.add_child(_power_phone_btn)

	var nav_row := HBoxContainer.new()
	nav_row.add_theme_constant_override("separation", 10)
	ctrl_col.add_child(nav_row)

	_prev_btn = Button.new()
	_prev_btn.text = "◄ Пред."
	_prev_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prev_btn.custom_minimum_size = Vector2(105.0, 40.0)
	_prev_btn.focus_mode = Control.FOCUS_NONE
	_prev_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_prev_btn.pressed.connect(_on_prev_phone)
	nav_row.add_child(_prev_btn)

	_next_btn = Button.new()
	_next_btn.text = "След. ►"
	_next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_next_btn.custom_minimum_size = Vector2(105.0, 40.0)
	_next_btn.focus_mode = Control.FOCUS_NONE
	_next_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_next_btn.pressed.connect(_on_next_phone)
	nav_row.add_child(_next_btn)

	_ask_btn = Button.new()
	_ask_btn.text = "Спросить: Чей это телефон?"
	_ask_btn.custom_minimum_size = Vector2(230.0, 44.0)
	_ask_btn.disabled = true
	_ask_btn.focus_mode = Control.FOCUS_NONE
	_ask_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_ask_btn.pressed.connect(_on_ask_whose_pressed)
	ctrl_col.add_child(_ask_btn)

	_inspect_status = Label.new()
	_inspect_status.text = ""
	_inspect_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_inspect_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspect_status.add_theme_font_size_override("font_size", 13)
	vbox.add_child(_inspect_status)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	vbox.add_child(footer)

	var close_btn := Button.new()
	close_btn.text = "Закрыть (Esc)"
	close_btn.custom_minimum_size = Vector2(140.0, 34.0)
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close_btn.pressed.connect(_close_inspect_ui)
	footer.add_child(close_btn)


func _toast(text: String, kind: String = "info", duration: float = 3.0) -> void:
	var fb := get_tree().get_first_node_in_group("action_feedback")
	if fb != null and fb.has_method("show_toast"):
		fb.show_toast(text, kind, duration)


func _shuffle_array(items: Array) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp = items[i]
		items[i] = items[j]
		items[j] = tmp


func _build_box_mesh() -> void:
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.66, 0.48, 0.28)
	wood_mat.roughness = 0.82

	var div_mat := StandardMaterial3D.new()
	div_mat.albedo_color = Color(0.56, 0.39, 0.22)
	div_mat.roughness = 0.85

	# Дно и 4 внешние стенки органайзера (0.36 x 0.10 x 0.22).
	_add_part(Vector3(0.36, 0.012, 0.22), Vector3(0.0, 0.006, 0.0), wood_mat)
	_add_part(Vector3(0.36, 0.10, 0.014), Vector3(0.0, 0.05, -0.103), wood_mat)
	_add_part(Vector3(0.36, 0.10, 0.014), Vector3(0.0, 0.05, 0.103), wood_mat)
	_add_part(Vector3(0.014, 0.10, 0.22), Vector3(-0.173, 0.05, 0.0), wood_mat)
	_add_part(Vector3(0.014, 0.10, 0.22), Vector3(0.173, 0.05, 0.0), wood_mat)

	var inner_w: float = 0.332
	var inner_d: float = 0.192
	for c in range(1, 5):
		var px: float = -inner_w * 0.5 + (inner_w / 5.0) * float(c)
		_add_part(Vector3(0.006, 0.082, inner_d), Vector3(px, 0.046, 0.0), div_mat)
	for r in range(1, 3):
		var pz: float = -inner_d * 0.5 + (inner_d / 3.0) * float(r)
		_add_part(Vector3(inner_w, 0.082, 0.006), Vector3(0.0, 0.046, pz), div_mat)

	var tag := Label3D.new()
	tag.text = "ТЕЛЕФОНЫ"
	tag.position = Vector3(0.0, 0.06, 0.114)
	tag.font_size = 20
	tag.pixel_size = 0.0016
	tag.modulate = Color(0.95, 0.92, 0.85)
	tag.outline_size = 4
	tag.outline_modulate = Color(0.12, 0.08, 0.04)
	add_child(tag)

	var phone_mesh := BoxMesh.new()
	phone_mesh.size = Vector3(0.048, 0.115, 0.009)
	var phone_mat := StandardMaterial3D.new()
	phone_mat.albedo_color = Color(0.1, 0.11, 0.14)
	phone_mat.metallic = 0.25
	phone_mat.roughness = 0.35

	for row in range(3):
		for col in range(5):
			var cx: float = -inner_w * 0.5 + (inner_w / 5.0) * (float(col) + 0.5)
			var cz: float = -inner_d * 0.5 + (inner_d / 3.0) * (float(row) + 0.5)
			var pm := MeshInstance3D.new()
			pm.mesh = phone_mesh
			pm.material_override = phone_mat
			pm.position = Vector3(cx, 0.068, cz)
			pm.rotation.x = deg_to_rad(-10.0)
			pm.visible = false
			add_child(pm)
			_phone_meshes.append(pm)

	# Отдельный 3D-муляж, остающийся лежать на столе преподавателя после выявления нарушителя
	_dummy_phone_mesh = Node3D.new()
	_dummy_phone_mesh.name = "DummyPhoneOnTable"
	_dummy_phone_mesh.position = Vector3(-0.26, 0.006, 0.06)
	_dummy_phone_mesh.rotation.y = deg_to_rad(14.0)
	_dummy_phone_mesh.visible = false
	add_child(_dummy_phone_mesh)

	var dummy_mi := MeshInstance3D.new()
	var d_box := BoxMesh.new()
	d_box.size = Vector3(0.068, 0.010, 0.135)
	dummy_mi.mesh = d_box
	var d_mat := StandardMaterial3D.new()
	d_mat.albedo_color = Color(0.06, 0.06, 0.08)
	d_mat.roughness = 0.25
	dummy_mi.material_override = d_mat
	_dummy_phone_mesh.add_child(dummy_mi)

	var dummy_lbl := Label3D.new()
	dummy_lbl.text = "МУЛЯЖ"
	dummy_lbl.position = Vector3(0.0, 0.025, 0.0)
	dummy_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	dummy_lbl.font_size = 20
	dummy_lbl.pixel_size = 0.0022
	dummy_lbl.modulate = Color(1.0, 0.35, 0.30)
	dummy_lbl.outline_size = 4
	_dummy_phone_mesh.add_child(dummy_lbl)


func _add_part(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	add_child(mi)


func _build_collision() -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.42, 0.22, 0.28)
	cs.shape = shape
	cs.position = Vector3(0.0, 0.06, 0.0)
	add_child(cs)


func _build_prompt_ui() -> void:
	_prompt_layer = CanvasLayer.new()
	_prompt_layer.layer = 45
	add_child(_prompt_layer)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_layer.add_child(root)

	var center := CenterContainer.new()
	center.anchor_left = 0.0
	center.anchor_top = 1.0
	center.anchor_right = 1.0
	center.anchor_bottom = 1.0
	center.offset_top = -110.0
	center.offset_bottom = -64.0
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.visible = false
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.1, 0.9)
	style.border_color = Color(0.4, 0.65, 0.88, 1.0)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	_prompt_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_prompt_panel)

	_prompt_lbl = Label.new()
	_prompt_lbl.add_theme_font_size_override("font_size", 14)
	_prompt_lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	_prompt_panel.add_child(_prompt_lbl)
