class_name FishingMinigame
extends Control

## Уютная 2D-мини-игра «Рыбалка 2D» на растровых PNG-спрайтах.
## Поддерживает заброс по дуге (в том числе по клику на воду), серию уловов,
## редкость трофеев и мини-садок.

const SaveServiceScript = preload("res://scripts/core/save_service.gd")
const UiStyleScript = preload("res://scripts/ui/ui_style.gd")

enum Phase {
	IDLE,
	CASTING,
	WAITING,
	BITE,
	REELING,
	CAUGHT,
}

const CATCH_TABLE: Array[Dictionary] = [
	{"id": "crucian", "name": "Серебряный карась", "rarity": "Обычный", "r_col": Color(0.68, 0.86, 1.0), "pts": 15, "weight_min": 0.35, "weight_max": 0.95, "speed": 0.52, "tex": "res://assets/ui/fishing/fish_crucian.png", "w": 36},
	{"id": "perch", "name": "Полосатый окунь", "rarity": "Необычный", "r_col": Color(0.42, 0.92, 0.64), "pts": 25, "weight_min": 0.25, "weight_max": 0.85, "speed": 0.76, "tex": "res://assets/ui/fishing/fish_perch.png", "w": 30},
	{"id": "pike", "name": "Речная щука", "rarity": "Редкая", "r_col": Color(0.55, 0.72, 1.0), "pts": 55, "weight_min": 1.20, "weight_max": 3.50, "speed": 1.02, "tex": "res://assets/ui/fishing/fish_pike.png", "w": 18},
	{"id": "gold", "name": "Золотой карп", "rarity": "Трофей!", "r_col": Color(1.0, 0.82, 0.26), "pts": 130, "weight_min": 1.80, "weight_max": 4.40, "speed": 1.18, "tex": "res://assets/ui/fishing/fish_gold.png", "w": 7},
	{"id": "boot", "name": "Старый сапог", "rarity": "Находка", "r_col": Color(0.75, 0.78, 0.82), "pts": 5, "weight_min": 0.80, "weight_max": 0.80, "speed": 0.22, "tex": "res://assets/ui/fishing/item_boot.png", "w": 9},
]

const ROD_TIP := Vector2(127.0, 106.0)

var _phase: int = Phase.IDLE
var _score: int = 0
var _best_score: int = 0
var _fish_count: int = 0
var _streak: int = 0
var _bag_counts: Dictionary = {}

var _cast_t: float = 0.0
var _wait_timer: float = 0.0
var _bite_timer: float = 0.0
var _phase_time: float = 0.0
var _bobber_pos: Vector2 = Vector2(430.0, 206.0)
var _bobber_base: Vector2 = Vector2(430.0, 206.0)

var _target_fish: Dictionary = {}
var _fish_pos: float = 0.5
var _fish_dir: float = 1.0
var _fish_ai_timer: float = 0.0
var _zone_pos: float = 0.5
var _zone_vel: float = 0.0
var _reel_progress: float = 0.35
var _reel_hold: bool = false
var _rng := RandomNumberGenerator.new()

var _score_lbl: Label = null
var _status_lbl: Label = null
var _streak_lbl: Label = null
var _bag_lbl: Label = null
var _action_btn: Button = null
var _stage: Control = null
var _lake_canvas: _LakeDrawCanvas = null
var _fisher_rect: TextureRect = null
var _bobber_rect: TextureRect = null

var _reel_panel: PanelContainer = null
var _reel_track: _ReelTrackCanvas = null
var _reel_prog_bar: ProgressBar = null

var _catch_popup: PanelContainer = null
var _catch_tex_rect: TextureRect = null
var _catch_title_lbl: Label = null
var _catch_rarity_lbl: Label = null
var _catch_desc_lbl: Label = null


# --- Жизненный цикл и ввод ---
func _ready() -> void:
	_rng.randomize()
	var save_d: Dictionary = SaveServiceScript.load_data()
	var prof: Dictionary = SaveServiceScript.get_profile(save_d)
	_best_score = int(prof.get("fishing_best", 0))
	_build_ui()
	_refresh_header()
	_set_phase(Phase.IDLE)


