class_name NewYearDecor
extends Node3D

## Управляемое новогоднее оформление кабинета 1-в-1 по реальным фото:
## узорный ковёр и «С НОВЫМ ГОДОМ!» на задней стене, дождик и красные кружки под потолком,
## рождественские носки и пушистая мишура на левой стене/двери, пряничные человечки и трости,
## новогодние рисунки на доске, настольная ёлочка на центральном острове и снег за окнами.
## Показывается только при new_year_mode == true; в обычной версии полностью скрывается.

const SaveServiceScript := preload("res://scripts/core/save_service.gd")

var enabled: bool = false

var _decor_root: Node3D = null

var _garland_mats: Array[StandardMaterial3D] = []
var _snow_mm: MultiMesh = null
var _snow_positions: PackedVector3Array = PackedVector3Array()
var _snow_speeds: PackedFloat32Array = PackedFloat32Array()
var _snow_sways: PackedFloat32Array = PackedFloat32Array()
var _phase_t: float = 0.0
var _fx_accum: float = 0.0

var _orig_ext_mats: Dictionary = {}
var _orig_sky_top: Color = Color(0.025, 0.045, 0.11, 1.0)
var _orig_sky_horizon: Color = Color(0.09, 0.13, 0.25, 1.0)
var _sky_saved: bool = false
var _santa_hats: Array[Node3D] = []


func _ready() -> void:
	add_to_group("new_year_decor")
	var bus := get_node_or_null("/root/Bus")
	if bus != null and bus.has_signal("setting_changed"):
		bus.setting_changed.connect(_on_setting_changed)
	set_enabled(true)


func _on_setting_changed(_key: String, _value: Variant) -> void:
	pass


func set_enabled(value: bool) -> void:
	enabled = value
	if enabled and _decor_root == null:
		_build_decor()
	if _decor_root != null:
		_decor_root.visible = enabled
	for h in _santa_hats:
		if is_instance_valid(h):
			h.visible = enabled
	set_process(enabled)
	_apply_atmosphere(enabled)


func _process(delta: float) -> void:
	if not enabled:
		return
	_phase_t += delta
	_fx_accum += delta
	if _fx_accum < 0.033:
		return
	var step_dt: float = _fx_accum
	_fx_accum = 0.0

	# Мягкое мерцание гирлянд на доске и настольной ёлочке (~30 Гц)
	for i in range(_garland_mats.size()):
		var mat := _garland_mats[i]
		if mat == null:
			continue
		var wave: float = 0.5 + 0.5 * sin(_phase_t * 2.4 + float(i) * 1.9)
		mat.emission_energy_multiplier = 0.75 + wave * 1.15

	# Лёгкий снегопад за 3 окнами (X = 5.28..5.56)
	if _snow_mm != null:
		var count: int = _snow_mm.instance_count
		var xform := Transform3D.IDENTITY
		for i in range(count):
			var p: Vector3 = _snow_positions[i]
			p.y -= _snow_speeds[i] * step_dt
			if p.y < 0.78:
				p.y = 2.42
			var x_off: float = sin(_phase_t * 1.4 + _snow_sways[i]) * 0.06
			var z_off: float = cos(_phase_t * 1.1 + _snow_sways[i]) * 0.10
			_snow_positions[i] = p
			xform.origin = Vector3(p.x + x_off, p.y, p.z + z_off)
			_snow_mm.set_instance_transform(i, xform)


func _build_decor() -> void:
	_decor_root = Node3D.new()
	_decor_root.name = "DecorRoot"
	add_child(_decor_root)

	_build_back_wall_carpet_and_banner()
	_build_ceiling_rain_and_circles()
	_build_left_wall_socks_and_tinsel()
	_build_board_garland()
	_build_paper_cutouts()
	_build_desk_christmas_tree(Vector3(0.0, 0.75, -2.68))
	_build_teacher_desk_festive()
	_build_student_santa_hats()
	_build_outside_snow()


func _build_back_wall_carpet_and_banner() -> void:
	var back_root := Node3D.new()
	back_root.name = "BackWallCarpetBanner"
	_decor_root.add_child(back_root)

	# Настоящий красный узорный ковёр на задней стене из чётких обоев ПК
	var carpet_tex := load("res://assets/ui/carpet_wallpaper.jpg") as Texture2D
	if carpet_tex != null:
		var back_mat := StandardMaterial3D.new()
		back_mat.albedo_color = Color(0.45, 0.10, 0.10)
		back_mat.roughness = 0.90
		var c_back := MeshInstance3D.new()
		var cm_back := BoxMesh.new()
		cm_back.size = Vector3(1.68, 1.14, 0.016)
		c_back.mesh = cm_back
		c_back.position = Vector3(0.0, 1.62, -5.95)
		c_back.material_override = back_mat
		c_back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		back_root.add_child(c_back)

		var carp_mat := StandardMaterial3D.new()
		carp_mat.albedo_texture = carpet_tex
		carp_mat.roughness = 0.88
		var carp := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1.65, 1.12)
		carp.mesh = qm
		carp.position = Vector3(0.0, 1.62, -5.936)
		carp.material_override = carp_mat
		carp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		back_root.add_child(carp)

	# Красная объёмная надпись «С НОВЫМ ГОДОМ!» над ковром без лишних фигур
	var letter_col := Color(0.80, 0.14, 0.16)
	var l1 := Label3D.new()
	l1.text = "С НОВЫМ ГОДОМ!"
	l1.position = Vector3(0.0, 2.34, -5.935)
	l1.font_size = 42
	l1.outline_size = 4
	l1.pixel_size = 0.0036
	l1.modulate = letter_col
	l1.outline_modulate = Color(0.32, 0.04, 0.06)
	back_root.add_child(l1)


