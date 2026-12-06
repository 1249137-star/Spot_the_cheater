extends Node3D

@export_file("*.tscn") var game_scene_path: String = ""
@export var music_bus_name: String = "Music"
@export var music_player: AudioStreamPlayer

const WINDOWED_DEFAULT_SIZE := Vector2i(1280, 720)

const COL_BURGUNDY_BORDER := Color(0.58, 0.08, 0.14, 0.72)
const COL_BURGUNDY_GLOW := Color(0.68, 0.09, 0.16, 0.45)
const COL_BURGUNDY_DARK := Color(0.22, 0.04, 0.06, 1.0)
const COL_WARM_TEXT := Color(1.0, 0.78, 0.56, 1.0)
const COL_WARM_BRIGHT := Color(1.0, 0.90, 0.72, 1.0)
const COL_RED_STEP := Color(0.88, 0.18, 0.14, 1.0)
const COL_GREEN_STEP := Color(0.22, 0.76, 0.36, 1.0)

var camera: Camera3D
var menu_mesh: MeshInstance3D
var menu_vignette_mesh: MeshInstance3D
var menu_area: Area3D
var viewport: SubViewport
var menu_size := Vector2(1.78, 1.62)
var vp_size := Vector2i(560, 510)
var time_passed := 0.0

var main_screen: Control
var settings_screen: Control
var main_vbox: VBoxContainer
var settings_popup: PanelContainer
var status_label: Label
var title_label: Label

var main_menu_buttons: Array[Button] = []
var settings_buttons: Array[Button] = []
var vol_label: Label
var fullscreen_btn: Button
var _back_btn: Button

var code_screens: Array[MeshInstance3D] = []
var screen_timers: Array[float] = []
var _last_vp_mouse_pos := Vector2(-1.0, -1.0)
var _music_percent := 100
var _fullscreen_enabled := true

var _floor_tex: ImageTexture
var _wall_tex: ImageTexture
var _ceiling_tex: ImageTexture
var _desk_tex: ImageTexture
var _menu_dark_aura_tex: ImageTexture

var _ceiling_light: OmniLight3D
var _ceiling_diff_mat: StandardMaterial3D
var _lamp_flicker_timer := 1.2
var _lamp_spark_remaining := 0.0
var _lamp_base_energy := 0.72

func _ready() -> void:
	_apply_fullscreen_state(true)
	_build_room_textures()
	setup_environment()
	build_room()
	build_ceiling_lamps()
	build_giant_monitor_and_desk()
	build_chair_and_cables()
	await build_3d_menu()
	_sync_volume_from_audio()

func _process(delta: float) -> void:
	time_passed += delta
	if camera:
		camera.position.y = 1.65 + sin(time_passed * 1.1) * 0.025
		camera.rotation_degrees.y = 16.0 + cos(time_passed * 0.8) * 0.6
	if menu_mesh:
		menu_mesh.position.y = 1.68 + cos(time_passed * 1.4) * 0.015
	if menu_vignette_mesh:
		menu_vignette_mesh.position.y = 1.68 + cos(time_passed * 1.4) * 0.015
	animate_student_code_screens(delta)
	animate_ceiling_lamp_flicker(delta)

func _build_room_textures() -> void:
	_floor_tex = _make_wood_plank_texture(256, 256)
	_wall_tex = _make_plaster_wall_texture(256, 256)
	_ceiling_tex = _make_armstrong_ceiling_texture(512, 512)
	_desk_tex = _make_desk_wood_texture(384, 384)
	_menu_dark_aura_tex = _make_menu_dark_aura_texture(256, 256)

func _make_menu_dark_aura_texture(w: int, h: int) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for x in range(w):
		var nx: float = (float(x) / float(w - 1)) * 2.0 - 1.0
		for y in range(h):
			var ny: float = (float(y) / float(h - 1)) * 2.0 - 1.0
			var dx: float = (nx + 0.08) / 0.92
			var dy: float = (ny + 0.04) / 0.92
			var dist: float = sqrt(dx * dx + dy * dy)
			var t: float = clampf(1.0 - smoothstep(0.28, 1.0, dist), 0.0, 1.0)
			var alpha: float = pow(t, 1.45) * 0.94
			img.set_pixel(x, y, Color(0.01, 0.012, 0.018, alpha))
	return ImageTexture.create_from_image(img)

func _make_desk_wood_texture(w: int, h: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7319
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)

	var base_dark := Color(0.35, 0.29, 0.24)
	var base_mid := Color(0.45, 0.38, 0.32)
	var base_warm := Color(0.53, 0.44, 0.36)

	for x in range(w):
		var fx: float = float(x) / float(w)
		var horiz_band: float = 0.5 + 0.5 * sin(fx * 18.0 + sin(fx * 5.0) * 1.6)
		for y in range(h):
			var fy: float = float(y) / float(h)
			var wave_arg: float = fy * 22.0 + sin(fx * 7.5 + fy * 3.0) * 2.4 + cos(fx * 3.2 - fy * 6.0) * 1.3
			var ring_wave: float = absf(sin(wave_arg))
			var knot_dist: float = sqrt(pow((fx - 0.58) * 1.6, 2.0) + pow((fy - 0.66) * 2.4, 2.0))
			var knot_pattern: float = 0.5 + 0.5 * cos(knot_dist * 26.0)

			var grain_mix: float = clampf(ring_wave * 0.65 + knot_pattern * 0.35, 0.0, 1.0)
			var col: Color = base_dark.lerp(base_mid, grain_mix)
			col = col.lerp(base_warm, horiz_band * 0.28)

			var fine_line: float = 0.025 * sin(fy * 110.0 + fx * 12.0)
			var jitter: float = rng.randf_range(-0.014, 0.014)
			var shade: float = clampf(1.0 + fine_line + jitter, 0.78, 1.20)

			img.set_pixel(x, y, Color(
				clampf(col.r * shade, 0.0, 1.0),
				clampf(col.g * shade, 0.0, 1.0),
				clampf(col.b * shade, 0.0, 1.0),
				1.0
			))

	return ImageTexture.create_from_image(img)

func _make_wood_plank_texture(w: int, h: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4021
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)

	var plank_cols: Array[Color] = [
		Color(0.56, 0.41, 0.27),
		Color(0.64, 0.48, 0.32),
		Color(0.50, 0.36, 0.23),
		Color(0.60, 0.44, 0.29)
	]

	var rows := 8
	var row_h: int = w / rows
	var cols_per_row := 4
	var plank_w: int = h / cols_per_row

	for px in range(w):
		var r_idx: int = mini(px / row_h, rows - 1)
		var local_x: int = px - r_idx * row_h
		var row_offset: int = (r_idx * plank_w / 2) % plank_w

		for py in range(h):
			var shifted_y: int = (py + row_offset) % h
			var c_idx: int = mini(shifted_y / plank_w, cols_per_row - 1)
			var local_y: int = shifted_y - c_idx * plank_w

			var base_col: Color = plank_cols[(r_idx * 5 + c_idx * 2) % plank_cols.size()]
			var fx: float = float(local_x)
			var fy: float = float(local_y)

			var grain: float = 0.055 * sin(fx * 0.55 + 0.03 * fy * sin(fx * 0.05))
			var fine_streak: float = 0.03 * cos(fx * 1.45 + fy * 0.10)
			var speckle: float = rng.randf_range(-0.025, 0.025)
			var shade: float = clampf(1.0 + grain + fine_streak + speckle, 0.74, 1.20)

			var col := Color(
				clampf(base_col.r * shade, 0.0, 1.0),
				clampf(base_col.g * shade, 0.0, 1.0),
				clampf(base_col.b * shade, 0.0, 1.0),
				1.0
			)

			if local_x == 0 or local_x == row_h - 1 or local_y == 0:
				col = col.darkened(0.32)

			img.set_pixel(px, py, col)

	return ImageTexture.create_from_image(img)

