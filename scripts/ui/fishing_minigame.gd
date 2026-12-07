class_name FishingMinigame
extends Control

## Уютная 2D-мини-игра «Рыбалка 2D» на растровых PNG-спрайтах.
## Открывается на ПК преподавателя после победы на сложности «Спокойно» и получения в Магазине.

const SaveServiceScript = preload("res://scripts/core/save_service.gd")
const UiStyleScript = preload("res://scripts/ui/ui_style.gd")

enum Phase {
	IDLE,
	WAITING,
	BITE,
	REELING,
	CAUGHT,
}

const CATCH_TABLE: Array[Dictionary] = [
	{"id": "crucian", "name": "Серебряный карась", "pts": 15, "weight_min": 0.35, "weight_max": 0.90, "speed": 0.55, "tex": "res://assets/ui/fishing/fish_crucian.png", "w": 36},
	{"id": "perch", "name": "Полосатый окунь", "pts": 25, "weight_min": 0.25, "weight_max": 0.75, "speed": 0.78, "tex": "res://assets/ui/fishing/fish_perch.png", "w": 30},
	{"id": "pike", "name": "Речная щука", "pts": 55, "weight_min": 1.20, "weight_max": 3.40, "speed": 1.05, "tex": "res://assets/ui/fishing/fish_pike.png", "w": 18},
	{"id": "gold", "name": "Золотой карп", "pts": 120, "weight_min": 1.80, "weight_max": 4.20, "speed": 1.22, "tex": "res://assets/ui/fishing/fish_gold.png", "w": 6},
	{"id": "boot", "name": "Старый сапог", "pts": 5, "weight_min": 0.80, "weight_max": 0.80, "speed": 0.25, "tex": "res://assets/ui/fishing/item_boot.png", "w": 10},
]

var _phase: int = Phase.IDLE
var _score: int = 0
var _best_score: int = 0
var _fish_count: int = 0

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
var _action_btn: Button = null
var _lake_canvas: _LakeDrawCanvas = null
var _fisher_rect: TextureRect = null
var _bobber_rect: TextureRect = null

var _reel_panel: PanelContainer = null
var _reel_track: _ReelTrackCanvas = null
var _reel_prog_bar: ProgressBar = null

var _catch_popup: PanelContainer = null
var _catch_tex_rect: TextureRect = null
var _catch_title_lbl: Label = null
var _catch_desc_lbl: Label = null


func _ready() -> void:
	_rng.randomize()
	var save_d: Dictionary = SaveServiceScript.load_data()
	var prof: Dictionary = SaveServiceScript.get_profile(save_d)
	_best_score = int(prof.get("fishing_best", 0))
	_build_ui()
	_refresh_header()
	_set_phase(Phase.IDLE)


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
		Phase.WAITING:
			_wait_timer -= delta
			_bobber_pos = _bobber_base + Vector2(sin(_phase_time * 1.4) * 3.0, sin(_phase_time * 3.2) * 3.5)
			if _wait_timer <= 0.0:
				_trigger_bite()
		Phase.BITE:
			_bite_timer -= delta
			_bobber_pos = _bobber_base + Vector2(sin(_phase_time * 24.0) * 4.5, 11.0 + absf(sin(_phase_time * 16.0)) * 6.0)
			if _bite_timer <= 0.0:
				_status_lbl.text = "Рыба сорвалась! Не успели подсечь. Закиньте снова."
				_set_phase(Phase.IDLE)
		Phase.REELING:
			_update_reeling(delta)
			_bobber_pos = _bobber_base + Vector2((_fish_pos - 0.5) * 85.0, 5.0 + sin(_phase_time * 18.0) * 4.0)
		Phase.IDLE, Phase.CAUGHT:
			_bobber_pos = _bobber_base

	if _bobber_rect != null:
		_bobber_rect.visible = _phase in [Phase.WAITING, Phase.BITE, Phase.REELING]
		_bobber_rect.position = _bobber_pos - Vector2(16.0, 34.0)

	if _lake_canvas != null:
		_lake_canvas.bobber_pos = _bobber_pos
		_lake_canvas.show_line = _phase in [Phase.WAITING, Phase.BITE, Phase.REELING]
		_lake_canvas.is_biting = _phase == Phase.BITE
		_lake_canvas.phase_time = _phase_time
		_lake_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventKey and event.keycode == KEY_SPACE and not event.echo:
		if _phase == Phase.REELING:
			_reel_hold = event.pressed
		elif event.pressed:
			_on_action_pressed()