## Сбрасывает позицию поплавка, лески и фаз рыбы к началу.
func reset_view() -> void:
	var save_d: Dictionary = SaveServiceScript.load_data()
	var prof: Dictionary = SaveServiceScript.get_profile(save_d)
	_best_score = maxi(_best_score, int(prof.get("fishing_best", 0)))
	_refresh_header()


func _process(delta: float) -> void:
	if not visible:
		return
	_phase_time += delta

	match _phase:
		Phase.CASTING:
			_cast_t += delta / 0.38
			if _cast_t >= 1.0:
				_bobber_pos = _bobber_base
				if _lake_canvas != null:
					_lake_canvas.spawn_splash(_bobber_base, 1.0)
				_set_phase(Phase.WAITING)
			else:
				var arc_y: float = sin(_cast_t * PI) * 58.0
				_bobber_pos = _get_rod_tip().lerp(_bobber_base, _cast_t) - Vector2(0.0, arc_y)
		Phase.WAITING:
			_wait_timer -= delta
			_bobber_pos = _bobber_base + Vector2(sin(_phase_time * 1.4) * 3.0, sin(_phase_time * 3.2) * 3.5)
			if _wait_timer <= 0.0:
				_trigger_bite()
		Phase.BITE:
			_bite_timer -= delta
			_bobber_pos = _bobber_base + Vector2(sin(_phase_time * 24.0) * 4.5, 11.0 + absf(sin(_phase_time * 16.0)) * 6.0)
			if _bite_timer <= 0.0:
				_streak = 0
				_refresh_header()
				_status_lbl.text = "Рыба сорвалась! Не успели подсечь. Закиньте снова."
				_set_phase(Phase.IDLE)
		Phase.REELING:
			_update_reeling(delta)
			_bobber_pos = _bobber_base + Vector2((_fish_pos - 0.5) * 88.0, 5.0 + sin(_phase_time * 18.0) * 4.0)
		Phase.IDLE, Phase.CAUGHT:
			_bobber_pos = _bobber_base

	if _bobber_rect != null:
		_bobber_rect.visible = _phase in [Phase.CASTING, Phase.WAITING, Phase.BITE, Phase.REELING]
		_bobber_rect.size = Vector2(12.0, 16.0)
		_bobber_rect.position = _bobber_pos - Vector2(6.0, 10.0)

	if _lake_canvas != null:
		_lake_canvas.rod_tip = _get_rod_tip()
		_lake_canvas.bobber_pos = _bobber_pos
		_lake_canvas.show_line = _phase in [Phase.CASTING, Phase.WAITING, Phase.BITE, Phase.REELING]
		_lake_canvas.is_biting = _phase == Phase.BITE
		_lake_canvas.is_reeling = _phase == Phase.REELING
		_lake_canvas.phase_time = _phase_time
		_lake_canvas.tick_ripples(delta)
		_lake_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventKey and not event.echo and (event.physical_keycode == KEY_E or event.keycode == KEY_E):
		if _phase == Phase.REELING:
			_reel_hold = event.pressed
		elif event.pressed:
			_on_action_pressed()
		get_viewport().set_input_as_handled()


