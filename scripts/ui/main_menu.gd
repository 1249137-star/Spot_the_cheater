extends Node3D

@export_file("*.tscn") var game_scene_path: String = "res://scenes/game/game.tscn"

var camera: Camera3D
var menu_mesh: MeshInstance3D
var viewport: SubViewport
var menu_size := Vector2(1.45, 1.35)
var vp_size := Vector2i(460, 430)
var time_passed := 0.0

var main_vbox: VBoxContainer
var settings_vbox: VBoxContainer
var status_label: Label
var title_label: Label

var code_screens: Array[MeshInstance3D] = []
var screen_timers: Array[float] = []

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	setup_environment()
	build_room()
	build_giant_monitor_and_desk()
	await build_3d_menu()

	if UiFx != null:
		UiFx.play_menu_music()

func _process(delta: float) -> void:
	time_passed += delta
	if camera:
		camera.position.y = 1.65 + sin(time_passed * 1.1) * 0.025
		camera.rotation_degrees.y = 16.0 + cos(time_passed * 0.8) * 0.6
	if menu_mesh:
		menu_mesh.position.y = 1.68 + cos(time_passed * 1.4) * 0.015
	animate_student_code_screens(delta)

func setup_environment() -> void:
	camera = Camera3D.new()
	camera.position = Vector3(1.15, 1.65, 3.6)
	camera.rotation_degrees = Vector3(-4, 16, 0)
	add_child(camera)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.05, 0.08)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.12, 0.18, 0.25)
	env.glow_enabled = true
	env.glow_intensity = 1.3
	env.glow_bloom = 0.2

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

func build_room() -> void:
	create_toon_box(Vector3(9, 0.2, 9), Vector3(0, -0.1, 0), Color(0.20, 0.16, 0.13), false)
	create_toon_box(Vector3(0.2, 4.5, 9), Vector3(-2.4, 2.25, 0), Color(0.16, 0.25, 0.22), false)
	create_toon_box(Vector3(9, 4.5, 0.2), Vector3(0, 2.25, -3.5), Color(0.12, 0.19, 0.18), false)