func _build_ceiling_rain_and_circles() -> void:
	# Золотисто-красный дождик и подвешенные красные кружки с потолка через MultiMeshInstance3D
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261207

	# 1. Золотые и красные нити дождика (y = 2.25..2.98)
	var strip_mesh := BoxMesh.new()
	strip_mesh.size = Vector3(0.008, 1.0, 0.008)

	var gold_rain_mat := StandardMaterial3D.new()
	gold_rain_mat.albedo_color = Color(0.95, 0.78, 0.32, 0.92)
	gold_rain_mat.metallic = 0.65
	gold_rain_mat.roughness = 0.25

	var red_rain_mat := StandardMaterial3D.new()
	red_rain_mat.albedo_color = Color(0.86, 0.18, 0.22, 0.92)
	red_rain_mat.metallic = 0.55
	red_rain_mat.roughness = 0.28

	var gold_count := 160
	var red_count := 95
	var mm_gold := MultiMesh.new()
	mm_gold.transform_format = MultiMesh.TRANSFORM_3D
	mm_gold.mesh = strip_mesh
	mm_gold.instance_count = gold_count

	var mm_red := MultiMesh.new()
	mm_red.transform_format = MultiMesh.TRANSFORM_3D
	mm_red.mesh = strip_mesh
	mm_red.instance_count = red_count

	for i in range(gold_count):
		var px := rng.randf_range(-3.22, 3.22)
		var pz := rng.randf_range(-5.7, 5.5)
		var h := rng.randf_range(0.42, 0.74)
		var bas := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, PI), rng.randf_range(-0.08, 0.08))).scaled(Vector3(1.0, h, 1.0))
		mm_gold.set_instance_transform(i, Transform3D(bas, Vector3(px, 2.98 - h * 0.5, pz)))

	for i in range(red_count):
		var px := rng.randf_range(-3.22, 3.22)
		var pz := rng.randf_range(-5.7, 5.5)
		var h := rng.randf_range(0.38, 0.70)
		var bas := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, PI), rng.randf_range(-0.08, 0.08))).scaled(Vector3(1.0, h, 1.0))
		mm_red.set_instance_transform(i, Transform3D(bas, Vector3(px, 2.98 - h * 0.5, pz)))

	for pair in [["CeilingGoldRain", mm_gold, gold_rain_mat], ["CeilingRedRain", mm_red, red_rain_mat]]:
		var mmi := MultiMeshInstance3D.new()
		mmi.name = pair[0]
		mmi.multimesh = pair[1]
		mmi.material_override = pair[2]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_decor_root.add_child(mmi)

	# 2. Красные бумажные кружки на нитях под потолком (фото 1, 2, 3)
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 0.056
	disc_mesh.bottom_radius = 0.056
	disc_mesh.height = 0.006
	disc_mesh.radial_segments = 12

	var disc_mat := StandardMaterial3D.new()
	disc_mat.albedo_color = Color(0.84, 0.12, 0.16)
	disc_mat.roughness = 0.65

	var thread_mat := StandardMaterial3D.new()
	thread_mat.albedo_color = Color(0.88, 0.86, 0.82)
	thread_mat.roughness = 0.7

	var disc_count := 32
	var mm_discs := MultiMesh.new()
	mm_discs.transform_format = MultiMesh.TRANSFORM_3D
	mm_discs.mesh = disc_mesh
	mm_discs.instance_count = disc_count

	var mm_threads := MultiMesh.new()
	mm_threads.transform_format = MultiMesh.TRANSFORM_3D
	mm_threads.mesh = strip_mesh
	mm_threads.instance_count = disc_count

	for i in range(disc_count):
		var px := rng.randf_range(-3.05, 2.95)
		var pz := rng.randf_range(-5.3, 5.1)
		var py := rng.randf_range(2.26, 2.66)
		var bas := Basis.from_euler(Vector3(PI * 0.5, rng.randf_range(-0.6, 0.6), 0.0))
		mm_discs.set_instance_transform(i, Transform3D(bas, Vector3(px, py, pz)))

		var th := 2.98 - py
		var t_bas := Basis.IDENTITY.scaled(Vector3(0.4, th, 0.4))
		mm_threads.set_instance_transform(i, Transform3D(t_bas, Vector3(px, py + th * 0.5, pz)))

	var mmi_d := MultiMeshInstance3D.new()
	mmi_d.name = "CeilingRedCircles"
	mmi_d.multimesh = mm_discs
	mmi_d.material_override = disc_mat
	mmi_d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_decor_root.add_child(mmi_d)

	var mmi_t := MultiMeshInstance3D.new()
	mmi_t.name = "CeilingCircleThreads"
	mmi_t.multimesh = mm_threads
	mmi_t.material_override = thread_mat
	mmi_t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_decor_root.add_child(mmi_t)


