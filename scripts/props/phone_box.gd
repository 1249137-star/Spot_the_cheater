class_name PhoneBox
extends StaticBody3D

## Деревянный органайзер для телефонов на 15 ячеек на столе преподавателя.
## Позволяет собрать телефоны, пересчитать, пригрозить за несдачу,
## визуально проверить каждый смартфон кнопкой питания и выявить муляж.

const NpcWalkerScript = preload("res://scripts/characters/npc_walker.gd")
const UiStyle := preload("res://scripts/ui/ui_style.gd")

enum BoxState {
	IDLE,
	COLLECTING,
	COLLECTED_UNCOUNTED,
	MISSING_FOUND,
	READY_TO_INSPECT,
	INSPECTED,
}

const BOX_TABLE_POS := Vector3(0.72, 0.745, 1.92)
const DROP_POINT := Vector3(1.48, 0.0, 1.92)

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
var _screen_carrier_lbl: Label = null
var _screen_top_lbl: Label = null
var _screen_clock_lbl: Label = null
var _screen_notif_lbl: Label = null
var _screen_dead_lbl: Label = null
var _power_phone_btn: Button = null
var _airplane_btn: Button = null
var _prev_btn: Button = null
var _next_btn: Button = null
var _ask_btn: Button = null

const CARRIERS: PackedStringArray = ["A1 4G", "MTS LTE", "life:) 4G"]
const PHONE_BODY_COLORS: Array[Color] = [
	Color(0.92, 0.93, 0.95), # белый
	Color(0.11, 0.17, 0.30), # тёмно-синий
	Color(0.46, 0.48, 0.52), # серый
	Color(0.07, 0.07, 0.09), # чёрный
]
const PHONE_WALLPAPERS: PackedStringArray = [
	"res://assets/ui/phone_wallpapers/wall_1.jpg",
	"res://assets/ui/phone_wallpapers/wall_2.jpg",
	"res://assets/ui/phone_wallpapers/wall_3.jpg",
	"res://assets/ui/phone_wallpapers/wall_4.jpg",
	"res://assets/ui/phone_wallpapers/wall_5.jpg",
]

var _screen_wall_rect: TextureRect = null
var _held_frame_mat: StandardMaterial3D = null

const WALL_PALETTE: Array[Color] = [
	Color(0.09, 0.30, 0.58),
	Color(0.11, 0.42, 0.34),
	Color(0.36, 0.16, 0.46),
	Color(0.42, 0.24, 0.14),
	Color(0.10, 0.38, 0.48),
]
const PHONE_NOTIFS: PackedStringArray = [
	"Telegram: Вышел за кофе, вернусь к 2-й паре",
	"Расписание: ТРПО, ауд. 204",
	"VK: Скинь потом фото конспекта",
	"Погода: +4 C, переменная облачность",
	"Будильник: Перенесён на 09:00",
	"YouTube: Паттерны проектирования за 10 минут",
]

var _inspect_open: bool = false
var _inspection_done: bool = false
var _slot_data: Array = []
var _current_slot: int = 0
var _culprit_scene_active: bool = false
var _replacing_slots: Dictionary = {}

var _held_phone: Node3D = null
var _held_power_btn_mesh: MeshInstance3D = null
var _held_viewport: SubViewport = null
var _held_screen_mat: StandardMaterial3D = null
var _phone_tween: Tween = null
var _phone_animating: bool = false
var _active_slot_mesh_idx: int = -1
var _hand_base_xform := Transform3D.IDENTITY
var _hand_bob_time: float = 0.0
var _center_click_area: Control = null
var box_enabled: bool = true
var _collision_shape: CollisionShape3D = null
var _lesson_ended: bool = false



# --- Публичное состояние и взаимодействие ---
## Включает или выключает коробку телефонов (доступна после бонуса магазина).
func set_box_enabled(enabled: bool) -> void:
	box_enabled = enabled
	visible = enabled
	if _collision_shape != null:
		_collision_shape.disabled = not enabled
	if not enabled:
		force_close()
		if _prompt_panel != null:
			_prompt_panel.visible = false


func _ready() -> void:
	add_to_group("phone_box")
	collision_layer = 1
	collision_mask = 0
	position = BOX_TABLE_POS
	_rng.randomize()
	_build_box_mesh()
	_build_collision()
	_build_prompt_ui()
	_build_held_phone_3d()
	_build_inspect_ui()


func _process(delta: float) -> void:
	if not box_enabled:
		if _prompt_panel != null:
			_prompt_panel.visible = false
		return
	if _inspect_open and _held_phone != null and _held_phone.visible and not _phone_animating:
		_hand_base_xform = _compute_hand_transform()
		_hand_bob_time += delta
		var bob_pos := Vector3(sin(_hand_bob_time * 1.6) * 0.0018, cos(_hand_bob_time * 2.1) * 0.0022, 0.0)
		var bob_rot := Vector3(sin(_hand_bob_time * 1.9) * 0.009, cos(_hand_bob_time * 1.4) * 0.011, 0.0)
		_held_phone.global_transform = _hand_base_xform * Transform3D(Basis.from_euler(bob_rot), bob_pos)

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


func _find_classroom() -> Node3D:
	var scene_root: Node = get_tree().current_scene
	if scene_root == null:
		scene_root = get_parent()
	if scene_root == null:
		return null
	return scene_root.find_child("Classroom", true, false) as Node3D


## Взаимодействие [E] с коробкой: запуск сбора телефонов или открытие осмотра.
func interact() -> void:
	if not box_enabled:
		return
	var session := get_tree().get_first_node_in_group("game_session")
	if session == null or not bool(session.get("lesson_started")):
		_toast("Сначала начните урок", "warn", 2.5)
		return
	if _lesson_ended or _is_lesson_over_in_session(session):
		_toast("Урок окончен — ученики уже забрали телефоны", "info", 2.4)
		return
	if _state == BoxState.IDLE and bool(session.get("intro_walk_active")):
		_toast("Дождитесь, пока все ученики займут свои места!", "info", 2.4)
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
			if _filled_count <= 0:
				_toast("В коробке больше нет телефонов", "info", 2.2)
				return
			_open_inspect_ui()



# --- Сбор телефонов учеников ---
func _present_students(manager) -> Array:
	var res: Array = []
	if manager == null:
		return res
	for st in (manager.students as Array):
		if st != null and not bool(st.absent):
			res.append(st)
	return res


func _expected_phone_count() -> int:
	var manager := get_tree().get_first_node_in_group("student_manager")
	var cnt: int = _present_students(manager).size()
	return cnt if cnt > 0 else 9


func _start_initial_collection() -> void:
	var manager := get_tree().get_first_node_in_group("student_manager")
	if manager == null:
		return

	_toast("Преподаватель: Сдаём все телефоны в коробку!", "info", 3.5)
	_play_voice("teacher_phones_collect")
	_state = BoxState.COLLECTING
	_missing_places.clear()

	var all_students: Array = _present_students(manager)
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
	var expected := _expected_phone_count()
	if _filled_count >= expected and _missing_places.is_empty():
		_state = BoxState.READY_TO_INSPECT
		_toast("Пересчёт: %d из %d телефонов. Теперь проверьте каждый телефон [E]!" % [expected, expected], "good", 4.0)
	else:
		_state = BoxState.MISSING_FOUND
		_toast("Пересчёт: %d из %d телефонов! Кто-то не сдал." % [_filled_count, expected], "warn", 4.0)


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

	var classroom := _find_classroom()
	var manager := get_tree().get_first_node_in_group("student_manager")
	var pending: Array[int] = [places_to_add.size()]

	# Отправляем каждого сдающего ученика — пересчёт разблокируется только после сдачи последнего
	for i in range(places_to_add.size()):
		if not is_inside_tree():
			return
		var pl: String = places_to_add[i]
		_send_one_student(classroom, manager, pl, 1, target_total, pending)
		if i < places_to_add.size() - 1:
			var t: float = 0.0
			while t < 0.65 and is_inside_tree():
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
	await walker.walk_route(route_to, 2.05)

	if is_inside_tree():
		walker.play_put_phone()
		await get_tree().create_timer(0.36, true).timeout
		if is_inside_tree():
			_set_filled_count(mini(_filled_count + chunk, target_total))

	# Сразу засчитываем сдачу в коробке, пока ученик возвращается к парте
	pending[0] -= 1

	var route_back: Array[Vector3] = NpcWalkerScript.reverse_route(route_to)
	await walker.walk_route(route_back, 2.05)

	if is_instance_valid(walker):
		walker.queue_free()
	if is_inside_tree() and not was_awaiting and (st == null or not bool(st.awaiting_lab_check)):
		NpcWalkerScript.set_seated_student_visible(classroom, place, true)


