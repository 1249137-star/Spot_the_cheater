extends CharacterBody3D

## FPS-контроллер преподавателя.
## WASD + мышь, гравитация, луч взаимодействия из камеры,
## посадка на стул преподавателя по E / правой кнопке мыши.

const SaveServiceScript := preload("res://scripts/core/save_service.gd")

@export var speed: float = 3.0
@export var sprint_speed: float = 4.6
@export var mouse_sensitivity: float = 0.002
@export var gravity: float = 9.8
@export var fall_gravity_scale: float = 1.6
@export var jump_velocity: float = 2.8
@export var sit_distance: float = 1.0
@export var stand_step: float = 0.8
@export var cctv_distance: float = 1.9
@export var interact_distance: float = 2.2

@onready var camera: Camera3D = $Camera3D
@onready var ray: RayCast3D = $Camera3D/RayCast3D

var _is_seated: bool = false
var _seat_yaw: float = 0.0
var _seat_pitch: float = 0.0
var _saved_camera_position: Vector3 = Vector3.ZERO
var _saved_player_position: Vector3 = Vector3.ZERO
var _saved_player_rotation_y: float = 0.0
var _has_saved_stand_pose: bool = false
var _controls_enabled: bool = true


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var save_d: Dictionary = SaveServiceScript.load_data()
	var sens_scaled: float = clampf(float(SaveServiceScript.get_setting(save_d, "mouse_sensitivity", 2.0)), 0.5, 6.0)
	mouse_sensitivity = sens_scaled / 1000.0
	var bus := get_node_or_null("/root/Bus")
	if bus != null and bus.has_signal("setting_changed"):
		bus.setting_changed.connect(_on_setting_changed)


func _on_setting_changed(key: String, value: Variant) -> void:
	if key == "mouse_sensitivity":
		mouse_sensitivity = clampf(float(value), 0.5, 6.0) / 1000.0


func _unhandled_input(event: InputEvent) -> void:
	if not _controls_enabled:
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if _is_seated:
			_seat_yaw -= event.relative.x * mouse_sensitivity
			_seat_pitch -= event.relative.y * mouse_sensitivity
			_seat_pitch = clamp(_seat_pitch, deg_to_rad(-80.0), deg_to_rad(80.0))
			camera.rotation = Vector3(_seat_pitch, _seat_yaw, 0.0)
		else:
			rotate_y(-event.relative.x * mouse_sensitivity)
			camera.rotation.x = clamp(
				camera.rotation.x - event.relative.y * mouse_sensitivity,
				deg_to_rad(-80.0),
				deg_to_rad(80.0)
			)
	elif event.is_action_pressed("interact"):
		_try_interact()
	elif event.is_action_pressed("toggle_cctv"):
		_toggle_cctv()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		_on_right_click()


func _physics_process(delta: float) -> void:
	if not _controls_enabled:
		velocity = Vector3.ZERO
		return

	if _is_seated:
		velocity = Vector3.ZERO
		return

	if not is_on_floor():
		var current_gravity := gravity
		if velocity.y < 0.0:
			current_gravity *= fall_gravity_scale
		velocity.y -= current_gravity * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = jump_velocity

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input.x, 0.0, input.y)).normalized()
	var current_speed := sprint_speed if Input.is_key_pressed(KEY_SHIFT) else speed

	velocity.x = direction.x * current_speed
	velocity.z = direction.z * current_speed
	move_and_slide()


func _try_interact() -> void:
	if ray.is_colliding():
		var aimed := ray.get_collider()
		if aimed != null and aimed.is_in_group("phone_box") and aimed.has_method("interact"):
			if _flat_distance_to(aimed) <= interact_distance:
				aimed.interact()
			else:
				_toast_warn("Подойдите ближе к коробке для телефонов")
			return
		var sleep_place := get_aimed_student_id()
		if not sleep_place.is_empty():
			if _flat_distance_to(aimed) <= 2.5:
				var session := get_tree().get_first_node_in_group("game_session")
				if session != null and session.has_method("wake_sleeping_student"):
					if bool(session.wake_sleeping_student(sleep_place)):
						return
				if session != null and session.has_method("help_student"):
					if bool(session.help_student(sleep_place)):
						return
				if session != null and session.has_method("open_student_question"):
					if bool(session.open_student_question(sleep_place)):
						return
			else:
				_toast_warn("Подойдите ближе к парте, чтобы взаимодействовать с учеником")
				return

	if not ray.is_colliding():
		return

	var target := ray.get_collider()
	if target == null:
		return

	print("[E] ", target.name)


func get_aimed_student_id() -> String:
	if not _controls_enabled:
		return ""

	ray.force_raycast_update()
	if not ray.is_colliding():
		return ""

	var target := ray.get_collider()
	if target == null or not target.has_meta("student_id"):
		return ""

	return str(target.get_meta("student_id"))