func _make_plaster_wall_texture(w: int, h: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8821
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var base := Color(0.62, 0.60, 0.58)

	for x in range(w):
		for y in range(h):
			var soft_wave: float = 0.015 * sin(float(x) * 0.05 + float(y) * 0.04)
			var micro_grain: float = rng.randf_range(-0.022, 0.022)
			var delta: float = soft_wave + micro_grain
			img.set_pixel(x, y, Color(
				clampf(base.r + delta, 0.0, 1.0),
				clampf(base.g + delta, 0.0, 1.0),
				clampf(base.b + delta, 0.0, 1.0),
				1.0
			))

	return ImageTexture.create_from_image(img)

func _make_armstrong_ceiling_texture(w: int, h: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9913
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)

	var tile_col := Color(0.76, 0.78, 0.80)
	var grid_col := Color(0.52, 0.55, 0.58)
	var grid_step := 128

	for x in range(w):
		for y in range(h):
			var is_grid: bool = (x % grid_step < 3) or (y % grid_step < 3)
			if is_grid:
				img.set_pixel(x, y, grid_col)
				continue

			var n: float = rng.randf_range(-0.015, 0.015)
			var perf: float = -0.05 if (x % 16 == 4 and y % 16 == 4) else 0.0
			img.set_pixel(x, y, Color(
				clampf(tile_col.r + n + perf, 0.0, 1.0),
				clampf(tile_col.g + n + perf, 0.0, 1.0),
				clampf(tile_col.b + n + perf, 0.0, 1.0),
				1.0
			))

	return ImageTexture.create_from_image(img)

func setup_environment() -> void:
	camera = Camera3D.new()
	camera.position = Vector3(1.15, 1.65, 3.6)
	camera.rotation_degrees = Vector3(-4, 16, 0)
	add_child(camera)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.008, 0.010, 0.015)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.035, 0.042, 0.055)
	env.ambient_light_energy = 0.45
	env.glow_enabled = true
	env.glow_intensity = 0.58
	env.glow_bloom = 0.10

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	_ceiling_light = OmniLight3D.new()
	_ceiling_light.position = Vector3(0.15, 4.25, -0.35)
	_ceiling_light.light_color = Color(0.80, 0.88, 1.0)
	_ceiling_light.light_energy = _lamp_base_energy
	_ceiling_light.omni_range = 8.0
	_ceiling_light.shadow_enabled = true
	_ceiling_light.shadow_bias = 0.04
	add_child(_ceiling_light)

	var floor_fill_light := OmniLight3D.new()
	floor_fill_light.position = Vector3(0.45, 1.05, 1.55)
	floor_fill_light.light_color = Color(0.95, 0.76, 0.55)
	floor_fill_light.light_energy = 0.35
	floor_fill_light.omni_range = 5.5
	floor_fill_light.shadow_enabled = true
	add_child(floor_fill_light)

func animate_ceiling_lamp_flicker(delta: float) -> void:
	if _lamp_spark_remaining > 0.0:
		_lamp_spark_remaining -= delta
		var spark_wave: float = absf(sin(time_passed * 68.0))
		var energy_mult: float = 0.12 if spark_wave < 0.35 else (1.35 if spark_wave > 0.88 else 0.75)
		if _ceiling_light:
			_ceiling_light.light_energy = _lamp_base_energy * energy_mult
			_ceiling_light.light_color = Color(1.0, 0.92, 0.76) if spark_wave > 0.88 else Color(0.75, 0.86, 1.0)
		if _ceiling_diff_mat:
			_ceiling_diff_mat.emission_energy_multiplier = 0.95 * energy_mult
		return

	if _ceiling_light:
		_ceiling_light.light_color = Color(0.80, 0.88, 1.0)
	if _ceiling_diff_mat:
		_ceiling_diff_mat.emission_energy_multiplier = 0.95

	_lamp_flicker_timer -= delta
	if _lamp_flicker_timer <= 0.0:
		_lamp_spark_remaining = randf_range(0.14, 0.42)
		_lamp_flicker_timer = randf_range(2.6, 6.2)

	var gentle_pulse: float = 1.0 + sin(time_passed * 4.5) * 0.04
	if _ceiling_light:
		_ceiling_light.light_energy = _lamp_base_energy * gentle_pulse

func build_room() -> void:
	create_textured_box(Vector3(9, 0.2, 9), Vector3(0, -0.1, 0), Color(0.40, 0.37, 0.34), _floor_tex, 0.65, 0.04, false, self, Vector3(6.0, 6.0, 1.0))
	create_textured_box(Vector3(0.2, 4.5, 9), Vector3(-2.4, 2.25, 0), Color(0.32, 0.33, 0.35), _wall_tex, 0.88, 0.0, false, self, Vector3(3.0, 2.0, 1.0))
	create_textured_box(Vector3(9, 4.5, 0.2), Vector3(0, 2.25, -3.5), Color(0.26, 0.28, 0.31), _wall_tex, 0.88, 0.0, false, self, Vector3(3.0, 2.0, 1.0))
	create_toon_box(Vector3(0.25, 4.8, 9), Vector3(3.85, 2.25, 0.5), Color(0.012, 0.014, 0.018), false)
	create_textured_box(Vector3(9, 0.2, 9), Vector3(0, 4.55, 0), Color(0.42, 0.44, 0.47), _ceiling_tex, 0.75, 0.1, false, self, Vector3(2.0, 2.0, 1.0))

	var plinth_col := Color(0.08, 0.09, 0.11)
	create_toon_box(Vector3(0.06, 0.12, 8.8), Vector3(-2.27, 0.06, 0.0), plinth_col, true)
	create_toon_box(Vector3(8.8, 0.12, 0.06), Vector3(0.0, 0.06, -3.37), plinth_col, true)