func _build_left_wall_socks_and_tinsel() -> void:
	var left_root := Node3D.new()
	left_root.name = "LeftWallSocksTinsel"
	_decor_root.add_child(left_root)

	var red_mat := StandardMaterial3D.new()
	red_mat.albedo_color = Color(0.84, 0.12, 0.16)
	red_mat.roughness = 0.72

	var red_tinsel_mat := StandardMaterial3D.new()
	red_tinsel_mat.albedo_color = Color(0.86, 0.10, 0.16)
	red_tinsel_mat.metallic = 0.58
	red_tinsel_mat.roughness = 0.25

	var gold_tinsel_mat := StandardMaterial3D.new()
	gold_tinsel_mat.albedo_color = Color(0.96, 0.80, 0.24)
	gold_tinsel_mat.metallic = 0.65
	gold_tinsel_mat.roughness = 0.24

	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.97, 0.97, 0.99)
	white_mat.roughness = 0.88

	# 1. Крупные красные носки в свободных промежутках между стендами левой стены
	var sock_zs := [2.85, 2.35, 0.55, -1.15, -2.75, -4.30]
	for idx in range(sock_zs.size()):
		var sz: float = sock_zs[idx]
		var sock := Node3D.new()
		sock.name = "ChristmasSock_%d" % idx
		sock.position = Vector3(-3.43, 2.15, sz)
		sock.rotation.y = PI * 0.5
		sock.scale = Vector3(1.45, 1.45, 1.25)
		left_root.add_child(sock)

		# Белая опушка сверху
		var cuff := _ny_box(sock, Vector3(0.14, 0.065, 0.024), white_mat, Vector3(0.0, 0.15, 0.0), Vector3.ZERO)
		cuff.rotation.z = 0.06 if idx % 2 == 0 else -0.06
		# Красное голенище и мысок
		_ny_box(sock, Vector3(0.115, 0.22, 0.018), red_mat, Vector3(0.0, 0.02, -0.002), Vector3(0.0, 0.0, -0.08))
		_ny_box(sock, Vector3(0.18, 0.095, 0.018), red_mat, Vector3(0.035, -0.09, -0.002), Vector3(0.0, 0.0, 0.14))

	# 2. Волнистая красная пушистая мишура над дверным проёмом + свисающие красные кружки (фото 2, 5)
	_build_wavy_tinsel(left_root, Vector3(-3.42, 2.22, 4.50), PI * 0.5, 1.15, 0.10, red_tinsel_mat)
	var disc_m := CylinderMesh.new()
	disc_m.top_radius = 0.044
	disc_m.bottom_radius = 0.044
	disc_m.height = 0.006
	disc_m.radial_segments = 10
	var th_m := BoxMesh.new()
	th_m.size = Vector3(0.004, 0.18, 0.004)
	for di in range(5):
		var dz := 4.16 + float(di) * 0.17
		var dy := 1.98 - (0.05 if di % 2 == 1 else 0.0)
		_ny_mesh(left_root, th_m, white_mat, Vector3(-3.42, dy + 0.11, dz), Vector3.ZERO)
		_ny_mesh(left_root, disc_m, red_mat, Vector3(-3.42, dy, dz), Vector3(0.0, 0.0, PI * 0.5))

	# 3. Красная мишура над стендом «ЛИДЕРЫ IT-РЫНКА» и золотая над «ДИАГРАММА ДЕЯТЕЛЬНОСТИ»
	_build_wavy_tinsel(left_root, Vector3(-3.43, 2.38, 1.45), PI * 0.5, 1.02, 0.07, red_tinsel_mat)
	_build_wavy_tinsel(left_root, Vector3(-3.43, 2.38, -0.35), PI * 0.5, 1.02, 0.07, gold_tinsel_mat)


