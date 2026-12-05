class_name CheaterMarkers
extends Node3D

## Показывает заметный 3D-маркер над партой спаленного ученика (просвечивает через класс),
## пока ему не выдадут дополнительный вариант по этой улике.

var _labels: Dictionary = {}
var _t: float = 0.0


func _ready() -> void:
	add_to_group("cheater_markers")
	var bus := get_node_or_null("/root/Bus")
	if bus != null:
		if bus.has_signal("evidence_added"):
			bus.evidence_added.connect(_on_bus_event)
		if bus.has_signal("variant_changed"):
			bus.variant_changed.connect(_on_bus_event_str)
		if bus.has_signal("sanction_applied"):
			bus.sanction_applied.connect(_on_sanction_event)
	_setup_labels.call_deferred()


func _process(delta: float) -> void:
	_t += delta
	var pulse: float = 0.78 + 0.22 * sin(_t * 4.5)
	for place in _labels:
		var lbl: Label3D = _labels[place]
		if lbl.visible:
			lbl.modulate = Color(1.0, 0.34, 0.22, pulse)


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


func _on_bus_event(_arg = null) -> void:
	refresh()


func _on_bus_event_str(_place: String = "") -> void:
	refresh()


func _on_sanction_event(_place: String = "", _kind: String = "", _ok: bool = false, _reason: String = "") -> void:
	refresh()