func build_ceiling_lamps() -> void:
	var lamp_pos := Vector3(0.15, 4.42, -0.35)

	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.58, 0.61, 0.65)
	frame_mat.metallic = 0.65
	frame_mat.roughness = 0.35

	_ceiling_diff_mat = StandardMaterial3D.new()
	_ceiling_diff_mat.albedo_color = Color(0.92, 0.95, 1.0)
	_ceiling_diff_mat.emission_enabled = true
	_ceiling_diff_mat.emission = Color(0.78, 0.88, 1.0)
	_ceiling_diff_mat.emission_energy_multiplier = 0.95

	var louver_mat := StandardMaterial3D.new()
	louver_mat.albedo_color = Color(0.22, 0.25, 0.29)
	louver_mat.metallic = 0.72
	louver_mat.roughness = 0.28

	var lamp_root := Node3D.new()
	lamp_root.position = lamp_pos
	add_child(lamp_root)

	var outer := MeshInstance3D.new()
	var outer_box := BoxMesh.new()
	outer_box.size = Vector3(1.28, 0.045, 1.28)
	outer.mesh = outer_box
	outer.material_override = frame_mat
	lamp_root.add_child(outer)

	var diffuser := MeshInstance3D.new()
	var diff_box := BoxMesh.new()
	diff_box.size = Vector3(1.16, 0.016, 1.16)
	diffuser.mesh = diff_box
	diffuser.position = Vector3(0.0, -0.022, 0.0)
	diffuser.material_override = _ceiling_diff_mat
	lamp_root.add_child(diffuser)

	for i in range(-3, 4):
		var offset: float = float(i) * 0.15
		var slat_x := MeshInstance3D.new()
		var sx_box := BoxMesh.new()
		sx_box.size = Vector3(1.16, 0.028, 0.024)
		slat_x.mesh = sx_box
		slat_x.position = Vector3(0.0, -0.028, offset)
		slat_x.material_override = louver_mat
		lamp_root.add_child(slat_x)

		var slat_z := MeshInstance3D.new()
		var sz_box := BoxMesh.new()
		sz_box.size = Vector3(0.024, 0.028, 1.16)
		slat_z.mesh = sz_box
		slat_z.position = Vector3(offset, -0.028, 0.0)
		slat_z.material_override = louver_mat
		lamp_root.add_child(slat_z)

func create_textured_box(
	size: Vector3,
	pos: Vector3,
	tint: Color,
	tex: Texture2D,
	roughness_val: float,
	metallic_val: float,
	outline := false,
	parent: Node = self,
	uv_scale := Vector3.ONE
) -> void:
	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.position = pos
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	if tex:
		mat.albedo_texture = tex
	mat.uv1_scale = uv_scale
	mat.roughness = roughness_val
	mat.metallic = metallic_val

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

func build_giant_monitor_and_desk() -> void:
	var center_z := 0.25

	create_textured_box(Vector3(1.15, 0.08, 3.6), Vector3(-1.72, 0.78, center_z), Color(0.95, 0.90, 0.85), _desk_tex, 0.48, 0.02, true, self, Vector3(2.0, 4.0, 1.0))

	create_toon_box(Vector3(1.0, 0.74, 0.08), Vector3(-1.72, 0.37, center_z - 1.62), Color(0.10, 0.11, 0.13), true)
	create_toon_box(Vector3(1.0, 0.74, 0.08), Vector3(-1.72, 0.37, center_z + 1.62), Color(0.10, 0.11, 0.13), true)
	create_toon_box(Vector3(0.06, 0.55, 3.2), Vector3(-2.15, 0.45, center_z), Color(0.12, 0.14, 0.16), true)

	create_toon_box(Vector3(0.46, 0.48, 0.22), Vector3(-1.75, 0.25, center_z + 1.38), Color(0.08, 0.09, 0.11), true)
	var pc_led := MeshInstance3D.new()
	var led_box := BoxMesh.new()
	led_box.size = Vector3(0.02, 0.28, 0.03)
	pc_led.mesh = led_box
	pc_led.position = Vector3(-1.51, 0.28, center_z + 1.38)
	var led_mat := StandardMaterial3D.new()
	led_mat.albedo_color = Color(0.2, 0.85, 1.0)
	led_mat.emission_enabled = true
	led_mat.emission = Color(0.2, 0.85, 1.0)
	led_mat.emission_energy_multiplier = 1.4
	pc_led.material_override = led_mat
	add_child(pc_led)

	var kb_root := Node3D.new()
	kb_root.position = Vector3(-1.40, 0.822, center_z + 0.04)
	kb_root.rotation_degrees = Vector3(0.0, 4.0, 2.5)
	add_child(kb_root)

	create_toon_box(Vector3(0.24, 0.016, 0.72), Vector3(0.0, 0.008, 0.0), Color(0.07, 0.08, 0.10), true, kb_root)
	create_toon_box(Vector3(0.21, 0.008, 0.68), Vector3(0.0, 0.017, 0.0), Color(0.11, 0.13, 0.16), false, kb_root)

	var key_col_dark := Color(0.18, 0.20, 0.24)
	var key_col_accent := Color(0.68, 0.14, 0.18)
	for row_i in range(5):
		var kx: float = -0.072 + float(row_i) * 0.034
		var key_count := 13 if row_i < 4 else 9
		for k_i in range(key_count):
			var kz: float = -0.29 + float(k_i) * 0.046
			var k_size_z := 0.038
			var k_size_x := 0.026
			var k_col := key_col_dark
			if row_i == 4 and k_i >= 2 and k_i <= 6:
				kz = -0.04 + float(k_i - 4) * 0.042
				k_size_z = 0.19
				k_col = Color(0.22, 0.24, 0.29)
			elif row_i == 0 and k_i == 0:
				k_col = key_col_accent
			create_toon_box(Vector3(k_size_x, 0.010, k_size_z), Vector3(kx, 0.024, kz), k_col, false, kb_root)

	var kb_led := MeshInstance3D.new()
	var kb_led_box := BoxMesh.new()
	kb_led_box.size = Vector3(0.008, 0.005, 0.035)
	kb_led.mesh = kb_led_box
	kb_led.position = Vector3(-0.098, 0.018, 0.28)
	var kb_led_mat := StandardMaterial3D.new()
	kb_led_mat.albedo_color = Color(1.0, 0.35, 0.22)
	kb_led_mat.emission_enabled = true
	kb_led_mat.emission = Color(1.0, 0.30, 0.18)
	kb_led_mat.emission_energy_multiplier = 2.0
	kb_led.material_override = kb_led_mat
	kb_root.add_child(kb_led)

	create_toon_box(Vector3(0.11, 0.025, 0.07), Vector3(-1.40, 0.835, center_z + 0.46), Color(0.14, 0.16, 0.19), true)

	create_toon_box(Vector3(0.32, 0.025, 0.24), Vector3(-1.55, 0.835, center_z - 0.85), Color(0.84, 0.82, 0.77), true)
	create_toon_box(Vector3(0.30, 0.02, 0.22), Vector3(-1.53, 0.855, center_z - 0.82), Color(0.90, 0.88, 0.83), true)

	var mug_root := Node3D.new()
	mug_root.position = Vector3(-1.45, 0.82, center_z + 0.85)
	mug_root.rotation_degrees = Vector3(0.0, 22.0, 0.0)
	add_child(mug_root)

	var mug_body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.056
	cyl.bottom_radius = 0.050
	cyl.height = 0.125
	mug_body.mesh = cyl
	mug_body.position = Vector3(0.0, 0.0625, 0.0)
	mug_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mug_body.material_override = create_toon_material(Color(0.84, 0.17, 0.14))
	mug_root.add_child(mug_body)

	var mug_rim := MeshInstance3D.new()
	var rim_cyl := CylinderMesh.new()
	rim_cyl.top_radius = 0.058
	rim_cyl.bottom_radius = 0.058
	rim_cyl.height = 0.012
	mug_rim.mesh = rim_cyl
	mug_rim.position = Vector3(0.0, 0.122, 0.0)
	mug_rim.material_override = create_toon_material(Color(0.95, 0.88, 0.76))
	mug_root.add_child(mug_rim)

	var coffee := MeshInstance3D.new()
	var cof_cyl := CylinderMesh.new()
	cof_cyl.top_radius = 0.047
	cof_cyl.bottom_radius = 0.047
	cof_cyl.height = 0.008
	coffee.mesh = cof_cyl
	coffee.position = Vector3(0.0, 0.106, 0.0)
	coffee.material_override = create_toon_material(Color(0.11, 0.05, 0.03))
	mug_root.add_child(coffee)

	create_toon_box(Vector3(0.014, 0.072, 0.036), Vector3(0.0, 0.064, 0.066), Color(0.84, 0.17, 0.14), true, mug_root)
	create_toon_box(Vector3(0.014, 0.014, 0.034), Vector3(0.0, 0.094, 0.062), Color(0.84, 0.17, 0.14), false, mug_root)
	create_toon_box(Vector3(0.014, 0.014, 0.034), Vector3(0.0, 0.034, 0.062), Color(0.84, 0.17, 0.14), false, mug_root)

	var lamp_base_pos := Vector3(-1.82, 0.82, center_z + 1.38)
	var lamp_root := Node3D.new()
	lamp_root.position = lamp_base_pos
	add_child(lamp_root)

	var base_disc := MeshInstance3D.new()
	var base_cyl := CylinderMesh.new()
	base_cyl.top_radius = 0.11
	base_cyl.bottom_radius = 0.13
	base_cyl.height = 0.04
	base_disc.mesh = base_cyl
	base_disc.position = Vector3(0.0, 0.02, 0.0)
	base_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	base_disc.material_override = create_toon_material(Color(0.16, 0.18, 0.21))
	lamp_root.add_child(base_disc)

	create_toon_box(Vector3(0.036, 0.34, 0.036), Vector3(-0.02, 0.20, -0.02), Color(0.22, 0.24, 0.28), true, lamp_root)

	var arm_pivot := Node3D.new()
	arm_pivot.position = Vector3(-0.02, 0.37, -0.02)
	arm_pivot.rotation_degrees = Vector3(18.0, 0.0, -26.0)
	lamp_root.add_child(arm_pivot)

	create_toon_box(Vector3(0.03, 0.36, 0.03), Vector3(0.0, 0.18, 0.0), Color(0.24, 0.26, 0.30), true, arm_pivot)

	var shade_pivot := Node3D.new()
	shade_pivot.position = Vector3(0.0, 0.36, 0.0)
	shade_pivot.rotation_degrees = Vector3(-14.0, 0.0, 34.0)
	arm_pivot.add_child(shade_pivot)

	var shade := MeshInstance3D.new()
	var shade_cyl := CylinderMesh.new()
	shade_cyl.top_radius = 0.065
	shade_cyl.bottom_radius = 0.165
	shade_cyl.height = 0.14
	shade.mesh = shade_cyl
	shade.position = Vector3(0.06, -0.03, 0.04)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	shade.material_override = create_toon_material(Color(0.20, 0.23, 0.27))
	shade_pivot.add_child(shade)

	var bulb := MeshInstance3D.new()
	var bulb_sphere := SphereMesh.new()
	bulb_sphere.radius = 0.055
	bulb_sphere.height = 0.11
	bulb.mesh = bulb_sphere
	bulb.position = Vector3(0.06, -0.085, 0.04)
	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color(1.0, 0.90, 0.65)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color(1.0, 0.78, 0.38)
	bulb_mat.emission_energy_multiplier = 3.2
	bulb.material_override = bulb_mat
	shade_pivot.add_child(bulb)

	create_toon_box(Vector3(0.14, 2.38, 3.95), Vector3(-2.22, 2.18, center_z), Color(0.05, 0.06, 0.08), true)
	create_toon_box(Vector3(0.18, 0.28, 0.48), Vector3(-2.22, 0.92, center_z), Color(0.07, 0.08, 0.10), true)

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
			mat.emission_energy_multiplier = 1.95
			feed.material_override = mat

			add_child(feed)
			code_screens.append(feed)
			screen_timers.append(randf_range(0.4, 3.5))

	var monitor_light := OmniLight3D.new()
	monitor_light.position = Vector3(-1.35, 2.15, center_z)
	monitor_light.light_color = Color(0.38, 0.82, 1.0)
	monitor_light.light_energy = 2.15
	monitor_light.omni_range = 6.2
	monitor_light.shadow_enabled = true
	monitor_light.shadow_bias = 0.04
	add_child(monitor_light)

	var desk_lamp_light := OmniLight3D.new()
	desk_lamp_light.position = Vector3(-1.48, 1.32, center_z + 1.12)
	desk_lamp_light.light_color = Color(1.0, 0.74, 0.36)
	desk_lamp_light.light_energy = 2.55
	desk_lamp_light.omni_range = 4.4
	desk_lamp_light.shadow_enabled = true
	desk_lamp_light.shadow_bias = 0.03
	add_child(desk_lamp_light)

