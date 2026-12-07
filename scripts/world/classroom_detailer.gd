class_name ClassroomDetailer
extends Node3D

## Реконструкция реального кабинета по фотографиям:
## клавиатуры (keyboard.glb) в ImportedProps, мыши с ковриками, веб-камеры,
## системный блок, реальные стенды/плакаты, пожарный шкаф, кабель-каналы,
## удлинитель-пилот, ноутбук на подоконнике, рюкзаки и коллайдеры стульев/учеников.


func _ready() -> void:
	_build_details.call_deferred()


func _build_details() -> void:
	var classroom := get_parent()
	if classroom == null:
		return

	var detail_root := Node3D.new()
	detail_root.name = "DetailRoot"
	add_child(detail_root)

	var props_root := Node3D.new()
	props_root.name = "ImportedProps"
	detail_root.add_child(props_root)

	var mat_pad := StandardMaterial3D.new()
	mat_pad.albedo_color = Color(0.08, 0.09, 0.12)
	mat_pad.roughness = 0.90

	var mat_keycaps := StandardMaterial3D.new()
	mat_keycaps.albedo_color = Color(0.11, 0.12, 0.15)
	mat_keycaps.roughness = 0.52

	var mat_metal := StandardMaterial3D.new()
	mat_metal.albedo_color = Color(0.22, 0.24, 0.28)
	mat_metal.metallic = 0.55
	mat_metal.roughness = 0.30

	var mat_case := StandardMaterial3D.new()
	mat_case.albedo_color = Color(0.09, 0.10, 0.12)
	mat_case.metallic = 0.25
	mat_case.roughness = 0.42

	var mat_led_green := StandardMaterial3D.new()
	mat_led_green.albedo_color = Color(0.22, 0.95, 0.45)
	mat_led_green.emission_enabled = true
	mat_led_green.emission = Color(0.22, 0.95, 0.45)
	mat_led_green.emission_energy_multiplier = 1.8

	var mat_led_blue := StandardMaterial3D.new()
	mat_led_blue.albedo_color = Color(0.20, 0.72, 1.0)
	mat_led_blue.emission_enabled = true
	mat_led_blue.emission = Color(0.20, 0.72, 1.0)
	mat_led_blue.emission_energy_multiplier = 2.0

	var mesh_pad := BoxMesh.new()
	mesh_pad.size = Vector3(0.22, 0.004, 0.24)
	var mesh_mouse_dome := SphereMesh.new()
	mesh_mouse_dome.radius = 0.032
	mesh_mouse_dome.height = 0.034
	mesh_mouse_dome.radial_segments = 10
	mesh_mouse_dome.rings = 4
	var mesh_scroll := CylinderMesh.new()
	mesh_scroll.top_radius = 0.007
	mesh_scroll.bottom_radius = 0.007
	mesh_scroll.height = 0.012
	mesh_scroll.radial_segments = 8

	var mesh_key_main := BoxMesh.new()
	mesh_key_main.size = Vector3(0.26, 0.008, 0.09)
	var mesh_key_num := BoxMesh.new()
	mesh_key_num.size = Vector3(0.09, 0.008, 0.09)
	var mesh_spacebar := BoxMesh.new()
	mesh_spacebar.size = Vector3(0.11, 0.009, 0.022)

	var mesh_webcam := BoxMesh.new()
	mesh_webcam.size = Vector3(0.068, 0.020, 0.026)
	var mesh_cam_lens := CylinderMesh.new()
	mesh_cam_lens.top_radius = 0.006
	mesh_cam_lens.bottom_radius = 0.006
	mesh_cam_lens.height = 0.006
	mesh_cam_lens.radial_segments = 8
	var mesh_led := BoxMesh.new()
	mesh_led.size = Vector3(0.014, 0.006, 0.006)

	var mesh_pc_tower := BoxMesh.new()
	mesh_pc_tower.size = Vector3(0.19, 0.42, 0.40)
	var mesh_pc_front := BoxMesh.new()
	mesh_pc_front.size = Vector3(0.17, 0.36, 0.012)
	var mesh_pc_btn := CylinderMesh.new()
	mesh_pc_btn.top_radius = 0.012
	mesh_pc_btn.bottom_radius = 0.012
	mesh_pc_btn.height = 0.008
	mesh_pc_btn.radial_segments = 10

	var desks := classroom.get_node_or_null("Desks")
	var teacher := classroom.get_node_or_null("Teacher")
	var containers: Array[Node] = []
	if desks != null:
		containers.append(desks)
	if teacher != null:
		containers.append(teacher)

	var kb_scene := load("res://assets/models/props/keyboard.glb") as PackedScene
	var has_kb_model := kb_scene != null

	for cont in containers:
		for ch in cont.get_children():
			if not ch is Node3D:
				continue
			var cname := str(ch.name)
			var n3 := ch as Node3D
			var gp := n3.global_position
			var is_side := false

			if cname.begins_with("Keyboard_") or cname == "TeacherKeyboard":
				is_side = (cname.contains("_L") or cname.contains("_R") or cname.contains("_C")) and not cname.contains("_T")
				var rot_y: float = PI * 0.5 if is_side else 0.0
				if has_kb_model:
					n3.visible = false
					var kb_rot: float = rot_y
					if cname.contains("_L") or cname in ["Keyboard_C3", "Keyboard_C4"]:
						kb_rot = PI * 0.5
					elif cname.contains("_R") or cname in ["Keyboard_C1", "Keyboard_C2", "Keyboard_C5"]:
						kb_rot = -PI * 0.5
					elif cname.contains("_T"):
						kb_rot = PI
					else:
						kb_rot = 0.0
					_spawn_glb_prop(props_root, kb_scene, gp - Vector3(0.0, 0.008, 0.0), Vector3(1.38, 1.38, 1.38), kb_rot, Vector3(-0.141, 0.0, 0.059))
				else:
					_add_mesh(detail_root, mesh_key_main, mat_keycaps, gp + Vector3(0, 0.012, 0).rotated(Vector3.UP, rot_y), Vector3(0, rot_y, 0))
					var num_off := Vector3(0.155, 0.012, 0.0).rotated(Vector3.UP, rot_y)
					_add_mesh(detail_root, mesh_key_num, mat_keycaps, gp + num_off, Vector3(0, rot_y, 0))
					var sp_off := Vector3(-0.03, 0.013, 0.045).rotated(Vector3.UP, rot_y)
					_add_mesh(detail_root, mesh_spacebar, mat_metal, gp + sp_off, Vector3(0, rot_y, 0))
			elif cname.begins_with("Mouse_") or cname == "TeacherMouse":
				var rot_y_m := PI * 0.5 if ((cname.contains("_L") or cname.contains("_R") or cname.contains("_C")) and not cname.contains("_T")) else 0.0
				_add_mesh(detail_root, mesh_pad, mat_pad, Vector3(gp.x, 0.752, gp.z), Vector3(0, rot_y_m, 0))
				var dome := _add_mesh(detail_root, mesh_mouse_dome, mat_case, Vector3(gp.x, 0.768, gp.z), Vector3(0, rot_y_m, 0))
				dome.scale = Vector3(0.92, 0.65, 1.38)
				_add_mesh(detail_root, mesh_scroll, mat_led_blue, Vector3(gp.x, 0.779, gp.z), Vector3(0, rot_y_m, PI * 0.5))
			elif cname.begins_with("Monoblock_") or cname == "Monoblock_Teacher":
				var mon_xf := n3.global_transform
				var cam_local := Vector3(0.0, 0.215, 0.012)
				var cam_m := _add_mesh_xf(detail_root, mesh_webcam, mat_case, mon_xf * Transform3D(Basis.IDENTITY, cam_local))
				var lens_m := MeshInstance3D.new()
				lens_m.mesh = mesh_cam_lens
				lens_m.material_override = mat_led_blue
				lens_m.rotation.x = PI * 0.5
				lens_m.position = Vector3(0.0, 0.0, 0.014)
				lens_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				cam_m.add_child(lens_m)

				var led_local := Vector3(0.22, -0.175, 0.016)
				_add_mesh_xf(detail_root, mesh_led, mat_led_green, mon_xf * Transform3D(Basis.IDENTITY, led_local))

	if teacher != null:
		var dt := teacher.get_node_or_null("DeskTop_Teacher") as Node3D
		if dt != null:
			var t_pos := Vector3(dt.global_position.x - 0.72, 0.21, dt.global_position.z + 0.05)
			_add_pc_tower(detail_root, t_pos, 0.0, mesh_pc_tower, mesh_pc_front, mesh_pc_btn, mat_case, mat_metal, mat_led_blue)

	_build_real_architecture(detail_root)
	_build_real_wall_stands(detail_root)
	_build_real_desk_and_floor_details(detail_root, props_root)
	_build_colliders(classroom)
	_optimize_scene_rendering(classroom)


