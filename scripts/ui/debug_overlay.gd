class_name DebugOverlay
extends CanvasLayer

## Отладочная панель (клавиша F3): сид, инварианты I1/I2/I12, Director, ToolService и журнал команд.

var _panel: PanelContainer = null
var _info_lbl: Label = null


func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("debug_overlay")
	visible = false
	_build_ui()


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.name = "DebugPanel"
	_panel.offset_left = 14.0
	_panel.offset_top = 14.0
	_panel.offset_right = 470.0
	_panel.offset_bottom = 410.0
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.03, 0.05, 0.08, 0.90)
	st.border_color = Color(0.32, 0.78, 0.56, 0.85)
	st.set_border_width_all(1)
	st.set_corner_radius_all(6)
	st.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", st)
	add_child(_panel)

	_info_lbl = Label.new()
	_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_lbl.add_theme_font_size_override("font_size", 12)
	_info_lbl.add_theme_color_override("font_color", Color(0.84, 0.98, 0.88))
	_panel.add_child(_info_lbl)


func toggle() -> void:
	visible = not visible
	if visible:
		_refresh()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key_ev := event as InputEventKey
		if key_ev.physical_keycode == KEY_F3:
			toggle()
			get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if visible:
		_refresh()


func _refresh() -> void:
	if _info_lbl == null:
		return
	var session := get_tree().get_first_node_in_group("game_session")
	if session == null:
		_info_lbl.text = "Отладка [F3]: GameSession не найден"
		return

	var ctrl = session.get("controller")
	var sm = session.get("student_manager")
	var dir = session.get("director")
	var ts = session.get("tool_service")

	var seed_val: int = int(session.get("session_seed"))
	var level_val: int = int(session.get("current_level"))
	var phase_val: String = str(ctrl.get("phase")) if ctrl != null else "?"
	var trust_val: int = int(ctrl.get("trust")) if ctrl != null else 70
	var t_left: float = float(session.get("time_left"))

	var i1_ok := true
	var i2_ok := true
	if sm != null:
		var students_arr: Array = sm.get("students")
		for st in students_arr:
			if st == null:
				continue
			var cp: float = float(st.copied)
			var lp: float = float(st.lab_progress)
			var lt: float = float(st.lab_target)
			if cp < -0.0001 or cp > lp + 0.0001 or lp > lt + 0.0001:
				i1_ok = false
			var ev: Array = st.extra_variants
			if ev.size() > 10:
				i2_ok = false
	var i12_ok: bool = trust_val >= 0 and trust_val <= 100

	var lines: Array[String] = [
		"Отладка [F3] · Журнал воспроизведения",
		"Seed: %d  |  Уровень: %d  |  Фаза: %s" % [seed_val, level_val, phase_val],
		"Время: %.1f с  |  Доверие: %d%%" % [t_left, trust_val],
		"Инварианты: I1:%s  I2:%s  I12:%s" % [
			"OK" if i1_ok else "FAIL",
			"OK" if i2_ok else "FAIL",
			"OK" if i12_ok else "FAIL",
		],
	]

	if dir != null:
		var active_ev: Array = dir.call("active_events_list")
		var queued_ev: Array = dir.call("queued_events_list")
		lines.append("События: актив=%s | очередь=%s" % [str(active_ev), str(queued_ev)])

	if ts != null:
		var summary: Dictionary = ts.call("get_state_summary")
		lines.append("Инструменты: wifi_cd=%.0fс glare_cd=%.0fс mirror_cd=%.0fс bluff=%s" % [
			float(summary.get("wifi_cd", 0.0)),
			float(summary.get("glare_cd", 0.0)),
			float(summary.get("mirror_cd", 0.0)),
			"исп" if bool(summary.get("bluff_used", false)) else "готов",
		])

	var log_v = session.get("replay_log")
	if log_v is Array:
		var log_arr: Array = log_v
		lines.append("Команды (%d):" % log_arr.size())
		var start_idx: int = maxi(0, log_arr.size() - 6)
		for idx in range(start_idx, log_arr.size()):
			var entry_v = log_arr[idx]
			if entry_v is Dictionary:
				var entry: Dictionary = entry_v
				lines.append("  %.1fс  %s %s" % [
					float(entry.get("t", 0.0)),
					str(entry.get("cmd", "")),
					str(entry.get("args", {})),
				])

	_info_lbl.text = "\n".join(lines)
