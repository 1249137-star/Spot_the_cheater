class_name StudentManager
extends Node

## Создаёт и хранит состояния всех учеников из единого реестра,
## а также передаёт им обстановку: где преподаватель и смотрит ли он.

const StudentRegistry = preload("res://scripts/students/student_registry.gd")
const StudentStateScript = preload("res://scripts/students/student_state.gd")
const ConfigLoaderScript = preload("res://scripts/core/config_loader.gd")

const DEFAULT_TRUST := 7
const POST_BUSY_GRACE_SECONDS := 4.0
const SLEEP_COOLDOWN_SECONDS := 35.0
const WHISPER_COOLDOWN_SECONDS := 24.0
const WHISPER_PAUSE_SECONDS := 28.0
const WHISPER_RETRY_SECONDS := 8.0
const WHISPER_MIN_SOCIABILITY := 4
const WHISPER_LEAD_POINTS := 8.0
const WHISPER_CHEAT_BONUS := 4.0
const LOOK_DISTANCE_MAX := 12.0
const LOOK_HALF_ANGLE_DEG := 55.0

var students: Array = []
var teacher: Node3D = null
var classroom: Node3D = null
var rng_service = null
var tutorial_mode: bool = false

var _desk_positions: Dictionary = {}
var _elapsed: float = 0.0
var _grace_period: float = 15.0
var _max_concurrent_cheaters: int = 2
var _sleep_cooldown: float = 0.0
var _post_busy_grace: float = 0.0
var social_cheating_enabled: bool = false
var _whisper_cooldown: float = WHISPER_COOLDOWN_SECONDS
var _whisper_rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("student_manager")
	if students.is_empty():
		setup()


## Создаёт состояния всех учеников из реестра с общими balance/methods и RNG-потоками.
func setup(custom_rng_service = null) -> void:
	if custom_rng_service != null:
		rng_service = custom_rng_service
	var balance_cfg: Dictionary = ConfigLoaderScript.load_balance()
	var methods_cfg: Dictionary = ConfigLoaderScript.load_methods()
	_elapsed = 0.0
	_sleep_cooldown = 0.0
	_post_busy_grace = 0.0
	_whisper_cooldown = WHISPER_COOLDOWN_SECONDS
	if rng_service != null:
		_whisper_rng = rng_service.stream("social_whisper")
	else:
		_whisper_rng.seed = 31337
	_grace_period = float(balance_cfg.get("grace_period_seconds", 15.0))
	_max_concurrent_cheaters = int(balance_cfg.get("max_concurrent_cheaters", 2))
	students.clear()
	for data in StudentRegistry.all():
		var custom_rng: RandomNumberGenerator = null
		if rng_service != null:
			custom_rng = rng_service.stream("student_" + str(data.get("place", "")))
		students.append(StudentStateScript.new(data, custom_rng, balance_cfg, methods_cfg))


## Проверяет инварианты состояний у всех учеников (I1/I2).
func check_invariants() -> bool:
	for student in students:
		if not student.check_invariants():
			return false
	return true


## Привязывает преподавателя и класс, пересчитывая позиции парт для расчёта взгляда.
func set_teacher(teacher_node: Node3D, classroom_node: Node3D) -> void:
	teacher = teacher_node
	classroom = classroom_node
	_rebuild_desk_positions()


func _is_teacher_busy_ui() -> bool:
	if not is_inside_tree():
		return false
	var session := get_tree().get_first_node_in_group("game_session")
	if session != null and session.get("_active_lab_student") != null:
		return true

	var root: Node = get_tree().current_scene
	if root == null:
		root = get_tree().root

	var lab_dlg := get_tree().get_first_node_in_group("lab_check_dialog")
	if lab_dlg == null and root != null:
		lab_dlg = root.find_child("LabCheckDialog", true, false)
	if lab_dlg != null and lab_dlg.has_method("is_busy") and bool(lab_dlg.call("is_busy")):
		return true

	var phone_box := get_tree().get_first_node_in_group("phone_box")
	if phone_box == null and root != null:
		phone_box = root.find_child("PhoneBox", true, false)
	if phone_box != null and phone_box.has_method("is_inspect_open") and bool(phone_box.call("is_inspect_open")):
		return true

	var overlay := get_tree().get_first_node_in_group("cctv_overlay")
	if overlay == null and root != null:
		overlay = root.find_child("CCTVOverlay", true, false)
	if overlay != null and bool(overlay.get("is_open")):
		var desktop = overlay.get("desktop")
		if desktop != null and str(desktop.get("active_app")) == "excel":
			return true

	return false