func build_giant_monitor_and_desk() -> void:
	var center_z := 0.25

	create_toon_box(Vector3(1.15, 0.08, 3.6), Vector3(-1.72, 0.78, center_z), Color(0.46, 0.28, 0.15))
	create_toon_box(Vector3(1.0, 0.74, 0.08), Vector3(-1.72, 0.37, center_z - 1.62), Color(0.13, 0.14, 0.16))
	create_toon_box(Vector3(1.0, 0.74, 0.08), Vector3(-1.72, 0.37, center_z + 1.62), Color(0.13, 0.14, 0.16))
	create_toon_box(Vector3(0.06, 0.55, 3.2), Vector3(-2.15, 0.45, center_z), Color(0.16, 0.18, 0.20))

	create_toon_box(Vector3(0.46, 0.48, 0.22), Vector3(-1.75, 0.25, center_z + 1.38), Color(0.11, 0.12, 0.14))
	var pc_led := MeshInstance3D.new()
	var led_box := BoxMesh.new()
	led_box.size = Vector3(0.02, 0.28, 0.03)
	pc_led.mesh = led_box
	pc_led.position = Vector3(-1.51, 0.28, center_z + 1.38)
	var led_mat := StandardMaterial3D.new()
	led_mat.albedo_color = Color(0.2, 0.9, 1.0)
	led_mat.emission_enabled = true
	led_mat.emission = Color(0.2, 0.9, 1.0)
	led_mat.emission_energy_multiplier = 2.0
	pc_led.material_override = led_mat
	add_child(pc_led)

	create_toon_box(Vector3(0.26, 0.01, 0.76), Vector3(-1.40, 0.825, center_z + 0.1), Color(0.12, 0.13, 0.15), false)
	create_toon_box(Vector3(0.18, 0.02, 0.48), Vector3(-1.40, 0.835, center_z + 0.02), Color(0.18, 0.2, 0.24))
	create_toon_box(Vector3(0.11, 0.025, 0.07), Vector3(-1.40, 0.835, center_z + 0.38), Color(0.18, 0.2, 0.24))

	create_toon_box(Vector3(0.32, 0.025, 0.24), Vector3(-1.55, 0.835, center_z - 0.85), Color(0.92, 0.92, 0.90))
	create_toon_box(Vector3(0.30, 0.02, 0.22), Vector3(-1.53, 0.855, center_z - 0.82), Color(0.96, 0.93, 0.82))

	var mug := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.055
	cyl.bottom_radius = 0.05
	cyl.height = 0.12
	mug.mesh = cyl
	mug.position = Vector3(-1.45, 0.88, center_z + 0.85)
	mug.material_override = create_toon_material(Color(0.88, 0.22, 0.15))
	add_child(mug)

	create_toon_box(Vector3(0.16, 0.03, 0.16), Vector3(-1.82, 0.835, center_z + 1.38), Color(0.15, 0.16, 0.18))
	create_toon_box(Vector3(0.03, 0.45, 0.03), Vector3(-1.85, 1.05, center_z + 1.41), Color(0.2, 0.22, 0.25))
	create_toon_box(Vector3(0.22, 0.06, 0.14), Vector3(-1.75, 1.26, center_z + 1.31), Color(0.22, 0.24, 0.28))

	create_toon_box(Vector3(0.14, 2.38, 3.95), Vector3(-2.22, 2.18, center_z), Color(0.07, 0.08, 0.10))
	create_toon_box(Vector3(0.18, 0.28, 0.48), Vector3(-2.22, 0.92, center_z), Color(0.09, 0.10, 0.12))

	var rows := 3
	var cols := 5
	var scr_h := 0.68
	var scr_w := 0.72
	var gap := 0.045

	for r in range(rows):
		for c in range(cols):
			var feed := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.03, scr_h, scr_w)
			feed.mesh = box

			var y_pos: float = 2.18 + (1 - r) * (scr_h + gap)
			var z_pos: float = center_z + (c - 2) * (scr_w + gap)
			feed.position = Vector3(-2.14, y_pos, z_pos)

			var mat := StandardMaterial3D.new()
			var tex := generate_code_screen_texture(false)
			mat.albedo_texture = tex
			mat.emission_enabled = true
			mat.emission_texture = tex
			mat.emission_energy_multiplier = 1.65
			feed.material_override = mat

			add_child(feed)
			code_screens.append(feed)
			screen_timers.append(randf_range(0.4, 3.5))

	var monitor_light := OmniLight3D.new()
	monitor_light.position = Vector3(-1.35, 2.15, center_z)
	monitor_light.light_color = Color(0.35, 0.85, 1.0)
	monitor_light.light_energy = 3.2
	monitor_light.omni_range = 6.5
	add_child(monitor_light)

	var desk_lamp_light := OmniLight3D.new()
	desk_lamp_light.position = Vector3(-1.60, 1.18, center_z + 1.15)
	desk_lamp_light.light_color = Color(1.0, 0.78, 0.45)
	desk_lamp_light.light_energy = 1.5
	desk_lamp_light.omni_range = 2.5
	add_child(desk_lamp_light)

func generate_code_screen_texture(is_cheating: bool) -> ImageTexture:
	var w := 96
	var h := 72
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)

	var bg: Color = Color(0.18, 0.04, 0.04) if is_cheating else Color(0.04, 0.11, 0.16)
	img.fill(bg)

	var header_col: Color = Color(0.85, 0.2, 0.15) if is_cheating else Color(0.15, 0.45, 0.65)
	for x in range(w):
		for y in range(6):
			img.set_pixel(x, y, header_col)

	var code_colors: Array[Color] = [
		Color(0.3, 0.9, 1.0),
		Color(0.4, 0.95, 0.55),
		Color(0.95, 0.8, 0.35),
		Color(0.85, 0.85, 0.9)
	]
	if is_cheating:
		code_colors = [Color(1.0, 0.35, 0.25), Color(1.0, 0.75, 0.2)]

	var y := 10
	while y < h - 4:
		var indent: int = randi_range(0, 3) * 6
		var line_len: int = randi_range(18, w - 12 - indent)
		var col: Color = code_colors[randi() % code_colors.size()]
		for x in range(4 + indent, mini(w - 4, 4 + indent + line_len)):
			if x % 11 != 0:
				img.set_pixel(x, y, col)
				img.set_pixel(x, y + 1, col)
		y += 5

	return ImageTexture.create_from_image(img)