# --- Сборка интерфейса ---
func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 6)
	add_child(root)

	# Верхняя информационная панель
	var top_bar := PanelContainer.new()
	var top_st := UiStyleScript.make_panel(Color("#15202b"), Color("#294158"), 10, 1, 0, 12.0, 7.0)
	top_bar.add_theme_stylebox_override("panel", top_st)
	root.add_child(top_bar)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	top_bar.add_child(top_row)

	var title_lbl := Label.new()
	title_lbl.text = "Тихое озеро"
	title_lbl.add_theme_font_size_override("font_size", 14)
	title_lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	top_row.add_child(title_lbl)

	_status_lbl = Label.new()
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", Color(0.75, 0.88, 0.98))
	top_row.add_child(_status_lbl)

	_streak_lbl = Label.new()
	_streak_lbl.add_theme_font_size_override("font_size", 12)
	_streak_lbl.add_theme_color_override("font_color", Color(0.45, 0.92, 0.65))
	top_row.add_child(_streak_lbl)

	_score_lbl = Label.new()
	_score_lbl.add_theme_font_size_override("font_size", 13)
	_score_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.42))
	top_row.add_child(_score_lbl)

	# Игровая зона с фоном озера
	_stage = Control.new()
	_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.clip_contents = true
	_stage.gui_input.connect(_on_stage_gui_input)
	_stage.resized.connect(_layout_fisher_on_pier)
	root.add_child(_stage)

	var bg_tex := load("res://assets/ui/fishing/bg_lake.png") as Texture2D
	var bg := TextureRect.new()
	bg.texture = bg_tex
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(bg)

	_lake_canvas = _LakeDrawCanvas.new()
	_lake_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lake_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_lake_canvas)

	_fisher_rect = TextureRect.new()
	_fisher_rect.texture = load("res://assets/ui/fishing/fisher.png") as Texture2D
	_fisher_rect.position = Vector2(248.0, 108.0)
	_fisher_rect.custom_minimum_size = Vector2(96.0, 96.0)
	_fisher_rect.size = Vector2(96.0, 96.0)
	_fisher_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fisher_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_fisher_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_fisher_rect)
	_layout_fisher_on_pier.call_deferred()

	_bobber_rect = TextureRect.new()
	_bobber_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bobber_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_bobber_rect.custom_minimum_size = Vector2(12.0, 16.0)
	_bobber_rect.size = Vector2(12.0, 16.0)
	_bobber_rect.texture = load("res://assets/ui/fishing/bobber.png") as Texture2D
	_bobber_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bobber_rect.visible = false
	_stage.add_child(_bobber_rect)

	# Полоса вываживания рыбы
	_reel_panel = PanelContainer.new()
	_reel_panel.visible = false
	_reel_panel.anchor_left = 0.5
	_reel_panel.anchor_right = 0.5
	_reel_panel.anchor_top = 1.0
	_reel_panel.anchor_bottom = 1.0
	_reel_panel.offset_left = -220.0
	_reel_panel.offset_right = 220.0
	_reel_panel.offset_top = -90.0
	_reel_panel.offset_bottom = -10.0
	_reel_panel.add_theme_stylebox_override("panel", UiStyleScript.make_panel(Color(0.07, 0.11, 0.16, 0.94), Color(0.32, 0.72, 0.95), 10, 1, 12, 12.0, 8.0))
	_stage.add_child(_reel_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	_reel_panel.add_child(rv)

	var rh := Label.new()
	rh.text = "Удерживайте ЛКМ или E, чтобы удержать рыбку в зелёной зоне!"
	rh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rh.add_theme_font_size_override("font_size", 11)
	rh.add_theme_color_override("font_color", Color(0.88, 0.95, 1.0))
	rv.add_child(rh)

	_reel_track = _ReelTrackCanvas.new()
	_reel_track.custom_minimum_size = Vector2(400.0, 24.0)
	rv.add_child(_reel_track)

	_reel_prog_bar = ProgressBar.new()
	_reel_prog_bar.max_value = 100.0
	_reel_prog_bar.value = 35.0
	_reel_prog_bar.custom_minimum_size = Vector2(0.0, 12.0)
	_reel_prog_bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.12, 0.17, 0.24)
	bar_bg.set_corner_radius_all(5)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color(0.22, 0.80, 0.48)
	bar_fill.set_corner_radius_all(5)
	_reel_prog_bar.add_theme_stylebox_override("background", bar_bg)
	_reel_prog_bar.add_theme_stylebox_override("fill", bar_fill)
	rv.add_child(_reel_prog_bar)

	# Карточка пойманного улова
	_catch_popup = PanelContainer.new()
	_catch_popup.visible = false
	_catch_popup.anchor_left = 0.5
	_catch_popup.anchor_right = 0.5
	_catch_popup.anchor_top = 0.5
	_catch_popup.anchor_bottom = 0.5
	_catch_popup.offset_left = -175.0
	_catch_popup.offset_right = 175.0
	_catch_popup.offset_top = -102.0
	_catch_popup.offset_bottom = 102.0
	_catch_popup.pivot_offset = Vector2(175.0, 102.0)
	_catch_popup.add_theme_stylebox_override("panel", UiStyleScript.make_panel(Color(0.09, 0.14, 0.21, 0.97), Color(0.98, 0.76, 0.26), 14, 2, 18, 16.0, 12.0))
	_stage.add_child(_catch_popup)

	var cv := VBoxContainer.new()
	cv.alignment = BoxContainer.ALIGNMENT_CENTER
	cv.add_theme_constant_override("separation", 5)
	_catch_popup.add_child(cv)

	_catch_rarity_lbl = Label.new()
	_catch_rarity_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_catch_rarity_lbl.add_theme_font_size_override("font_size", 11)
	cv.add_child(_catch_rarity_lbl)

	_catch_title_lbl = Label.new()
	_catch_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_catch_title_lbl.add_theme_font_size_override("font_size", 17)
	_catch_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	cv.add_child(_catch_title_lbl)

	_catch_tex_rect = TextureRect.new()
	_catch_tex_rect.custom_minimum_size = Vector2(132.0, 68.0)
	_catch_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_catch_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cv.add_child(_catch_tex_rect)

	_catch_desc_lbl = Label.new()
	_catch_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_catch_desc_lbl.add_theme_font_size_override("font_size", 12)
	_catch_desc_lbl.add_theme_color_override("font_color", Color(0.86, 0.92, 0.98))
	cv.add_child(_catch_desc_lbl)

	# Нижняя панель управления + мини-садок
	var bot_row := HBoxContainer.new()
	bot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_row.add_theme_constant_override("separation", 14)
	root.add_child(bot_row)

	_bag_lbl = Label.new()
	_bag_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bag_lbl.add_theme_font_size_override("font_size", 11)
	_bag_lbl.add_theme_color_override("font_color", Color(0.74, 0.84, 0.92))
	bot_row.add_child(_bag_lbl)

	_action_btn = Button.new()
	_action_btn.custom_minimum_size = Vector2(260.0, 38.0)
	_action_btn.focus_mode = Control.FOCUS_NONE
	_action_btn.pressed.connect(_on_action_pressed)
	_action_btn.button_down.connect(func() -> void: _reel_hold = true)
	_action_btn.button_up.connect(func() -> void: _reel_hold = false)
	UiStyleScript.style_button(_action_btn, Color("#1d70b8"), Color("#2886d8"), Color("#14548c"), Color(1, 1, 1, 0.16), Color.WHITE, 8, 16.0, 6.0, 2)
	bot_row.add_child(_action_btn)

	var hint_lbl := Label.new()
	hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint_lbl.text = "ЛКМ по воде — забросить в точку"
	hint_lbl.add_theme_font_size_override("font_size", 11)
	hint_lbl.add_theme_color_override("font_color", Color(0.62, 0.74, 0.84))
	bot_row.add_child(hint_lbl)

	if UiFx != null:
		UiFx.bind_controls(self)