func build_chair_and_cables() -> void:
	var center_z := 0.25
	var chair_x := -0.58
	var chair_z := center_z + 0.22

	var plastic_dark := Color(0.08, 0.09, 0.10)
	var mesh_back_col := Color(0.13, 0.14, 0.16)
	var cushion_col := Color(0.07, 0.075, 0.085)

	var chair_root := Node3D.new()
	chair_root.position = Vector3(chair_x, 0.0, chair_z)
	chair_root.rotation_degrees = Vector3(0.0, -28.0, 0.0)
	chair_root.scale = Vector3.ONE * 1.25
	add_child(chair_root)

	create_toon_box(Vector3(0.055, 0.34, 0.055), Vector3(0.0, 0.26, 0.0), plastic_dark, false, chair_root)
	for leg_i in range(5):
		var angle: float = deg_to_rad(float(leg_i) * 72.0)
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		var leg := MeshInstance3D.new()
		var leg_box := BoxMesh.new()
		leg_box.size = Vector3(0.29, 0.034, 0.046)
		leg.mesh = leg_box
		leg.position = dir * 0.145 + Vector3(0.0, 0.085, 0.0)
		leg.rotation = Vector3(0.0, -angle, -0.14)
		leg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		leg.material_override = create_toon_material(plastic_dark)
		chair_root.add_child(leg)

		var wheel := MeshInstance3D.new()
		var w_cyl := CylinderMesh.new()
		w_cyl.top_radius = 0.034
		w_cyl.bottom_radius = 0.034
		w_cyl.height = 0.028
		wheel.mesh = w_cyl
		wheel.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		wheel.position = dir * 0.28 + Vector3(0.0, 0.034, 0.0)
		wheel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		wheel.material_override = create_toon_material(Color(0.05, 0.05, 0.06))
		chair_root.add_child(wheel)

	create_toon_box(Vector3(0.52, 0.09, 0.52), Vector3(0.02, 0.46, 0.0), cushion_col, true, chair_root)
	create_toon_box(Vector3(0.04, 0.07, 0.50), Vector3(0.27, 0.455, 0.0), cushion_col, false, chair_root)

	var back_pivot := Node3D.new()
	back_pivot.position = Vector3(-0.23, 0.50, 0.0)
	back_pivot.rotation_degrees = Vector3(0.0, 0.0, 11.0)
	chair_root.add_child(back_pivot)

	create_toon_box(Vector3(0.048, 0.60, 0.48), Vector3(-0.02, 0.30, 0.0), mesh_back_col, true, back_pivot)
	create_toon_box(Vector3(0.034, 0.58, 0.036), Vector3(-0.005, 0.30, -0.245), plastic_dark, false, back_pivot)
	create_toon_box(Vector3(0.034, 0.58, 0.036), Vector3(-0.005, 0.30, 0.245), plastic_dark, false, back_pivot)
	create_toon_box(Vector3(0.036, 0.036, 0.50), Vector3(-0.005, 0.595, 0.0), plastic_dark, false, back_pivot)
	create_toon_box(Vector3(0.15, 0.036, 0.04), Vector3(0.05, 0.02, -0.19), plastic_dark, false, back_pivot)
	create_toon_box(Vector3(0.15, 0.036, 0.04), Vector3(0.05, 0.02, 0.19), plastic_dark, false, back_pivot)

	for side_z in [-0.275, 0.275]:
		create_toon_box(Vector3(0.068, 0.175, 0.056), Vector3(0.0, 0.56, side_z), plastic_dark, false, chair_root)
		create_toon_box(Vector3(0.27, 0.034, 0.088), Vector3(0.04, 0.66, side_z), plastic_dark, true, chair_root)

	var cable_dark := Color(0.05, 0.06, 0.07)
	var cable_blue := Color(0.12, 0.36, 0.52)

	_add_cable_segment(Vector3(-1.75, 0.18, center_z + 1.28), Vector3(-2.12, 0.04, center_z + 0.65), 0.016, cable_dark)
	_add_cable_segment(Vector3(-2.12, 0.04, center_z + 0.65), Vector3(-2.18, 0.10, center_z - 0.35), 0.016, cable_dark)
	_add_cable_segment(Vector3(-1.42, 0.80, center_z + 0.10), Vector3(-1.95, 0.55, center_z - 0.25), 0.012, cable_blue)
	_add_cable_segment(Vector3(-1.82, 0.82, center_z + 1.38), Vector3(-2.12, 0.03, center_z + 1.20), 0.010, cable_dark)