func animate_student_code_screens(delta: float) -> void:
	for i in range(code_screens.size()):
		screen_timers[i] -= delta
		if screen_timers[i] <= 0.0:
			var cheating: bool = randf() < 0.18
			var tex := generate_code_screen_texture(cheating)
			var mat := code_screens[i].material_override as StandardMaterial3D
			mat.albedo_texture = tex
			mat.emission_texture = tex
			mat.emission_energy_multiplier = 2.2 if cheating else 1.65
			screen_timers[i] = randf_range(0.8, 2.5) if cheating else randf_range(1.2, 4.0)

func create_toon_box(size: Vector3, pos: Vector3, color: Color, outline := true, parent: Node = self) -> void:
	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.position = pos

	var mat := create_toon_material(color)
	if outline:
		var outline_mat := StandardMaterial3D.new()
		outline_mat.cull_mode = BaseMaterial3D.CULL_FRONT
		outline_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		outline_mat.albedo_color = Color(0.04, 0.04, 0.05)
		outline_mat.grow = true
		outline_mat.grow_amount = 0.015
		mat.next_pass = outline_mat

	mesh_inst.material_override = mat
	parent.add_child(mesh_inst)

func create_toon_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	mat.roughness = 0.4
	return mat

func build_3d_menu() -> void:
	viewport = SubViewport.new()
	viewport.size = vp_size
	viewport.transparent_bg = true
	viewport.gui_embed_subwindows = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)

	var bg_panel := PanelContainer.new()
	bg_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.12, 0.12, 0.14, 0.95)
	bg_style.border_width_left = 6
	bg_style.border_width_right = 6
	bg_style.border_width_top = 6
	bg_style.border_width_bottom = 6
	bg_style.border_color = Color(0.05, 0.05, 0.06)
	bg_style.set_content_margin_all(14)
	bg_panel.add_theme_stylebox_override("panel", bg_style)
	viewport.add_child(bg_panel)

	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 8)
	bg_panel.add_child(root_box)

	var header := PanelContainer.new()
	var header_style := StyleBoxFlat.new()
	header_style.bg_color = Color(0.22, 0.22, 0.24)
	header_style.set_content_margin_all(16)
	header.add_theme_stylebox_override("panel", header_style)
	root_box.add_child(header)

	title_label = Label.new()
	title_label.text = "ГЛАВНОЕ МЕНЮ"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	title_label.add_theme_font_size_override("font_size", 36)
	title_label.add_theme_color_override("font_color", Color.WHITE)
	header.add_child(title_label)

	main_vbox = VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 8)
	root_box.add_child(main_vbox)

	var menu_items := [
		{"text": "Обучение", "action": _on_tutorial_pressed},
		{"text": "Играть", "action": _on_play_pressed},
		{"text": "Настройки", "action": _on_options_pressed},
		{"text": "Выход", "action": _on_exit_pressed}
	]

	for item in menu_items:
		var btn := create_styled_button(item["text"], 60)
		btn.pressed.connect(item["action"])
		main_vbox.add_child(btn)

	status_label = Label.new()
	status_label.text = ""
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status_label.add_theme_font_size_override("font_size", 18)
	status_label.add_theme_color_override("font_color", Color(1.0, 0.65, 0.25))
	main_vbox.add_child(status_label)

	settings_vbox = VBoxContainer.new()
	settings_vbox.add_theme_constant_override("separation", 14)
	settings_vbox.visible = false
	root_box.add_child(settings_vbox)

	var vol_label := Label.new()
	vol_label.text = "Громкость звука: 100%"
	vol_label.add_theme_font_size_override("font_size", 24)
	vol_label.add_theme_color_override("font_color", Color.WHITE)
	settings_vbox.add_child(vol_label)

	var vol_slider := HSlider.new()
	vol_slider.min_value = 0.0
	vol_slider.max_value = 100.0
	vol_slider.value = 100.0
	vol_slider.custom_minimum_size = Vector2(0, 32)
	vol_slider.value_changed.connect(func(val: float) -> void:
		vol_label.text = "Громкость звука: %d%%" % int(val)
		var bus_idx := AudioServer.get_bus_index("Master")
		if bus_idx >= 0:
			AudioServer.set_bus_volume_db(bus_idx, linear_to_db(maxf(val / 100.0, 0.0001)))
	)
	settings_vbox.add_child(vol_slider)

	var fullscreen_check := CheckButton.new()
	fullscreen_check.text = "Полноэкранный режим"
	fullscreen_check.add_theme_font_size_override("font_size", 24)
	fullscreen_check.add_theme_color_override("font_color", Color.WHITE)
	fullscreen_check.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fullscreen_check.toggled.connect(func(pressed: bool) -> void:
		if pressed:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	)
	settings_vbox.add_child(fullscreen_check)

	var back_btn := create_styled_button("Назад", 68)
	back_btn.pressed.connect(func() -> void:
		settings_vbox.visible = false
		main_vbox.visible = true
		title_label.text = "ГЛАВНОЕ МЕНЮ"
	)
	settings_vbox.add_child(back_btn)

	await get_tree().process_frame

	menu_mesh = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = menu_size
	menu_mesh.mesh = quad
	menu_mesh.position = Vector3(1.58, 1.68, 1.45)
	menu_mesh.rotation_degrees = Vector3(0, -14, 1.5)

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_texture = viewport.get_texture()
	menu_mesh.material_override = mat
	add_child(menu_mesh)

	var area := Area3D.new()
	menu_mesh.add_child(area)
	var col := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(menu_size.x, menu_size.y, 0.05)
	col.shape = box_shape
	area.add_child(col)
	area.input_event.connect(_on_menu_input_event)

