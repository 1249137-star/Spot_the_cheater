class_name PhoneBox
extends StaticBody3D

## Деревянный органайзер для телефонов на 15 ячеек на столе преподавателя.
## Позволяет попросить учеников сдать телефоны, пересчитать их и приказать досдать под угрозой доп. варианта.

const NpcWalkerScript = preload("res://scripts/characters/npc_walker.gd")

enum BoxState {
	IDLE,
	COLLECTING,
	COLLECTED_UNCOUNTED,
	MISSING_FOUND,
	READY_TO_INSPECT,
	INSPECTED,
}

const BOX_TABLE_POS := Vector3(0.55, 0.745, 1.92)
const DROP_POINT := Vector3(0.55, 0.0, 1.38)

var _state: int = BoxState.IDLE
var _phone_meshes: Array[MeshInstance3D] = []
var _filled_count: int = 0
var _missing_places: Array[String] = []
var _prompt_layer: CanvasLayer = null
var _prompt_panel: PanelContainer = null
var _prompt_lbl: Label = null
var _rng := RandomNumberGenerator.new()

var _inspect_layer: CanvasLayer = null
var _inspect_root: Control = null
var _inspect_grid: GridContainer = null
var _inspect_status: Label = null
var _ask_btn: Button = null
var _extra_btn: Button = null
var _inspect_open: bool = false
var _inspection_done: bool = false
var _slot_data: Array = []
var _slot_buttons: Array[Button] = []
var _selected_dead_slot: int = -1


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

	if _inspect_open:
		_prompt_panel.visible = false
		return

	var ray := player.get_node_or_null("Camera3D/RayCast3D") as RayCast3D
	var aimed: bool = ray != null and ray.is_colliding() and ray.get_collider() == self
	if aimed:
		_prompt_lbl.text = _current_prompt_text()
		_prompt_panel.visible = true
	else:
		_prompt_panel.visible = false


func interact() -> void:
	var session := get_tree().get_first_node_in_group("game_session")
	if session == null or not bool(session.get("lesson_started")):
		_toast("Сначала начните урок", "warn", 2.5)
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

	# Предпочитаем оставлять без сдачи любителей телефона.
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
		_toast("Пересчёт: 15 из 15 телефонов. Теперь проверьте их включение [E]!", "good", 4.0)
	else:
		_state = BoxState.MISSING_FOUND
		_toast("Пересчёт: %d из 15 телефонов! Кто-то не сдал." % _filled_count, "warn", 4.0)


func _order_remaining_phones() -> void:
	var manager := get_tree().get_first_node_in_group("student_manager")
	if manager == null:
		return

	_toast("Если сейчас не досдадите, всем выдам по доп. варианту!", "warn", 4.0)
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
		_toast("Все 15 телефонов сданы! Нажмите E для проверки на работоспособность", "good", 4.0)


func _run_collection_wave(places_to_add: Array[String], next_state: int) -> void:
	_run_collection_wave_async(places_to_add, next_state)


func _run_collection_wave_async(places_to_add: Array[String], next_state: int) -> void:
	var target_total: int = mini(_filled_count + places_to_add.size(), _phone_meshes.size())
	if places_to_add.is_empty():
		_set_filled_count(target_total)
		_state = next_state
		return

	# Берём до 4 представителей, чтобы не создавать давку, но показать живую сдачу.
	var reps: Array[String] = []
	var max_reps: int = mini(4, places_to_add.size())
	for i in range(max_reps):
		reps.append(places_to_add[i])

	var classroom := get_tree().current_scene.find_child("Classroom", true, false) as Node3D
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
			return "[E] Приказать досдать (угроза: всем +вариант!)"
		BoxState.READY_TO_INSPECT, BoxState.INSPECTED:
			return "[E] Проверить телефоны на работоспособность"
		_:
			return "Коробка для телефонов (%d/15)" % _filled_count


func _play_voice(key: String) -> void:
	var vm := get_tree().get_first_node_in_group("voice_manager")
	if vm != null and vm.has_method("play_voice"):
		vm.play_voice(key)


func _input(event: InputEvent) -> void:
	if _inspect_open and event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			_close_inspect_ui()
			get_viewport().set_input_as_handled()


func _open_inspect_ui() -> void:
	if _inspect_open:
		return
	if _slot_data.is_empty():
		_init_inspect_slots()

	_inspect_open = true
	_inspect_root.visible = true
	var overlay := get_tree().get_first_node_in_group("cctv_overlay")
	if overlay != null and bool(overlay.get("is_open")) and overlay.has_method("close"):
		overlay.close()
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("set_controls_enabled"):
		player.set_controls_enabled(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_inspect_grid()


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
		var dead_cnt: int = _rng.randi_range(1, mini(2, cand.size()))
		for i in range(dead_cnt):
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
			"extra_given": false,
		})