func _set_filled_count(count: int) -> void:
	_filled_count = clampi(count, 0, _phone_meshes.size())
	for i in range(_phone_meshes.size()):
		_phone_meshes[i].visible = i < _filled_count


## Истина, если в коробке уже есть собранные телефоны.
func has_collected_phones() -> bool:
	return _filled_count > 0


## Сообщает коробке, что пара закончилась.
func mark_lesson_ended() -> void:
	_lesson_ended = true
	force_close()



# --- Состояние коробки и завершение пары ---
func _is_lesson_over_in_session(session: Node) -> bool:
	if session == null:
		return false
	if bool(session.get("finished")):
		return true
	var ctrl = session.get("controller")
	if ctrl != null and ctrl.get("phase") != null:
		var p := str(ctrl.get("phase"))
		return p == "Resolving" or p == "Result"
	return false


## Выдаёт один телефон ученику при выходе из класса; true при успехе.
func take_one_phone() -> bool:
	if _filled_count <= 0:
		return false
	_set_filled_count(_filled_count - 1)
	if _filled_count <= 0:
		_lesson_ended = true
		_slot_data.clear()
		_active_slot_mesh_idx = -1
		force_close()
	return true


## Текущее состояние коробки (фаза сбора).
func get_box_state() -> int:
	return _state


## Истина, если все телефоны в коробке уже проверены.
func is_inspection_done() -> bool:
	if not box_enabled:
		return true
	return _inspection_done


## Истина, если открыт режим осмотра телефонов.
func is_inspect_open() -> bool:
	return _inspect_open


## Принудительно закрывает осмотр и возвращает телефон на место.
func force_close() -> void:
	_kill_phone_tween()
	_phone_animating = false
	if _active_slot_mesh_idx >= 0 and _active_slot_mesh_idx < _phone_meshes.size():
		_phone_meshes[_active_slot_mesh_idx].visible = (_active_slot_mesh_idx < _filled_count)
		_active_slot_mesh_idx = -1
	if _held_phone != null:
		_held_phone.visible = false
		_held_phone.scale = Vector3.ONE
	for sl in _slot_data:
		if bool(sl.get("dead", false)) and bool(sl.get("claimed", false)) and _dummy_phone_mesh != null:
			_dummy_phone_mesh.visible = true
			break
	if _inspect_open:
		_inspect_open = false
		if _inspect_root != null:
			_inspect_root.visible = false
		var player := get_tree().get_first_node_in_group("player")
		if player != null and player.has_method("set_controls_enabled"):
			player.set_controls_enabled(true)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_check_inspection_complete()



# --- Подсказки и озвучка ---
func _current_prompt_text() -> String:
	var session := get_tree().get_first_node_in_group("game_session")
	if _lesson_ended or _is_lesson_over_in_session(session):
		return "Урок окончен — коробка пуста" if _filled_count <= 0 else "Урок окончен — ученики забирают телефоны"
	if _state == BoxState.IDLE and session != null and bool(session.get("intro_walk_active")):
		return "Дождитесь, пока ученики рассядутся по местам..."
	match _state:
		BoxState.IDLE:
			return "[E] Попросить сдать телефоны"
		BoxState.COLLECTING:
			return "Ученики несут телефоны..."
		BoxState.COLLECTED_UNCOUNTED:
			return "[E] Пересчитать телефоны"
		BoxState.MISSING_FOUND:
			return "[E] Пригрозить +вариантом и досдать (%d/%d)" % [_filled_count, _expected_phone_count()]
		BoxState.READY_TO_INSPECT:
			return "[E] Взять и проверить телефоны (%d/%d)" % [_filled_count, _expected_phone_count()]
		BoxState.INSPECTED:
			return "[E] Коробка проверена (осмотреть снова)"
	return "[E] Коробка для телефонов"


func _play_voice(key: String) -> void:
	var vm := get_tree().get_first_node_in_group("voice_manager")
	if vm != null and vm.has_method("play_voice"):
		vm.play_voice(key, 1.0, "dialogue")



# --- Осмотр телефонов: ввод, навигация и проверки ---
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
		elif event.physical_keycode == KEY_F:
			_on_airplane_off_pressed()
			get_viewport().set_input_as_handled()