# --- Игровые фазы и действия ---
func _on_stage_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if _phase == Phase.REELING:
			_reel_hold = mb.pressed
		elif mb.pressed:
			if _phase in [Phase.IDLE, Phase.CAUGHT]:
				var target_x: float = clampf(mb.position.x, 250.0, maxf(260.0, _stage.size.x - 50.0))
				var target_y: float = clampf(mb.position.y, 155.0, maxf(165.0, _stage.size.y - 45.0))
				_start_cast(Vector2(target_x, target_y))
			elif _phase == Phase.BITE:
				_start_reeling()


func _set_phase(p: int) -> void:
	_phase = p
	_phase_time = 0.0
	_reel_hold = false
	if _reel_panel != null:
		_reel_panel.visible = (p == Phase.REELING)
	if _catch_popup != null and p != Phase.CAUGHT:
		_catch_popup.visible = false

	match p:
		Phase.IDLE:
			_action_btn.text = "Забросить удочку"
			UiStyleScript.style_button(_action_btn, Color("#1d70b8"), Color("#2886d8"), Color("#14548c"), Color(1, 1, 1, 0.16), Color.WHITE, 8, 16.0, 6.0, 2)
			if _status_lbl.text.is_empty():
				_status_lbl.text = "Тихая гладь. Кликните по воде или нажмите «Забросить»"
		Phase.CASTING:
			_action_btn.text = "Заброс..."
			UiStyleScript.style_button(_action_btn, Color("#2c4157"), Color("#37526d"), Color("#203244"), Color(1, 1, 1, 0.14), Color.WHITE, 8, 16.0, 6.0, 2)
			_status_lbl.text = "Поплавок летит в воду..."
		Phase.WAITING:
			_action_btn.text = "Вытащить (ждать поклёвки...)"
			UiStyleScript.style_button(_action_btn, Color("#2c4157"), Color("#37526d"), Color("#203244"), Color(1, 1, 1, 0.14), Color.WHITE, 8, 16.0, 6.0, 2)
			_status_lbl.text = "Поплавок на воде... ждите поклёвки!"
		Phase.BITE:
			_action_btn.text = "ПОДСЕЧЬ СЕЙЧАС! [E]"
			UiStyleScript.style_button(_action_btn, Color("#d9480f"), Color("#f76707"), Color("#a61e4d"), Color(1, 1, 1, 0.25), Color.WHITE, 8, 16.0, 6.0, 2)
			_status_lbl.text = "КЛЮЁТ! Быстро жмите «ПОДСЕЧЬ» или клавишу E!"
		Phase.REELING:
			_action_btn.text = "Тянуть! (удерживайте ЛКМ или E)"
			UiStyleScript.style_button(_action_btn, Color("#0f9d58"), Color("#14b86a"), Color("#0a7540"), Color(1, 1, 1, 0.2), Color.WHITE, 8, 16.0, 6.0, 2)
			_status_lbl.text = "Вываживаем: %s!" % str(_target_fish.get("name", "Рыба"))
		Phase.CAUGHT:
			_action_btn.text = "Забросить ещё раз"
			UiStyleScript.style_button(_action_btn, Color("#1d70b8"), Color("#2886d8"), Color("#14548c"), Color(1, 1, 1, 0.16), Color.WHITE, 8, 16.0, 6.0, 2)