func _build_real_architecture(detail_root: Node3D) -> void:
	var arch_root := Node3D.new()
	arch_root.name = "RealArchitecture"
	detail_root.add_child(arch_root)

	var mat_wall_cream := StandardMaterial3D.new()
	mat_wall_cream.albedo_color = Color(0.89, 0.84, 0.74)
	mat_wall_cream.roughness = 0.84

	var mat_white := StandardMaterial3D.new()
	mat_white.albedo_color = Color(0.94, 0.95, 0.96)
	mat_white.roughness = 0.35

	var mat_dark := StandardMaterial3D.new()
	mat_dark.albedo_color = Color(0.14, 0.15, 0.18)
	mat_dark.roughness = 0.55

	var mat_red_metal := StandardMaterial3D.new()
	mat_red_metal.albedo_color = Color(0.76, 0.10, 0.12)
	mat_red_metal.metallic = 0.28
	mat_red_metal.roughness = 0.36

	var mat_fire_glass := StandardMaterial3D.new()
	mat_fire_glass.albedo_color = Color(0.12, 0.14, 0.17)
	mat_fire_glass.roughness = 0.20

	# 1. Выступ-пилон на левой стене между дверным проёмом и зоной парт (x = -3.40, z = 3.25)
	var mesh_pil := BoxMesh.new()
	mesh_pil.size = Vector3(0.20, 3.0, 0.22)
	_add_mesh(arch_root, mesh_pil, mat_wall_cream, Vector3(-3.40, 1.50, 3.25), Vector3.ZERO)

	# 2. Потолочный короб-ригель в передней зоне под суженную ширину 7.0 м
	var mesh_beam := BoxMesh.new()
	mesh_beam.size = Vector3(6.96, 0.28, 0.24)
	_add_mesh(arch_root, mesh_beam, mat_wall_cream, Vector3(0.0, 2.86, 2.65), Vector3.ZERO)

	# 3. Скрученный короб проекционного экрана над доской (z = 5.93, y = 2.42)
	var mesh_scr_box := BoxMesh.new()
	mesh_scr_box.size = Vector3(3.10, 0.10, 0.11)
	_add_mesh(arch_root, mesh_scr_box, mat_white, Vector3(0.0, 2.42, 5.93), Vector3.ZERO)
	var mesh_scr_cap := BoxMesh.new()
	mesh_scr_cap.size = Vector3(0.06, 0.11, 0.12)
	_add_mesh(arch_root, mesh_scr_cap, mat_dark, Vector3(-1.55, 2.42, 5.93), Vector3.ZERO)
	_add_mesh(arch_root, mesh_scr_cap, mat_dark, Vector3(1.55, 2.42, 5.93), Vector3.ZERO)

	# 4. Красный пожарный шкаф в переднем углу у двери (x = -3.05, y = 0.88, z = 5.90)
	var mesh_fc_body := BoxMesh.new()
	mesh_fc_body.size = Vector3(0.36, 0.56, 0.16)
	_add_mesh(arch_root, mesh_fc_body, mat_red_metal, Vector3(-3.05, 0.88, 5.90), Vector3.ZERO)
	var mesh_fc_win := BoxMesh.new()
	mesh_fc_win.size = Vector3(0.18, 0.30, 0.02)
	_add_mesh(arch_root, mesh_fc_win, mat_fire_glass, Vector3(-3.05, 0.90, 5.815), Vector3.ZERO)
	var mesh_fc_lock := BoxMesh.new()
	mesh_fc_lock.size = Vector3(0.03, 0.06, 0.025)
	_add_mesh(arch_root, mesh_fc_lock, mat_dark, Vector3(-2.91, 0.88, 5.81), Vector3.ZERO)

	# Небольшой белый электрощиток/коробочка правее пожарного ящика (x = -2.68, y = 1.62)
	var mesh_small_box := BoxMesh.new()
	mesh_small_box.size = Vector3(0.12, 0.20, 0.06)
	_add_mesh(arch_root, mesh_small_box, mat_white, Vector3(-2.68, 1.62, 5.95), Vector3.ZERO)

	# 5. Тройной выключатель у двери (x = -3.47, y = 1.15, z = 3.72)
	var mesh_sw_plate := BoxMesh.new()
	mesh_sw_plate.size = Vector3(0.024, 0.085, 0.19)
	_add_mesh(arch_root, mesh_sw_plate, mat_white, Vector3(-3.47, 1.15, 3.72), Vector3.ZERO)

	# 6. Белые кабель-каналы и розетки вдоль стен (y = 0.28)
	var mesh_duct_z := BoxMesh.new()
	mesh_duct_z.size = Vector3(0.03, 0.055, 8.90)
	_add_mesh(arch_root, mesh_duct_z, mat_white, Vector3(-3.48, 0.28, -1.35), Vector3.ZERO)

	var mesh_duct_x := BoxMesh.new()
	mesh_duct_x.size = Vector3(6.80, 0.055, 0.03)
	_add_mesh(arch_root, mesh_duct_x, mat_white, Vector3(0.0, 0.28, -5.98), Vector3.ZERO)

	var mesh_duct_front := BoxMesh.new()
	mesh_duct_front.size = Vector3(1.25, 0.055, 0.03)
	_add_mesh(arch_root, mesh_duct_front, mat_white, Vector3(-2.48, 0.42, 5.97), Vector3.ZERO)

	var mesh_outlet := BoxMesh.new()
	mesh_outlet.size = Vector3(0.075, 0.075, 0.025)
	var mesh_outlet_side := BoxMesh.new()
	mesh_outlet_side.size = Vector3(0.025, 0.075, 0.075)

	# 3 розетки под пожарным шкафом и тёмным стендом + розетка под голубым плакатом
	for ox in [-2.38, -2.28, -2.18]:
		_add_mesh(arch_root, mesh_outlet, mat_white, Vector3(ox, 0.42, 5.955), Vector3.ZERO)
	_add_mesh(arch_root, mesh_outlet, mat_white, Vector3(2.42, 0.72, 5.97), Vector3.ZERO)
	_add_mesh(arch_root, mesh_outlet, mat_white, Vector3(-1.80, 0.28, -5.96), Vector3.ZERO)
	_add_mesh(arch_root, mesh_outlet, mat_white, Vector3(1.80, 0.28, -5.96), Vector3.ZERO)
	_add_mesh(arch_root, mesh_outlet_side, mat_white, Vector3(-3.46, 0.28, -3.2), Vector3.ZERO)
	_add_mesh(arch_root, mesh_outlet_side, mat_white, Vector3(-3.46, 0.28, 0.2), Vector3.ZERO)