func _add_cable_segment(p1: Vector3, p2: Vector3, radius: float, col: Color) -> void:
	var diff: Vector3 = p2 - p1
	var length: float = diff.length()
	if length <= 0.001:
		return

	var mesh_inst := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = length
	mesh_inst.mesh = cyl

	var mid: Vector3 = (p1 + p2) * 0.5
	mesh_inst.position = mid
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	var up_dir: Vector3 = diff.normalized()
	if absf(up_dir.dot(Vector3.UP)) > 0.999:
		mesh_inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	else:
		mesh_inst.basis = Basis.looking_at(up_dir, Vector3.UP)
		mesh_inst.rotate_object_local(Vector3.RIGHT, PI * 0.5)

	mesh_inst.material_override = create_toon_material(col)
	add_child(mesh_inst)

func generate_code_screen_texture(is_cheating: bool) -> ImageTexture:
	var w := 128
	var h := 96
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)

	var bg: Color = Color(0.18, 0.04, 0.04) if is_cheating else Color(0.05, 0.12, 0.18)
	img.fill(bg)

	var gutter_col: Color = Color(0.26, 0.06, 0.07) if is_cheating else Color(0.08, 0.17, 0.26)
	for x in range(10):
		for y in range(6, h):
			img.set_pixel(x, y, gutter_col)

	var header_col: Color = Color(0.90, 0.22, 0.16) if is_cheating else Color(0.18, 0.48, 0.72)
	for x in range(w):
		for y in range(6):
			img.set_pixel(x, y, header_col)

	var kw_col: Color = Color(1.0, 0.42, 0.30) if is_cheating else Color(0.92, 0.48, 1.0)
	var fn_col: Color = Color(1.0, 0.84, 0.32) if is_cheating else Color(0.42, 0.92, 1.0)
	var str_col: Color = Color(1.0, 0.62, 0.30) if is_cheating else Color(0.52, 1.0, 0.62)
	var var_col := Color(0.90, 0.93, 0.98)
	var num_col := Color(0.42, 0.55, 0.68)

	var y := 10
	var line_idx := 0
	while y < h - 6:
		var num_w: int = 3 + (line_idx % 4)
		for nx in range(3, 3 + num_w):
			img.set_pixel(nx, y, num_col)

		var indent: int = 14 + ((line_idx * 7) % 24)
		if line_idx % 7 == 6:
			indent = 14
			for bx in range(indent, indent + 5):
				img.set_pixel(bx, y, var_col)
				img.set_pixel(bx, y + 1, var_col)
		else:
			var cx: int = indent
			var segments := randi_range(2, 5)
			for s in range(segments):
				if cx >= w - 10:
					break
				var seg_len: int = randi_range(6, 22)
				var col: Color = var_col
				match (line_idx + s) % 4:
					0:
						col = kw_col
					1:
						col = fn_col
					2:
						col = str_col
					_:
						col = var_col

				for px in range(cx, mini(w - 6, cx + seg_len)):
					if (px - cx) % 6 != 5:
						img.set_pixel(px, y, col)
						img.set_pixel(px, y + 1, col)
				cx += seg_len + randi_range(3, 7)

		line_idx += 1
		y += 6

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
			mat.emission_energy_multiplier = 2.3 if cheating else 1.95
			screen_timers[i] = randf_range(0.8, 2.5) if cheating else randf_range(1.2, 4.0)

func create_toon_box(size: Vector3, pos: Vector3, color: Color, outline := true, parent: Node = self) -> void:
	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.position = pos
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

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
	mat.roughness = 0.45
	return mat