func _on_action_pressed() -> void:
	match _phase:
		Phase.IDLE, Phase.CAUGHT:
			_start_cast()
		Phase.WAITING:
			_streak = 0
			_refresh_header()
			_status_lbl.text = "Поспешили! Рыбка ещё не клюнула."
			_set_phase(Phase.IDLE)
		Phase.BITE:
			_start_reeling()
		Phase.CASTING, Phase.REELING:
			pass


func _layout_fisher_on_pier() -> void:
	if _stage == null or _fisher_rect == null:
		return
	var sw: float = maxf(_stage.size.x, 400.0)
	var sh: float = maxf(_stage.size.y, 200.0)
	var f_sz: float = clampf(sh * 0.22, 54.0, 82.0)
	_fisher_rect.custom_minimum_size = Vector2(f_sz, f_sz)
	_fisher_rect.size = Vector2(f_sz, f_sz)
	# Сажаем чистого чиби-рыбака прямо на край досок деревянного пирса
	_fisher_rect.position = Vector2(sw * 0.445, sh * 0.465)
	if _lake_canvas != null:
		_lake_canvas.fisher_shadow_pos = _fisher_rect.position + Vector2(f_sz * 0.40, f_sz * 0.80)


func _get_rod_tip() -> Vector2:
	if _fisher_rect != null:
		return _fisher_rect.position + Vector2(_fisher_rect.size.x * 0.96, _fisher_rect.size.y * 0.30)
	return ROD_TIP


