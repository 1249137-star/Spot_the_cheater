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
	ALL_COLLECTED,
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


func _ready() -> void:
	add_to_group("phone_box")
	collision_layer = 1
	collision_mask = 0
	position = BOX_TABLE_POS
	_rng.randomize()
	_build_box_mesh()
	_build_collision()
	_build_prompt_ui()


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
		BoxState.ALL_COLLECTED:
			_toast("В коробке все 15 телефонов (15/15)", "good", 2.5)


func _start_initial_collection() -> void:
	var manager := get_tree().get_first_node_in_group("student_manager")
	if manager == null:
		return

	_toast("Преподаватель: Сдаём все телефоны в коробку!", "info", 3.5)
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
		_state = BoxState.ALL_COLLECTED
		_toast("Пересчёт: 15 из 15 телефонов. Все сдали!", "good", 3.5)
	else:
		_state = BoxState.MISSING_FOUND
		_toast("Пересчёт: %d из 15 телефонов! Кто-то не сдал." % _filled_count, "warn", 4.0)


func _order_remaining_phones() -> void:
	var manager := get_tree().get_first_node_in_group("student_manager")
	if manager == null:
		return

	_toast("Если сейчас не досдадите, всем выдам по доп. варианту!", "warn", 4.0)
	_state = BoxState.COLLECTING

	var to_bring: Array[String] = _missing_places.duplicate()
	_missing_places.clear()
	for pl in to_bring:
		var st = manager.by_place(pl)
		if st != null:
			st.phone_surrendered = true

	await _run_collection_wave_async(to_bring, BoxState.ALL_COLLECTED)
	if is_inside_tree():
		_toast("Все 15 телефонов сданы в коробку!", "good", 3.5)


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
		_:
			return "Коробка для телефонов (%d/15)" % _filled_count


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
