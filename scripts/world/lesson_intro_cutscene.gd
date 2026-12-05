class_name LessonIntroCutscene
extends Node3D

## Свободный заход учеников в кабинет: преподаватель может сразу двигаться по классу,
## а ученики по очереди заходят, проходят с анимацией ходьбы, здороваются и садятся за ПК.

signal cutscene_finished

const NpcWalkerScript = preload("res://scripts/characters/npc_walker.gd")

const FEMALE_VOICES: PackedStringArray = [
	"res://assets/audio/greetings/f1.mp3",
	"res://assets/audio/greetings/f2.mp3",
	"res://assets/audio/greetings/f3.mp3",
	"res://assets/audio/greetings/f4.mp3",
	"res://assets/audio/greetings/f5.mp3",
]

const MALE_VOICES: PackedStringArray = [
	"res://assets/audio/greetings/m1.mp3",
	"res://assets/audio/greetings/m2.mp3",
]

const FEMALE_PITCHES: Array[float] = [0.96, 1.0, 1.05, 0.93, 1.07]
const MALE_PITCHES: Array[float] = [0.93, 1.0, 1.08, 0.88, 1.13]

const DOOR_POS := Vector3(-4.5, 0.0, 4.5)
const GREET_POS := Vector3(-2.1, 0.0, 4.2)
const WALK_SPEED: float = 1.95
const SPAWN_INTERVAL: float = 0.8

var _classroom: Node3D = null
var _screens_sim: Node = null
var _session: Node = null
var _finished_emitted: bool = false
var _walkers: Array = []
var _audio_players: Array[AudioStreamPlayer] = []
var _pending_walks: int = 0
var _female_voice_idx: int = 0
var _male_voice_idx: int = 0


func play(classroom: Node3D, student_manager: Node, screens_sim: Node, rng = null, session: Node = null) -> void:
	_classroom = classroom
	_screens_sim = screens_sim
	_session = session if session != null else get_tree().get_first_node_in_group("game_session")
	_finished_emitted = false
	_pending_walks = 0

	var list: Array = []
	if student_manager != null:
		list = (student_manager.students as Array).duplicate()
	_shuffle_list(list, rng)

	if list.is_empty():
		_complete()
		return

	_pending_walks = list.size()
	for i in range(list.size()):
		if not is_inside_tree():
			break
		var student = list[i]
		_walk_student(student)
		if i < list.size() - 1:
			var elapsed: float = 0.0
			while elapsed < SPAWN_INTERVAL and is_inside_tree():
				await get_tree().process_frame
				elapsed += get_process_delta_time()


func _walk_student(student) -> void:
	var place: String = str(student.place)
	var walker := NpcWalkerScript.new()
	walker.name = "WalkActor_" + place
	add_child(walker)
	walker.setup_model(NpcWalkerScript.model_for_place(place), "%s (%s)" % [str(student.name), place])
	_walkers.append(walker)

	var route: Array[Vector3] = _build_entry_route(place)
	var greeted: Array[bool] = [false]
	var on_wp := func(seg_idx: int) -> void:
		if seg_idx == 1 and not greeted[0]:
			greeted[0] = true
			if _session != null:
				student.entered_at = float(_session.get("lesson_elapsed"))
			if bool(student.greeted_teacher):
				_play_greeting(place)
				walker.play_nod()

	await walker.walk_route(route, WALK_SPEED, on_wp)

	if not is_inside_tree():
		return

	NpcWalkerScript.set_seated_student_visible(_classroom, place, true)
	if _screens_sim != null and _screens_sim.has_method("set_screen_powered"):
		_screens_sim.set_screen_powered(place, true)

	_walkers.erase(walker)
	if is_instance_valid(walker):
		walker.queue_free()

	_pending_walks -= 1
	if _pending_walks <= 0:
		_complete()


func _build_entry_route(place: String) -> Array[Vector3]:
	var route: Array[Vector3] = [DOOR_POS, GREET_POS]
	var desk_pos := NpcWalkerScript.get_desk_pos(_classroom, place)
	var seat_pos := NpcWalkerScript.get_seat_pos(_classroom, place)

	if place.begins_with("L"):
		route.append(Vector3(-2.3, 0.0, desk_pos.z))
	elif place.begins_with("R"):
		route.append(Vector3(2.3, 0.0, 3.8))
		route.append(Vector3(2.3, 0.0, desk_pos.z))
	elif place.begins_with("T"):
		route.append(Vector3(-2.0, 0.0, -4.3))
	elif desk_pos.x > 0.0:
		route.append(Vector3(2.0, 0.0, 3.8))
		route.append(Vector3(2.0, 0.0, desk_pos.z))
	else:
		route.append(Vector3(-2.0, 0.0, desk_pos.z))

	route.append(seat_pos)
	return route


func _play_greeting(place: String) -> void:
	var is_female := NpcWalkerScript.is_female_place(place)
	var voice_path := ""
	var pitch_val: float = 1.0
	if is_female:
		voice_path = FEMALE_VOICES[_female_voice_idx % FEMALE_VOICES.size()]
		pitch_val = FEMALE_PITCHES[_female_voice_idx % FEMALE_PITCHES.size()]
		_female_voice_idx += 1
	else:
		voice_path = MALE_VOICES[_male_voice_idx % MALE_VOICES.size()]
		pitch_val = MALE_PITCHES[_male_voice_idx % MALE_PITCHES.size()]
		_male_voice_idx += 1

	if ResourceLoader.exists(voice_path):
		var stream := load(voice_path) as AudioStream
		if stream != null:
			var player := AudioStreamPlayer.new()
			player.stream = stream
			player.volume_db = -2.0
			player.pitch_scale = pitch_val
			add_child(player)
			_audio_players.append(player)
			player.finished.connect(func() -> void:
				_audio_players.erase(player)
				if is_instance_valid(player):
					player.queue_free()
			)
			player.play()


func _shuffle_list(items: Array, rng) -> void:
	if items.size() <= 1:
		return
	for i in range(items.size() - 1, 0, -1):
		var j := 0
		if rng != null and rng.has_method("stream"):
			j = int(rng.stream("cutscene").randi_range(0, i))
		elif rng is RandomNumberGenerator:
			j = (rng as RandomNumberGenerator).randi_range(0, i)
		else:
			j = randi_range(0, i)
		var tmp = items[i]
		items[i] = items[j]
		items[j] = tmp


func _complete() -> void:
	if _finished_emitted:
		return
	_finished_emitted = true

	for w in _walkers:
		if is_instance_valid(w):
			w.queue_free()
	_walkers.clear()

	cutscene_finished.emit()
	# Дождёмся окончания последних голосовых реплик перед удалением узла.
	while not _audio_players.is_empty() and is_inside_tree():
		await get_tree().process_frame
	if is_inside_tree():
		queue_free()