## Запускает заброс поплавка в точку custom_pos (или по клику).
func _start_cast(custom_pos: Vector2 = Vector2.ZERO) -> void:
	if custom_pos != Vector2.ZERO:
		_bobber_base = custom_pos
	else:
		var sw: float = maxf(_stage.size.x, 600.0) if _stage != null else 640.0
		var sh: float = maxf(_stage.size.y, 280.0) if _stage != null else 300.0
		_bobber_base = Vector2(_rng.randf_range(sw * 0.58, sw * 0.88), _rng.randf_range(sh * 0.55, sh * 0.78))
	_bobber_pos = _get_rod_tip()
	_cast_t = 0.0
	_wait_timer = _rng.randf_range(1.4, 3.0)
	if UiFx != null:
		UiFx.play_hover()
	_set_phase(Phase.CASTING)


## Переводит рыбалку в фазу поклёвки и проигрывает сигнал.
func _trigger_bite() -> void:
	_bite_timer = 1.95
	if _lake_canvas != null:
		_lake_canvas.spawn_splash(_bobber_base, 1.35)
	if UiFx != null:
		UiFx.play_alert("question")
	_set_phase(Phase.BITE)


## Начинает вываживание рыбы после подсечки.
func _start_reeling() -> void:
	_target_fish = _pick_random_fish()
	_fish_pos = 0.45
	_fish_dir = 1.0 if _rng.randf() > 0.5 else -1.0
	_fish_ai_timer = 0.45
	_zone_pos = 0.45
	_zone_vel = 0.0
	_reel_progress = 0.36
	_set_phase(Phase.REELING)


func _update_reeling(delta: float) -> void:
	var spd: float = float(_target_fish.get("speed", 0.7))
	_fish_ai_timer -= delta
	if _fish_ai_timer <= 0.0:
		_fish_ai_timer = _rng.randf_range(0.32, 0.90)
		_fish_dir = _rng.randf_range(-1.0, 1.0)
	_fish_pos += _fish_dir * spd * 0.54 * delta
	if _fish_pos < 0.08:
		_fish_pos = 0.08
		_fish_dir = absf(_fish_dir)
	elif _fish_pos > 0.92:
		_fish_pos = 0.92
		_fish_dir = -absf(_fish_dir)

	var accel: float = 2.75 if _reel_hold else -2.15
	_zone_vel = clampf(_zone_vel + accel * delta, -1.28, 1.28)
	_zone_pos += _zone_vel * delta
	if _zone_pos < 0.14:
		_zone_pos = 0.14
		_zone_vel = maxf(0.0, _zone_vel)
	elif _zone_pos > 0.86:
		_zone_pos = 0.86
		_zone_vel = minf(0.0, _zone_vel)

	var in_zone: bool = absf(_fish_pos - _zone_pos) <= 0.155
	if in_zone:
		_reel_progress += delta * 0.46
	else:
		_reel_progress -= delta * 0.23

	if _reel_track != null:
		_reel_track.fish_pos = _fish_pos
		_reel_track.zone_pos = _zone_pos
		_reel_track.in_zone = in_zone
		_reel_track.queue_redraw()
	if _reel_prog_bar != null:
		_reel_prog_bar.value = clampf(_reel_progress * 100.0, 0.0, 100.0)

	if _reel_progress >= 1.0:
		_complete_catch()
	elif _reel_progress <= 0.0:
		_streak = 0
		_refresh_header()
		_status_lbl.text = "Эх, сорвалась! Попробуйте удержать плавнее."
		_set_phase(Phase.IDLE)