## Продвигает всех учеников: контекст преподавателя, лимиты читеров, сон и социальное списывание.
func tick(delta: float, context: Dictionary = {}) -> void:
	_elapsed += delta
	_sleep_cooldown = maxf(0.0, _sleep_cooldown - delta)
	var time_left := float(context.get("time_left", 300.0))
	var teacher_info := _teacher_info()
	var teacher_busy_ui: bool = _is_teacher_busy_ui()
	if teacher_busy_ui:
		_post_busy_grace = POST_BUSY_GRACE_SECONDS
	else:
		_post_busy_grace = maxf(0.0, _post_busy_grace - delta)
	var busy_pause: bool = teacher_busy_ui or (_post_busy_grace > 0.0)

	var active_cheaters := 0
	var active_sleepers := 0
	for student in students:
		if bool(student.absent):
			continue
		if student.is_cheating():
			active_cheaters += 1
		if int(student.state) == StudentStateScript.State.SLEEP:
			active_sleepers += 1

	var trust_val: int = DEFAULT_TRUST
	if is_inside_tree():
		var sess := get_tree().get_first_node_in_group("game_session")
		if sess != null and sess.controller != null:
			trust_val = int(sess.controller.trust)

	for student in students:
		if bool(student.absent):
			continue
		var blocked: bool = tutorial_mode or (_elapsed <= _grace_period) or (active_cheaters >= _max_concurrent_cheaters) or busy_pause
		var sleep_blocked: bool = tutorial_mode or (_elapsed <= _grace_period) or (_sleep_cooldown > 0.0) or (active_sleepers >= 1) or busy_pause
		var was_cheating: bool = student.is_cheating()
		var was_sleeping: bool = int(student.state) == StudentStateScript.State.SLEEP
		var s_ctx := _student_context(student, teacher_info, time_left)
		s_ctx["cheat_blocked"] = blocked
		s_ctx["sleep_blocked"] = sleep_blocked
		s_ctx["teacher_busy_ui"] = teacher_busy_ui
		s_ctx["trust"] = trust_val
		s_ctx["checkpoint_risk_bonus"] = int(context.get("checkpoint_risk_bonus", 0))
		student.tick(delta, s_ctx)
		if not was_cheating and student.is_cheating():
			active_cheaters += 1
		if not was_sleeping and int(student.state) == StudentStateScript.State.SLEEP:
			active_sleepers += 1
			_sleep_cooldown = SLEEP_COOLDOWN_SECONDS

	if social_cheating_enabled and not tutorial_mode and not busy_pause and _elapsed > _grace_period:
		_whisper_cooldown -= delta
		if _whisper_cooldown <= 0.0:
			var whispered := false
			for donor in students:
				if donor == null or bool(donor.absent) or int(donor.state) != StudentStateScript.State.WORK or int(donor.sociability) < WHISPER_MIN_SOCIABILITY:
					continue
				for nb_place in get_neighbor_places(str(donor.place)):
					var nb = by_place(nb_place)
					if nb != null and not bool(nb.absent) and float(donor.lab_progress) > float(nb.lab_progress) + WHISPER_LEAD_POINTS:
						if trigger_social_whisper(donor, nb):
							whispered = true
							break
				if whispered:
					break
			_whisper_cooldown = WHISPER_PAUSE_SECONDS if whispered else WHISPER_RETRY_SECONDS


## Возвращает соседние места в том же ряду (например, L2 → L1, L3).
func get_neighbor_places(place: String) -> Array[String]:
	var result: Array[String] = []
	if place.length() < 2:
		return result
	var row_char: String = place.substr(0, 1)
	var num: int = int(place.substr(1))
	if num <= 0:
		return result
	for d in [-1, 1]:
		var cand: String = row_char + str(num + int(d))
		if by_place(cand) != null:
			result.append(cand)
	return result