func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 6)
	add_child(root)

	# Верхняя информационная панель
	var top_bar := PanelContainer.new()
	var top_st := UiStyleScript.make_panel(Color("#162332"), Color("#2a4259"), 8, 1, 0, 12.0, 6.0)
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

	_score_lbl = Label.new()
	_score_lbl.add_theme_font_size_override("font_size", 13)
	_score_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.42))
	top_row.add_child(_score_lbl)

	# Игровая зона с фоном озера
	var stage := Control.new()
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.clip_contents = true
	root.add_child(stage)

	var bg_tex := load("res://assets/ui/fishing/bg_lake.png") as Texture2D
	var bg := TextureRect.new()
	bg.texture = bg_tex
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(bg)

	_lake_canvas = _LakeDrawCanvas.new()
	_lake_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lake_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_lake_canvas)

	_fisher_rect = TextureRect.new()
	_fisher_rect.texture = load("res://assets/ui/fishing/fisher.png") as Texture2D
	_fisher_rect.position = Vector2(36.0, 82.0)
	_fisher_rect.custom_minimum_size = Vector2(96.0, 120.0)
	_fisher_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fisher_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_fisher_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_fisher_rect)

	_bobber_rect = TextureRect.new()
	_bobber_rect.texture = load("res://assets/ui/fishing/bobber.png") as Texture2D
	_bobber_rect.custom_minimum_size = Vector2(32.0, 48.0)
	_bobber_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bobber_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_bobber_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bobber_rect.visible = false
	stage.add_child(_bobber_rect)

	# Полоса вываживания рыбы
	_reel_panel = PanelContainer.new()
	_reel_panel.visible = false
	_reel_panel.anchor_left = 0.5
	_reel_panel.anchor_right = 0.5
	_reel_panel.anchor_top = 1.0
	_reel_panel.anchor_bottom = 1.0
	_reel_panel.offset_left = -210.0
	_reel_panel.offset_right = 210.0
	_reel_panel.offset_top = -86.0
	_reel_panel.offset_bottom = -12.0
	_reel_panel.add_theme_stylebox_override("panel", UiStyleScript.make_panel(Color(0.07, 0.11, 0.16, 0.92), Color(0.32, 0.72, 0.95), 10, 1, 12, 12.0, 8.0))
	stage.add_child(_reel_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	_reel_panel.add_child(rv)

	var rh := Label.new()
	rh.text = "Удерживайте ЛКМ или Пробел, чтобы держать рыбку в зелёной зоне!"
	rh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rh.add_theme_font_size_override("font_size", 11)
	rh.add_theme_color_override("font_color", Color(0.88, 0.95, 1.0))
	rv.add_child(rh)

	_reel_track = _ReelTrackCanvas.new()
	_reel_track.custom_minimum_size = Vector2(380.0, 22.0)
	rv.add_child(_reel_track)

	_reel_prog_bar = ProgressBar.new()
	_reel_prog_bar.max_value = 100.0
	_reel_prog_bar.value = 35.0
	_reel_prog_bar.custom_minimum_size = Vector2(0.0, 12.0)
	_reel_prog_bar.show_percentage = false
	rv.add_child(_reel_prog_bar)

	# Карточка пойманного улова
	_catch_popup = PanelContainer.new()
	_catch_popup.visible = false
	_catch_popup.anchor_left = 0.5
	_catch_popup.anchor_right = 0.5
	_catch_popup.anchor_top = 0.5
	_catch_popup.anchor_bottom = 0.5
	_catch_popup.offset_left = -165.0
	_catch_popup.offset_right = 165.0
	_catch_popup.offset_top = -92.0
	_catch_popup.offset_bottom = 92.0
	_catch_popup.add_theme_stylebox_override("panel", UiStyleScript.make_panel(Color(0.09, 0.14, 0.21, 0.96), Color(0.98, 0.76, 0.26), 12, 2, 18, 14.0, 12.0))
	stage.add_child(_catch_popup)

	var cv := VBoxContainer.new()
	cv.alignment = BoxContainer.ALIGNMENT_CENTER
	cv.add_theme_constant_override("separation", 6)
	_catch_popup.add_child(cv)

	_catch_title_lbl = Label.new()
	_catch_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_catch_title_lbl.add_theme_font_size_override("font_size", 16)
	_catch_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.36))
	cv.add_child(_catch_title_lbl)

	_catch_tex_rect = TextureRect.new()
	_catch_tex_rect.custom_minimum_size = Vector2(128.0, 64.0)
	_catch_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_catch_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cv.add_child(_catch_tex_rect)

	_catch_desc_lbl = Label.new()
	_catch_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_catch_desc_lbl.add_theme_font_size_override("font_size", 12)
	_catch_desc_lbl.add_theme_color_override("font_color", Color(0.86, 0.92, 0.98))
	cv.add_child(_catch_desc_lbl)

	# Нижняя кнопка управления
	var bot_row := HBoxContainer.new()
	bot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_row.add_theme_constant_override("separation", 12)
	root.add_child(bot_row)

	_action_btn = Button.new()
	_action_btn.custom_minimum_size = Vector2(260.0, 38.0)
	_action_btn.focus_mode = Control.FOCUS_NONE
	_action_btn.pressed.connect(_on_action_pressed)
	_action_btn.button_down.connect(func() -> void: _reel_hold = true)
	_action_btn.button_up.connect(func() -> void: _reel_hold = false)
	UiStyleScript.style_button(_action_btn, Color("#1d70b8"), Color("#2886d8"), Color("#14548c"), Color(1, 1, 1, 0.16), Color.WHITE, 8, 16.0, 6.0, 2)
	bot_row.add_child(_action_btn)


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
				_status_lbl.text = "Тихая гладь. Нажмите «Забросить удочку»"
		Phase.WAITING:
			_action_btn.text = "Вытащить (ждать поклёвки...)"
			UiStyleScript.style_button(_action_btn, Color("#2c4157"), Color("#37526d"), Color("#203244"), Color(1, 1, 1, 0.14), Color.WHITE, 8, 16.0, 6.0, 2)
			_status_lbl.text = "Поплавок на воде... ждите поклёвки!"
		Phase.BITE:
			_action_btn.text = "ПОДСЕЧЬ СЕЙЧАС!"
			UiStyleScript.style_button(_action_btn, Color("#d9480f"), Color("#f76707"), Color("#a61e4d"), Color(1, 1, 1, 0.25), Color.WHITE, 8, 16.0, 6.0, 2)
			_status_lbl.text = "КЛЮЁТ! Быстро жмите «ПОДСЕЧЬ» или Пробел!"
		Phase.REELING:
			_action_btn.text = "Тянуть! (удерживайте кнопку)"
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
			_status_lbl.text = "Поспешили! Рыбка ещё не клюнула."
			_set_phase(Phase.IDLE)
		Phase.BITE:
			_start_reeling()
		Phase.REELING:
			pass