# --- Улов и награда ---
## Завершает поимку: начисляет очки, обновляет садок и показывает результат.
func _complete_catch() -> void:
	var base_pts: int = int(_target_fish.get("pts", 10))
	var wt_min: float = float(_target_fish.get("weight_min", 0.3))
	var wt_max: float = float(_target_fish.get("weight_max", 1.0))
	var wt: float = _rng.randf_range(wt_min, wt_max)
	var is_trophy: bool = wt_max > wt_min and wt >= lerpf(wt_min, wt_max, 0.85)

	_streak += 1
	var mult: float = 1.0 + minf(float(_streak - 1) * 0.1, 0.5)
	var pts: int = int(roundf(float(base_pts) * mult)) + (10 if is_trophy else 0)

	_score += pts
	_fish_count += 1
	var fid: String = str(_target_fish.get("id", "fish"))
	_bag_counts[fid] = int(_bag_counts.get(fid, 0)) + 1

	if _score > _best_score:
		_best_score = _score
		var d: Dictionary = SaveServiceScript.load_data()
		var prof: Dictionary = d.get("profile", {})
		if not (prof is Dictionary):
			prof = {}
		prof["fishing_best"] = _best_score
		d["profile"] = prof
		SaveServiceScript.save_data(d)

	_refresh_header()
	var f_name: String = str(_target_fish.get("name", "Улов"))
	_status_lbl.text = "Отличный улов: %s (+%d очков)!" % [f_name, pts]

	if UiFx != null:
		UiFx.play_alert("bell")

	if _catch_popup != null:
		var rarity_txt: String = str(_target_fish.get("rarity", "Обычный"))
		if is_trophy:
			rarity_txt += " · Рекордный вес!"
		_catch_rarity_lbl.text = rarity_txt
		_catch_rarity_lbl.add_theme_color_override("font_color", _target_fish.get("r_col", Color(0.85, 0.92, 1.0)))
		_catch_title_lbl.text = "%s!" % f_name
		_catch_tex_rect.texture = load(str(_target_fish.get("tex", ""))) as Texture2D
		_catch_desc_lbl.text = "Вес: %.2f кг · +%d очков (×%.1f)" % [wt, pts, mult]
		_catch_popup.visible = true
		_catch_popup.scale = Vector2(0.84, 0.84)
		_catch_popup.modulate.a = 0.0
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(_catch_popup, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_catch_popup, "modulate:a", 1.0, 0.16)
	_set_phase(Phase.CAUGHT)


# --- Данные и заголовок ---
## Выбирает случайную рыбу по редкости и возвращает её описание.
func _pick_random_fish() -> Dictionary:
	var total_w: int = 0
	for item in CATCH_TABLE:
		total_w += int(item.get("w", 10))
	var roll: int = _rng.randi_range(1, maxi(total_w, 1))
	var acc: int = 0
	for item in CATCH_TABLE:
		acc += int(item.get("w", 10))
		if roll <= acc:
			return item
	return CATCH_TABLE[0]


## Обновляет заголовок с очками, рекордом и садком.
func _refresh_header() -> void:
	if _score_lbl != null:
		_score_lbl.text = "Улов: %d · Очки: %d (Рекорд: %d)" % [_fish_count, _score, _best_score]
	if _streak_lbl != null:
		_streak_lbl.text = ("Серия ×%d" % _streak) if _streak >= 2 else ""
	if _bag_lbl != null:
		if _bag_counts.is_empty():
			_bag_lbl.text = "Садок пуст"
		else:
			var parts: PackedStringArray = []
			for item in CATCH_TABLE:
				var fid: String = str(item["id"])
				var cnt: int = int(_bag_counts.get(fid, 0))
				if cnt > 0:
					parts.append("%s: %d" % [str(item["name"]).split(" ")[-1], cnt])
			_bag_lbl.text = "Садок: " + ", ".join(parts)