func _build_wavy_tinsel(parent: Node3D, center: Vector3, rot_y: float, length: float, sag: float, mat: Material, puff_r: float = 0.036) -> void:
	var puff := SphereMesh.new()
	puff.radius = puff_r
	puff.height = puff_r * 1.95
	puff.radial_segments = 6
	puff.rings = 4

	var count := 18
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = puff
	mm.instance_count = count

	var p_bas := Basis.from_scale(Vector3(1.15, 0.95, 0.72))
	for i in range(count):
		var t := float(i) / float(count - 1)
		var lx := (t - 0.5) * length
		var ly := -sin(t * PI * 2.0) * sag * 0.5 - sin(t * PI) * sag
		mm.set_instance_transform(i, Transform3D(p_bas, Vector3(lx, ly, 0.0)))

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.position = center
	mmi.rotation.y = rot_y
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


func _build_board_garland() -> void:
	# Белая тонкая гирлянда по верхнему краю доски (фото 4)
	var b_root := Node3D.new()
	b_root.name = "BoardGarland"
	_decor_root.add_child(b_root)

	var wire_mat := StandardMaterial3D.new()
	wire_mat.albedo_color = Color(0.86, 0.88, 0.92)
	wire_mat.roughness = 0.65

	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color(1.0, 0.94, 0.78)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color(1.0, 0.92, 0.70)
	bulb_mat.emission_energy_multiplier = 1.2
	_garland_mats.append(bulb_mat)

	var seg_m := BoxMesh.new()
	seg_m.size = Vector3(0.24, 0.012, 0.010)
	var bulb_m := SphereMesh.new()
	bulb_m.radius = 0.013
	bulb_m.height = 0.026
	bulb_m.radial_segments = 6
	bulb_m.rings = 4

	var count := 16
	for i in range(count):
		var t := float(i) / float(count - 1)
		var x := lerpf(-1.58, 1.58, t)
		var sag := sin(t * PI) * 0.09
		var y := 2.15 - sag
		_ny_mesh(b_root, seg_m, wire_mat, Vector3(x, y, 5.918), Vector3.ZERO)
		if i % 2 == 0:
			_ny_mesh(b_root, bulb_m, bulb_mat, Vector3(x, y - 0.025, 5.915), Vector3.ZERO)


