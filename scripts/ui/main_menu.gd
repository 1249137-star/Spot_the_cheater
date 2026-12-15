extends Node3D

const SaveServiceScript := preload("res://scripts/core/save_service.gd")
const ScoringServiceScript := preload("res://scripts/core/scoring_service.gd")

@export_file("*.tscn") var game_scene_path: String = "res://scenes/game/game.tscn"

var camera: Camera3D
var menu_mesh: MeshInstance3D
var viewport: SubViewport
var menu_size := Vector2(1.42, 1.32)
var vp_size := Vector2i(460, 428)
var time_passed := 0.0

var main_vbox: VBoxContainer
var settings_vbox: VBoxContainer
var status_label: Label
var title_label: Label
var _ver_label: Label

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
		camera.position.y = 1.54 + sin(time_passed * 1.05) * 0.022
		camera.rotation_degrees.y = 17.5 + cos(time_passed * 0.75) * 0.55
	if menu_mesh:
		menu_mesh.position.y = 1.58 + cos(time_passed * 1.35) * 0.012
	animate_student_code_screens(delta)


func setup_environment() -> void:
	camera = Camera3D.new()
	camera.position = Vector3(1.18, 1.54, 3.62)
	camera.rotation_degrees = Vector3(-5.0, 17.5, 0.0)
	add_child(camera)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.024, 0.058, 0.072)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.11, 0.22, 0.24)
	env.ambient_light_energy = 0.72
	env.glow_enabled = true
	env.glow_intensity = 1.45
	env.glow_bloom = 0.24

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)


func build_room() -> void:
	# Тёмный кабинет-пульт управления с глубоким бирюзово-сланцевым освещением
	create_toon_box(Vector3(10.0, 0.2, 10.0), Vector3(0.0, -0.1, 0.0), Color(0.13, 0.14, 0.13), false)
	create_toon_box(Vector3(0.25, 4.8, 10.0), Vector3(-2.55, 2.35, 0.0), Color(0.11, 0.19, 0.18), false)
	create_toon_box(Vector3(10.0, 4.8, 0.25), Vector3(0.0, 2.35, -3.55), Color(0.09, 0.15, 0.15), false)
	create_toon_box(Vector3(10.0, 0.25, 10.0), Vector3(0.0, 4.2, 0.0), Color(0.06, 0.10, 0.11), false)

	# Архитектурные пилястры для объёма и глубины
	create_toon_box(Vector3(0.32, 4.4, 0.36), Vector3(-2.35, 2.1, -2.5), Color(0.09, 0.14, 0.14))
	create_toon_box(Vector3(0.32, 4.4, 0.36), Vector3(-2.35, 2.1, 2.85), Color(0.09, 0.14, 0.14))