## Подсказка соседу: передаёт часть прогресса от донора получателю, если оба работают.
func trigger_social_whisper(donor, receiver) -> bool:
	if donor == null or receiver == null or donor == receiver:
		return false
	if int(donor.state) != StudentStateScript.State.WORK or int(receiver.state) != StudentStateScript.State.WORK:
		return false
	if donor.is_done() or receiver.is_done():
		return false
	if bool(donor.pc_broken) or bool(receiver.pc_broken):
		return false

	donor.whisper_partner = str(receiver.place)
	receiver.whisper_partner = str(donor.place)
	donor.whisper_timer = 8.0
	receiver.whisper_timer = 8.0

	var room_left: float = maxf(float(receiver.lab_target) - float(receiver.lab_progress), 0.0)
	var add_amt: float = minf(WHISPER_CHEAT_BONUS, room_left)
	receiver.lab_progress = float(receiver.lab_progress) + add_amt
	receiver.copied = clampf(float(receiver.copied) + add_amt, 0.0, float(receiver.lab_progress))
	return true


## Находит состояние ученика по месту (например, C2) или null.
func by_place(place: String):
	for student in students:
		if student.place == place:
			return student
	return null


## Список всех мест учеников в порядке реестра.
func places() -> PackedStringArray:
	var result := PackedStringArray()
	for student in students:
		result.append(student.place)
	return result


func _rebuild_desk_positions() -> void:
	_desk_positions.clear()
	if classroom == null:
		return
	for student in students:
		var desk := classroom.find_child("DeskTop_" + student.place, true, false) as Node3D
		if desk != null:
			_desk_positions[student.place] = desk.global_position + Vector3(0.0, 0.45, 0.0)


func _teacher_info() -> Dictionary:
	var info := {
		"valid": false,
		"origin": Vector3.ZERO,
		"forward": Vector3(0.0, 0.0, -1.0),
		"at_pc": false,
	}
	if teacher == null:
		return info

	var camera := teacher.get_node_or_null("Camera3D") as Camera3D
	if camera != null:
		info["origin"] = camera.global_position
		info["forward"] = (-camera.global_transform.basis.z).normalized()
	else:
		info["origin"] = teacher.global_position + Vector3(0.0, 1.6, 0.0)
		info["forward"] = (-teacher.global_transform.basis.z).normalized()

	var overlay := get_tree().get_first_node_in_group("cctv_overlay")
	var pc_open := overlay != null and bool(overlay.get("is_open"))
	var busy := bool(teacher.get("_is_seated")) or pc_open

	info["valid"] = true
	info["at_pc"] = busy
	info["teacher_busy"] = busy
	return info


func _student_context(student, teacher_info: Dictionary, time_left: float) -> Dictionary:
	var distance := 999.0
	var looking := false

	if teacher_info["valid"]:
		var target: Vector3 = _desk_positions.get(student.place, Vector3.ZERO)
		if target != Vector3.ZERO:
			var origin: Vector3 = teacher_info["origin"]
			distance = origin.distance_to(target)
			if not teacher_info["at_pc"] and distance < LOOK_DISTANCE_MAX and distance > 0.01:
				var direction := (target - origin).normalized()
				if teacher_info["forward"].dot(direction) > cos(deg_to_rad(LOOK_HALF_ANGLE_DEG)):
					looking = _has_line_of_sight(origin, target, str(student.place))

	return {
		"teacher_at_pc": teacher_info["at_pc"],
		"teacher_distance": distance,
		"teacher_looking": looking,
		"time_left": time_left,
	}


func _has_line_of_sight(origin: Vector3, target: Vector3, target_place: String) -> bool:
	if not is_inside_tree() or teacher == null:
		return true
	var world: World3D = teacher.get_world_3d()
	if world == null:
		return true
	var space_state: PhysicsDirectSpaceState3D = world.direct_space_state
	if space_state == null:
		return true

	var ray_target: Vector3 = target + Vector3(0.0, 0.35, 0.0)
	var query := PhysicsRayQueryParameters3D.create(origin, ray_target)
	query.collide_with_areas = false
	if teacher is CollisionObject3D:
		query.exclude = [(teacher as CollisionObject3D).get_rid()]

	var hit: Dictionary = space_state.intersect_ray(query)
	if hit.is_empty():
		return true

	var hit_pos: Vector3 = hit.get("position", ray_target)
	if hit_pos.distance_to(ray_target) <= 0.85 or hit_pos.distance_to(target) <= 0.85:
		return true

	var col = hit.get("collider")
	if col != null:
		if col.has_meta("student_id") and str(col.get_meta("student_id")) == target_place:
			return true
		if not target_place.is_empty() and target_place in str(col.name):
			return true

	return false
