extends CanvasLayer

## Полноэкранный экран учительского ПК: рабочий стол по центру, 70% экрана.
## Открывается клавишей C или правой кнопкой по моноблоку.
## Внутри работает курсор: клик по ярлыку или вкладке открывает и закрывает CCTV.
## Закрывается клавишей C, Esc или кликом вне экрана.

signal opened
signal closed

const DESKTOP_SIZE := Vector2(800, 480)

@onready var dim: ColorRect = $Root/Dim
@onready var frame: Panel = $Root/Frame
@onready var holder: Control = $Root/Frame/DesktopHolder
@onready var desktop: Control = $Root/Frame/DesktopHolder/Desktop

var is_open: bool = false

var _player: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_player = get_tree().get_first_node_in_group("player")
	dim.gui_input.connect(_on_dim_gui_input)
	desktop.app_changed.connect(_on_desktop_app_changed)
	frame.resized.connect(_fit_desktop)
	_fit_desktop.call_deferred()


func _input(event: InputEvent) -> void:
	if not is_open:
		return

	if event.is_action_pressed("pause"):
		var focus_owner := get_viewport().gui_get_focus_owner()
		if focus_owner is LineEdit or focus_owner is TextEdit:
			return
		if desktop != null and desktop.has_method("is_editing") and desktop.is_editing():
			return
		close()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("toggle_cctv"):
		var focus_owner := get_viewport().gui_get_focus_owner()
		if focus_owner is LineEdit or focus_owner is TextEdit:
			return
		close()
		get_viewport().set_input_as_handled()


func open() -> void:
	if is_open:
		return

	is_open = true
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_fit_desktop()
	_sync_from_monitor()

	if _player != null and _player.has_method("set_controls_enabled"):
		_player.set_controls_enabled(false)

	$Root.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property($Root, "modulate:a", 1.0, 0.18)

	if UiFx != null:
		UiFx.play_click()

	opened.emit()


func close() -> void:
	if not is_open:
		return

	is_open = false
	if UiFx != null:
		UiFx.play_click()

	var tw := create_tween()
	tw.tween_property($Root, "modulate:a", 0.0, 0.14)
	await tw.finished

	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if _player != null and _player.has_method("set_controls_enabled"):
		_player.set_controls_enabled(true)

	closed.emit()


func _fit_desktop() -> void:
	var available := frame.size - Vector2(10.0, 10.0)
	if available.x < 10.0 or available.y < 10.0:
		return

	var factor := minf(available.x / DESKTOP_SIZE.x, available.y / DESKTOP_SIZE.y)
	holder.scale = Vector2(factor, factor)
	holder.position = (frame.size - DESKTOP_SIZE * factor) * 0.5


func _sync_from_monitor() -> void:
	var monitor := get_tree().get_first_node_in_group("cctv_monitor")
	if monitor != null and "app" in monitor:
		desktop.apply_app(monitor.app)


func _on_desktop_app_changed(app: String) -> void:
	var monitor := get_tree().get_first_node_in_group("cctv_monitor")
	if monitor != null and monitor.has_method("set_app"):
		monitor.set_app(app)


func _on_dim_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		close()