func build_giant_monitor_and_desk() -> void:
	var center_z := 0.25

	# Консольный стол пульта наблюдения
	create_toon_box(Vector3(1.12, 0.09, 3.65), Vector3(-1.72, 0.78, center_z), Color(0.26, 0.22, 0.18))
	create_toon_box(Vector3(1.00, 0.74, 0.08), Vector3(-1.72, 0.37, center_z - 1.64), Color(0.12, 0.14, 0.16))
	create_toon_box(Vector3(1.00, 0.74, 0.08), Vector3(-1.72, 0.37, center_z + 1.64), Color(0.12, 0.14, 0.16))
	create_toon_box(Vector3(0.06, 0.56, 3.25), Vector3(-2.15, 0.45, center_z), Color(0.14, 0.16, 0.19))

	# Разноцветные кнопки пульта вдоль края консоли (как в комнате слежения на фото)
	var btn_colors := [
		Color(0.92, 0.24, 0.18),
		Color(0.20, 0.85, 0.38),
		Color(0.96, 0.76, 0.18),
		Color(0.24, 0.72, 0.98),
	]
	for bi in range(10):
		var bz := center_z - 1.1 + float(bi) * 0.24
		var b_col: Color = btn_colors[bi % btn_colors.size()]
		var b_mi := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.032
		bm.bottom_radius = 0.036
		bm.height = 0.024
		bm.radial_segments = 10
		b_mi.mesh = bm
		b_mi.position = Vector3(-1.32, 0.835, bz)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = b_col
		bmat.emission_enabled = true
		bmat.emission = b_col
		bmat.emission_energy_multiplier = 0.85
		b_mi.material_override = bmat
		add_child(b_mi)

	# Системный блок справа под столом + голубой светодиод
	create_toon_box(Vector3(0.46, 0.50, 0.24), Vector3(-1.75, 0.26, center_z + 1.38), Color(0.10, 0.12, 0.15))
	var pc_led := MeshInstance3D.new()
	var led_box := BoxMesh.new()
	led_box.size = Vector3(0.02, 0.28, 0.03)
	pc_led.mesh = led_box
	pc_led.position = Vector3(-1.51, 0.28, center_z + 1.38)
	var led_mat := StandardMaterial3D.new()
	led_mat.albedo_color = Color(0.20, 0.90, 1.0)
	led_mat.emission_enabled = true
	led_mat.emission = Color(0.20, 0.90, 1.0)
	led_mat.emission_energy_multiplier = 2.0
	pc_led.material_override = led_mat
	add_child(pc_led)

	# Акцентная синяя тумба/бочка справа у стены пульта (узнаваемая деталь композиции)
	var drum := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.26
	dm.bottom_radius = 0.26
	dm.height = 0.78
	dm.radial_segments = 16
	drum.mesh = dm
	drum.position = Vector3(-1.95, 0.39, center_z - 2.30)
	drum.material_override = create_toon_material(Color(0.12, 0.32, 0.62))
	add_child(drum)

	# Коврик, клавиатура, мышь и стопка конспектов
	create_toon_box(Vector3(0.28, 0.01, 0.78), Vector3(-1.54, 0.826, center_z + 0.08), Color(0.10, 0.12, 0.14), false)
	create_toon_box(Vector3(0.18, 0.02, 0.48), Vector3(-1.54, 0.836, center_z + 0.02), Color(0.16, 0.18, 0.22))
	create_toon_box(Vector3(0.10, 0.025, 0.07), Vector3(-1.54, 0.836, center_z + 0.36), Color(0.16, 0.18, 0.22))

	# Кружка преподавателя и настольная лампа
	var mug := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.050
	cyl.bottom_radius = 0.045
	cyl.height = 0.11
	mug.mesh = cyl
	mug.position = Vector3(-1.46, 0.88, center_z + 0.86)
	mug.material_override = create_toon_material(Color(0.88, 0.24, 0.16))
	add_child(mug)

	create_toon_box(Vector3(0.16, 0.03, 0.16), Vector3(-1.80, 0.835, center_z + 1.38), Color(0.15, 0.16, 0.18))
	create_toon_box(Vector3(0.03, 0.45, 0.03), Vector3(-1.84, 1.05, center_z + 1.41), Color(0.20, 0.22, 0.25))
	create_toon_box(Vector3(0.22, 0.06, 0.14), Vector3(-1.74, 1.26, center_z + 1.31), Color(0.22, 0.24, 0.28))

	# Офисное вращающееся кресло перед пультом (как в центре кадра на фото)
	_build_console_chair(Vector3(-0.78, 0.0, center_z + 0.05))

	# Огромная стена из 15 экранов Veyon (3x5)
	create_toon_box(Vector3(0.14, 2.38, 3.95), Vector3(-2.24, 2.18, center_z), Color(0.06, 0.08, 0.10))
	create_toon_box(Vector3(0.18, 0.28, 0.48), Vector3(-2.24, 0.92, center_z), Color(0.08, 0.09, 0.11))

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
			feed.position = Vector3(-2.16, y_pos, z_pos)

			var mat := StandardMaterial3D.new()
			var tex := generate_code_screen_texture(false)
			mat.albedo_texture = tex
			mat.emission_enabled = true
			mat.emission_texture = tex
			mat.emission_energy_multiplier = 1.85
			feed.material_override = mat

			add_child(feed)
			code_screens.append(feed)
			screen_timers.append(randf_range(0.4, 3.5))

	# Мощное бирюзово-голубое свечение стены экранов и тёплый акцент лампы
	var monitor_light := OmniLight3D.new()
	monitor_light.position = Vector3(-1.30, 2.10, center_z)
	monitor_light.light_color = Color(0.28, 0.88, 1.0)
	monitor_light.light_energy = 3.8
	monitor_light.omni_range = 7.2
	add_child(monitor_light)

	var desk_lamp_light := OmniLight3D.new()
	desk_lamp_light.position = Vector3(-1.55, 1.18, center_z + 1.15)
	desk_lamp_light.light_color = Color(1.0, 0.68, 0.34)
	desk_lamp_light.light_energy = 1.85
	desk_lamp_light.omni_range = 3.2
	add_child(desk_lamp_light)

	# Если включена новогодняя версия, ставим маленькую ёлочку и на пульт в меню
	if bool(SaveServiceScript.get_setting(SaveServiceScript.load_data(), "new_year_mode", false)):
		_build_menu_festive_tree(Vector3(-1.52, 0.83, center_z - 1.28))