func build_3d_menu() -> void:
	main_menu_buttons.clear()
	settings_buttons.clear()

	viewport = SubViewport.new()
	viewport.size = vp_size
	viewport.transparent_bg = true
	viewport.gui_embed_subwindows = true
	viewport.handle_input_locally = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)

	var menu_root := Control.new()
	menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	viewport.add_child(menu_root)

	var outer_frame := PanelContainer.new()
	outer_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	outer_frame.offset_left = 18
	outer_frame.offset_top = 18
	outer_frame.offset_right = -18
	outer_frame.offset_bottom = -18
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color(0.055, 0.045, 0.050, 1.0)
	frame_style.border_width_left = 3
	frame_style.border_width_right = 3
	frame_style.border_width_top = 3
	frame_style.border_width_bottom = 3
	frame_style.border_color = COL_BURGUNDY_BORDER
	frame_style.corner_radius_top_left = 8
	frame_style.corner_radius_top_right = 8
	frame_style.corner_radius_bottom_left = 8
	frame_style.corner_radius_bottom_right = 8
	frame_style.shadow_color = COL_BURGUNDY_GLOW
	frame_style.shadow_size = 22
	frame_style.set_content_margin_all(14)
	outer_frame.add_theme_stylebox_override("panel", frame_style)
	menu_root.add_child(outer_frame)

	main_screen = Control.new()
	main_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	outer_frame.add_child(main_screen)

	main_vbox = VBoxContainer.new()
	main_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	main_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	main_vbox.add_theme_constant_override("separation", 14)
	main_screen.add_child(main_vbox)

	var header := PanelContainer.new()
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var header_style := StyleBoxFlat.new()
	header_style.bg_color = Color(0.13, 0.048, 0.068, 1.0)
	header_style.border_width_bottom = 2
	header_style.border_color = COL_BURGUNDY_BORDER
	header_style.corner_radius_top_left = 6
	header_style.corner_radius_top_right = 6
	header_style.set_content_margin_all(12)
	header.add_theme_stylebox_override("panel", header_style)
	main_vbox.add_child(header)

	title_label = Label.new()
	title_label.text = "ГЛАВНОЕ МЕНЮ"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 32)
	title_label.add_theme_color_override("font_color", COL_WARM_BRIGHT)
	header.add_child(title_label)

	var menu_items := [
		{"text": "Играть", "action": _on_play_pressed},
		{"text": "Настройки", "action": _on_options_pressed},
		{"text": "Выход", "action": _on_exit_pressed}
	]

	for item in menu_items:
		var btn := create_styled_button(item["text"], 390, 72)
		btn.pressed.connect(item["action"])
		main_vbox.add_child(btn)
		main_menu_buttons.append(btn)

	status_label = Label.new()
	status_label.text = ""
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 17)
	status_label.add_theme_color_override("font_color", Color(1.0, 0.65, 0.45))
	main_vbox.add_child(status_label)

	settings_screen = Control.new()
	settings_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	settings_screen.visible = false
	outer_frame.add_child(settings_screen)

	settings_popup = PanelContainer.new()
	settings_popup.set_anchors_preset(Control.PRESET_FULL_RECT)
	settings_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	var pop_style := StyleBoxFlat.new()
	pop_style.bg_color = Color(0.055, 0.045, 0.050, 1.0)
	pop_style.corner_radius_top_left = 6
	pop_style.corner_radius_top_right = 6
	pop_style.corner_radius_bottom_left = 6
	pop_style.corner_radius_bottom_right = 6
	pop_style.set_content_margin_all(8)
	settings_popup.add_theme_stylebox_override("panel", pop_style)
	settings_screen.add_child(settings_popup)

	var settings_vbox := VBoxContainer.new()
	settings_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	settings_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	settings_vbox.add_theme_constant_override("separation", 14)
	settings_popup.add_child(settings_vbox)

	var s_header := PanelContainer.new()
	s_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var s_header_style := StyleBoxFlat.new()
	s_header_style.bg_color = Color(0.13, 0.048, 0.068, 1.0)
	s_header_style.border_width_bottom = 2
	s_header_style.border_color = COL_BURGUNDY_BORDER
	s_header_style.corner_radius_top_left = 6
	s_header_style.corner_radius_top_right = 6
	s_header_style.set_content_margin_all(12)
	s_header.add_theme_stylebox_override("panel", s_header_style)
	settings_vbox.add_child(s_header)

	var settings_title := Label.new()
	settings_title.text = "НАСТРОЙКИ"
	settings_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settings_title.add_theme_font_size_override("font_size", 30)
	settings_title.add_theme_color_override("font_color", COL_WARM_BRIGHT)
	s_header.add_child(settings_title)

	vol_label = Label.new()
	vol_label.text = "Громкость музыки: 100%"
	vol_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vol_label.add_theme_font_size_override("font_size", 22)
	vol_label.add_theme_color_override("font_color", COL_WARM_BRIGHT)
	settings_vbox.add_child(vol_label)

	var vol_step_row := HBoxContainer.new()
	vol_step_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vol_step_row.add_theme_constant_override("separation", 20)
	settings_vbox.add_child(vol_step_row)

	var minus_btn := create_step_button("-", 96, 54, COL_RED_STEP, COL_BURGUNDY_DARK)
	minus_btn.pressed.connect(_on_volume_minus_pressed)
	vol_step_row.add_child(minus_btn)
	settings_buttons.append(minus_btn)

	var plus_btn := create_step_button("+", 96, 54, COL_GREEN_STEP, Color(0.08, 0.28, 0.14, 1.0))
	plus_btn.pressed.connect(_on_volume_plus_pressed)
	vol_step_row.add_child(plus_btn)
	settings_buttons.append(plus_btn)

	fullscreen_btn = create_fullscreen_toggle_button(360, 56)
	fullscreen_btn.pressed.connect(_on_fullscreen_toggle_pressed)
	settings_vbox.add_child(fullscreen_btn)
	settings_buttons.append(fullscreen_btn)

	var reset_btn := create_styled_button("Сбросить", 330, 50)
	reset_btn.pressed.connect(_on_reset_settings_pressed)
	settings_vbox.add_child(reset_btn)
	settings_buttons.append(reset_btn)

	_back_btn = create_styled_button("Назад", 330, 52)
	_back_btn.pressed.connect(_on_back_from_settings_pressed)
	settings_vbox.add_child(_back_btn)
	settings_buttons.append(_back_btn)

	await get_tree().process_frame

	menu_mesh = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = menu_size
	menu_mesh.mesh = quad
	menu_mesh.position = Vector3(1.28, 1.68, 1.38)
	menu_mesh.rotation_degrees = Vector3(0, -14, 1.5)
	menu_mesh.sorting_offset = 2.0

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_texture = viewport.get_texture()
	menu_mesh.material_override = mat
	add_child(menu_mesh)

	menu_vignette_mesh = MeshInstance3D.new()
	var aura_quad := QuadMesh.new()
	aura_quad.size = Vector2(4.4, 4.1)
	menu_vignette_mesh.mesh = aura_quad
	menu_vignette_mesh.position = Vector3(1.18, 1.68, 1.32)
	menu_vignette_mesh.rotation_degrees = Vector3(0, -14, 1.5)
	menu_vignette_mesh.sorting_offset = 1.0

	var aura_mat := StandardMaterial3D.new()
	aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aura_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	aura_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	aura_mat.albedo_texture = _menu_dark_aura_tex
	menu_vignette_mesh.material_override = aura_mat
	add_child(menu_vignette_mesh)

	menu_area = Area3D.new()
	menu_mesh.add_child(menu_area)
	var col := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(menu_size.x, menu_size.y, 0.05)
	col.shape = box_shape
	menu_area.add_child(col)
	menu_area.input_event.connect(_on_menu_input_event)

	_set_settings_popup_open(false)
	_refresh_fullscreen_button_ui()