## Открывает 3D-осмотр коробки и выбирает первый телефон.
func _open_inspect_ui() -> void:
	if _inspect_open:
		return
	if _slot_data.is_empty():
		_init_inspect_slots()

	# Автоматически выбираем первый непроверенный или проблемный (муляж / полёт / без SIM) слот
	for i in range(_slot_data.size()):
		var sl: Dictionary = _slot_data[i]
		var need_action: bool = bool(sl["dead"]) or bool(sl.get("airplane_mode", false)) or not bool(sl.get("has_sim", true))
		if not bool(sl["checked"]) or (need_action and not bool(sl["claimed"])):
			_current_slot = i
			break

	_inspect_open = true
	_hand_bob_time = 0.0
	_inspect_root.visible = true
	var overlay := get_tree().get_first_node_in_group("cctv_overlay")
	if overlay != null and bool(overlay.get("is_open")) and overlay.has_method("close"):
		overlay.close()
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("set_controls_enabled"):
		player.set_controls_enabled(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_hand_base_xform = _compute_hand_transform()
	_refresh_inspect_view()
	_take_slot_to_hand(_current_slot, true)


## Закрывает осмотр, возвращает камеру и управление преподавателю.
func _close_inspect_ui() -> void:
	if not _inspect_open:
		return
	_inspect_open = false
	if _inspect_root != null:
		_inspect_root.visible = false
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("set_controls_enabled"):
		player.set_controls_enabled(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_check_inspection_complete()
	if _active_slot_mesh_idx >= 0:
		_put_back_from_hand(_active_slot_mesh_idx)


func _init_inspect_slots() -> void:
	_slot_data.clear()
	_current_slot = 0
	var manager := get_tree().get_first_node_in_group("student_manager")
	if manager == null:
		return

	var students: Array = _present_students(manager)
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
	var is_tut: bool = bool(manager.get("tutorial_mode"))
	var air_indices: Array[int] = []
	for i in range(students.size()):
		var st = students[i]
		var pl := str(st.place)
		var is_dead_slot: bool = dead_places.has(pl)
		_slot_data.append({
			"idx": i,
			"place": pl,
			"name": str(st.name),
			"dead": is_dead_slot,
			"checked": false,
			"claimed": false,
			"airplane_mode": false,
			"has_sim": true,
			"carrier": CARRIERS[_rng.randi_range(0, CARRIERS.size() - 1)],
			"wall_col": WALL_PALETTE[_rng.randi_range(0, WALL_PALETTE.size() - 1)],
			"wall_path": PHONE_WALLPAPERS[_rng.randi_range(0, PHONE_WALLPAPERS.size() - 1)],
			"body_col": PHONE_BODY_COLORS[i % PHONE_BODY_COLORS.size()],
			"battery": _rng.randi_range(22, 99),
			"notif": PHONE_NOTIFS[_rng.randi_range(0, PHONE_NOTIFS.size() - 1)],
			"clock": "09:%02d" % _rng.randi_range(35, 58),
		})
		if not is_dead_slot:
			air_indices.append(i)

	_shuffle_array(air_indices)
	var air_cnt: int = 1 if is_tut else mini(_rng.randi_range(2, 3), air_indices.size())
	for k in range(mini(air_cnt, air_indices.size())):
		var s_idx: int = air_indices[k]
		_slot_data[s_idx]["airplane_mode"] = true
		if not is_tut and k == 0 and _rng.randf() < 0.55:
			_slot_data[s_idx]["has_sim"] = false


func _on_slot_pressed(idx: int) -> void:
	if idx < 0 or idx >= _slot_data.size() or idx == _current_slot:
		return
	_switch_slot_animated(idx)


func _on_prev_phone() -> void:
	if _slot_data.is_empty():
		return
	var target: int = (_current_slot - 1 + _slot_data.size()) % _slot_data.size()
	if target != _current_slot:
		_switch_slot_animated(target)


func _on_next_phone() -> void:
	if _slot_data.is_empty():
		return
	var target: int = (_current_slot + 1) % _slot_data.size()
	if target != _current_slot:
		_switch_slot_animated(target)


func _switch_slot_animated(new_idx: int) -> void:
	var use_anim: bool = _inspect_open
	if _phone_animating and use_anim:
		return
	if _active_slot_mesh_idx >= 0 and _inspect_open:
		await _put_back_from_hand(_active_slot_mesh_idx)
		if not is_inside_tree() or not _inspect_open:
			return
	_current_slot = new_idx
	_refresh_inspect_view()
	_take_slot_to_hand(_current_slot, use_anim)


## Кнопка питания: отмечает телефон проверенным и показывает реакцию экрана или муляж.
func _on_power_phone_pressed() -> void:
	if _current_slot < 0 or _current_slot >= _slot_data.size():
		return
	# Если телефон ещё летит в руку, сразу фиксируем перед глазами и нажимаем кнопку
	if _phone_animating and _held_phone != null and _active_slot_mesh_idx == _current_slot:
		_kill_phone_tween()
		_held_phone.global_transform = _hand_base_xform
		_held_phone.scale = Vector3.ONE
		_phone_animating = false
	elif _phone_animating:
		return

	var slot_idx: int = _current_slot
	var slot: Dictionary = _slot_data[slot_idx]
	if bool(slot["checked"]):
		return
	slot["checked"] = true
	if UiFx != null:
		UiFx.play_click()

	_animate_side_button_press()
	_check_inspection_complete()
	_refresh_inspect_view()

	if not bool(slot["dead"]):
		if _held_screen_mat != null and is_inside_tree():
			var stw := create_tween()
			stw.set_parallel(true)
			stw.tween_property(_held_screen_mat, "emission_energy_multiplier", 0.85, 0.20)
			stw.tween_property(_held_screen_mat, "albedo_color", Color(0.45, 0.45, 0.45), 0.20)
		var needs_airplane_or_sim: bool = bool(slot.get("airplane_mode", false)) or not bool(slot.get("has_sim", true))
		if not needs_airplane_or_sim:
			_sequence_return_and_next(slot_idx)
	else:
		# Лёгкий тактильный толчок: муляж не реагирует на кнопку питания
		if _held_phone != null and is_inside_tree():
			var tap_xf := _hand_base_xform * Transform3D(Basis.from_euler(Vector3(0.0, 0.0, deg_to_rad(-3.5))), Vector3(-0.004, -0.003, 0.0))
			var ttw := create_tween()
			ttw.tween_property(_held_phone, "global_transform", tap_xf, 0.07)
			ttw.tween_property(_held_phone, "global_transform", _hand_base_xform, 0.11)


## Выключает режим полёта у проверяемого телефона, чтобы проверить SIM.
func _on_airplane_off_pressed() -> void:
	if _current_slot < 0 or _current_slot >= _slot_data.size():
		return
	var slot_idx: int = _current_slot
	var slot: Dictionary = _slot_data[slot_idx]
	if not bool(slot["checked"]) or bool(slot["dead"]) or not bool(slot.get("airplane_mode", false)):
		return
	slot["airplane_mode"] = false
	if UiFx != null:
		UiFx.play_click()
	_check_inspection_complete()
	_refresh_inspect_view()
	if bool(slot.get("has_sim", true)):
		_sequence_return_and_next(slot_idx)


func _sequence_return_and_next(from_idx: int) -> void:
	if not is_inside_tree():
		return
	await get_tree().create_timer(0.48, true).timeout
	if not is_inside_tree() or not _inspect_open or _current_slot != from_idx:
		return

	var next_idx: int = -1
	for step in range(1, _slot_data.size() + 1):
		var cand: int = (from_idx + step) % _slot_data.size()
		var sl: Dictionary = _slot_data[cand]
		var unresolved: bool = not bool(sl["checked"]) or (not bool(sl["dead"]) and bool(sl.get("airplane_mode", false)))
		if unresolved:
			next_idx = cand
			break

	await _put_back_from_hand(from_idx)
	if not is_inside_tree() or not _inspect_open:
		return
	if next_idx >= 0:
		_current_slot = next_idx
		_refresh_inspect_view()
		_take_slot_to_hand(next_idx, true)
	else:
		_refresh_inspect_view()


## Спрашивает владельца проблемного телефона и запускает сцену с муляжом.
func _on_ask_whose_pressed() -> void:
	if _current_slot < 0 or _current_slot >= _slot_data.size():
		return
	var slot_idx: int = _current_slot
	var slot: Dictionary = _slot_data[slot_idx]
	var is_bad: bool = bool(slot["dead"]) or (bool(slot["checked"]) and not bool(slot.get("has_sim", true)))
	if not is_bad or bool(slot["claimed"]):
		return

	var was_dead: bool = bool(slot["dead"])
	slot["claimed"] = true
	slot["replacing"] = true
	_replacing_slots[slot_idx] = true
	_culprit_scene_active = true
	var pl: String = str(slot["place"])
	var st_name: String = str(slot["name"])

	_play_voice("teacher_phone_whose")
	if was_dead:
		_toast("Преподаватель: Чей это неработающий муляж?!", "warn", 3.2)
	else:
		_toast("Преподаватель: Чей это телефон без SIM-карты?!", "warn", 3.2)

	var manager := get_tree().get_first_node_in_group("student_manager")
	var st = manager.by_place(pl) if manager != null else null
	if st != null:
		st.fake_phone_caught = true

	var store := get_tree().get_first_node_in_group("evidence_store")
	var session := get_tree().get_first_node_in_group("game_session")
	var t_left: float = float(session.time_left) if session != null else 0.0
	if store != null:
		var reason_txt: String = "Сдал муляж телефона (настоящий донесён)" if was_dead else "Сдал пустышку без SIM (настоящий донесён)"
		store.add(pl, "fake_phone", t_left, null, reason_txt, "phone_box")

	if _dummy_phone_mesh != null:
		_dummy_phone_mesh.visible = true
	if slot_idx >= 0 and slot_idx < _phone_meshes.size():
		_phone_meshes[slot_idx].visible = false

	_check_inspection_complete()
	if _inspect_open:
		_refresh_inspect_view()
		_sequence_return_and_next(slot_idx)
	else:
		_animate_place_dummy_on_table(false)

	# Автоматический плавный поворот камеры преподавателя на ученика, чей муляж обнаружен,
	# с возвратом взгляда на коробку, чтобы проверка остальных телефонов не срывалась
	var player := get_tree().get_first_node_in_group("player")
	var classroom := _find_classroom()
	if player != null and player.has_method("look_at_world_point") and classroom != null:
		var look_target: Vector3 = NpcWalkerScript.get_seat_pos(classroom, pl) + Vector3(0.0, 1.15, 0.0)
		player.look_at_world_point(look_target, 0.40)
		_restore_camera_to_box_after(player, 1.35)

	_play_fake_phone_culprit_scene(pl, st_name, slot_idx)



# --- Анимации и сцена с муляжом ---
func _restore_camera_to_box_after(player: Node, delay_sec: float) -> void:
	await get_tree().create_timer(delay_sec, true).timeout
	if not is_inside_tree() or not _inspect_open or not is_instance_valid(player):
		return
	if player.has_method("look_at_world_point"):
		player.look_at_world_point(global_position + Vector3(0.0, 0.08, 0.0), 0.40)


func _play_fake_phone_culprit_scene(place: String, student_name: String, slot_idx: int = -1) -> void:
	if not is_inside_tree():
		return
	var classroom := _find_classroom()
	var manager := get_tree().get_first_node_in_group("student_manager")
	var st = manager.by_place(place) if manager != null else null

	await get_tree().create_timer(1.0, true).timeout
	if not is_inside_tree():
		_finish_slot_replace(slot_idx)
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

	var vm := get_tree().get_first_node_in_group("voice_manager")
	if vm != null and vm.has_method("play_student_voice"):
		vm.play_student_voice("student_phone_mine", place, 1.0, "dialogue")
	else:
		_play_voice("student_phone_mine")
	_toast("%s (%s) встал: «Извините, это мой... Сейчас сдам настоящий!»" % [student_name, place], "info", 3.5)

	await get_tree().create_timer(1.25, true).timeout
	if not is_inside_tree():
		if is_instance_valid(walker):
			walker.queue_free()
		_finish_slot_replace(slot_idx)
		return

	var route_to: Array[Vector3] = NpcWalkerScript.build_desk_to_point_route(classroom, place, DROP_POINT)
	await walker.walk_route(route_to, 1.95)

	if is_inside_tree():
		walker.play_nod()
		# Сданный взамен муляжа настоящий телефон становится рабочим в коробке
		if slot_idx >= 0 and slot_idx < _slot_data.size():
			var sl: Dictionary = _slot_data[slot_idx]
			sl["dead"] = false
			sl["has_sim"] = true
			sl["airplane_mode"] = false
			sl["checked"] = true
			sl["claimed"] = true
			sl["notif"] = "Настоящий телефон (%s)" % student_name
		_finish_slot_replace(slot_idx)
		if slot_idx >= 0 and slot_idx < _phone_meshes.size() and _active_slot_mesh_idx != slot_idx:
			_phone_meshes[slot_idx].visible = true
		if _inspect_open:
			_refresh_inspect_view()
		_toast("Муляж остался на столе! Настоящий в коробке, %s (%s) отмечен в Excel" % [student_name, place], "good", 4.5)

	var route_back: Array[Vector3] = NpcWalkerScript.reverse_route(route_to)
	await walker.walk_route(route_back, 1.95)

	if is_instance_valid(walker):
		walker.queue_free()
	if is_inside_tree() and (st == null or not bool(st.awaiting_lab_check)):
		NpcWalkerScript.set_seated_student_visible(classroom, place, true)

	_finish_slot_replace(slot_idx)
	_check_inspection_complete()


func _finish_slot_replace(slot_idx: int) -> void:
	if slot_idx >= 0 and slot_idx < _slot_data.size():
		(_slot_data[slot_idx] as Dictionary).erase("replacing")
	_replacing_slots.erase(slot_idx)
	_culprit_scene_active = not _replacing_slots.is_empty()


func _kill_phone_tween() -> void:
	if _phone_tween != null and is_instance_valid(_phone_tween):
		_phone_tween.kill()
	_phone_tween = null


func _compute_hand_transform() -> Transform3D:
	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		var cam := player.get_node_or_null("Camera3D") as Camera3D
		if cam != null and cam.is_inside_tree():
			var local_xform := Transform3D(
				Basis.from_euler(Vector3(deg_to_rad(-8.0), deg_to_rad(-5.0), deg_to_rad(1.5))),
				Vector3(0.0, -0.015, -0.29)
			)
			return cam.global_transform * local_xform
	return Transform3D(Basis.IDENTITY, global_position + Vector3(0.0, 0.42, 0.18))


func _take_slot_to_hand(idx: int, animated: bool = true) -> void:
	if _held_phone == null:
		return
	_hand_base_xform = _compute_hand_transform()
	_kill_phone_tween()
	if _active_slot_mesh_idx >= 0 and _active_slot_mesh_idx != idx and _active_slot_mesh_idx < _phone_meshes.size():
		_phone_meshes[_active_slot_mesh_idx].visible = true
	_active_slot_mesh_idx = idx
	if idx >= 0 and idx < _phone_meshes.size():
		_phone_meshes[idx].visible = false

	_hand_base_xform = _compute_hand_transform()
	_apply_screen_visual_for_slot(idx)
	_held_phone.visible = true

	if not animated or not is_inside_tree() or idx < 0 or idx >= _phone_meshes.size():
		_held_phone.global_transform = _hand_base_xform
		_held_phone.scale = Vector3.ONE
		_phone_animating = false
		return

	_phone_animating = true
	var start_xf: Transform3D = _phone_meshes[idx].global_transform
	var lift_xf := Transform3D(start_xf.basis, start_xf.origin + Vector3(0.0, 0.14, 0.0))
	_held_phone.global_transform = start_xf
	_held_phone.scale = Vector3(0.66, 0.78, 1.0)

	_phone_tween = create_tween()
	_phone_tween.set_parallel(true)
	_phone_tween.tween_property(_held_phone, "global_transform", lift_xf, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_phone_tween.tween_property(_held_phone, "scale", Vector3(0.84, 0.90, 1.0), 0.11)
	_phone_tween.set_parallel(false)
	_phone_tween.tween_property(_held_phone, "global_transform", _hand_base_xform, 0.21).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_phone_tween.parallel().tween_property(_held_phone, "scale", Vector3.ONE, 0.21)
	await _phone_tween.finished
	_phone_animating = false


func _put_back_from_hand(idx: int) -> void:
	if _held_phone == null:
		return
	_kill_phone_tween()
	if not is_inside_tree() or idx < 0 or idx >= _phone_meshes.size():
		_held_phone.visible = false
		_held_phone.scale = Vector3.ONE
		if idx >= 0 and idx < _phone_meshes.size():
			_phone_meshes[idx].visible = not bool((_slot_data[idx] as Dictionary).get("replacing", false))
		if _active_slot_mesh_idx == idx:
			_active_slot_mesh_idx = -1
		_phone_animating = false
		return

	_phone_animating = true
	var end_xf: Transform3D = _phone_meshes[idx].global_transform
	var lift_xf := Transform3D(end_xf.basis, end_xf.origin + Vector3(0.0, 0.14, 0.0))
	_phone_tween = create_tween()
	_phone_tween.set_parallel(true)
	_phone_tween.tween_property(_held_phone, "global_transform", lift_xf, 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_phone_tween.tween_property(_held_phone, "scale", Vector3(0.84, 0.90, 1.0), 0.15)
	_phone_tween.set_parallel(false)
	_phone_tween.tween_property(_held_phone, "global_transform", end_xf, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_phone_tween.parallel().tween_property(_held_phone, "scale", Vector3(0.66, 0.78, 1.0), 0.11)
	await _phone_tween.finished
	if is_instance_valid(_held_phone):
		_held_phone.visible = false
		_held_phone.scale = Vector3.ONE
	if idx >= 0 and idx < _phone_meshes.size():
		_phone_meshes[idx].visible = not bool((_slot_data[idx] as Dictionary).get("replacing", false))
	if _active_slot_mesh_idx == idx:
		_active_slot_mesh_idx = -1
	_phone_animating = false


func _animate_side_button_press() -> void:
	if _held_power_btn_mesh == null or not is_inside_tree():
		return
	var btw := create_tween()
	btw.tween_property(_held_power_btn_mesh, "position:x", 0.0355, 0.06)
	btw.tween_property(_held_power_btn_mesh, "position:x", 0.0382, 0.08)


func _animate_place_dummy_on_table(animated: bool = true) -> void:
	if not animated or _held_phone == null or _dummy_phone_mesh == null or not is_inside_tree():
		_kill_phone_tween()
		_phone_animating = false
		if _held_phone != null:
			_held_phone.visible = false
			_held_phone.scale = Vector3.ONE
		if _dummy_phone_mesh != null:
			_dummy_phone_mesh.visible = true
		_active_slot_mesh_idx = -1
		return

	_kill_phone_tween()
	_phone_animating = true
	_held_phone.visible = true
	# Разворачиваем смартфон экраном вверх, чтобы аккуратно положить его на стол на место муляжа
	var table_basis: Basis = _dummy_phone_mesh.global_transform.basis * Basis.from_euler(Vector3(deg_to_rad(-90.0), 0.0, 0.0))
	var target_xf := Transform3D(table_basis, _dummy_phone_mesh.global_position + Vector3(0.0, 0.008, 0.0))

	_phone_tween = create_tween()
	_phone_tween.tween_property(_held_phone, "global_transform", target_xf, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await _phone_tween.finished
	if is_instance_valid(_held_phone):
		_held_phone.visible = false
		_held_phone.scale = Vector3.ONE
	if is_instance_valid(_dummy_phone_mesh):
		_dummy_phone_mesh.visible = true
	_active_slot_mesh_idx = -1
	_phone_animating = false


func _apply_screen_visual_for_slot(idx: int) -> void:
	if _held_screen_mat == null or idx < 0 or idx >= _slot_data.size():
		return
	var sl: Dictionary = _slot_data[idx]
	var is_checked: bool = bool(sl["checked"])
	var is_dead: bool = bool(sl["dead"])
	if is_checked and not is_dead:
		_held_screen_mat.emission_energy_multiplier = 0.85
		_held_screen_mat.albedo_color = Color(0.45, 0.45, 0.45)
	else:
		_held_screen_mat.emission_energy_multiplier = 0.0
		_held_screen_mat.albedo_color = Color(0.14, 0.14, 0.16)



# --- Обновление интерфейса осмотра ---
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
				if bool(sl.get("replacing", false)):
					bg = Color(0.20, 0.44, 0.72)
					brd = Color(0.45, 0.78, 1.0)
				elif bool(sl["dead"]) or not bool(sl.get("has_sim", true)):
					bg = Color(0.68, 0.16, 0.16)
					brd = Color(1.0, 0.42, 0.38)
				elif bool(sl.get("airplane_mode", false)):
					bg = Color(0.72, 0.46, 0.12)
					brd = Color(1.0, 0.78, 0.32)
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
	var is_replacing: bool = bool(cur.get("replacing", false))
	var is_air: bool = bool(cur.get("airplane_mode", false))
	var has_sim: bool = bool(cur.get("has_sim", true))

	var scr_st := StyleBoxFlat.new()
	if not is_checked:
		scr_st.bg_color = Color(0.025, 0.025, 0.035)
		_screen_idle_lbl.visible = true
		_screen_on_box.visible = false
		_screen_dead_lbl.visible = false
		_power_phone_btn.disabled = false
		_power_phone_btn.text = "⏻ Питание (ЛКМ / Пробел)"
		if _airplane_btn != null:
			_airplane_btn.disabled = true
		_ask_btn.disabled = true
		_inspect_status.text = "Телефон в руке. Нажмите кнопку питания (ЛКМ по экрану или Пробел)."
		_inspect_status.add_theme_color_override("font_color", Color(0.86, 0.90, 0.96))
	elif is_dead:
		scr_st.bg_color = Color(0.012, 0.012, 0.016)
		_screen_idle_lbl.visible = false
		_screen_on_box.visible = false
		_screen_dead_lbl.visible = false
		_power_phone_btn.disabled = true
		_power_phone_btn.text = "⏻ Экран чёрный"
		if _airplane_btn != null:
			_airplane_btn.disabled = true
		_ask_btn.disabled = is_claimed
		if is_replacing:
			_inspect_status.text = "Ученик %s (%s) несёт настоящий телефон! Можете проверять остальные." % [str(cur["name"]), str(cur["place"])]
			_inspect_status.add_theme_color_override("font_color", Color(0.48, 0.84, 1.0))
		elif is_claimed:
			_inspect_status.text = "Муляж опознан: %s (%s). Не забудьте выдать ему +вариант!" % [str(cur["name"]), str(cur["place"])]
			_inspect_status.add_theme_color_override("font_color", Color(0.95, 0.72, 0.35))
		else:
			_inspect_status.text = "Экран не загорается, это муляж! Нажмите «Спросить: Чей это телефон?»"
			_inspect_status.add_theme_color_override("font_color", Color(0.98, 0.42, 0.38))
	else:
		var wall_c: Color = cur.get("wall_col", Color(0.09, 0.30, 0.56))
		scr_st.bg_color = wall_c
		if _screen_wall_rect != null:
			var w_tex := load(str(cur.get("wall_path", ""))) as Texture2D
			_screen_wall_rect.texture = w_tex
			_screen_wall_rect.visible = (w_tex != null)
		if _held_frame_mat != null:
			_held_frame_mat.albedo_color = cur.get("body_col", Color(0.20, 0.22, 0.26))
		if _screen_carrier_lbl != null:
			if is_air:
				_screen_carrier_lbl.text = "✈ Полёт"
				_screen_carrier_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.38))
			elif not has_sim:
				_screen_carrier_lbl.text = "Нет SIM"
				_screen_carrier_lbl.add_theme_color_override("font_color", Color(1.0, 0.40, 0.36))
			else:
				_screen_carrier_lbl.text = str(cur.get("carrier", "A1 4G"))
				_screen_carrier_lbl.add_theme_color_override("font_color", Color(0.90, 0.98, 1.0))
		if _screen_top_lbl != null:
			_screen_top_lbl.text = "%d%%" % int(cur.get("battery", 85))
		if _screen_clock_lbl != null:
			_screen_clock_lbl.text = str(cur.get("clock", "09:41"))
		if _screen_notif_lbl != null:
			_screen_notif_lbl.text = str(cur.get("notif", "Уведомлений нет"))
		_screen_idle_lbl.visible = false
		_screen_on_box.visible = true
		_screen_dead_lbl.visible = false
		_power_phone_btn.disabled = true
		_power_phone_btn.text = "⏻ Включён"
		if _airplane_btn != null:
			_airplane_btn.disabled = not is_air
		_ask_btn.disabled = has_sim or is_claimed

		if is_air:
			_inspect_status.text = "Включён режим полёта! Нажмите «✈ Выкл. полёт (F)», чтобы проверить SIM-карту."
			_inspect_status.add_theme_color_override("font_color", Color(1.0, 0.80, 0.34))
		elif not has_sim:
			if is_replacing:
				_inspect_status.text = "Ученик %s (%s) несёт настоящий телефон! Можете проверять остальные." % [str(cur["name"]), str(cur["place"])]
				_inspect_status.add_theme_color_override("font_color", Color(0.48, 0.84, 1.0))
			elif is_claimed:
				_inspect_status.text = "Пустышка без SIM опознана (%s, %s)." % [str(cur["name"]), str(cur["place"])]
				_inspect_status.add_theme_color_override("font_color", Color(0.95, 0.72, 0.35))
			else:
				_inspect_status.text = "Слева сверху «Нет SIM»! Нажмите «Спросить: Чей это телефон?»"
				_inspect_status.add_theme_color_override("font_color", Color(0.98, 0.42, 0.38))
		elif _inspection_done:
			_inspect_status.text = "Все 15 телефонов проверены! Закройте (Esc) и отправьте ЛР в Google Класс."
			_inspect_status.add_theme_color_override("font_color", Color(0.45, 0.92, 0.60))
		else:
			_inspect_status.text = "SIM-карта активна (%s), рабочий стол в порядке! Кладу в коробку..." % str(cur.get("carrier", "A1 4G"))
			_inspect_status.add_theme_color_override("font_color", Color(0.45, 0.92, 0.60))

	_phone_screen.add_theme_stylebox_override("panel", scr_st)
	if not is_checked or is_dead:
		_apply_screen_visual_for_slot(_current_slot)


func _style_dot_btn(btn: Button, bg: Color, border: Color, current: bool) -> void:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(3 if current else 1)
	st.set_corner_radius_all(6)
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", st)
	btn.add_theme_stylebox_override("pressed", st)


## Проверяет, все ли телефоны осмотрены, и завершает инспекцию.
func _check_inspection_complete() -> void:
	if _slot_data.is_empty():
		return
	var all_checked: bool = true
	var all_resolved: bool = true
	for slot in _slot_data:
		if not bool(slot["checked"]):
			all_checked = false
		var is_bad: bool = bool(slot["dead"]) or not bool(slot.get("has_sim", true))
		if is_bad and not bool(slot["claimed"]):
			all_resolved = false
		if not bool(slot["dead"]) and bool(slot.get("airplane_mode", false)):
			all_resolved = false
	if all_checked and all_resolved and not _inspection_done:
		_inspection_done = true
		_state = BoxState.INSPECTED
		_toast("Все телефоны проверены! Откройте ПК -> Google и отправьте лабораторную!", "good", 4.5)



# --- Сборка 3D-телефона и UI осмотра ---
## Создаёт 3D-модель телефона в руке преподавателя (корпус, экран, кнопки).
func _build_held_phone_3d() -> void:
	_held_viewport = SubViewport.new()
	_held_viewport.name = "HeldPhoneScreenViewport"
	_held_viewport.size = Vector2i(240, 480)
	_held_viewport.transparent_bg = false
	_held_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_held_viewport)

	_phone_screen = Panel.new()
	_phone_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_phone_screen.custom_minimum_size = Vector2(240.0, 480.0)
	var init_scr_st := StyleBoxFlat.new()
	init_scr_st.bg_color = Color(0.025, 0.025, 0.035)
	_phone_screen.add_theme_stylebox_override("panel", init_scr_st)
	_held_viewport.add_child(_phone_screen)

	_screen_wall_rect = TextureRect.new()
	_screen_wall_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen_wall_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_screen_wall_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_screen_wall_rect.visible = false
	_phone_screen.add_child(_screen_wall_rect)

	_screen_idle_lbl = Label.new()
	_screen_idle_lbl.text = "Экран выключен\n\nНажмите кнопку питания\nсправа или пробел"
	_screen_idle_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen_idle_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_screen_idle_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_screen_idle_lbl.add_theme_font_size_override("font_size", 14)
	_screen_idle_lbl.add_theme_color_override("font_color", Color(0.45, 0.50, 0.58))
	_phone_screen.add_child(_screen_idle_lbl)

	_screen_dead_lbl = Label.new()
	_screen_dead_lbl.text = ""
	_screen_dead_lbl.visible = false
	_phone_screen.add_child(_screen_dead_lbl)

	_screen_on_box = VBoxContainer.new()
	_screen_on_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen_on_box.offset_left = 10.0
	_screen_on_box.offset_top = 8.0
	_screen_on_box.offset_right = -10.0
	_screen_on_box.offset_bottom = -8.0
	_screen_on_box.visible = false
	_screen_on_box.add_theme_constant_override("separation", 8)
	_phone_screen.add_child(_screen_on_box)

	# Строка состояния + Dynamic Island в верхней части экрана блокировки
	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 4)
	_screen_on_box.add_child(status_row)

	_screen_carrier_lbl = Label.new()
	_screen_carrier_lbl.text = "A1 5G"
	_screen_carrier_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_screen_carrier_lbl.add_theme_font_size_override("font_size", 11)
	_screen_carrier_lbl.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0))
	status_row.add_child(_screen_carrier_lbl)

	var island := PanelContainer.new()
	island.custom_minimum_size = Vector2(68.0, 14.0)
	var isl_st := StyleBoxFlat.new()
	isl_st.bg_color = Color(0.03, 0.03, 0.04, 0.98)
	isl_st.border_color = Color(1.0, 1.0, 1.0, 0.08)
	isl_st.set_border_width_all(1)
	isl_st.set_corner_radius_all(8)
	island.add_theme_stylebox_override("panel", isl_st)
	status_row.add_child(island)

	var isl_dot_row := HBoxContainer.new()
	isl_dot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	island.add_child(isl_dot_row)
	var isl_cam := ColorRect.new()
	isl_cam.custom_minimum_size = Vector2(6.0, 6.0)
	isl_cam.color = Color(0.10, 0.16, 0.28, 0.95)
	isl_dot_row.add_child(isl_cam)

	_screen_top_lbl = Label.new()
	_screen_top_lbl.text = "100%"
	_screen_top_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_screen_top_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_screen_top_lbl.add_theme_font_size_override("font_size", 11)
	_screen_top_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	status_row.add_child(_screen_top_lbl)

	# Виджет времени в стиле экрана блокировки iPhone (без лишних уведомлений и иконок)
	var clock_wrap := VBoxContainer.new()
	clock_wrap.add_theme_constant_override("separation", 2)
	clock_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_screen_on_box.add_child(clock_wrap)

	var top_pad := Control.new()
	top_pad.custom_minimum_size = Vector2(0.0, 18.0)
	clock_wrap.add_child(top_pad)

	_screen_clock_lbl = Label.new()
	_screen_clock_lbl.text = "09:41"
	_screen_clock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_screen_clock_lbl.add_theme_font_size_override("font_size", 48)
	_screen_clock_lbl.add_theme_color_override("font_color", Color.WHITE)
	_screen_clock_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
	_screen_clock_lbl.add_theme_constant_override("shadow_offset_y", 2)
	clock_wrap.add_child(_screen_clock_lbl)

	var date_sub := Label.new()
	date_sub.text = "Понедельник, 14 декабря"
	date_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	date_sub.add_theme_font_size_override("font_size", 12)
	date_sub.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0, 0.92))
	date_sub.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
	date_sub.add_theme_constant_override("shadow_offset_y", 1)
	clock_wrap.add_child(date_sub)

	# Индикатор жестов (Home Indicator)
	var home_wrap := CenterContainer.new()
	_screen_on_box.add_child(home_wrap)
	var home_pill := PanelContainer.new()
	home_pill.custom_minimum_size = Vector2(78.0, 4.0)
	var hp_st := StyleBoxFlat.new()
	hp_st.bg_color = Color(1.0, 1.0, 1.0, 0.72)
	hp_st.set_corner_radius_all(2)
	home_pill.add_theme_stylebox_override("panel", hp_st)
	home_wrap.add_child(home_pill)

	_held_phone = Node3D.new()
	_held_phone.name = "HeldPhone3D"
	_held_phone.visible = false
	add_child(_held_phone)

	var frame_mi := MeshInstance3D.new()
	var frame_box := BoxMesh.new()
	frame_box.size = Vector3(0.075, 0.152, 0.0085)
	frame_mi.mesh = frame_box
	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.20, 0.22, 0.26)
	frame_mat.metallic = 0.48
	frame_mat.roughness = 0.28
	_held_frame_mat = frame_mat
	frame_mi.material_override = frame_mat
	_held_phone.add_child(frame_mi)

	var glass_mi := MeshInstance3D.new()
	var glass_box := BoxMesh.new()
	glass_box.size = Vector3(0.069, 0.144, 0.0092)
	glass_mi.mesh = glass_box
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.025, 0.025, 0.032)
	glass_mat.roughness = 0.14
	glass_mi.material_override = glass_mat
	_held_phone.add_child(glass_mi)

	_held_screen_mat = StandardMaterial3D.new()
	_held_screen_mat.albedo_color = Color(0.14, 0.14, 0.16)
	_held_screen_mat.roughness = 0.16
	_held_screen_mat.metallic = 0.04
	_held_screen_mat.emission_enabled = true
	_held_screen_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	_held_screen_mat.emission = Color.WHITE
	_held_screen_mat.emission_energy_multiplier = 0.0
	var vp_tex: ViewportTexture = _held_viewport.get_texture()
	_held_screen_mat.albedo_texture = vp_tex
	_held_screen_mat.emission_texture = vp_tex

	var screen_mi := MeshInstance3D.new()
	var scr_quad := QuadMesh.new()
	scr_quad.size = Vector2(0.065, 0.136)
	screen_mi.mesh = scr_quad
	screen_mi.material_override = _held_screen_mat
	screen_mi.position = Vector3(0.0, -0.001, 0.0049)
	_held_phone.add_child(screen_mi)

	var spk_mi := MeshInstance3D.new()
	var spk_box := BoxMesh.new()
	spk_box.size = Vector3(0.018, 0.0022, 0.0012)
	spk_mi.mesh = spk_box
	var spk_mat := StandardMaterial3D.new()
	spk_mat.albedo_color = Color(0.26, 0.28, 0.34)
	spk_mi.material_override = spk_mat
	spk_mi.position = Vector3(0.0, 0.069, 0.0048)
	_held_phone.add_child(spk_mi)

	_held_power_btn_mesh = MeshInstance3D.new()
	var pwr_box := BoxMesh.new()
	pwr_box.size = Vector3(0.004, 0.018, 0.004)
	_held_power_btn_mesh.mesh = pwr_box
	var pwr_mat := StandardMaterial3D.new()
	pwr_mat.albedo_color = Color(0.74, 0.78, 0.85)
	pwr_mat.metallic = 0.55
	pwr_mat.roughness = 0.25
	_held_power_btn_mesh.material_override = pwr_mat
	_held_power_btn_mesh.position = Vector3(0.0382, 0.018, 0.0)
	_held_phone.add_child(_held_power_btn_mesh)

	var cam_island := MeshInstance3D.new()
	var ci_box := BoxMesh.new()
	ci_box.size = Vector3(0.028, 0.030, 0.0032)
	cam_island.mesh = ci_box
	cam_island.material_override = glass_mat
	cam_island.position = Vector3(-0.017, 0.052, -0.0054)
	_held_phone.add_child(cam_island)

	# 3 объектива камеры + вспышка и боковые кнопки смартфона
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.78, 0.82, 0.90)
	ring_mat.metallic = 0.80
	ring_mat.roughness = 0.20
	var lens_mat := StandardMaterial3D.new()
	lens_mat.albedo_color = Color(0.03, 0.06, 0.14)
	lens_mat.metallic = 0.60
	lens_mat.roughness = 0.08

	var ring_mesh := CylinderMesh.new()
	ring_mesh.top_radius = 0.0056
	ring_mesh.bottom_radius = 0.0056
	ring_mesh.height = 0.0022
	ring_mesh.radial_segments = 14
	var lens_mesh := CylinderMesh.new()
	lens_mesh.top_radius = 0.0038
	lens_mesh.bottom_radius = 0.0038
	lens_mesh.height = 0.0026
	lens_mesh.radial_segments = 12

	for l_off in [Vector2(-0.006, 0.006), Vector2(-0.006, -0.007), Vector2(0.006, 0.0)]:
		var lr := MeshInstance3D.new()
		lr.mesh = ring_mesh
		lr.material_override = ring_mat
		lr.rotation.x = PI * 0.5
		lr.position = Vector3(l_off.x, l_off.y, -0.0018)
		cam_island.add_child(lr)
		var lg := MeshInstance3D.new()
		lg.mesh = lens_mesh
		lg.material_override = lens_mat
		lg.rotation.x = PI * 0.5
		lg.position = Vector3(l_off.x, l_off.y, -0.0020)
		cam_island.add_child(lg)

	var flash_mi := MeshInstance3D.new()
	var flash_sph := SphereMesh.new()
	flash_sph.radius = 0.0024
	flash_sph.height = 0.0048
	flash_mi.mesh = flash_sph
	var flash_mat := StandardMaterial3D.new()
	flash_mat.albedo_color = Color(1.0, 0.92, 0.70)
	flash_mat.roughness = 0.20
	flash_mi.material_override = flash_mat
	flash_mi.position = Vector3(0.0065, 0.008, -0.0020)
	cam_island.add_child(flash_mi)

	# Кнопки громкости слева и USB-C снизу
	for vy in [0.024, 0.004]:
		var vol := MeshInstance3D.new()
		var vm := BoxMesh.new()
		vm.size = Vector3(0.0026, 0.013, 0.0034)
		vol.mesh = vm
		vol.material_override = frame_mat
		vol.position = Vector3(-0.038, vy, 0.0)
		_held_phone.add_child(vol)

	var usbc := MeshInstance3D.new()
	var um := BoxMesh.new()
	um.size = Vector3(0.012, 0.0018, 0.0038)
	usbc.mesh = um
	usbc.material_override = lens_mat
	usbc.position = Vector3(0.0, -0.0762, 0.0)
	_held_phone.add_child(usbc)


