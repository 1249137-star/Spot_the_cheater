class_name WindowsBootOverlay
extends CanvasLayer

## Экран загрузки в стиле запуска Windows, который скрывает первичную просадку FPS
## во время компиляции шейдеров и расстановки объектов кабинета.

const MIN_BOOT_TIME: float = 1.65
const MAX_BOOT_TIME: float = 3.60

var _root_ctrl: Control = null
var _logo_canvas: _WinBootCanvas = null
var _status_lbl: Label = null
var _elapsed: float = 0.0
var _scene_elapsed: float = 0.0
var _stable_frames: int = 0
var _fading: bool = false
var _player_locked: bool = false


func _ready() -> void:
	add_to_group("windows_boot_overlay")
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() == "headless":
		queue_free()
		return
	_build_ui()
	_set_player_controls(false)


func _build_ui() -> void:
	_root_ctrl = Control.new()
	_root_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root_ctrl)

	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.05, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 24)
	center.add_child(vbox)

	_logo_canvas = _WinBootCanvas.new()
	_logo_canvas.custom_minimum_size = Vector2(220.0, 220.0)
	vbox.add_child(_logo_canvas)

	var title := Label.new()
	title.text = "Запуск Windows"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	vbox.add_child(title)

	_status_lbl = Label.new()
	_status_lbl.text = "Подготовка кабинета и устройств..."
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_font_size_override("font_size", 14)
	_status_lbl.add_theme_color_override("font_color", Color(0.62, 0.72, 0.84))
	vbox.add_child(_status_lbl)


func _process(delta: float) -> void:
	if _fading:
		return
	_elapsed += delta
	if _logo_canvas != null:
		_logo_canvas.boot_t = _elapsed
		_logo_canvas.queue_redraw()

	var session := get_tree().get_first_node_in_group("game_session")
	if session == null:
		return
	if not _player_locked:
		_set_player_controls(false)
	_scene_elapsed += delta

	if _status_lbl != null:
		if _scene_elapsed < 0.55:
			_status_lbl.text = "Подготовка кабинета и устройств..."
		elif _scene_elapsed < 1.15:
			_status_lbl.text = "Оптимизация графики и освещения..."
		else:
			_status_lbl.text = "Добро пожаловать!"

	if delta <= 0.045:
		_stable_frames += 1
	else:
		_stable_frames = 0

	if (_scene_elapsed >= MIN_BOOT_TIME and _stable_frames >= 4) or _scene_elapsed >= MAX_BOOT_TIME:
		_finish_boot()


func _finish_boot() -> void:
	if _fading:
		return
	_fading = true
	_set_player_controls(true)
	if _root_ctrl != null and is_inside_tree():
		var tw := create_tween()
		tw.tween_property(_root_ctrl, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.finished.connect(queue_free)
	else:
		queue_free()


func _set_player_controls(enabled: bool) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("set_controls_enabled"):
		if not enabled:
			_player_locked = true
			player.set_controls_enabled(false)
		elif _player_locked:
			_player_locked = false
			player.set_controls_enabled(true)


class _WinBootCanvas extends Control:
	var boot_t: float = 0.0

	func _draw() -> void:
		var cx: float = size.x * 0.5
		var logo_cy: float = 68.0
		var gap: float = 5.0
		var tile: float = 38.0
		var win_blue := Color(0.0, 0.64, 0.94, 1.0)
		var win_hi := Color(0.18, 0.76, 1.0, 1.0)

		# 4 плитки логотипа Windows
		draw_rect(Rect2(cx - tile - gap * 0.5, logo_cy - tile - gap * 0.5, tile, tile), win_blue)
		draw_rect(Rect2(cx + gap * 0.5, logo_cy - tile - gap * 0.5, tile, tile), win_hi)
		draw_rect(Rect2(cx - tile - gap * 0.5, logo_cy + gap * 0.5, tile, tile), win_blue)
		draw_rect(Rect2(cx + gap * 0.5, logo_cy + gap * 0.5, tile, tile), win_hi)

		# Кольцо из 6 вращающихся точек загрузки Windows 10/11
		var spin_center := Vector2(cx, 178.0)
		var radius: float = 18.0
		for i in range(6):
			var phase: float = fmod(boot_t * 1.15 - float(i) * 0.11, 1.0)
			if phase < 0.0:
				phase += 1.0
			var eased: float = phase + 0.14 * sin(phase * TAU)
			var ang: float = eased * TAU - PI * 0.5
			var pt := spin_center + Vector2(cos(ang), sin(ang)) * radius
			var alpha: float = clampf(1.0 - float(i) * 0.12, 0.28, 1.0)
			draw_circle(pt, 3.0, Color(0.92, 0.96, 1.0, alpha))