func _refresh_fullscreen_button_ui() -> void:
	if not fullscreen_btn:
		return
	fullscreen_btn.text = "Полноэкранный режим: ВКЛ" if _fullscreen_enabled else "Полноэкранный режим: ВЫКЛ"

	var style_on := StyleBoxFlat.new()
	style_on.bg_color = Color(0.32, 0.08, 0.11, 1.0)
	style_on.border_width_left = 4
	style_on.border_width_right = 2
	style_on.border_width_top = 2
	style_on.border_width_bottom = 2
	style_on.border_color = Color(1.0, 0.56, 0.24, 1.0)
	style_on.corner_radius_top_left = 6
	style_on.corner_radius_top_right = 6
	style_on.corner_radius_bottom_left = 6
	style_on.corner_radius_bottom_right = 6
	style_on.shadow_color = Color(0.95, 0.24, 0.14, 0.55)
	style_on.shadow_size = 14

	var style_off := StyleBoxFlat.new()
	style_off.bg_color = Color(0.11, 0.075, 0.085, 1.0)
	style_off.border_width_left = 3
	style_off.border_width_right = 1
	style_off.border_width_top = 1
	style_off.border_width_bottom = 1
	style_off.border_color = Color(0.58, 0.16, 0.20, 0.80)
	style_off.corner_radius_top_left = 6
	style_off.corner_radius_top_right = 6
	style_off.corner_radius_bottom_left = 6
	style_off.corner_radius_bottom_right = 6
	style_off.shadow_color = Color(0.30, 0.04, 0.06, 0.30)
	style_off.shadow_size = 8

	fullscreen_btn.add_theme_stylebox_override("normal", style_on if _fullscreen_enabled else style_off)
	fullscreen_btn.add_theme_color_override("font_color", COL_WARM_BRIGHT if _fullscreen_enabled else COL_WARM_TEXT)

func create_fullscreen_toggle_button(width: int, height: int) -> Button:
	var style_hover := StyleBoxFlat.new()
	style_hover.bg_color = Color(0.36, 0.09, 0.12, 1.0)
	style_hover.border_width_left = 4
	style_hover.border_width_right = 2
	style_hover.border_width_top = 2
	style_hover.border_width_bottom = 2
	style_hover.border_color = Color(1.0, 0.64, 0.30, 1.0)
	style_hover.corner_radius_top_left = 6
	style_hover.corner_radius_top_right = 6
	style_hover.corner_radius_bottom_left = 6
	style_hover.corner_radius_bottom_right = 6
	style_hover.shadow_color = Color(0.95, 0.28, 0.16, 0.65)
	style_hover.shadow_size = 16

	var style_pressed := StyleBoxFlat.new()
	style_pressed.bg_color = Color(0.48, 0.11, 0.15, 1.0)
	style_pressed.border_width_left = 4
	style_pressed.border_width_right = 2
	style_pressed.border_width_top = 2
	style_pressed.border_width_bottom = 2
	style_pressed.border_color = COL_WARM_BRIGHT
	style_pressed.corner_radius_top_left = 6
	style_pressed.corner_radius_top_right = 6
	style_pressed.corner_radius_bottom_left = 6
	style_pressed.corner_radius_bottom_right = 6

	var btn := Button.new()
	btn.text = "Полноэкранный режим: ВКЛ"
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	btn.custom_minimum_size = Vector2(width, height)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 22)
	btn.add_theme_color_override("font_color", COL_WARM_BRIGHT)
	btn.add_theme_color_override("font_hover_color", COL_WARM_BRIGHT)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_stylebox_override("hover", style_hover)
	btn.add_theme_stylebox_override("focus", style_hover)
	btn.add_theme_stylebox_override("pressed", style_pressed)
	return btn

func _apply_fullscreen_state(enable_fullscreen: bool) -> void:
	_fullscreen_enabled = enable_fullscreen
	if _fullscreen_enabled:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		var screen_idx := DisplayServer.window_get_current_screen()
		var usable_rect := DisplayServer.screen_get_usable_rect(screen_idx)
		var win_w := mini(WINDOWED_DEFAULT_SIZE.x, int(usable_rect.size.x * 0.85))
		var win_h := mini(WINDOWED_DEFAULT_SIZE.y, int(usable_rect.size.y * 0.85))
		var target_size := Vector2i(maxi(win_w, 640), maxi(win_h, 400))
		DisplayServer.window_set_size(target_size)
		var centered_pos := usable_rect.position + (usable_rect.size - target_size) / 2
		DisplayServer.window_set_position(centered_pos)
	_refresh_fullscreen_button_ui()

func _on_fullscreen_toggle_pressed() -> void:
	if not settings_screen or not settings_screen.visible:
		return
	_apply_fullscreen_state(not _fullscreen_enabled)

func _resolve_music_bus_index() -> int:
	if music_bus_name != "":
		var idx := AudioServer.get_bus_index(music_bus_name)
		if idx >= 0:
			return idx
	return AudioServer.get_bus_index("Master")

func _sync_volume_from_audio() -> void:
	var pct := 100
	var bus_idx := _resolve_music_bus_index()
	if bus_idx >= 0:
		var db := AudioServer.get_bus_volume_db(bus_idx)
		pct = clampi(int(roundf(db_to_linear(db) * 100.0)), 0, 100)
	elif music_player:
		pct = clampi(int(roundf(db_to_linear(music_player.volume_db) * 100.0)), 0, 100)
	_apply_music_volume_percent(pct)

func _apply_music_volume_percent(pct: int) -> void:
	_music_percent = clampi(pct, 0, 100)
	if vol_label:
		vol_label.text = "Громкость музыки: %d%%" % _music_percent

	var ratio := float(_music_percent) / 100.0
	var target_db := -80.0 if _music_percent <= 0 else linear_to_db(maxf(ratio, 0.0001))
	var bus_idx := _resolve_music_bus_index()
	if bus_idx >= 0:
		AudioServer.set_bus_mute(bus_idx, _music_percent <= 0)
		AudioServer.set_bus_volume_db(bus_idx, target_db)

	if music_player:
		music_player.volume_db = target_db

func _on_volume_minus_pressed() -> void:
	if not settings_screen or not settings_screen.visible:
		return
	_apply_music_volume_percent(_music_percent - 5)

func _on_volume_plus_pressed() -> void:
	if not settings_screen or not settings_screen.visible:
		return
	_apply_music_volume_percent(_music_percent + 5)

func _set_settings_popup_open(is_open: bool) -> void:
	_last_vp_mouse_pos = Vector2(-1.0, -1.0)

	var gui_owner := viewport.gui_get_focus_owner()
	if gui_owner:
		gui_owner.release_focus()

	if main_screen:
		main_screen.visible = not is_open
		main_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE if is_open else Control.MOUSE_FILTER_STOP

	if settings_screen:
		settings_screen.visible = is_open
		settings_screen.mouse_filter = Control.MOUSE_FILTER_STOP if is_open else Control.MOUSE_FILTER_IGNORE

	for btn: Button in main_menu_buttons:
		if btn:
			btn.disabled = is_open
			btn.mouse_filter = Control.MOUSE_FILTER_IGNORE if is_open else Control.MOUSE_FILTER_STOP

	for s_btn: Button in settings_buttons:
		if s_btn:
			s_btn.disabled = not is_open
			s_btn.mouse_filter = Control.MOUSE_FILTER_STOP

	if is_open:
		_sync_volume_from_audio()
		_refresh_fullscreen_button_ui()

func _on_reset_settings_pressed() -> void:
	if not settings_screen or not settings_screen.visible:
		return
	_apply_music_volume_percent(100)
	_apply_fullscreen_state(false)

func _on_back_from_settings_pressed() -> void:
	if not settings_screen or not settings_screen.visible:
		return
	_set_settings_popup_open(false)