## Собирает интерфейс осмотра: счётчик, кнопки проверки и подсказки.
func _build_inspect_ui() -> void:
	_inspect_layer = CanvasLayer.new()
	_inspect_layer.layer = 70
	add_child(_inspect_layer)

	_inspect_root = Control.new()
	_inspect_root.visible = false
	_inspect_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_inspect_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_layer.add_child(_inspect_root)

	# Прозрачная центральная область для прямого клика ЛКМ по телефону в руке
	_center_click_area = Control.new()
	_center_click_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_center_click_area.offset_top = 88.0
	_center_click_area.offset_bottom = -132.0
	_center_click_area.mouse_filter = Control.MOUSE_FILTER_PASS
	_center_click_area.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_center_click_area.gui_input.connect(_on_phone_screen_gui_input)
	_inspect_root.add_child(_center_click_area)

	var bar_style := UiStyle.make_panel(
		Color(0.08, 0.09, 0.11, 0.92),
		Color(1.0, 1.0, 1.0, 0.12),
		14,
		1,
		18,
		14.0,
		10.0
	)

	# Верхняя компактная панель слотов 1..15
	var top_center := CenterContainer.new()
	top_center.anchor_left = 0.0
	top_center.anchor_top = 0.0
	top_center.anchor_right = 1.0
	top_center.anchor_bottom = 0.0
	top_center.offset_top = 10.0
	top_center.offset_bottom = 84.0
	top_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_root.add_child(top_center)

	var top_panel := PanelContainer.new()
	top_panel.add_theme_stylebox_override("panel", bar_style)
	top_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	top_center.add_child(top_panel)

	var top_vb := VBoxContainer.new()
	top_vb.add_theme_constant_override("separation", 6)
	top_panel.add_child(top_vb)

	_inspect_title = Label.new()
	_inspect_title.text = "Телефон 1 из 15"
	_inspect_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_inspect_title.add_theme_font_size_override("font_size", 15)
	_inspect_title.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	top_vb.add_child(_inspect_title)

	_dots_box = HBoxContainer.new()
	_dots_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_dots_box.add_theme_constant_override("separation", 5)
	top_vb.add_child(_dots_box)

	_dot_buttons.clear()
	for i in range(15):
		var db := Button.new()
		db.text = str(i + 1)
		db.custom_minimum_size = Vector2(34.0, 26.0)
		db.focus_mode = Control.FOCUS_NONE
		db.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		db.add_theme_font_size_override("font_size", 11)
		db.add_theme_color_override("font_color", Color.WHITE)
		db.pressed.connect(_on_slot_pressed.bind(i))
		_dots_box.add_child(db)
		_dot_buttons.append(db)

	# Нижняя компактная полоса управления (3D-обзор центра экрана остаётся полностью свободным)
	var bot_center := CenterContainer.new()
	bot_center.anchor_left = 0.0
	bot_center.anchor_top = 1.0
	bot_center.anchor_right = 1.0
	bot_center.anchor_bottom = 1.0
	bot_center.offset_top = -124.0
	bot_center.offset_bottom = -12.0
	bot_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_root.add_child(bot_center)

	var bot_panel := PanelContainer.new()
	bot_panel.add_theme_stylebox_override("panel", bar_style)
	bot_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	bot_center.add_child(bot_panel)

	var bot_vb := VBoxContainer.new()
	bot_vb.add_theme_constant_override("separation", 8)
	bot_panel.add_child(bot_vb)

	_inspect_status = Label.new()
	_inspect_status.text = ""
	_inspect_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_inspect_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspect_status.add_theme_font_size_override("font_size", 13)
	bot_vb.add_child(_inspect_status)

	var ctrl_row := HBoxContainer.new()
	ctrl_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ctrl_row.add_theme_constant_override("separation", 8)
	bot_vb.add_child(ctrl_row)

	_prev_btn = Button.new()
	_prev_btn.text = "< Пред."
	_prev_btn.custom_minimum_size = Vector2(92.0, 38.0)
	UiStyle.style_button(_prev_btn, UiStyle.FLUENT_BG_CARD, UiStyle.FLUENT_BG_HOVER, UiStyle.FLUENT_BG_PANEL, Color(1, 1, 1, 0.12), Color(0.95, 0.96, 0.98), 8, 12.0, 6.0, 4)
	_prev_btn.pressed.connect(_on_prev_phone)
	ctrl_row.add_child(_prev_btn)

	_power_phone_btn = Button.new()
	_power_phone_btn.text = "Питание (ЛКМ / Пробел)"
	var pwr_tex := load("res://assets/ui/icons/power.svg") as Texture2D
	if pwr_tex != null:
		_power_phone_btn.icon = pwr_tex
		_power_phone_btn.add_theme_constant_override("icon_max_width", 16)
	_power_phone_btn.custom_minimum_size = Vector2(204.0, 38.0)
	UiStyle.style_button(_power_phone_btn, UiStyle.FLUENT_ACCENT, UiStyle.FLUENT_ACCENT_LIGHT, Color(0.0, 0.36, 0.68), Color(1, 1, 1, 0.18), Color.WHITE, 8, 12.0, 6.0, 4)
	_power_phone_btn.pressed.connect(_on_power_phone_pressed)
	ctrl_row.add_child(_power_phone_btn)

	_airplane_btn = Button.new()
	_airplane_btn.text = "Выкл. полёт (F)"
	var pln_tex := load("res://assets/ui/icons/plane.svg") as Texture2D
	if pln_tex != null:
		_airplane_btn.icon = pln_tex
		_airplane_btn.add_theme_constant_override("icon_max_width", 16)
	_airplane_btn.custom_minimum_size = Vector2(160.0, 38.0)
	_airplane_btn.disabled = true
	UiStyle.style_button(_airplane_btn, Color(0.18, 0.32, 0.48), Color(0.24, 0.42, 0.62), Color(0.14, 0.24, 0.38), Color(1, 1, 1, 0.16), Color.WHITE, 8, 12.0, 6.0, 4)
	_airplane_btn.pressed.connect(_on_airplane_off_pressed)
	ctrl_row.add_child(_airplane_btn)

	_ask_btn = Button.new()
	_ask_btn.text = "Спросить: Чей это телефон?"
	_ask_btn.custom_minimum_size = Vector2(208.0, 38.0)
	_ask_btn.disabled = true
	UiStyle.style_button(_ask_btn, Color(0.56, 0.36, 0.10), Color(0.68, 0.44, 0.12), Color(0.44, 0.28, 0.08), Color(1, 1, 1, 0.16), Color.WHITE, 8, 12.0, 6.0, 4)
	_ask_btn.pressed.connect(_on_ask_whose_pressed)
	ctrl_row.add_child(_ask_btn)

	_next_btn = Button.new()
	_next_btn.text = "След. >"
	_next_btn.custom_minimum_size = Vector2(92.0, 38.0)
	UiStyle.style_button(_next_btn, UiStyle.FLUENT_BG_CARD, UiStyle.FLUENT_BG_HOVER, UiStyle.FLUENT_BG_PANEL, Color(1, 1, 1, 0.12), Color(0.95, 0.96, 0.98), 8, 12.0, 6.0, 4)
	_next_btn.pressed.connect(_on_next_phone)
	ctrl_row.add_child(_next_btn)

	var close_btn := Button.new()
	close_btn.text = "Закрыть (Esc)"
	close_btn.custom_minimum_size = Vector2(122.0, 38.0)
	UiStyle.style_button(close_btn, Color(0.42, 0.14, 0.16), Color(0.56, 0.18, 0.20), Color(0.34, 0.10, 0.12), Color(1, 1, 1, 0.14), Color.WHITE, 8, 12.0, 6.0, 4)
	close_btn.pressed.connect(_close_inspect_ui)
	ctrl_row.add_child(close_btn)