func _build_real_wall_stands(detail_root: Node3D) -> void:
	var stands_root := Node3D.new()
	stands_root.name = "WallStands"
	detail_root.add_child(stands_root)

	# Стенды строго по фото 1-5:
	# 1) Левая стена (x = -3.46): «ЛИДЕРЫ IT-РЫНКА» (z = 1.45) и «ДИАГРАММА ДЕЯТЕЛЬНОСТИ» (z = -0.35)
	_add_textured_board(
		stands_root,
		"Stand_ItLeaders",
		"res://assets/textures/room/stand_it_leaders.png",
		Vector3(-3.46, 1.72, 1.45),
		PI * 0.5,
		Vector2(0.94, 1.24),
		Color(0.90, 0.93, 0.96)
	)
	_add_textured_board(
		stands_root,
		"Stand_ActivityDiagram",
		"res://assets/textures/room/stand_activity_diagram.png",
		Vector3(-3.46, 1.72, -0.35),
		PI * 0.5,
		Vector2(0.94, 1.24),
		Color(0.92, 0.94, 0.96)
	)

	# 2) Передняя стена (z = 5.95): слева от доски — «КОМПЬЮТЕР И БЕЗОПАСНОСТЬ»,
	#    справа — тёмный стенд 2x3 и рамка с гербом и флагом РБ.
	_add_textured_board(
		stands_root,
		"Stand_PcSafety",
		"res://assets/textures/room/stand_pc_safety.png",
		Vector3(2.42, 1.62, 5.95),
		PI,
		Vector2(1.08, 0.84),
		Color(0.24, 0.48, 0.78)
	)
	_add_textured_board(
		stands_root,
		"Stand_DarkBoard",
		"res://assets/textures/room/stand_dark_board.png",
		Vector3(-2.22, 1.55, 5.95),
		PI,
		Vector2(0.82, 1.12),
		Color(0.16, 0.19, 0.22)
	)
	_add_textured_board(
		stands_root,
		"Stand_BelarusEmblem",
		"res://assets/textures/room/belarus_emblem_frame.png",
		Vector3(-1.78, 2.28, 5.95),
		PI,
		Vector2(0.28, 0.36),
		Color(0.32, 0.20, 0.12)
	)