func _build_console_chair(pos: Vector3) -> void:
	var chair := Node3D.new()
	chair.position = pos
	chair.rotation.y = deg_to_rad(14.0)
	add_child(chair)

	# Крестовина на колёсиках и газлифт
	create_toon_box(Vector3(0.46, 0.04, 0.06), Vector3(0.0, 0.05, 0.0), Color(0.14, 0.16, 0.19), true, chair)
	create_toon_box(Vector3(0.06, 0.04, 0.46), Vector3(0.0, 0.05, 0.0), Color(0.14, 0.16, 0.19), true, chair)
	var col := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.032
	cm.bottom_radius = 0.038
	cm.height = 0.38
	col.mesh = cm
	col.position = Vector3(0.0, 0.25, 0.0)
	col.material_override = create_toon_material(Color(0.16, 0.18, 0.22))
	chair.add_child(col)

	# Сиденье и спинка
	create_toon_box(Vector3(0.42, 0.08, 0.44), Vector3(0.0, 0.46, 0.0), Color(0.12, 0.13, 0.16), true, chair)
	create_toon_box(Vector3(0.07, 0.44, 0.38), Vector3(0.18, 0.72, 0.0), Color(0.14, 0.16, 0.20), true, chair)


func _build_menu_festive_tree(pos: Vector3) -> void:
	var tree := Node3D.new()
	tree.position = pos
	add_child(tree)
	var pine := create_toon_material(Color(0.09, 0.38, 0.18))
	for tier in [{"y": 0.14, "h": 0.22, "r": 0.16}, {"y": 0.28, "h": 0.18, "r": 0.11}]:
		var m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.bottom_radius = float(tier["r"])
		cm.top_radius = 0.015
		cm.height = float(tier["h"])
		cm.radial_segments = 10
		m.mesh = cm
		m.position = Vector3(0, float(tier["y"]), 0)
		m.material_override = pine
		tree.add_child(m)