func _on_phone_screen_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_on_power_phone_pressed()



# --- Вспомогательные методы и сборка коробки ---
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


## Строит 3D-меш деревянной коробки с ячейками под телефоны.
func _build_box_mesh() -> void:
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.66, 0.48, 0.28)
	wood_mat.roughness = 0.82

	var div_mat := StandardMaterial3D.new()
	div_mat.albedo_color = Color(0.56, 0.39, 0.22)
	div_mat.roughness = 0.85

	var felt_mat := StandardMaterial3D.new()
	felt_mat.albedo_color = Color(0.11, 0.13, 0.16)
	felt_mat.roughness = 0.95

	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.76, 0.62, 0.30)
	brass_mat.metallic = 0.72
	brass_mat.roughness = 0.28

	# Дно, мягкий тёмный фетр, 4 внешние стенки и латунные уголки органайзера
	_add_part(Vector3(0.36, 0.012, 0.22), Vector3(0.0, 0.006, 0.0), wood_mat)
	_add_part(Vector3(0.336, 0.004, 0.196), Vector3(0.0, 0.013, 0.0), felt_mat)
	_add_part(Vector3(0.36, 0.10, 0.014), Vector3(0.0, 0.05, -0.103), wood_mat)
	_add_part(Vector3(0.36, 0.10, 0.014), Vector3(0.0, 0.05, 0.103), wood_mat)
	_add_part(Vector3(0.014, 0.10, 0.22), Vector3(-0.173, 0.05, 0.0), wood_mat)
	_add_part(Vector3(0.014, 0.10, 0.22), Vector3(0.173, 0.05, 0.0), wood_mat)
	for cx in [-0.176, 0.176]:
		for cz in [-0.106, 0.106]:
			_add_part(Vector3(0.016, 0.022, 0.016), Vector3(cx, 0.092, cz), brass_mat)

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
	phone_mat.albedo_color = Color(0.10, 0.12, 0.16)
	phone_mat.metallic = 0.38
	phone_mat.roughness = 0.26
	var phone_rim_mesh := BoxMesh.new()
	phone_rim_mesh.size = Vector3(0.051, 0.118, 0.006)
	var phone_rim_mat := StandardMaterial3D.new()
	phone_rim_mat.albedo_color = Color(0.45, 0.48, 0.54)
	phone_rim_mat.metallic = 0.70
	phone_rim_mat.roughness = 0.24
	var slot_cam_mesh := BoxMesh.new()
	slot_cam_mesh.size = Vector3(0.016, 0.018, 0.003)

	for row in range(3):
		for col in range(5):
			var idx_slot: int = row * 5 + col
			var cx: float = -inner_w * 0.5 + (inner_w / 5.0) * (float(col) + 0.5)
			var cz: float = -inner_d * 0.5 + (inner_d / 3.0) * (float(row) + 0.5)
			var pm := MeshInstance3D.new()
			pm.mesh = phone_mesh
			var slot_mat := StandardMaterial3D.new()
			slot_mat.albedo_color = PHONE_BODY_COLORS[idx_slot % PHONE_BODY_COLORS.size()]
			slot_mat.metallic = 0.38
			slot_mat.roughness = 0.26
			pm.material_override = slot_mat
			pm.position = Vector3(cx, 0.068, cz)
			pm.rotation.x = deg_to_rad(-10.0)
			pm.visible = false
			var rim := MeshInstance3D.new()
			rim.mesh = phone_rim_mesh
			rim.material_override = phone_rim_mat
			pm.add_child(rim)
			var sc := MeshInstance3D.new()
			sc.mesh = slot_cam_mesh
			sc.material_override = phone_rim_mat
			sc.position = Vector3(-0.012, 0.040, -0.005)
			pm.add_child(sc)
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
	_collision_shape = cs
	add_child(cs)
	if not box_enabled:
		cs.disabled = true


## Создаёт подсказку взаимодействия [E] над коробкой.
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