func create_step_button(btn_text: String, width: int, height: int, border_col: Color, active_bg: Color) -> Button:
	var style_normal := StyleBoxFlat.new()
	style_normal.bg_color = Color(0.10, 0.08, 0.08, 1.0)
	style_normal.border_width_left = 2
	style_normal.border_width_right = 2
	style_normal.border_width_top = 2
	style_normal.border_width_bottom = 2
	style_normal.border_color = border_col
	style_normal.corner_radius_top_left = 5
	style_normal.corner_radius_top_right = 5
	style_normal.corner_radius_bottom_left = 5
	style_normal.corner_radius_bottom_right = 5
	style_normal.shadow_color = Color(border_col.r, border_col.g, border_col.b, 0.40)
	style_normal.shadow_size = 8

	var style_hover := StyleBoxFlat.new()
	style_hover.bg_color = active_bg
	style_hover.border_width_left = 2
	style_hover.border_width_right = 2
	style_hover.border_width_top = 2
	style_hover.border_width_bottom = 2
	style_hover.border_color = Color(1.0, 0.85, 0.55)
	style_hover.corner_radius_top_left = 5
	style_hover.corner_radius_top_right = 5
	style_hover.corner_radius_bottom_left = 5
	style_hover.corner_radius_bottom_right = 5
	style_hover.shadow_color = Color(border_col.r, border_col.g, border_col.b, 0.70)
	style_hover.shadow_size = 14

	var style_pressed := StyleBoxFlat.new()
	style_pressed.bg_color = border_col
	style_pressed.border_width_left = 2
	style_pressed.border_width_right = 2
	style_pressed.border_width_top = 2
	style_pressed.border_width_bottom = 2
	style_pressed.border_color = Color.WHITE
	style_pressed.corner_radius_top_left = 5
	style_pressed.corner_radius_top_right = 5
	style_pressed.corner_radius_bottom_left = 5
	style_pressed.corner_radius_bottom_right = 5

	var btn := Button.new()
	btn.text = btn_text
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	btn.custom_minimum_size = Vector2(width, height)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 28)
	btn.add_theme_color_override("font_color", COL_WARM_BRIGHT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color(0.08, 0.06, 0.06))
	btn.add_theme_stylebox_override("normal", style_normal)
	btn.add_theme_stylebox_override("hover", style_hover)
	btn.add_theme_stylebox_override("focus", style_hover)
	btn.add_theme_stylebox_override("pressed", style_pressed)
	return btn

func create_styled_button(btn_text: String, width: int, height: int) -> Button:
	var style_normal := StyleBoxFlat.new()
	style_normal.bg_color = Color(0.13, 0.055, 0.07, 1.0)
	style_normal.border_width_left = 3
	style_normal.border_width_right = 1
	style_normal.border_width_top = 1
	style_normal.border_width_bottom = 1
	style_normal.border_color = Color(0.68, 0.15, 0.21, 0.85)
	style_normal.corner_radius_top_left = 6
	style_normal.corner_radius_top_right = 6
	style_normal.corner_radius_bottom_left = 6
	style_normal.corner_radius_bottom_right = 6
	style_normal.shadow_color = Color(0.45, 0.05, 0.08, 0.35)
	style_normal.shadow_size = 8

	var style_hover := StyleBoxFlat.new()
	style_hover.bg_color = Color(0.30, 0.08, 0.11, 1.0)
	style_hover.border_width_left = 4
	style_hover.border_width_right = 2
	style_hover.border_width_top = 2
	style_hover.border_width_bottom = 2
	style_hover.border_color = Color(1.0, 0.52, 0.24, 1.0)
	style_hover.corner_radius_top_left = 6
	style_hover.corner_radius_top_right = 6
	style_hover.corner_radius_bottom_left = 6
	style_hover.corner_radius_bottom_right = 6
	style_hover.shadow_color = Color(0.95, 0.24, 0.14, 0.65)
	style_hover.shadow_size = 16

	var style_pressed := StyleBoxFlat.new()
	style_pressed.bg_color = Color(0.45, 0.10, 0.14, 1.0)
	style_pressed.border_width_left = 4
	style_pressed.border_width_right = 2
	style_pressed.border_width_top = 2
	style_pressed.border_width_bottom = 2
	style_pressed.border_color = COL_WARM_BRIGHT
	style_pressed.corner_radius_top_left = 6
	style_pressed.corner_radius_top_right = 6
	style_pressed.corner_radius_bottom_left = 6
	style_pressed.corner_radius_bottom_right = 6
	style_pressed.shadow_color = Color(1.0, 0.36, 0.18, 0.75)
	style_pressed.shadow_size = 18

	var style_disabled := StyleBoxFlat.new()
	style_disabled.bg_color = Color(0.10, 0.05, 0.05, 1.0)

	var btn := Button.new()
	btn.text = btn_text
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	btn.custom_minimum_size = Vector2(width, height)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 26)
	btn.add_theme_color_override("font_color", COL_WARM_TEXT)
	btn.add_theme_color_override("font_hover_color", COL_WARM_BRIGHT)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", Color(0.75, 0.52, 0.30, 0.35))
	btn.add_theme_stylebox_override("normal", style_normal)
	btn.add_theme_stylebox_override("hover", style_hover)
	btn.add_theme_stylebox_override("focus", style_hover)
	btn.add_theme_stylebox_override("pressed", style_pressed)
	btn.add_theme_stylebox_override("disabled", style_disabled)
	return btn

func _on_menu_input_event(_cam: Node, event: InputEvent, click_pos: Vector3, _normal: Vector3, _shape_idx: int) -> void:
	if event is InputEventMouse:
		var local_pos: Vector3 = menu_mesh.to_local(click_pos)
		var uv_x: float = (local_pos.x / menu_size.x) + 0.5
		var uv_y: float = 0.5 - (local_pos.y / menu_size.y)
		var vp_pos := Vector2(clampf(uv_x, 0.0, 1.0) * vp_size.x, clampf(uv_y, 0.0, 1.0) * vp_size.y)

		var motion := InputEventMouseMotion.new()
		motion.position = vp_pos
		motion.global_position = vp_pos
		if _last_vp_mouse_pos.x >= 0.0:
			motion.relative = vp_pos - _last_vp_mouse_pos
		else:
			motion.relative = Vector2.ZERO
		_last_vp_mouse_pos = vp_pos
		viewport.push_input(motion)

		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var press_ev := InputEventMouseButton.new()
			press_ev.position = vp_pos
			press_ev.global_position = vp_pos
			press_ev.button_index = MOUSE_BUTTON_LEFT
			press_ev.button_mask = MOUSE_BUTTON_MASK_LEFT
			press_ev.pressed = true
			viewport.push_input(press_ev)

			var release_ev := InputEventMouseButton.new()
			release_ev.position = vp_pos
			release_ev.global_position = vp_pos
			release_ev.button_index = MOUSE_BUTTON_LEFT
			release_ev.button_mask = 0
			release_ev.pressed = false
			viewport.push_input(release_ev)

func _on_play_pressed() -> void:
	if settings_screen and settings_screen.visible:
		return
	if game_scene_path != "":
		get_tree().change_scene_to_file(game_scene_path)
	else:
		status_label.text = "Укажите файл сцены в инспекторе (Game Scene Path)"

func _on_options_pressed() -> void:
	if settings_screen and settings_screen.visible:
		return
	_set_settings_popup_open(true)

func _on_exit_pressed() -> void:
	if settings_screen and settings_screen.visible:
		return
	get_tree().quit()
