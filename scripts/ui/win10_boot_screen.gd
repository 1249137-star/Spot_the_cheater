class_name Win10BootScreen
extends Control

## Экран загрузки Windows 11: чистый чёрный фон, 4 скруглённых сегмента логотипа
## в палитре Fluent Blue и плавное кольцо ProgressRing.

const BG_COLOR := Color(0.0, 0.0, 0.0, 1.0)
const WIN_COLORS: Array[Color] = [
	Color("#4cc2ff"),
	Color("#28a8ea"),
	Color("#1b94e0"),
	Color("#0078d4"),
]
const RING_COLOR := Color(1.0, 1.0, 1.0, 0.94)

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

	# Логотип Windows 11 по центру верхней половины
	var logo_s: float = clampf(minf(w, h) * 0.18, 48.0, 128.0)
	var cx: float = w * 0.5
	var cy: float = h * 0.39
	var gap: float = maxf(2.5, logo_s * 0.065)
	var tile: float = (logo_s - gap) * 0.5
	var x0: float = cx - logo_s * 0.5
	var y0: float = cy - logo_s * 0.5

	var rects := [
		Rect2(x0, y0, tile, tile),
		Rect2(x0 + tile + gap, y0, tile, tile),
		Rect2(x0, y0 + tile + gap, tile, tile),
		Rect2(x0 + tile + gap, y0 + tile + gap, tile, tile),
	]
	for idx in range(4):
		_draw_rounded_rect(rects[idx], maxf(2.0, tile * 0.12), WIN_COLORS[idx])

	# Гладкое кольцо ProgressRing в стиле Windows 11
	var spin_center := Vector2(cx, h * 0.78)
	var spin_radius: float = maxf(10.0, minf(w, h) * 0.036)
	var stroke_w: float = maxf(2.2, spin_radius * 0.16)
	var base_ang: float = _t * 3.8
	var span: float = lerpf(0.7, 4.1, 0.5 + 0.5 * sin(_t * 2.4))
	draw_arc(spin_center, spin_radius, base_ang, base_ang + span, 28, RING_COLOR, stroke_w, true)


func _draw_rounded_rect(r: Rect2, cr: float, col: Color) -> void:
	var rad: float = minf(cr, minf(r.size.x, r.size.y) * 0.5)
	draw_rect(Rect2(r.position + Vector2(rad, 0.0), Vector2(r.size.x - rad * 2.0, r.size.y)), col, true)
	draw_rect(Rect2(r.position + Vector2(0.0, rad), Vector2(r.size.x, r.size.y - rad * 2.0)), col, true)
	for corner in [
		Vector2(r.position.x + rad, r.position.y + rad),
		Vector2(r.position.x + r.size.x - rad, r.position.y + rad),
		Vector2(r.position.x + rad, r.position.y + r.size.y - rad),
		Vector2(r.position.x + r.size.x - rad, r.position.y + r.size.y - rad),
	]:
		draw_circle(corner, rad, col)
