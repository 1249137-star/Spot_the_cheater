class_name Win10BootScreen
extends Control

## Экран загрузки Windows 10: чисто чёрный фон, голубой логотип в перспективе и вращающиеся белые точки.

const BG_COLOR := Color(0.0, 0.0, 0.0, 1.0)
const WIN_BLUE := Color(0.0, 0.678, 0.937, 1.0)
const DOT_COLOR := Color(1.0, 1.0, 1.0, 1.0)

var _t: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 1.0 or h <= 1.0:
		return

	draw_rect(Rect2(Vector2.ZERO, size), BG_COLOR, true)

	# Логотип Windows 10 в перспективе чуть выше центра
	var s: float = minf(w, h) * 0.22
	var cx: float = w * 0.5
	var cy: float = h * 0.40
	var x0: float = cx - s * 0.52
	var x1: float = cx + s * 0.52
	var split_x: float = cx - s * 0.06
	var gap_x: float = maxf(2.0, s * 0.045)
	var gap_y: float = maxf(2.0, s * 0.045)

	# Уравнения верхней и нижней граней (перспектива расширяется вправо)
	var top_left_y: float = cy - s * 0.34
	var top_right_y: float = cy - s * 0.48
	var bot_left_y: float = cy + s * 0.34
	var bot_right_y: float = cy + s * 0.48

	var y_top_at := func(x: float) -> float:
		var u: float = (x - x0) / maxf(1.0, x1 - x0)
		return lerpf(top_left_y, top_right_y, u)
	var y_bot_at := func(x: float) -> float:
		var u: float = (x - x0) / maxf(1.0, x1 - x0)
		return lerpf(bot_left_y, bot_right_y, u)

	var lx0: float = x0
	var lx1: float = split_x - gap_x * 0.5
	var rx0: float = split_x + gap_x * 0.5
	var rx1: float = x1

	# 1. Верхнее левое окно
	draw_colored_polygon(PackedVector2Array([
		Vector2(lx0, y_top_at.call(lx0)),
		Vector2(lx1, y_top_at.call(lx1)),
		Vector2(lx1, cy - gap_y * 0.5),
		Vector2(lx0, cy - gap_y * 0.5),
	]), WIN_BLUE)

	# 2. Верхнее правое окно
	draw_colored_polygon(PackedVector2Array([
		Vector2(rx0, y_top_at.call(rx0)),
		Vector2(rx1, y_top_at.call(rx1)),
		Vector2(rx1, cy - gap_y * 0.5),
		Vector2(rx0, cy - gap_y * 0.5),
	]), WIN_BLUE)

	# 3. Нижнее левое окно
	draw_colored_polygon(PackedVector2Array([
		Vector2(lx0, cy + gap_y * 0.5),
		Vector2(lx1, cy + gap_y * 0.5),
		Vector2(lx1, y_bot_at.call(lx1)),
		Vector2(lx0, y_bot_at.call(lx0)),
	]), WIN_BLUE)

	# 4. Нижнее правое окно
	draw_colored_polygon(PackedVector2Array([
		Vector2(rx0, cy + gap_y * 0.5),
		Vector2(rx1, cy + gap_y * 0.5),
		Vector2(rx1, y_bot_at.call(rx1)),
		Vector2(rx0, y_bot_at.call(rx0)),
	]), WIN_BLUE)

	# Классический спиннер из 5 белых точек внизу
	var spin_center := Vector2(cx, h * 0.81)
	var spin_radius: float = maxf(8.0, minf(w, h) * 0.036)
	var dot_radius: float = maxf(1.5, spin_radius * 0.16)
	var period: float = 1.65
	for i in range(5):
		var phase: float = fposmod(_t / period - float(i) * 0.085, 1.0)
		var eased: float = phase - 0.12 * sin(phase * TAU)
		var angle: float = -PI * 0.5 + eased * TAU
		var pos := spin_center + Vector2(cos(angle), sin(angle)) * spin_radius
		var alpha: float = clampf(1.0 - float(i) * 0.12, 0.35, 1.0)
		draw_circle(pos, dot_radius, Color(DOT_COLOR.r, DOT_COLOR.g, DOT_COLOR.b, alpha))
