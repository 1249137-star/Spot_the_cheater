class_name SubtitleOverlay
extends CanvasLayer

## Панель субтитров звуков и сигналов для доступности (внизу по центру).

const SaveServiceScript := preload("res://scripts/core/save_service.gd")

var enabled: bool = false
var _panel: PanelContainer = null
var _lbl: Label = null
var _timer: float = 0.0
var _current_text: String = ""


func _ready() -> void:
	layer = 92
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("subtitle_overlay")
	_build_ui()

	var save_data: Dictionary = SaveServiceScript.load_data()
	set_enabled(bool(SaveServiceScript.get_setting(save_data, "sound_subtitles", false)))

	var bus := get_node_or_null("/root/Bus")
	if bus != null and bus.has_signal("setting_changed"):
		bus.setting_changed.connect(_on_setting_changed)


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.name = "SubtitlePanel"
	_panel.visible = false
	_panel.anchor_left = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_right = 0.5
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -240.0
	_panel.offset_top = -126.0
	_panel.offset_right = 240.0
	_panel.offset_bottom = -82.0
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.04, 0.06, 0.10, 0.90)
	st.border_color = Color(0.92, 0.78, 0.32, 0.85)
	st.set_border_width_all(1)
	st.set_corner_radius_all(6)
	st.set_content_margin_all(8)
	_panel.add_theme_stylebox_override("panel", st)
	add_child(_panel)

	_lbl = Label.new()
	_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl.add_theme_font_size_override("font_size", 14)
	_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.82))
	_panel.add_child(_lbl)


func _on_setting_changed(key: String, value: Variant) -> void:
	if key == "sound_subtitles":
		set_enabled(bool(value))


func set_enabled(val: bool) -> void:
	enabled = val
	if not enabled and _panel != null:
		_panel.visible = false
		_timer = 0.0
		_current_text = ""


func show_subtitle(text: String, duration: float = 2.6) -> void:
	if not enabled or text.strip_edges().is_empty():
		return
	_current_text = text
	_timer = maxf(duration, 0.5)
	if _lbl != null:
		_lbl.text = text
	if _panel != null:
		_panel.visible = true


func is_showing() -> bool:
	return _panel != null and _panel.visible


func get_current_text() -> String:
	return _current_text


func _process(delta: float) -> void:
	if _timer > 0.0:
		_timer -= delta
		if _timer <= 0.0:
			_timer = 0.0
			_current_text = ""
			if _panel != null:
				_panel.visible = false
