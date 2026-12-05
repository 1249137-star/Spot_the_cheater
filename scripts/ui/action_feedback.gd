extends CanvasLayer

## Лёгкий динамичный HUD: счётчик пойманных нарушений под FPS и короткие тосты событий.

var caught_count: int = 0
var _caught_lbl: Label = null
var _toast_panel: PanelContainer = null
var _toast_style: StyleBoxFlat = null
var _toast_lbl: Label = null
var _toast_timer: float = 0.0


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("action_feedback")
	_build_ui()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer = maxf(_toast_timer - delta, 0.0)
		if _toast_timer <= 0.0:
			_toast_panel.visible = false


func add_caught() -> void:
	caught_count += 1
	_caught_lbl.text = "Поймано: %d" % caught_count


func show_toast(text: String, kind: String = "info", duration: float = 3.0) -> void:
	if _toast_lbl == null:
		return
	_toast_lbl.text = text
	match kind:
		"good":
			_toast_style.border_color = Color(0.28, 0.82, 0.46, 1.0)
			_toast_lbl.add_theme_color_override("font_color", Color(0.75, 0.98, 0.82))
		"warn":
			_toast_style.border_color = Color(0.95, 0.52, 0.22, 1.0)
			_toast_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.72))
		_:
			_toast_style.border_color = Color(0.32, 0.56, 0.78, 1.0)
			_toast_lbl.add_theme_color_override("font_color", Color(0.9, 0.94, 0.98))

	_toast_panel.visible = true
	_toast_timer = duration


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_caught_lbl = Label.new()
	_caught_lbl.text = "Поймано: 0"
	_caught_lbl.offset_left = 16.0
	_caught_lbl.offset_top = 40.0
	_caught_lbl.offset_right = 220.0
	_caught_lbl.offset_bottom = 68.0
	_caught_lbl.add_theme_font_size_override("font_size", 18)
	_caught_lbl.add_theme_color_override("font_color", Color(0.55, 0.95, 0.68))
	_caught_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	_caught_lbl.add_theme_constant_override("outline_size", 4)
	_caught_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_caught_lbl)

	var top_center := CenterContainer.new()
	top_center.anchor_left = 0.0
	top_center.anchor_top = 0.0
	top_center.anchor_right = 1.0
	top_center.anchor_bottom = 0.0
	top_center.offset_top = 104.0
	top_center.offset_bottom = 154.0
	top_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_center)

	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_style = StyleBoxFlat.new()
	_toast_style.bg_color = Color(0.045, 0.065, 0.085, 0.92)
	_toast_style.border_color = Color(0.32, 0.56, 0.78, 1.0)
	_toast_style.set_border_width_all(2)
	_toast_style.set_corner_radius_all(6)
	_toast_style.set_content_margin_all(8)
	_toast_panel.add_theme_stylebox_override("panel", _toast_style)
	top_center.add_child(_toast_panel)

	_toast_lbl = Label.new()
	_toast_lbl.add_theme_font_size_override("font_size", 14)
	_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_child(_toast_lbl)