func _build_paper_cutouts() -> void:
	# Бумажные пряничные человечки и полосатые карамельки-трости (батч в 3 MultiMeshInstance3D)
	var cut_root := Node3D.new()
	cut_root.name = "PaperCutouts"
	_decor_root.add_child(cut_root)

	var ging_mat := StandardMaterial3D.new()
	ging_mat.albedo_color = Color(0.68, 0.45, 0.28)
	ging_mat.roughness = 0.82

	var candy_red := StandardMaterial3D.new()
	candy_red.albedo_color = Color(0.84, 0.14, 0.18)
	candy_red.roughness = 0.62

	var candy_white := StandardMaterial3D.new()
	candy_white.albedo_color = Color(0.96, 0.96, 0.97)
	candy_white.roughness = 0.62

	var cutouts := [
		# Задняя стена вокруг ковра (z = -5.94, rot_y = 0)
		{"kind": "ging", "pos": Vector3(-2.95, 1.55, -5.94), "rot_y": 0.0, "tilt": 0.08},
		{"kind": "cane", "pos": Vector3(-2.20, 1.68, -5.94), "rot_y": 0.0, "tilt": -0.25},
		{"kind": "ging", "pos": Vector3(-2.45, 1.38, -5.94), "rot_y": 0.0, "tilt": -0.06},
		{"kind": "cane", "pos": Vector3(-1.32, 1.85, -5.94), "rot_y": 0.0, "tilt": 0.28},
		{"kind": "ging", "pos": Vector3(-1.55, 1.62, -5.94), "rot_y": 0.0, "tilt": 0.06},
		{"kind": "cane", "pos": Vector3(1.15, 2.12, -5.94), "rot_y": 0.0, "tilt": -0.22},
		{"kind": "ging", "pos": Vector3(2.15, 1.70, -5.94), "rot_y": 0.0, "tilt": -0.05},
		{"kind": "cane", "pos": Vector3(1.75, 1.92, -5.94), "rot_y": 0.0, "tilt": 0.30},
		{"kind": "cane", "pos": Vector3(2.85, 1.82, -5.94), "rot_y": 0.0, "tilt": -0.22},
		{"kind": "ging", "pos": Vector3(2.95, 1.50, -5.94), "rot_y": 0.0, "tilt": 0.05},

		# Левая стена и дверь (в промежутках между стендами, x = -3.43, rot_y = PI * 0.5)
		{"kind": "ging", "pos": Vector3(-3.43, 1.62, 3.25), "rot_y": PI * 0.5, "tilt": -0.08},
		{"kind": "cane", "pos": Vector3(-3.43, 1.72, 2.62), "rot_y": PI * 0.5, "tilt": 0.24},
		{"kind": "ging", "pos": Vector3(-3.43, 1.54, 2.18), "rot_y": PI * 0.5, "tilt": 0.06},
		{"kind": "cane", "pos": Vector3(-3.43, 1.72, 0.72), "rot_y": PI * 0.5, "tilt": -0.22},
		{"kind": "ging", "pos": Vector3(-3.43, 1.44, 0.36), "rot_y": PI * 0.5, "tilt": 0.07},
		{"kind": "ging", "pos": Vector3(-3.43, 1.56, -1.15), "rot_y": PI * 0.5, "tilt": 0.05},
		{"kind": "cane", "pos": Vector3(-3.43, 1.70, -2.75), "rot_y": PI * 0.5, "tilt": 0.25},
		{"kind": "ging", "pos": Vector3(-3.43, 1.48, -4.30), "rot_y": PI * 0.5, "tilt": -0.06},
		{"kind": "cane", "pos": Vector3(-3.43, 1.68, -5.75), "rot_y": PI * 0.5, "tilt": 0.20},
		# На дверном полотне (z = 4.2..4.8)
		{"kind": "ging", "pos": Vector3(-3.42, 1.25, 4.52), "rot_y": PI * 0.5, "tilt": 0.08},
		{"kind": "cane", "pos": Vector3(-3.42, 1.62, 4.30), "rot_y": PI * 0.5, "tilt": -0.24},
		{"kind": "cane", "pos": Vector3(-3.42, 0.85, 4.68), "rot_y": PI * 0.5, "tilt": 0.28},

		# Передняя стена вокруг доски (z = 5.93, rot_y = PI)
		{"kind": "ging", "pos": Vector3(1.75, 1.74, 5.93), "rot_y": PI, "tilt": 0.08},
		{"kind": "cane", "pos": Vector3(1.80, 1.42, 5.93), "rot_y": PI, "tilt": -0.22},
		{"kind": "ging", "pos": Vector3(-1.72, 1.55, 5.93), "rot_y": PI, "tilt": -0.08},
		{"kind": "cane", "pos": Vector3(-1.74, 1.88, 5.93), "rot_y": PI, "tilt": 0.24},
	]

	var ging_xfs: Array[Transform3D] = []
	var red_xfs: Array[Transform3D] = []
	var white_xfs: Array[Transform3D] = []

	for spec in cutouts:
		var holder_xf := Transform3D(
			Basis(Vector3.UP, float(spec["rot_y"])) * Basis(Vector3.BACK, float(spec["tilt"])) * Basis.from_scale(Vector3(1.55, 1.55, 1.25)),
			spec["pos"] as Vector3
		)
		if str(spec["kind"]) == "ging":
			ging_xfs.append(holder_xf * Transform3D(Basis.from_scale(Vector3(0.065, 0.065, 0.010)), Vector3(0.0, 0.055, 0.0)))
			ging_xfs.append(holder_xf * Transform3D(Basis.from_scale(Vector3(0.075, 0.075, 0.010)), Vector3(0.0, -0.012, 0.0)))
			ging_xfs.append(holder_xf * Transform3D(Basis.from_scale(Vector3(0.145, 0.032, 0.010)), Vector3(0.0, 0.012, 0.0)))
			ging_xfs.append(holder_xf * Transform3D(Basis(Vector3.BACK, -0.14) * Basis.from_scale(Vector3(0.030, 0.058, 0.010)), Vector3(-0.025, -0.070, 0.0)))
			ging_xfs.append(holder_xf * Transform3D(Basis(Vector3.BACK, 0.14) * Basis.from_scale(Vector3(0.030, 0.058, 0.010)), Vector3(0.025, -0.070, 0.0)))
			white_xfs.append(holder_xf * Transform3D(Basis.from_scale(Vector3(0.016, 0.014, 0.012)), Vector3(0.0, 0.008, 0.002)))
		else:
			red_xfs.append(holder_xf * Transform3D(Basis.from_scale(Vector3(0.028, 0.14, 0.010)), Vector3(0.0, -0.01, 0.0)))
			red_xfs.append(holder_xf * Transform3D(Basis(Vector3.BACK, -0.25) * Basis.from_scale(Vector3(0.064, 0.028, 0.010)), Vector3(0.018, 0.065, 0.0)))
			white_xfs.append(holder_xf * Transform3D(Basis(Vector3.BACK, 0.35) * Basis.from_scale(Vector3(0.029, 0.024, 0.012)), Vector3(0.0, 0.018, 0.001)))
			white_xfs.append(holder_xf * Transform3D(Basis(Vector3.BACK, 0.35) * Basis.from_scale(Vector3(0.029, 0.024, 0.012)), Vector3(0.0, -0.036, 0.001)))

	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	for batch in [
		["PaperCutouts_Gingerbread", ging_xfs, ging_mat],
		["PaperCutouts_CandyRed", red_xfs, candy_red],
		["PaperCutouts_CandyWhite", white_xfs, candy_white],
	]:
		var xfs: Array[Transform3D] = batch[1]
		if xfs.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = unit_box
		mm.instance_count = xfs.size()
		for xi in range(xfs.size()):
			mm.set_instance_transform(xi, xfs[xi])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = batch[0]
		mmi.multimesh = mm
		mmi.material_override = batch[2]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cut_root.add_child(mmi)