func create_styled_button(btn_text: String, height: int) -> Button:
	var style_normal := StyleBoxFlat.new()
	style_normal.bg_color = Color(0.84, 0.84, 0.86)
	style_normal.border_width_bottom = 4
	style_normal.border_color = Color(0.45, 0.45, 0.48)
	style_normal.content_margin_right = 20

	var style_hover := StyleBoxFlat.new()
	style_hover.bg_color = Color(0.95, 0.36, 0.06)
	style_hover.border_width_top = 3
	style_hover.border_width_bottom = 4
	style_hover.border_color = Color(1.0, 0.7, 0.3)
	style_hover.content_margin_right = 20

	var style_pressed := StyleBoxFlat.new()
	style_pressed.bg_color = Color(0.75, 0.25, 0.02)
	style_pressed.content_margin_right = 20

	var btn := Button.new()
	btn.text = btn_text
	btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	btn.custom_minimum_size = Vector2(0, height)
	btn.add_theme_font_size_override("font_size", 28)
	btn.add_theme_color_override("font_color", Color(0.12, 0.12, 0.14))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_stylebox_override("normal", style_normal)
	btn.add_theme_stylebox_override("hover", style_hover)
	btn.add_theme_stylebox_override("focus", style_hover)
	btn.add_theme_stylebox_override("pressed", style_pressed)
	return btn

func _on_menu_input_event(_cam: Node, event: InputEvent, click_pos: Vector3, _normal: Vector3, _shape_idx: int) -> void:
	if event is InputEventMouse:
		var local_pos: Vector3 = menu_mesh.to_local(click_pos)
		var uv_x: float = (local_pos.x / menu_size.x) + 0.5
		var uv_y: float = 0.5 - (local_pos.y / menu_size.y)
		var vp_pos := Vector2(uv_x * vp_size.x, uv_y * vp_size.y)
		var cloned_event := event.duplicate()
		cloned_event.position = vp_pos
		if cloned_event is InputEventMouseMotion:
			cloned_event.relative = Vector2.ZERO
		viewport.push_input(cloned_event)

func _on_tutorial_pressed() -> void:
	var bus := get_node_or_null("/root/Bus")
	if bus != null:
		bus.start_in_tutorial = true
	if game_scene_path != "":
		if UiFx != null and UiFx.has_method("fade_to_scene"):
			UiFx.fade_to_scene(game_scene_path)
		else:
			get_tree().change_scene_to_file(game_scene_path)
	else:
		status_label.text = "Укажите файл сцены в инспекторе (Game Scene Path)"


func _on_play_pressed() -> void:
	var bus := get_node_or_null("/root/Bus")
	if bus != null:
		bus.start_in_tutorial = false
	if game_scene_path != "":
		if UiFx != null and UiFx.has_method("fade_to_scene"):
			UiFx.fade_to_scene(game_scene_path)
		else:
			get_tree().change_scene_to_file(game_scene_path)
	else:
		status_label.text = "Укажите файл сцены в инспекторе (Game Scene Path)"

func _on_options_pressed() -> void:
	main_vbox.visible = false
	settings_vbox.visible = true
	title_label.text = "НАСТРОЙКИ"

func _on_exit_pressed() -> void:
	get_tree().quit()