func _add_textured_board(
	parent: Node3D,
	board_name: String,
	tex_path: String,
	pos: Vector3,
	rot_y: float,
	board_size: Vector2,
	frame_col: Color
) -> void:
	var tex := load(tex_path) as Texture2D
	if tex == null:
		return

	var holder := Node3D.new()
	holder.name = board_name
	holder.position = pos
	holder.rotation.y = rot_y
	parent.add_child(holder)

	var mat_back := StandardMaterial3D.new()
	mat_back.albedo_color = frame_col
	mat_back.roughness = 0.55

	var back_mesh := BoxMesh.new()
	back_mesh.size = Vector3(board_size.x + 0.025, board_size.y + 0.025, 0.022)
	_add_mesh(holder, back_mesh, mat_back, Vector3.ZERO, Vector3.ZERO)

	var mat_face := StandardMaterial3D.new()
	mat_face.albedo_texture = tex
	mat_face.roughness = 0.65

	var face_mesh := QuadMesh.new()
	face_mesh.size = board_size
	_add_mesh(holder, face_mesh, mat_face, Vector3(0.0, 0.0, 0.014), Vector3.ZERO)


func _build_real_desk_and_floor_details(detail_root: Node3D, props_root: Node3D) -> void:
	var extras := Node3D.new()
	extras.name = "RealDeskFloorExtras"
	detail_root.add_child(extras)

	var mat_white_plastic := StandardMaterial3D.new()
	mat_white_plastic.albedo_color = Color(0.92, 0.93, 0.94)
	mat_white_plastic.roughness = 0.42

	var mat_dark := StandardMaterial3D.new()
	mat_dark.albedo_color = Color(0.11, 0.12, 0.14)
	mat_dark.roughness = 0.65

	var mat_red_btn := StandardMaterial3D.new()
	mat_red_btn.albedo_color = Color(0.90, 0.18, 0.15)
	mat_red_btn.emission_enabled = true
	mat_red_btn.emission = Color(0.90, 0.18, 0.15)
	mat_red_btn.emission_energy_multiplier = 0.9

	var mat_paper := StandardMaterial3D.new()
	mat_paper.albedo_color = Color(0.97, 0.97, 0.95)
	mat_paper.roughness = 0.85

	# 1. Белый сетевой удлинитель-пилот между мониторами центрального острова (фото 1, 2, 3)
	var strip := Node3D.new()
	strip.name = "PowerStripCenter"
	strip.position = Vector3(0.0, 0.76, -0.72)
	extras.add_child(strip)

	var m_strip := BoxMesh.new()
	m_strip.size = Vector3(0.075, 0.036, 0.34)
	_add_mesh(strip, m_strip, mat_white_plastic, Vector3.ZERO, Vector3.ZERO)
	var m_btn := BoxMesh.new()
	m_btn.size = Vector3(0.022, 0.012, 0.022)
	_add_mesh(strip, m_btn, mat_red_btn, Vector3(0.0, 0.018, 0.13), Vector3.ZERO)
	var m_sock := CylinderMesh.new()
	m_sock.top_radius = 0.019
	m_sock.bottom_radius = 0.019
	m_sock.height = 0.008
	m_sock.radial_segments = 10
	for sz in [-0.10, -0.03, 0.04]:
		_add_mesh(strip, m_sock, mat_dark, Vector3(0.0, 0.017, sz), Vector3.ZERO)

	# 2. Кружка mug.glb, стопка методичек, колонки и белые листы на столе преподавателя и центральных партах
	var s_mug := load("res://assets/models/props/mug.glb") as PackedScene
	if s_mug != null:
		_spawn_glb_prop(props_root, s_mug, Vector3(-0.46, 0.750, 1.76), Vector3(1.10, 1.10, 1.10), 0.9, Vector3.ZERO)

	var s_books := load("res://assets/models/props/book_stack.glb") as PackedScene
	if s_books != null:
		_spawn_glb_prop(props_root, s_books, Vector3(-0.80, 0.750, 1.86), Vector3(0.92, 0.92, 0.92), 0.18, Vector3.ZERO)

	var s_speaker := load("res://assets/models/props/speaker.glb") as PackedScene
	if s_speaker != null:
		_spawn_glb_prop(props_root, s_speaker, Vector3(-0.34, 0.750, 1.64), Vector3(0.34, 0.34, 0.34), PI - 0.22, Vector3(-0.074, 0.0, 0.074))
		_spawn_glb_prop(props_root, s_speaker, Vector3(0.34, 0.750, 1.64), Vector3(0.34, 0.34, 0.34), PI + 0.22, Vector3(-0.074, 0.0, 0.074))

	var s_trash := load("res://assets/models/props/trash_basket.glb") as PackedScene
	if s_trash != null:
		_spawn_glb_prop(props_root, s_trash, Vector3(-2.75, 0.0, 5.65), Vector3(0.85, 0.85, 0.85), 0.25, Vector3.ZERO)

	var s_plant := load("res://assets/models/props/plant_small.glb") as PackedScene
	if s_plant != null:
		_spawn_glb_prop(props_root, s_plant, Vector3(3.36, 0.89, -0.32), Vector3(1.0, 1.0, 1.0), 0.4, Vector3.ZERO)

	var m_sheet := BoxMesh.new()
	m_sheet.size = Vector3(0.22, 0.008, 0.30)
	_add_mesh(extras, m_sheet, mat_paper, Vector3(-0.58, 0.756, 2.02), Vector3(0.0, 0.14, 0.0))
	_add_mesh(extras, m_sheet, mat_paper, Vector3(-0.54, 0.764, 1.98), Vector3(0.0, -0.18, 0.0))
	_add_mesh(extras, m_sheet, mat_paper, Vector3(0.45, 0.756, 0.62), Vector3(0.0, 0.28, 0.0))

	# 3. Закрытый чёрный ноутбук со стикерами на подоконнике WinSill_1 (x = 3.36)
	var laptop := Node3D.new()
	laptop.name = "WindowSillLaptop"
	laptop.position = Vector3(3.36, 0.90, -3.85)
	laptop.rotation.y = 0.08
	extras.add_child(laptop)

	var m_lap := BoxMesh.new()
	m_lap.size = Vector3(0.24, 0.022, 0.34)
	_add_mesh(laptop, m_lap, mat_dark, Vector3.ZERO, Vector3.ZERO)
	var m_stk1 := BoxMesh.new()
	m_stk1.size = Vector3(0.05, 0.003, 0.06)
	_add_mesh(laptop, m_stk1, mat_white_plastic, Vector3(0.04, 0.012, -0.07), Vector3(0.0, 0.25, 0.0))
	_add_mesh(laptop, m_stk1, mat_white_plastic, Vector3(-0.05, 0.012, 0.08), Vector3(0.0, -0.35, 0.0))

	# 4. 4 ученических рюкзака на полу рядом со стульями (без коллизий, общие меши)
	var m_bp_main := BoxMesh.new()
	m_bp_main.size = Vector3(0.30, 0.42, 0.18)
	var m_bp_pocket := BoxMesh.new()
	m_bp_pocket.size = Vector3(0.24, 0.22, 0.06)
	var m_bp_handle := BoxMesh.new()
	m_bp_handle.size = Vector3(0.10, 0.05, 0.03)
	var mat_bp_trim := StandardMaterial3D.new()
	mat_bp_trim.albedo_color = Color(0.08, 0.08, 0.10)
	mat_bp_trim.roughness = 0.78

	_add_backpack(extras, Vector3(1.30, 0.0, 0.28), 0.55, Color(0.24, 0.27, 0.22), m_bp_main, m_bp_pocket, m_bp_handle, mat_bp_trim)   # хаки у C4
	_add_backpack(extras, Vector3(1.30, 0.0, -2.05), -0.45, Color(0.11, 0.12, 0.14), m_bp_main, m_bp_pocket, m_bp_handle, mat_bp_trim) # чёрный у C6
	_add_backpack(extras, Vector3(2.25, 0.0, 2.75), 1.95, Color(0.13, 0.14, 0.17), m_bp_main, m_bp_pocket, m_bp_handle, mat_bp_trim)   # тёмный у R4
	_add_backpack(extras, Vector3(-1.42, 0.0, -5.05), 0.22, Color(0.12, 0.13, 0.16), m_bp_main, m_bp_pocket, m_bp_handle, mat_bp_trim) # у T1/задней стены