class _LakeDrawCanvas extends Control:
	var rod_tip: Vector2 = Vector2(335.0, 124.0)
	var fisher_shadow_pos: Vector2 = Vector2(315.0, 195.0)
	var bobber_pos: Vector2 = Vector2(430.0, 206.0)
	var show_line: bool = false
	var is_biting: bool = false
	var is_reeling: bool = false
	var phase_time: float = 0.0
	var _splashes: Array[Dictionary] = []

	func spawn_splash(pos: Vector2, strength: float = 1.0) -> void:
		_splashes.append({"pos": pos, "t": 0.0, "dur": 0.65, "s": strength})

	func tick_ripples(delta: float) -> void:
		for i in range(_splashes.size() - 1, -1, -1):
			_splashes[i]["t"] = float(_splashes[i]["t"]) + delta
			if float(_splashes[i]["t"]) >= float(_splashes[i]["dur"]):
				_splashes.remove_at(i)

	func _draw() -> void:
		# Мягкая контактная тень под рыбаком на досках пирса
		draw_circle(fisher_shadow_pos, 18.0, Color(0.06, 0.08, 0.12, 0.24))

		# Лёгкие всплески от заброса и поклёвки
		for sp in _splashes:
			var prog: float = clampf(float(sp["t"]) / float(sp["dur"]), 0.0, 1.0)
			var p: Vector2 = sp["pos"]
			var rad: float = (10.0 + prog * 34.0) * float(sp["s"])
			var a: float = (1.0 - prog) * 0.85
			draw_arc(p + Vector2(0.0, 4.0), rad, 0.0, TAU, 28, Color(0.92, 0.98, 1.0, a), 2.2, true)

		if not show_line:
			return
		var start := rod_tip
		var end_pt := bobber_pos - Vector2(0.0, 10.0)
		if is_reeling or is_biting:
			draw_line(start, end_pt, Color(0.92, 0.96, 1.0, 0.9), 1.8, true)
		else:
			# Мягкий провис лески по кривой
			var mid := start.lerp(end_pt, 0.5) + Vector2(0.0, 18.0)
			var pts := PackedVector2Array()
			for i in range(13):
				var t: float = float(i) / 12.0
				var q0: Vector2 = start.lerp(mid, t)
				var q1: Vector2 = mid.lerp(end_pt, t)
				pts.append(q0.lerp(q1, t))
			draw_polyline(pts, Color(0.88, 0.94, 0.99, 0.82), 1.5, true)

		var ring_t: float = fmod(phase_time * (2.4 if is_biting else 0.9), 1.0)
		var rad2: float = 8.0 + ring_t * (30.0 if is_biting else 18.0)
		var col := Color(1.0, 0.72, 0.25, (1.0 - ring_t) * 0.9) if is_biting else Color(0.85, 0.95, 1.0, (1.0 - ring_t) * 0.55)
		draw_arc(bobber_pos + Vector2(0.0, 4.0), rad2, 0.0, TAU, 28, col, 2.0, true)

		if is_biting:
			var ex_pos := bobber_pos - Vector2(0.0, 48.0 + absf(sin(phase_time * 14.0)) * 8.0)
			draw_circle(ex_pos, 11.0, Color(0.95, 0.34, 0.14, 0.95))
			draw_line(ex_pos + Vector2(0.0, -5.0), ex_pos + Vector2(0.0, 1.5), Color.WHITE, 2.4, true)
			draw_circle(ex_pos + Vector2(0.0, 5.2), 1.5, Color.WHITE)


class _ReelTrackCanvas extends Control:
	var fish_pos: float = 0.5
	var zone_pos: float = 0.5
	var in_zone: bool = false

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		draw_rect(Rect2(0.0, 4.0, w, h - 8.0), Color(0.12, 0.18, 0.26, 1.0), true)
		var z_w: float = w * 0.28
		var z_x: float = clampf(zone_pos * w - z_w * 0.5, 0.0, w - z_w)
		var z_col := Color(0.18, 0.82, 0.45, 0.92) if in_zone else Color(0.14, 0.55, 0.34, 0.65)
		draw_rect(Rect2(z_x, 2.0, z_w, h - 4.0), z_col, true)

		# Рисуем стилизованную рыбку на треке
		var fx: float = clampf(fish_pos * w, 10.0, w - 10.0)
		var cy: float = h * 0.5
		var body_col := Color(1.0, 0.84, 0.24, 1.0)
		var tail := PackedVector2Array([
			Vector2(fx - 7.0, cy),
			Vector2(fx - 13.0, cy - 5.0),
			Vector2(fx - 13.0, cy + 5.0),
		])
		draw_colored_polygon(tail, Color(0.95, 0.68, 0.16, 1.0))
		draw_circle(Vector2(fx, cy), 7.5, body_col)
		draw_circle(Vector2(fx + 2.8, cy - 1.5), 1.8, Color(0.1, 0.1, 0.14, 1.0))