func _refresh_inspect_grid() -> void:
	for i in range(_slot_buttons.size()):
		if i >= _slot_data.size():
			_slot_buttons[i].visible = false
			continue
		var slot: Dictionary = _slot_data[i]
		var btn: Button = _slot_buttons[i]
		btn.visible = true
		if not bool(slot["checked"]):
			btn.text = "Тел. %d\n[Проверить]" % (i + 1)
			_style_slot_btn(btn, Color(0.14, 0.17, 0.22), Color(0.35, 0.42, 0.52))
		elif bool(slot["dead"]):
			var owner_line: String = "%s (%s)" % [slot["name"], slot["place"]] if bool(slot["claimed"]) else "НЕ ВКЛЮЧАЕТСЯ!"
			btn.text = "Тел. %d\n%s" % [i + 1, owner_line]
			_style_slot_btn(btn, Color(0.28, 0.08, 0.08), Color(0.95, 0.3, 0.25))
		else:
			btn.text = "Тел. %d\nРаботает (OK)" % (i + 1)
			_style_slot_btn(btn, Color(0.08, 0.22, 0.13), Color(0.28, 0.78, 0.46))

	_update_inspect_actions()


func _style_slot_btn(btn: Button, bg: Color, border: Color) -> void:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(2)
	st.set_corner_radius_all(6)
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", st)
	btn.add_theme_stylebox_override("pressed", st)


func _on_slot_pressed(idx: int) -> void:
	if idx < 0 or idx >= _slot_data.size():
		return
	var slot: Dictionary = _slot_data[idx]
	slot["checked"] = true
	if bool(slot["dead"]):
		_selected_dead_slot = idx
	_refresh_inspect_grid()
	_check_inspection_complete()


func _on_check_all_pressed() -> void:
	for i in range(_slot_data.size()):
		if not _inspect_open or not is_inside_tree():
			return
		var slot: Dictionary = _slot_data[i]
		if not bool(slot["checked"]):
			slot["checked"] = true
			if bool(slot["dead"]):
				_selected_dead_slot = i
			_refresh_inspect_grid()
			await get_tree().create_timer(0.08, true).timeout
	_check_inspection_complete()


func _on_ask_whose_pressed() -> void:
	if _selected_dead_slot < 0 or _selected_dead_slot >= _slot_data.size():
		return
	var slot: Dictionary = _slot_data[_selected_dead_slot]
	if bool(slot["claimed"]):
		return

	slot["claimed"] = true
	var pl: String = str(slot["place"])
	var st_name: String = str(slot["name"])

	_play_voice("teacher_phone_whose")
	_inspect_status.text = "Преподаватель: Чей это неработающий телефон?!"
	_refresh_inspect_grid()

	await get_tree().create_timer(1.1, true).timeout
	if not is_inside_tree():
		return

	_play_voice("student_phone_mine")
	_inspect_status.text = "%s (%s) отозвался: «Это мой, он просто разрядился...» Запись добавлена на Доску почета!" % [st_name, pl]

	var manager := get_tree().get_first_node_in_group("student_manager")
	var st = manager.by_place(pl) if manager != null else null
	if st != null:
		st.fake_phone_caught = true

	var store := get_tree().get_first_node_in_group("evidence_store")
	var session := get_tree().get_first_node_in_group("game_session")
	var t_left: float = float(session.time_left) if session != null else 0.0
	if store != null:
		store.add(pl, "fake_phone", t_left, null, "Сдал неработающий телефон (муляж)", "phone_box")

	_check_inspection_complete()
	_refresh_inspect_grid()


func _on_inspect_give_extra() -> void:
	if _selected_dead_slot < 0 or _selected_dead_slot >= _slot_data.size():
		return
	var slot: Dictionary = _slot_data[_selected_dead_slot]
	if not bool(slot["claimed"]) or bool(slot["extra_given"]):
		return

	var pl: String = str(slot["place"])
	var session := get_tree().get_first_node_in_group("game_session")
	var perm_reason: String = ""
	if session != null and session.has_method("check_extra_variant_permission"):
		var perm: Dictionary = session.check_extra_variant_permission(pl)
		if not bool(perm.get("allowed", false)):
			return
		perm_reason = str(perm.get("reason", ""))

	var manager := get_tree().get_first_node_in_group("student_manager")
	var student = manager.by_place(pl) if manager != null else null
	if student != null:
		var was_cheating: bool = float(student.copied) > 0.0 or bool(student.is_cheating())
		student.apply_extra_variant("")
		if session != null and session.has_method("consume_extra_variant_permission"):
			session.consume_extra_variant_permission(pl, perm_reason)
		slot["extra_given"] = true
		var emit_reason: String = "valid" if was_cheating else "clean"
		var bus := get_node_or_null("/root/Bus")
		if bus != null:
			bus.emit_signal("sanction_applied", pl, "extra_variant", true, emit_reason)
			bus.emit_signal("variant_changed", pl)
		_inspect_status.text = "%s (%s) получил доп. вариант за муляж телефона!" % [str(slot["name"]), pl]
	_refresh_inspect_grid()