func _add_backpack(
	parent: Node3D,
	pos: Vector3,
	rot_y: float,
	col: Color,
	m_main: Mesh,
	m_pocket: Mesh,
	m_handle: Mesh,
	mat_trim: Material
) -> void:
	var bp := Node3D.new()
	bp.position = pos
	bp.rotation.y = rot_y
	parent.add_child(bp)

	var mat_bp := StandardMaterial3D.new()
	mat_bp.albedo_color = col
	mat_bp.roughness = 0.88

	_add_mesh(bp, m_main, mat_bp, Vector3(0.0, 0.21, 0.0), Vector3(-0.10, 0.0, 0.0))
	_add_mesh(bp, m_pocket, mat_bp, Vector3(0.0, 0.14, 0.10), Vector3(-0.10, 0.0, 0.0))
	_add_mesh(bp, m_handle, mat_trim, Vector3(0.0, 0.44, -0.02), Vector3.ZERO)


func _build_colliders(classroom: Node) -> void:
	var chair_shape := CylinderShape3D.new()
	chair_shape.radius = 0.23
	chair_shape.height = 0.92

	var teacher_chair_shape := CylinderShape3D.new()
	teacher_chair_shape.radius = 0.22
	teacher_chair_shape.height = 0.88

	var student_shape := CapsuleShape3D.new()
	student_shape.radius = 0.24
	student_shape.height = 1.35

	var desks := classroom.get_node_or_null("Desks")
	if desks != null:
		for ch in desks.get_children():
			if not (ch is Node3D):
				continue
			var cname := str(ch.name)
			if cname.begins_with("Chair_") and ch.get_node_or_null("ChairCollider") == null:
				_attach_static_collider(ch, "ChairCollider", chair_shape, Vector3(0.0, 0.46, 0.0), false)
			elif cname.begins_with("Student_") and ch.get_node_or_null("StudentCollider") == null:
				_attach_static_collider(ch, "StudentCollider", student_shape, Vector3(0.0, 0.68, 0.0), not (ch as Node3D).visible)

	var teacher := classroom.get_node_or_null("Teacher")
	if teacher != null:
		var t_chair := teacher.get_node_or_null("Chair_Teacher")
		if t_chair != null and t_chair.get_node_or_null("ChairCollider") == null:
			_attach_static_collider(t_chair, "ChairCollider", teacher_chair_shape, Vector3(0.0, 0.44, 0.0), false)


