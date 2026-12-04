extends Control

## Кнопка-блокнот слева на экране.

signal pressed

var count: int = 0

var _hovered: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE
	tooltip_text = "Блокнот улик (Q)"
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))


func set_count(value: int) -> void:
	count = value
	queue_redraw()


func _on_hover(value: bool) -> void:
	_hovered = value
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		pressed.emit()
		accept_event()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var cover := Color(0.15, 0.25, 0.42) if not _hovered else Color(0.2, 0.33, 0.53)
	var cover_dark := Color(0.09, 0.16, 0.28)
	var pages := Color(0.93, 0.91, 0.84)
	var line_color := Color(0.45, 0.55, 0.65, 0.7)

	# тень
	draw_rect(Rect2(7.0, 7.0, w - 12.0, h - 12.0), Color(0.0, 0.0, 0.0, 0.35), true)
	# страницы
	draw_rect(Rect2(11.0, 8.0, w - 18.0, h - 16.0), pages, true)
	# обложка
	draw_rect(Rect2(5.0, 4.0, w - 16.0, h - 12.0), cover, true)
	# корешок
	draw_rect(Rect2(5.0, 4.0, 8.0, h - 12.0), cover_dark, true)
	# полосы на обложке
	draw_line(Vector2(17.0, 20.0), Vector2(w - 11.0, 20.0), line_color, 1.5)
	draw_line(Vector2(17.0, 30.0), Vector2(w - 11.0, 30.0), line_color, 1.5)
	draw_line(Vector2(17.0, 40.0), Vector2(w - 11.0, 40.0), line_color, 1.5)
	# закладка
	draw_rect(Rect2(w - 24.0, 4.0, 6.0, 20.0), Color(0.85, 0.25, 0.2), true)

	var font := ThemeDB.fallback_font
	if count > 0:
		var badge := Vector2(w - 9.0, 11.0)
		draw_circle(badge, 10.0, Color(0.85, 0.18, 0.16))
		var badge_text := str(count) if count < 10 else "9+"
		draw_string(font, badge + Vector2(-10.0, 4.0), badge_text, HORIZONTAL_ALIGNMENT_CENTER, 20.0, 11, Color.WHITE)

	draw_string(font, Vector2(0.0, h - 4.0), "Q", HORIZONTAL_ALIGNMENT_CENTER, w, 10, Color(0.75, 0.82, 0.9))