func _update_inspect_actions() -> void:
	if _selected_dead_slot < 0:
		for i in range(_slot_data.size()):
			if bool(_slot_data[i]["checked"]) and bool(_slot_data[i]["dead"]) and not bool(_slot_data[i]["claimed"]):
				_selected_dead_slot = i
				break

	if _selected_dead_slot >= 0 and _selected_dead_slot < _slot_data.size():
		var slot: Dictionary = _slot_data[_selected_dead_slot]
		var can_ask: bool = bool(slot["dead"]) and bool(slot["checked"]) and not bool(slot["claimed"])
		var can_extra: bool = bool(slot["claimed"]) and not bool(slot["extra_given"])
		_ask_btn.disabled = not can_ask
		_extra_btn.visible = bool(slot["claimed"])
		_extra_btn.disabled = not can_extra
		if _extra_btn.visible:
			_extra_btn.text = "+ Доп. вариант (%s)" % str(slot["place"])
	else:
		_ask_btn.disabled = true
		_extra_btn.visible = false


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
	if all_checked and all_dead_claimed:
		_inspection_done = true
		_state = BoxState.INSPECTED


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
	dim.color = Color(0.0, 0.0, 0.0, 0.65)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_inspect_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_inspect_root.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(760.0, 420.0)
	var c_st := StyleBoxFlat.new()
	c_st.bg_color = Color(0.06, 0.08, 0.11, 0.98)
	c_st.border_color = Color(0.32, 0.56, 0.78, 1.0)
	c_st.set_border_width_all(2)
	c_st.set_corner_radius_all(8)
	c_st.set_content_margin_all(16)
	card.add_theme_stylebox_override("panel", c_st)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	card.add_child(vbox)

	var title := Label.new()
	title.text = "Проверка телефонов в коробке (нажмите на каждый, чтобы включить)"
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	vbox.add_child(title)

	_inspect_grid = GridContainer.new()
	_inspect_grid.columns = 5
	_inspect_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inspect_grid.add_theme_constant_override("h_separation", 8)
	_inspect_grid.add_theme_constant_override("v_separation", 8)
	vbox.add_child(_inspect_grid)

	_slot_buttons.clear()
	for i in range(15):
		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(126.0, 64.0)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
		b.pressed.connect(_on_slot_pressed.bind(i))
		_inspect_grid.add_child(b)
		_slot_buttons.append(b)

	_inspect_status = Label.new()
	_inspect_status.text = "Нажмите на телефон или Проверить все по очереди"
	_inspect_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspect_status.add_theme_font_size_override("font_size", 13)
	_inspect_status.add_theme_color_override("font_color", Color(0.82, 0.88, 0.96))
	vbox.add_child(_inspect_status)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	vbox.add_child(footer)

	var check_all_btn := Button.new()
	check_all_btn.text = "Проверить все по очереди"
	check_all_btn.custom_minimum_size = Vector2(180.0, 36.0)
	check_all_btn.focus_mode = Control.FOCUS_NONE
	check_all_btn.pressed.connect(_on_check_all_pressed)
	footer.add_child(check_all_btn)

	_ask_btn = Button.new()
	_ask_btn.text = "Спросить: Чей это телефон?"
	_ask_btn.custom_minimum_size = Vector2(210.0, 36.0)
	_ask_btn.disabled = true
	_ask_btn.focus_mode = Control.FOCUS_NONE
	_ask_btn.pressed.connect(_on_ask_whose_pressed)
	footer.add_child(_ask_btn)

	_extra_btn = Button.new()
	_extra_btn.text = "+ Доп. вариант"
	_extra_btn.custom_minimum_size = Vector2(170.0, 36.0)
	_extra_btn.visible = false
	_extra_btn.focus_mode = Control.FOCUS_NONE
	_extra_btn.pressed.connect(_on_inspect_give_extra)
	footer.add_child(_extra_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)

	var close_btn := Button.new()
	close_btn.text = "Закрыть"
	close_btn.custom_minimum_size = Vector2(100.0, 36.0)
	close_btn.focus_mode = Control.FOCUS_NONE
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

	# Перегородки 5x3 (4 продольных, 2 поперечных).
	var inner_w: float = 0.332
	var inner_d: float = 0.192
	for c in range(1, 5):
		var px: float = -inner_w * 0.5 + (inner_w / 5.0) * float(c)
		_add_part(Vector3(0.006, 0.082, inner_d), Vector3(px, 0.046, 0.0), div_mat)
	for r in range(1, 3):
		var pz: float = -inner_d * 0.5 + (inner_d / 3.0) * float(r)
		_add_part(Vector3(inner_w, 0.082, 0.006), Vector3(0.0, 0.046, pz), div_mat)

	# Табличка "ТЕЛЕФОНЫ" на стороне преподавателя (+Z).
	var tag := Label3D.new()
	tag.text = "ТЕЛЕФОНЫ"
	tag.position = Vector3(0.0, 0.06, 0.114)
	tag.font_size = 20
	tag.pixel_size = 0.0016
	tag.modulate = Color(0.95, 0.92, 0.85)
	tag.outline_size = 4
	tag.outline_modulate = Color(0.12, 0.08, 0.04)
	add_child(tag)

	# 15 скрытых 3D-смартфонов в ячейках 5x3.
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
