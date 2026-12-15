extends Label

## Счётчик FPS в левом верхнем углу экрана.

@export var update_interval: float = 0.25

var _elapsed: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_update_text()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < update_interval:
		return
	_elapsed = 0.0
	_update_text()


func _update_text() -> void:
	text = "FPS: %d" % Engine.get_frames_per_second()