func _flat_distance_to(target: Object) -> float:
	if target is Node3D:
		var t3d := target as Node3D
		return Vector2(
			global_position.x - t3d.global_position.x,
			global_position.z - t3d.global_position.z
		).length()
	return 999.0


func _toast_warn(text: String) -> void:
	var fb := get_tree().get_first_node_in_group("action_feedback")
	if fb != null and fb.has_method("show_toast"):
		fb.show_toast(text, "warn", 2.4)


func _is_near_teacher_pc() -> bool:
	if _is_seated:
		return true
	var monitor := get_tree().get_first_node_in_group("cctv_monitor")
	if monitor == null:
		return false
	return _flat_distance_to(monitor) <= cctv_distance


func sit_at_desk() -> void:
	## Автоматически сажает преподавателя за учительский стол при открытии ПК.
	if _is_seated:
		return
	var seat := get_tree().get_first_node_in_group("teacher_seat") as Node3D
	if seat == null:
		return
	var sit_point := seat.get_node_or_null("SitPoint") as Marker3D
	var target_pos: Vector3 = sit_point.global_position if sit_point != null else (seat.global_position + Vector3(0.0, 1.0, 0.0))

	_saved_camera_position = camera.position
	_saved_player_position = global_position
	_saved_player_rotation_y = rotation.y
	_has_saved_stand_pose = true

	_is_seated = true
	velocity = Vector3.ZERO
	rotation = Vector3.ZERO
	_seat_yaw = 0.0
	_seat_pitch = 0.0

	camera.global_position = target_pos
	camera.rotation = Vector3.ZERO
	print("[Стул] Автопосадка за ПК")


func stand_from_desk() -> void:
	## Автоматически поднимает преподавателя из-за стола при закрытии ПК.
	if not _is_seated:
		return
	if _has_saved_stand_pose:
		global_position = _saved_player_position
		rotation = Vector3(0.0, _saved_player_rotation_y, 0.0)
	else:
		var yaw := _seat_yaw
		var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
		var step := 0.0
		for distance in [stand_step, stand_step * 0.75, stand_step * 0.5, stand_step * 0.25]:
			if not test_move(global_transform, forward * distance):
				step = distance
				break
		global_position += forward * step
		rotation = Vector3(0.0, yaw, 0.0)

	camera.position = _saved_camera_position
	camera.rotation = Vector3.ZERO
	_is_seated = false
	_has_saved_stand_pose = false
	print("[Стул] Автовставание из-за ПК")


func _toggle_cctv() -> void:
	var overlay := get_tree().get_first_node_in_group("cctv_overlay")
	if overlay == null or not overlay.has_method("open"):
		return

	if overlay.is_open:
		overlay.close()
		return

	if not _is_near_teacher_pc():
		_toast_warn("Подойдите ближе к столу преподавателя, чтобы открыть ПК")
		return

	overlay.open()


func _on_right_click() -> void:
	ray.force_raycast_update()

	if ray.is_colliding():
		var target := ray.get_collider()
		if target != null:
			if target.is_in_group("phone_box") and target.has_method("interact"):
				if _flat_distance_to(target) <= interact_distance:
					target.interact()
				else:
					_toast_warn("Подойдите ближе к коробке для телефонов")
				return
			if target.is_in_group("cctv_monitor"):
				_open_cctv()
				return


func _open_cctv() -> void:
	if not _is_near_teacher_pc():
		_toast_warn("Подойдите ближе к столу преподавателя, чтобы открыть ПК")
		return
	var overlay := get_tree().get_first_node_in_group("cctv_overlay")
	if overlay != null and overlay.has_method("open"):
		overlay.open()


func set_controls_enabled(value: bool) -> void:
	_controls_enabled = value
	if not value:
		velocity = Vector3.ZERO
	print("[Игрок] управление %s" % ("включено" if value else "выключено"))


func look_at_world_point(target_pos: Vector3, duration: float = 0.45) -> void:
	if camera == null or not is_inside_tree():
		return
	var eye_pos: Vector3 = camera.global_position
	var dir: Vector3 = (target_pos - eye_pos)
	if dir.length_squared() < 0.001:
		return
	var flat_dir := Vector3(dir.x, 0.0, dir.z).normalized()
	var target_yaw: float = atan2(-flat_dir.x, -flat_dir.z)
	var horiz: float = maxf(Vector2(dir.x, dir.z).length(), 0.001)
	var target_pitch: float = clampf(atan2(dir.y, horiz), deg_to_rad(-80.0), deg_to_rad(80.0))

	var tw := create_tween()
	tw.set_parallel(true)
	if _is_seated:
		var rel_yaw: float = wrapf(target_yaw - rotation.y - _seat_yaw, -PI, PI)
		tw.tween_property(self, "_seat_yaw", _seat_yaw + rel_yaw, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(camera, "rotation:x", target_pitch, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		var dyaw: float = wrapf(target_yaw - rotation.y, -PI, PI)
		tw.tween_property(self, "rotation:y", rotation.y + dyaw, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(camera, "rotation:x", target_pitch, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
