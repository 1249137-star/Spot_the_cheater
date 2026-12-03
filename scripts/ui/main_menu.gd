extends Control

const STUDENT_MODELS: PackedStringArray = [
	"res://assets/models/student_sitting_anim.glb",
	"res://assets/models/student_pashkevich_anim.glb",
	"res://assets/models/student_arseny_anim.glb",
	"res://assets/models/student_ilya_anim.glb",
	"res://assets/models/student_vlad_anim.glb",
]

@onready var main_box: VBoxContainer = $MenuCard/MainBox
@onready var settings_box: VBoxContainer = $MenuCard/SettingsBox
@onready var fullscreen_check: CheckBox = $MenuCard/SettingsBox/FullscreenCheck
@onready var sub_viewport: SubViewport = $BgViewportContainer/SubViewport
@onready var menu_cam: Camera3D = $BgViewportContainer/SubViewport/MenuCam
@onready var classroom: Node3D = $BgViewportContainer/SubViewport/Classroom


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

	main_box.visible = true
	settings_box.visible = false

	_setup_dark_menu_scene()

	$MenuCard/MainBox/PlayButton.pressed.connect(_on_play_pressed)
	$MenuCard/MainBox/SettingsButton.pressed.connect(_on_settings_pressed)
	$MenuCard/MainBox/ExitButton.pressed.connect(_on_exit_pressed)
	$MenuCard/SettingsBox/BackButton.pressed.connect(_on_back_pressed)
	fullscreen_check.toggled.connect(_on_fullscreen_toggled)

	if UiFx != null:
		UiFx.play_menu_music()
		UiFx.bind_controls(self)


func _setup_dark_menu_scene() -> void:
	if classroom == null:
		return

	var sun := classroom.find_child("Sun", true, false) as Light3D
	if sun != null:
		sun.light_energy = 0.05
	var fill := classroom.find_child("Fill", true, false) as Light3D
	if fill != null:
		fill.light_energy = 0.08

	var env_node := classroom.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if env_node != null and env_node.environment != null:
		var env := env_node.environment.duplicate() as Environment
		env.ambient_light_energy = 0.12
		env.background_color = Color(0.02, 0.03, 0.05)
		env_node.environment = env

	var monitor_glow := OmniLight3D.new()
	monitor_glow.position = Vector3(0.0, 1.25, 2.05)
	monitor_glow.light_color = Color(0.28, 0.72, 1.0)
	monitor_glow.light_energy = 2.4
	monitor_glow.omni_range = 3.5
	classroom.add_child(monitor_glow)

	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var model_path := STUDENT_MODELS[rng.randi_range(0, STUDENT_MODELS.size() - 1)]
	var packed := load(model_path) as PackedScene
	if packed != null:
		var student := packed.instantiate() as Node3D
		student.position = Vector3(0.0, 0.0, 2.52)
		student.rotation = Vector3(0.0, PI, 0.0)
		var idle_script := load("res://scripts/characters/idle_autoplay.gd") as Script
		if idle_script != null:
			student.set_script(idle_script)
		classroom.add_child(student)

	if menu_cam != null:
		menu_cam.position = Vector3(1.85, 1.38, 3.65)
		menu_cam.look_at(Vector3(-0.75, 0.92, 1.92), Vector3.UP)


func _on_play_pressed() -> void:
	if UiFx != null:
		UiFx.fade_to_scene("res://scenes/game/game.tscn")
	else:
		get_tree().change_scene_to_file("res://scenes/game/game.tscn")


func _on_settings_pressed() -> void:
	fullscreen_check.set_pressed_no_signal(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN)
	main_box.visible = false
	settings_box.visible = true


func _on_back_pressed() -> void:
	settings_box.visible = false
	main_box.visible = true


func _on_fullscreen_toggled(pressed: bool) -> void:
	if pressed:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


func _on_exit_pressed() -> void:
	get_tree().quit()
