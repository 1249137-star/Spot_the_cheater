extends Panel

## Карточка ученика, на которого смотрит преподаватель.
## Показывает имя, место и вариант, но не раскрывает, списывает ли он сейчас.

@onready var name_label: Label = $NameLabel
@onready var info_label: Label = $InfoLabel

var _player: Node = null


func _ready() -> void:
	visible = false
	_player = get_tree().get_first_node_in_group("player")


func _process(_delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
		return

	var place: String = ""
	if _player.has_method("get_aimed_student_id"):
		place = _player.get_aimed_student_id()

	if place.is_empty():
		visible = false
		return

	var manager := get_tree().get_first_node_in_group("student_manager")
	if manager == null:
		visible = false
		return

	var student = manager.by_place(place)
	if student == null:
		visible = false
		return

	name_label.text = "%s · %s" % [student.name, student.place]
	var evidence_count := 0
	var store := get_tree().get_first_node_in_group("evidence_store")
	if store != null:
		evidence_count = store.count_for(place)
	info_label.text = "Вариант %d · улики: %d" % [student.variant, evidence_count]
	visible = true