func _build_desk_christmas_tree(origin: Vector3) -> void:
	# Маленькая наряженная настольная ёлочка с золотой мишурой и подарками на углу центрального острова (фото 1, 3)
	var tree_root := Node3D.new()
	tree_root.name = "ChristmasTree"
	tree_root.position = origin
	_decor_root.add_child(tree_root)

	var tree_light := OmniLight3D.new()
	tree_light.light_color = Color(1.0, 0.76, 0.34)
	tree_light.light_energy = 0.52
	tree_light.omni_range = 2.6
	tree_light.omni_attenuation = 1.6
	tree_light.shadow_enabled = false
	tree_light.position = Vector3(0.0, 0.38, 0.0)
	tree_root.add_child(tree_light)

	var pot_mat := StandardMaterial3D.new()
	pot_mat.albedo_color = Color(0.55, 0.18, 0.16)
	pot_mat.roughness = 0.7

	var pine_mat := StandardMaterial3D.new()
	pine_mat.albedo_color = Color(0.09, 0.34, 0.16)
	pine_mat.roughness = 0.80

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(0.98, 0.80, 0.22)
	gold_mat.metallic = 0.70
	gold_mat.roughness = 0.22
	gold_mat.emission_enabled = true
	gold_mat.emission = Color(0.95, 0.72, 0.18)
	gold_mat.emission_energy_multiplier = 0.85
	_garland_mats.append(gold_mat)

	var red_mat := StandardMaterial3D.new()
	red_mat.albedo_color = Color(0.88, 0.12, 0.18)
	red_mat.metallic = 0.45
	red_mat.roughness = 0.25

	var pot := CylinderMesh.new()
	pot.top_radius = 0.055
	pot.bottom_radius = 0.042
	pot.height = 0.08
	pot.radial_segments = 10
	_ny_mesh(tree_root, pot, pot_mat, Vector3(0.0, 0.04, 0.0), Vector3.ZERO)

	for ti in range(4):
		var c := CylinderMesh.new()
		c.bottom_radius = 0.15 - float(ti) * 0.028
		c.top_radius = 0.02 + float(ti) * 0.005
		c.height = 0.14 - float(ti) * 0.015
		c.radial_segments = 10
		_ny_mesh(tree_root, c, pine_mat, Vector3(0.0, 0.12 + float(ti) * 0.082, 0.0), Vector3.ZERO)

	var ball := SphereMesh.new()
	ball.radius = 0.016
	ball.height = 0.032
	ball.radial_segments = 8
	ball.rings = 4
	for bi in range(10):
		var ang := float(bi) * 2.1
		var by := 0.12 + float(bi) * 0.028
		var br := 0.12 - float(bi) * 0.008
		_ny_mesh(tree_root, ball, gold_mat if bi % 2 == 0 else red_mat, Vector3(cos(ang) * br, by, sin(ang) * br), Vector3.ZERO)

	var star := _ny_box(tree_root, Vector3(0.046, 0.046, 0.018), gold_mat, Vector3(0.0, 0.45, 0.0), Vector3(0.0, 0.0, PI * 0.25))
	star.name = "StarTop"

	# Золотая мишура и маленькие подарочные коробочки рядом с ёлочкой
	_ny_box(tree_root, Vector3(0.08, 0.06, 0.08), red_mat, Vector3(-0.14, 0.03, 0.05), Vector3(0.0, 0.35, 0.0))
	_ny_box(tree_root, Vector3(0.065, 0.05, 0.065), gold_mat, Vector3(0.13, 0.025, 0.07), Vector3(0.0, -0.45, 0.0))