func _start_cast() -> void:
	_bobber_base = Vector2(_rng.randf_range(310.0, 600.0), _rng.randf_range(172.0, 232.0))
	_bobber_pos = _bobber_base
	_wait_timer = _rng.randf_range(1.6, 3.3)
	_set_phase(Phase.WAITING)


func _trigger_bite() -> void:
	_bite_timer = 1.95
	_set_phase(Phase.BITE)


func _start_reeling() -> void:
	_target_fish = _pick_random_fish()
	_fish_pos = 0.45
	_fish_dir = 1.0 if _rng.randf() > 0.5 else -1.0
	_fish_ai_timer = 0.5
	_zone_pos = 0.45
	_zone_vel = 0.0
	_reel_progress = 0.36
	_set_phase(Phase.REELING)


func _update_reeling(delta: float) -> void:
	var spd: float = float(_target_fish.get("speed", 0.7))
	_fish_ai_timer -= delta
	if _fish_ai_timer <= 0.0:
		_fish_ai_timer = _rng.randf_range(0.35, 0.95)
		_fish_dir = _rng.randf_range(-1.0, 1.0)
	_fish_pos += _fish_dir * spd * 0.55 * delta
	if _fish_pos < 0.08:
		_fish_pos = 0.08
		_fish_dir = absf(_fish_dir)
	elif _fish_pos > 0.92:
		_fish_pos = 0.92
		_fish_dir = -absf(_fish_dir)

	var accel: float = 2.6 if _reel_hold else -2.1
	_zone_vel = clampf(_zone_vel + accel * delta, -1.25, 1.25)
	_zone_pos += _zone_vel * delta
	if _zone_pos < 0.14:
		_zone_pos = 0.14
		_zone_vel = maxf(0.0, _zone_vel)
	elif _zone_pos > 0.86:
		_zone_pos = 0.86
		_zone_vel = minf(0.0, _zone_vel)

	var in_zone: bool = absf(_fish_pos - _zone_pos) <= 0.15
	if in_zone:
		_reel_progress += delta * 0.44
	else:
		_reel_progress -= delta * 0.24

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
		_status_lbl.text = "Эх, сорвалась! Попробуйте удержать плавнее."
		_set_phase(Phase.IDLE)


