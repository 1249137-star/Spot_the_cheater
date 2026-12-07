extends Control

## Чёткий минималистичный прицел с мягкой теневой окантовкой.

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var center := size * 0.5
	draw_circle(center, 4.2, Color(0.0, 0.0, 0.0, 0.45))
	draw_arc(center, 3.2, 0.0, TAU, 18, Color(0.96, 0.98, 1.0, 0.85), 1.2, true)
	draw_circle(center, 1.6, Color(1.0, 1.0, 1.0, 0.98))