func generate_code_screen_texture(is_cheating: bool) -> ImageTexture:
	var w := 96
	var h := 72
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)

	var bg: Color = Color(0.20, 0.04, 0.04) if is_cheating else Color(0.05, 0.15, 0.22)
	img.fill(bg)

	var header_col: Color = Color(0.90, 0.22, 0.16) if is_cheating else Color(0.16, 0.56, 0.78)
	for x in range(w):
		for y in range(6):
			img.set_pixel(x, y, header_col)

	var code_colors: Array[Color] = [
		Color(0.32, 0.94, 1.0),
		Color(0.45, 0.96, 0.60),
		Color(0.96, 0.84, 0.35),
		Color(0.88, 0.90, 0.96)
	]
	if is_cheating:
		code_colors = [Color(1.0, 0.36, 0.26), Color(1.0, 0.78, 0.22)]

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
			mat.emission_energy_multiplier = 2.3 if cheating else 1.85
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
		outline_mat.albedo_color = Color(0.03, 0.03, 0.04)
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

	# Строгий наклонный фрейм в духе меню на референсе (тёмная шапка + полосы + оранжевый фокус)
	var outer_vbox := VBoxContainer.new()
	outer_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	outer_vbox.add_theme_constant_override("separation", 4)
	viewport.add_child(outer_vbox)

	var top_meta := HBoxContainer.new()
	outer_vbox.add_child(top_meta)
	_ver_label = Label.new()
	_ver_label.text = "SPOT THE CHEATER · v1.0"
	_ver_label.add_theme_font_size_override("font_size", 13)
	_ver_label.add_theme_color_override("font_color", Color(0.74, 0.84, 0.94))
	top_meta.add_child(_ver_label)

	var card := PanelContainer.new()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var card_st := StyleBoxFlat.new()
	card_st.bg_color = Color(0.05, 0.05, 0.07, 0.96)
	card_st.border_color = Color(0.86, 0.16, 0.18, 0.55)
	card_st.set_border_width_all(1)
	card_st.set_corner_radius_all(12)
	card_st.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	card_st.shadow_size = 18
	card_st.set_content_margin_all(14)
	card.add_theme_stylebox_override("panel", card_st)
	outer_vbox.add_child(card)

	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 10)
	card.add_child(root_box)

	var header := PanelContainer.new()
	var header_st := StyleBoxFlat.new()
	header_st.bg_color = Color(0.09, 0.06, 0.07, 0.98)
	header_st.border_color = Color(0.86, 0.16, 0.18, 0.65)
	header_st.border_width_bottom = 2
	header_st.set_corner_radius_all(8)
	header_st.content_margin_left = 16.0
	header_st.content_margin_right = 16.0
	header_st.content_margin_top = 12.0
	header_st.content_margin_bottom = 12.0
	header.add_theme_stylebox_override("panel", header_st)
	root_box.add_child(header)

	title_label = Label.new()
	title_label.text = "ГЛАВНОЕ МЕНЮ"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	title_label.add_theme_font_size_override("font_size", 26)
	title_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	header.add_child(title_label)

	main_vbox = VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 8)
	root_box.add_child(main_vbox)

	var menu_items := [
		{"text": "Играть", "action": _on_play_pressed},
		{"text": "Обучение", "action": _on_tutorial_pressed},
		{"text": "Настройки", "action": _on_options_pressed},
		{"text": "Выход", "action": _on_exit_pressed},
	]

	for item in menu_items:
		var btn := create_styled_button(item["text"], 54)
		btn.pressed.connect(item["action"])
		main_vbox.add_child(btn)

	status_label = Label.new()
	status_label.text = ""
	status_label.visible = false
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status_label.add_theme_font_size_override("font_size", 14)
	status_label.add_theme_color_override("font_color", Color(0.75, 0.84, 0.94))
	main_vbox.add_child(status_label)

	settings_vbox = VBoxContainer.new()
	settings_vbox.add_theme_constant_override("separation", 8)
	settings_vbox.visible = false
	root_box.add_child(settings_vbox)

	var s_scroll := ScrollContainer.new()
	s_scroll.custom_minimum_size = Vector2(0, 235)
	s_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	settings_vbox.add_child(s_scroll)

	var s_list := VBoxContainer.new()
	s_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_list.add_theme_constant_override("separation", 8)
	s_scroll.add_child(s_list)

	var init_save: Dictionary = SaveServiceScript.load_data()
	var init_vol: float = clampf(float(SaveServiceScript.get_setting(init_save, "sound_volume", 1.0)) * 100.0, 0.0, 100.0)
	var init_sens: float = clampf(float(SaveServiceScript.get_setting(init_save, "mouse_sensitivity", 2.0)), 0.5, 6.0)

	var vol_label := Label.new()
	vol_label.text = "Громкость звука: %d%%" % int(roundf(init_vol))
	vol_label.add_theme_font_size_override("font_size", 17)
	vol_label.add_theme_color_override("font_color", Color.WHITE)
	s_list.add_child(vol_label)

	var vol_slider := HSlider.new()
	vol_slider.min_value = 0.0
	vol_slider.max_value = 100.0
	vol_slider.step = 2.0
	vol_slider.value = init_vol
	vol_slider.custom_minimum_size = Vector2(0, 24)
	vol_slider.value_changed.connect(func(val: float) -> void:
		vol_label.text = "Громкость звука: %d%%" % int(roundf(val))
		var lin: float = clampf(val / 100.0, 0.0, 1.0)
		var upd: Dictionary = SaveServiceScript.set_setting(SaveServiceScript.load_data(), "sound_volume", lin, get_node_or_null("/root/Bus"))
		SaveServiceScript.save_data(upd)
		if UiFx != null and UiFx.has_method("apply_sound_volume"):
			UiFx.apply_sound_volume(lin)
	)
	s_list.add_child(vol_slider)

	var sens_label := Label.new()
	sens_label.text = "Чувствительность мыши: %.1f" % init_sens
	sens_label.add_theme_font_size_override("font_size", 17)
	sens_label.add_theme_color_override("font_color", Color.WHITE)
	s_list.add_child(sens_label)

	var sens_slider := HSlider.new()
	sens_slider.min_value = 0.5
	sens_slider.max_value = 6.0
	sens_slider.step = 0.1
	sens_slider.value = init_sens
	sens_slider.custom_minimum_size = Vector2(0, 24)
	sens_slider.value_changed.connect(func(val: float) -> void:
		sens_label.text = "Чувствительность мыши: %.1f" % val
		var upd: Dictionary = SaveServiceScript.set_setting(SaveServiceScript.load_data(), "mouse_sensitivity", val, get_node_or_null("/root/Bus"))
		SaveServiceScript.save_data(upd)
	)
	s_list.add_child(sens_slider)

	var fullscreen_check := CheckButton.new()
	fullscreen_check.text = "Полноэкранный режим"
	fullscreen_check.add_theme_font_size_override("font_size", 17)
	fullscreen_check.add_theme_color_override("font_color", Color.WHITE)
	fullscreen_check.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fullscreen_check.toggled.connect(func(pressed: bool) -> void:
		if pressed:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		var upd: Dictionary = SaveServiceScript.set_setting(SaveServiceScript.load_data(), "fullscreen", pressed, get_node_or_null("/root/Bus"))
		SaveServiceScript.save_data(upd)
	)
	s_list.add_child(fullscreen_check)

	var hl_check := CheckButton.new()
	hl_check.text = "Подсветка нарушений"
	hl_check.add_theme_font_size_override("font_size", 17)
	hl_check.add_theme_color_override("font_color", Color(0.96, 0.90, 0.65))
	hl_check.button_pressed = bool(SaveServiceScript.get_setting(init_save, "highlight_tells", true))
	hl_check.toggled.connect(func(pressed: bool) -> void:
		var upd: Dictionary = SaveServiceScript.set_setting(SaveServiceScript.load_data(), "highlight_tells", pressed, get_node_or_null("/root/Bus"))
		SaveServiceScript.save_data(upd)
	)
	s_list.add_child(hl_check)

	var sub_check := CheckButton.new()
	sub_check.text = "Субтитры звуков"
	sub_check.add_theme_font_size_override("font_size", 17)
	sub_check.add_theme_color_override("font_color", Color.WHITE)
	sub_check.button_pressed = bool(SaveServiceScript.get_setting(init_save, "sound_subtitles", false))
	sub_check.toggled.connect(func(pressed: bool) -> void:
		var upd: Dictionary = SaveServiceScript.set_setting(SaveServiceScript.load_data(), "sound_subtitles", pressed, get_node_or_null("/root/Bus"))
		SaveServiceScript.save_data(upd)
	)
	s_list.add_child(sub_check)

	var cb_check := CheckButton.new()
	cb_check.text = "Режим для дальтоников"
	cb_check.add_theme_font_size_override("font_size", 17)
	cb_check.add_theme_color_override("font_color", Color(0.70, 0.90, 1.0))
	cb_check.button_pressed = bool(SaveServiceScript.get_setting(init_save, "colorblind_mode", false))
	cb_check.toggled.connect(func(pressed: bool) -> void:
		var upd: Dictionary = SaveServiceScript.set_setting(SaveServiceScript.load_data(), "colorblind_mode", pressed, get_node_or_null("/root/Bus"))
		SaveServiceScript.save_data(upd)
	)
	s_list.add_child(cb_check)

	var back_btn := create_styled_button("Назад", 48)
	back_btn.pressed.connect(func() -> void:
		settings_vbox.visible = false
		main_vbox.visible = true
		title_label.text = "ГЛАВНОЕ МЕНЮ"
	)
	settings_vbox.add_child(back_btn)

	if UiFx != null and UiFx.has_method("bind_controls"):
		UiFx.bind_controls(viewport)

	await get_tree().process_frame

	menu_mesh = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = menu_size
	menu_mesh.mesh = quad
	menu_mesh.position = Vector3(1.42, 1.58, 1.38)
	menu_mesh.rotation_degrees = Vector3(0.0, -14.0, 1.2)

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
	var btn := Button.new()
	btn.text = btn_text
	btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	btn.custom_minimum_size = Vector2(0, height)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 22)

	var n := StyleBoxFlat.new()
	n.bg_color = Color(0.09, 0.09, 0.11, 0.96)
	n.border_color = Color(0.82, 0.16, 0.18, 0.35)
	n.set_border_width_all(1)
	n.border_width_left = 3
	n.set_corner_radius_all(8)
	n.content_margin_left = 18.0
	n.content_margin_right = 20.0
	n.content_margin_top = 8.0
	n.content_margin_bottom = 8.0

	var h := StyleBoxFlat.new()
	h.bg_color = Color(0.76, 0.12, 0.16, 0.98)
	h.border_color = Color(1.0, 0.36, 0.36, 0.9)
	h.set_border_width_all(1)
	h.border_width_left = 4
	h.set_corner_radius_all(8)
	h.shadow_color = Color(0.88, 0.14, 0.18, 0.38)
	h.shadow_size = 10
	h.content_margin_left = 18.0
	h.content_margin_right = 20.0
	h.content_margin_top = 8.0
	h.content_margin_bottom = 8.0

	var p := StyleBoxFlat.new()
	p.bg_color = Color(0.55, 0.08, 0.11, 1.0)
	p.border_color = Color(1.0, 0.45, 0.45, 0.9)
	p.set_border_width_all(1)
	p.set_corner_radius_all(8)
	p.content_margin_left = 18.0
	p.content_margin_right = 20.0
	p.content_margin_top = 8.0
	p.content_margin_bottom = 8.0

	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("focus", h)
	btn.add_theme_stylebox_override("pressed", p)
	btn.add_theme_color_override("font_color", Color(0.90, 0.94, 0.99))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color(0.92, 0.97, 1.0))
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
		bus.use_daily_seed = false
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
		bus.use_daily_seed = false
	if game_scene_path != "":
		if UiFx != null and UiFx.has_method("fade_to_scene"):
			UiFx.fade_to_scene(game_scene_path)
		else:
			get_tree().change_scene_to_file(game_scene_path)
	else:
		status_label.text = "Укажите файл сцены в инспекторе (Game Scene Path)"


func _refresh_profile_banner() -> void:
	if status_label == null:
		return
	status_label.text = ""
	status_label.visible = false


func _on_options_pressed() -> void:
	main_vbox.visible = false
	settings_vbox.visible = true
	title_label.text = "НАСТРОЙКИ"


func _on_exit_pressed() -> void:
	get_tree().quit()