func _attach_static_collider(parent: Node, col_name: String, shape: Shape3D, pos: Vector3, start_disabled: bool) -> void:
	var body := StaticBody3D.new()
	body.name = col_name
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos
	cs.disabled = start_disabled
	body.add_child(cs)
	parent.add_child(body)


func _add_pc_tower(parent: Node3D, pos: Vector3, rot_y: float, m_body: Mesh, m_front: Mesh, m_btn: Mesh, mat_c: Material, mat_m: Material, mat_l: Material) -> void:
	var tower := _add_mesh(parent, m_body, mat_c, pos, Vector3(0, rot_y, 0))
	var fr := MeshInstance3D.new()
	fr.mesh = m_front
	fr.material_override = mat_m
	fr.position = Vector3(0.0, 0.0, 0.202)
	fr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tower.add_child(fr)

	var btn := MeshInstance3D.new()
	btn.mesh = m_btn
	btn.material_override = mat_l
	btn.rotation.x = PI * 0.5
	btn.position = Vector3(0.0, 0.13, 0.21)
	btn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tower.add_child(btn)


func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_mesh_xf(parent: Node3D, mesh: Mesh, mat: Material, xf: Transform3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xf
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _spawn_glb_prop(parent: Node3D, scene: PackedScene, pos: Vector3, sc: Vector3, rot_y: float, inner_offset: Vector3) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = rot_y
	holder.scale = sc
	parent.add_child(holder)

	var inst := scene.instantiate()
	if inst is Node3D:
		(inst as Node3D).position = inner_offset
	_disable_shadows_recursive(inst)
	holder.add_child(inst)
	return holder


func _disable_shadows_recursive(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in node.get_children():
		_disable_shadows_recursive(ch)


func _optimize_scene_rendering(classroom: Node) -> void:
	# Отключаем тени у тяжёлых высокополигональных моделей (стулья, моноблоки, сидячие студенты)
	# и у мелкого декора/рам, оставляя тени только у парт и стен: это резко снижает нагрузку на shadow pass.
	var prefixes := [
		"Chair_",
		"Monoblock_",
		"Student_",
		"Baseboard",
		"WinTop",
		"WinBottom",
		"WinLeft",
		"WinRight",
		"WinTransom",
		"WinSill",
		"Window_",
		"Mullion_",
		"Radiator",
		"ScreenFace",
		"Paper",
		"Pen",
		"LightPanel",
		"Door",
		"Ceiling",
		"ExteriorView",
		"Notice",
		"Fire",
		"BoardFrame",
		"BoardBar",
		"BoardFace",
		"WallSwitch",
		"Keyboard_",
		"Mouse_",
		"TeacherKeyboard",
		"TeacherMouse",
		"Teacher_PaperNotes",
		"Teacher_Calc",
		"Teacher_Pen",
		"Backpack_",
	]
	for group_name in ["Room", "Desks", "Teacher"]:
		var grp := classroom.get_node_or_null(group_name)
		if grp == null:
			continue
		for ch in grp.get_children():
			var cname := str(ch.name)
			for pref in prefixes:
				if cname.begins_with(pref):
					_disable_shadows_recursive(ch)
					break
