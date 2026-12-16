extends CanvasLayer

## Полноэкранный экран учительского ПК: рабочий стол по центру, 70% экрана.
## Открывается клавишей C или правой кнопкой по моноблоку.
## Внутри работает курсор: клик по ярлыку или вкладке открывает и закрывает CCTV.
## Закрывается клавишей C, Esc или кликом вне экрана.

signal opened
signal closed

const DESKTOP_SIZE := Vector2(800, 480)
const Win10BootScript = preload("res://scripts/ui/win10_boot_screen.gd")
const UiStyleScript = preload("res://scripts/ui/ui_style.gd")

@onready var dim: ColorRect = $Root/Dim
@onready var frame: Panel = $Root/Frame
@onready var holder: Control = $Root/Frame/DesktopHolder
@onready var desktop: Control = $Root/Frame/DesktopHolder/Desktop

var is_open: bool = false
var pc_powered_on: bool = false

var _player: Node = null
var _pc_booting: bool = false
var _power_overlay: ColorRect = null
var _power_vbox: Control = null
var _power_btn: Button = null
var _boot_lbl: Label = null
var _win_boot_screen: Control = null


# --- Жизненный цикл и ввод ---
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_player = get_tree().get_first_node_in_group("player")
	dim.gui_input.connect(_on_dim_gui_input)
	desktop.app_changed.connect(_on_desktop_app_changed)
	frame.resized.connect(_fit_desktop)
	_build_power_overlay()
	_fit_desktop.call_deferred()


func _input(event: InputEvent) -> void:
	if not is_open:
		return

	var lab := get_tree().get_first_node_in_group("lab_check_dialog")
	if lab != null and lab.has_method("is_busy") and bool(lab.is_busy()):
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


# --- Оверлей рабочего стола ПК ---
## Открывает полноэкранный рабочий стол ПК и выключает управление преподавателем.
func open() -> void:
	if is_open:
		return

	var session := get_tree().get_first_node_in_group("game_session")
	var is_pc_result: bool = session != null and bool(session.get("awaiting_pc_result"))
	var lab_dlg := get_tree().get_first_node_in_group("lab_check_dialog")
	var is_lab_review: bool = lab_dlg != null and bool(lab_dlg.get("_review_open"))
	if is_pc_result or is_lab_review:
		pc_powered_on = true
		_pc_booting = false
		var mon := get_tree().get_first_node_in_group("teacher_monitor")
		if mon != null and mon.has_method("set_powered"):
			mon.set_powered(true)

	is_open = true
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_fit_desktop()
	_sync_from_monitor()
	if _power_overlay != null:
		_power_overlay.visible = not pc_powered_on

	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
	if _player != null:
		if _player.has_method("sit_at_desk"):
			_player.sit_at_desk()
		if _player.has_method("set_controls_enabled"):
			_player.set_controls_enabled(false)

	$Root.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property($Root, "modulate:a", 1.0, 0.18)

	if is_pc_result:
		var rs := get_tree().get_first_node_in_group("result_screen")
		if rs != null and rs.has_method("show_result"):
			var res_dict: Dictionary = session.get("pending_result")
			rs.show_result(res_dict, true)

	if UiFx != null:
		UiFx.play_click()

	opened.emit()


## Закрывает рабочий стол ПК и возвращает управление преподавателю.
func close() -> void:
	if not is_open:
		return

	var rs := get_tree().get_first_node_in_group("result_screen")
	if rs != null and rs.has_method("hide_from_pc"):
		rs.hide_from_pc()

	is_open = false
	if UiFx != null:
		UiFx.play_click()

	var tw := create_tween()
	tw.tween_property($Root, "modulate:a", 0.0, 0.14)
	await tw.finished
	if not is_inside_tree():
		return

	visible = false
	var lab_dlg := get_tree().get_first_node_in_group("lab_check_dialog")
	var in_lab: bool = lab_dlg != null and lab_dlg.has_method("is_busy") and bool(lab_dlg.is_busy())
	if not in_lab:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if _player == null:
			_player = get_tree().get_first_node_in_group("player")
		if _player != null:
			if _player.has_method("stand_from_desk"):
				_player.stand_from_desk()
			if _player.has_method("set_controls_enabled"):
				_player.set_controls_enabled(true)

	closed.emit()


# --- Синхронизация с 3D-монитором ---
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
		var lab := get_tree().get_first_node_in_group("lab_check_dialog")
		if lab != null and lab.has_method("is_busy") and bool(lab.is_busy()):
			return
		close()


# --- Оверлей питания ---
func _build_power_overlay() -> void:
	_power_overlay = ColorRect.new()
	_power_overlay.color = Color(0.0, 0.0, 0.0, 1.0)
	_power_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_power_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_power_overlay.visible = not pc_powered_on
	frame.add_child(_power_overlay)

	_win_boot_screen = Win10BootScript.new()
	_win_boot_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_win_boot_screen.visible = false
	_power_overlay.add_child(_win_boot_screen)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_power_overlay.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	center.add_child(vbox)
	_power_vbox = vbox

	_boot_lbl = Label.new()
	_boot_lbl.text = "Компьютер преподавателя выключен"
	_boot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boot_lbl.add_theme_font_size_override("font_size", 18)
	_boot_lbl.add_theme_color_override("font_color", Color(0.85, 0.9, 0.96))
	vbox.add_child(_boot_lbl)

	_power_btn = Button.new()
	_power_btn.text = " Включить ПК"
	var pwr_tex := load("res://assets/ui/icons/power.svg") as Texture2D
	if pwr_tex != null:
		_power_btn.icon = pwr_tex
		_power_btn.expand_icon = true
	_power_btn.custom_minimum_size = Vector2(236.0, 52.0)
	_power_btn.add_theme_font_size_override("font_size", 16)
	UiStyleScript.style_button(
		_power_btn,
		UiStyleScript.FLUENT_ACCENT,
		UiStyleScript.FLUENT_ACCENT_LIGHT,
		Color("#005a9e"),
		Color(1.0, 1.0, 1.0, 0.25),
		Color.WHITE,
		10,
		18.0,
		10.0,
		8
	)
	_power_btn.pressed.connect(_on_power_btn_pressed)
	vbox.add_child(_power_btn)


func _on_power_btn_pressed() -> void:
	if pc_powered_on or _pc_booting:
		return
	_pc_booting = true
	if _power_vbox != null:
		_power_vbox.visible = false
	if _win_boot_screen != null:
		_win_boot_screen.visible = true
	if UiFx != null:
		UiFx.play_click()

	await get_tree().create_timer(2.4, true).timeout
	if not is_inside_tree():
		return
	_pc_booting = false
	pc_powered_on = true
	if _win_boot_screen != null:
		_win_boot_screen.visible = false
	if _power_overlay != null:
		_power_overlay.visible = false
	var monitor := get_tree().get_first_node_in_group("teacher_monitor")
	if monitor != null and monitor.has_method("set_powered"):
		monitor.set_powered(true)
	if UiFx != null:
		UiFx.play_click()