func _build_teacher_desk_festive() -> void:
	# Хвойная веточка с красными ягодами и красная пушистая мишура на столе преподавателя (фото 2, 3, 4)
	var desk_ny := Node3D.new()
	desk_ny.name = "TeacherDeskFestive"
	_decor_root.add_child(desk_ny)

	var pine_mat := StandardMaterial3D.new()
	pine_mat.albedo_color = Color(0.09, 0.35, 0.16)
	pine_mat.roughness = 0.80

	var red_mat := StandardMaterial3D.new()
	red_mat.albedo_color = Color(0.86, 0.12, 0.16)
	red_mat.metallic = 0.55
	red_mat.roughness = 0.28

	# Небольшая вазочка-горшочек с еловыми веточками сбоку стола (x = -0.82, y = 0.75, z = 2.15)
	var pot_mat := StandardMaterial3D.new()
	pot_mat.albedo_color = Color(0.82, 0.80, 0.76)
	pot_mat.roughness = 0.75
	var pot_m := CylinderMesh.new()
	pot_m.top_radius = 0.048
	pot_m.bottom_radius = 0.036
	pot_m.height = 0.075
	pot_m.radial_segments = 10
	_ny_mesh(desk_ny, pot_m, pot_mat, Vector3(-0.82, 0.788, 2.15), Vector3.ZERO)

	var sprig := CylinderMesh.new()
	sprig.top_radius = 0.008
	sprig.bottom_radius = 0.035
	sprig.height = 0.16
	sprig.radial_segments = 8
	for sa in [-0.45, 0.0, 0.45]:
		_ny_mesh(desk_ny, sprig, pine_mat, Vector3(-0.82 + sa * 0.05, 0.84, 2.15), Vector3(0.25, sa * 2.0, sa))

	var berry := SphereMesh.new()
	berry.radius = 0.012
	berry.height = 0.024
	for bp in [Vector3(-0.84, 0.86, 2.13), Vector3(-0.79, 0.87, 2.17), Vector3(-0.82, 0.89, 2.14)]:
		_ny_mesh(desk_ny, berry, red_mat, bp, Vector3.ZERO)

	# Полоска тонкой красной мишуры на краю стола преподавателя
	_build_wavy_tinsel(desk_ny, Vector3(-0.55, 0.768, 1.56), 0.12, 0.46, 0.015, red_mat, 0.018)


func _build_student_santa_hats() -> void:
	var parent_node := get_parent()
	if parent_node == null:
		return
	var desks := parent_node.get_node_or_null("Desks")
	if desks == null:
		return

	var red_mat := StandardMaterial3D.new()
	red_mat.albedo_color = Color(0.84, 0.10, 0.13)
	red_mat.roughness = 0.86
	red_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.98, 0.98, 1.0)
	white_mat.roughness = 0.96

	var brim_mesh := TorusMesh.new()
	brim_mesh.inner_radius = 0.108
	brim_mesh.outer_radius = 0.156
	brim_mesh.rings = 22
	brim_mesh.ring_segments = 12

	var hat_cloth := _create_curved_santa_hat_mesh()
	var cone_mesh: ArrayMesh = hat_cloth["mesh"]
	var tip_pos: Vector3 = hat_cloth["tip"]

	var pom_mesh := SphereMesh.new()
	pom_mesh.radius = 0.034
	pom_mesh.height = 0.068
	pom_mesh.radial_segments = 12
	pom_mesh.rings = 8

	_santa_hats.clear()
	for child in desks.get_children():
		if not str(child.name).begins_with("Student_"):
			continue
		var sk := _find_skeleton(child)
		if sk == null or sk.find_bone("head") < 0:
			continue
		var attach := BoneAttachment3D.new()
		attach.name = "SantaHatAttach"
		attach.bone_name = "head"
		sk.add_child(attach)

		var cname := str(child.name)
		var hat_y: float = 0.246
		var hat_z: float = -0.008
		var hat_scale := Vector3.ONE
		if cname == "Student_L2":
			hat_y = 0.266
			hat_z = -0.012
		elif cname == "Student_R3_Vlad":
			hat_y = 0.260
			hat_z = -0.010
			hat_scale = Vector3(1.10, 1.04, 1.10)

		var hat := Node3D.new()
		hat.name = "SantaHat"
		hat.position = Vector3(0.0, hat_y, hat_z)
		hat.rotation = Vector3(deg_to_rad(-4.0), 0.0, 0.0)
		hat.scale = hat_scale
		hat.visible = enabled
		attach.add_child(hat)

		var brim_mi := _ny_mesh(hat, brim_mesh, white_mat, Vector3.ZERO, Vector3.ZERO)
		brim_mi.scale = Vector3(1.0, 0.78, 1.0)
		_ny_mesh(hat, cone_mesh, red_mat, Vector3.ZERO, Vector3.ZERO)
		_ny_mesh(hat, pom_mesh, white_mat, tip_pos, Vector3.ZERO)

		_santa_hats.append(hat)