func _complete_catch() -> void:
	var pts: int = int(_target_fish.get("pts", 10))
	var wt: float = _rng.randf_range(float(_target_fish.get("weight_min", 0.3)), float(_target_fish.get("weight_max", 1.0)))
	_score += pts
	_fish_count += 1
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

	if _catch_popup != null:
		_catch_title_lbl.text = "%s!" % f_name
		_catch_tex_rect.texture = load(str(_target_fish.get("tex", ""))) as Texture2D
		_catch_desc_lbl.text = "Вес: %.2f кг · +%d очков" % [wt, pts]
		_catch_popup.visible = true
	_set_phase(Phase.CAUGHT)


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


func _refresh_header() -> void:
	if _score_lbl != null:
		_score_lbl.text = "Улов: %d · Очки: %d (Рекорд: %d)" % [_fish_count, _score, _best_score]


class _LakeDrawCanvas extends Control:
	var bobber_pos: Vector2 = Vector2(430.0, 206.0)
	var show_line: bool = false
	var is_biting: bool = false
	var phase_time: float = 0.0

	func _draw() -> void:
		if not show_line:
			return
		# Кончик удочки рыбака
		var rod_tip := Vector2(127.0, 106.0)
		draw_line(rod_tip, bobber_pos - Vector2(0.0, 28.0), Color(0.88, 0.94, 0.99, 0.85), 1.6, true)
		var ring_t: float = fmod(phase_time * (2.2 if is_biting else 0.9), 1.0)
		var rad: float = 8.0 + ring_t * (28.0 if is_biting else 18.0)
		var col := Color(1.0, 0.72, 0.25, (1.0 - ring_t) * 0.85) if is_biting else Color(0.85, 0.95, 1.0, (1.0 - ring_t) * 0.55)
		draw_arc(bobber_pos + Vector2(0.0, 4.0), rad, 0.0, TAU, 28, col, 2.0, true)


class _ReelTrackCanvas extends Control:
	var fish_pos: float = 0.5
	var zone_pos: float = 0.5
	var in_zone: bool = false

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		draw_rect(Rect2(0.0, 4.0, w, h - 8.0), Color(0.14, 0.20, 0.28, 1.0), true)
		var z_w: float = w * 0.28
		var z_x: float = clampf(zone_pos * w - z_w * 0.5, 0.0, w - z_w)
		var z_col := Color(0.18, 0.78, 0.42, 0.88) if in_zone else Color(0.14, 0.55, 0.34, 0.65)
		draw_rect(Rect2(z_x, 2.0, z_w, h - 4.0), z_col, true)
		var fx: float = clampf(fish_pos * w, 8.0, w - 8.0)
		draw_circle(Vector2(fx, h * 0.5), 7.5, Color(1.0, 0.82, 0.22, 1.0))
		draw_circle(Vector2(fx - 2.0, h * 0.5 - 1.5), 1.8, Color(0.1, 0.1, 0.14, 1.0))
