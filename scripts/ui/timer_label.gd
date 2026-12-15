extends Label

## HUD-таймер пары в виде аккуратной стеклянной пилл-карточки.

@onready var session: GameSession = get_node_or_null("../../GameSession") as GameSession

var _pill_style: StyleBoxFlat = null


func _ready() -> void:
	_pill_style = StyleBoxFlat.new()
	_pill_style.bg_color = Color(0.08, 0.09, 0.12, 0.86)
	_pill_style.border_color = Color(1.0, 1.0, 1.0, 0.16)
	_pill_style.set_border_width_all(1)
	_pill_style.set_corner_radius_all(12)
	_pill_style.shadow_color = Color(0.0, 0.0, 0.0, 0.34)
	_pill_style.shadow_size = 8
	_pill_style.shadow_offset = Vector2(0.0, 2.0)
	_pill_style.content_margin_left = 14.0
	_pill_style.content_margin_right = 14.0
	_pill_style.content_margin_top = 4.0
	_pill_style.content_margin_bottom = 4.0
	add_theme_stylebox_override("normal", _pill_style)

	if session == null:
		text = "--:--"
		return
	session.time_changed.connect(_on_time_changed)
	var initial := session.time_left
	if initial <= 0.0 and not session.running:
		initial = session.duration_seconds
	_on_time_changed(initial)


func _on_time_changed(seconds_left: float) -> void:
	var total := int(ceil(maxf(seconds_left, 0.0)))
	var minutes := int(total / 60.0)
	var seconds := total % 60
	text = "%02d:%02d" % [minutes, seconds]
	if _pill_style != null:
		if total > 0 and total <= 60:
			_pill_style.border_color = Color(0.95, 0.36, 0.32, 0.90)
			add_theme_color_override("font_color", Color(1.0, 0.84, 0.82))
		else:
			_pill_style.border_color = Color(1.0, 1.0, 1.0, 0.16)
			add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