func _create_curved_santa_hat_mesh() -> Dictionary:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: int = 14
	var segs: int = 20
	var ring_verts: Array[PackedVector3Array] = []
	var tip := Vector3.ZERO

	for r_i in range(rings + 1):
		var t: float = float(r_i) / float(rings)
		var center := Vector3(
			0.038 * pow(t, 1.85),
			0.245 * sin(t * PI * 0.56),
			-0.148 * pow(t, 1.65)
		)
		var next_t: float = minf(1.0, t + 0.03)
		var next_c := Vector3(
			0.038 * pow(next_t, 1.85),
			0.245 * sin(next_t * PI * 0.56),
			-0.148 * pow(next_t, 1.65)
		)
		var tangent := (next_c - center).normalized()
		if tangent.length_squared() < 0.001:
			tangent = Vector3(0.1, 0.4, -0.9).normalized()
		var side := tangent.cross(Vector3.RIGHT)
		if side.length_squared() < 0.001:
			side = tangent.cross(Vector3.FORWARD)
		side = side.normalized()
		var right := side.cross(tangent).normalized()

		var rad: float = lerpf(0.132, 0.015, pow(t, 0.85)) * (1.0 + 0.045 * sin(t * PI * 3.0))
		var pts := PackedVector3Array()
		for s_i in range(segs):
			var ang: float = (float(s_i) / float(segs)) * TAU
			var offset := (right * cos(ang) + side * sin(ang)) * rad
			pts.append(center + offset)
		ring_verts.append(pts)
		if r_i == rings:
			tip = center

	for r_i in range(rings):
		var cur: PackedVector3Array = ring_verts[r_i]
		var nxt: PackedVector3Array = ring_verts[r_i + 1]
		for s_i in range(segs):
			var s_next: int = (s_i + 1) % segs
			var a := cur[s_i]
			var b := cur[s_next]
			var c := nxt[s_next]
			var d := nxt[s_i]
			st.add_vertex(a)
			st.add_vertex(c)
			st.add_vertex(b)
			st.add_vertex(a)
			st.add_vertex(d)
			st.add_vertex(c)

	st.generate_normals()
	return {"mesh": st.commit(), "tip": tip}


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var s := _find_skeleton(c)
		if s != null:
			return s
	return null


func _build_outside_snow() -> void:
	_snow_mm = MultiMesh.new()
	_snow_mm.transform_format = MultiMesh.TRANSFORM_3D
	var flake := SphereMesh.new()
	flake.radius = 0.016
	flake.height = 0.032
	flake.radial_segments = 4
	flake.rings = 2
	_snow_mm.mesh = flake

	var rng := RandomNumberGenerator.new()
	rng.seed = 202612
	var total: int = 120
	_snow_mm.instance_count = total
	_snow_positions.resize(total)
	_snow_speeds.resize(total)
	_snow_sways.resize(total)

	var win_z_ranges := [
		Vector2(-4.65, -3.05),
		Vector2(-1.10, 0.50),
		Vector2(3.70, 5.30),
	]
	for i in range(total):
		var zr: Vector2 = win_z_ranges[i % win_z_ranges.size()]
		var p := Vector3(rng.randf_range(3.77, 4.07), rng.randf_range(0.80, 2.42), rng.randf_range(zr.x, zr.y))
		_snow_positions[i] = p
		_snow_speeds[i] = rng.randf_range(0.35, 0.70)
		_snow_sways[i] = rng.randf_range(0.0, TAU)
		_snow_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))

	var snow_mat := StandardMaterial3D.new()
	snow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	snow_mat.albedo_color = Color(0.96, 0.98, 1.0, 0.88)
	snow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var snow_node := MultiMeshInstance3D.new()
	snow_node.name = "OutsideSnowfall"
	snow_node.multimesh = _snow_mm
	snow_node.material_override = snow_mat
	snow_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_decor_root.add_child(snow_node)


func _apply_atmosphere(is_ny: bool) -> void:
	var parent_node := get_parent()
	if parent_node == null:
		return

	# Сохраняем уютный вечерний тон окон с лёгким морозным оттенком в новогоднем режиме
	for ext_name in ["ExteriorView_1", "ExteriorView_2", "ExteriorView_3"]:
		var ext := parent_node.find_child(ext_name, true, false) as MeshInstance3D
		if ext == null:
			continue
		if not _orig_ext_mats.has(ext_name):
			_orig_ext_mats[ext_name] = ext.material_override
		if is_ny:
			var orig_mat := _orig_ext_mats[ext_name] as StandardMaterial3D
			if orig_mat != null:
				var ny_mat := orig_mat.duplicate() as StandardMaterial3D
				ny_mat.albedo_color = Color(0.50, 0.58, 0.78, 1.0)
				ny_mat.emission = Color(0.42, 0.50, 0.72, 1.0)
				ext.material_override = ny_mat
		else:
			ext.material_override = _orig_ext_mats[ext_name]

	# Сохраняем тёмный зимний вечер за окнами в обеих версиях
	var world_env := parent_node.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if world_env != null and world_env.environment != null and world_env.environment.sky != null:
		var sky_mat := world_env.environment.sky.sky_material as ProceduralSkyMaterial
		if sky_mat != null:
			if not _sky_saved:
				_orig_sky_top = sky_mat.sky_top_color
				_orig_sky_horizon = sky_mat.sky_horizon_color
				_sky_saved = true
			if is_ny:
				sky_mat.sky_top_color = Color(0.02, 0.04, 0.10, 1.0)
				sky_mat.sky_horizon_color = Color(0.08, 0.12, 0.24, 1.0)
			else:
				sky_mat.sky_top_color = _orig_sky_top
				sky_mat.sky_horizon_color = _orig_sky_horizon


func _ny_box(parent: Node3D, box_size: Vector3, mat: Material, pos: Vector3, rot: Vector3) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = box_size
	return _ny_mesh(parent, bm, mat, pos, rot)


func _ny_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
