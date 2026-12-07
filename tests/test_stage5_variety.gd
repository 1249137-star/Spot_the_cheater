extends SceneTree

## Автотесты Этапа 5: уровни, особенности, социальное списывание, ToolService, Director, UI и F3-отладка.

const ConfigLoaderScript := preload("res://scripts/core/config_loader.gd")
const StudentRegistryScript := preload("res://scripts/students/student_registry.gd")
const StudentStateScript := preload("res://scripts/students/student_state.gd")
const StudentManagerScript := preload("res://scripts/students/student_manager.gd")
const ToolServiceScript := preload("res://scripts/core/tool_service.gd")
const DirectorScript := preload("res://scripts/core/director.gd")

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	call_deferred("_run")


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[OK] ", label)
	else:
		_failed += 1
		push_error("[FAIL] " + label)


func _find_with_method(node: Node, method_name: String) -> Node:
	if node == null:
		return null
	if node.has_method(method_name):
		return node
	for child in node.get_children():
		var found: Node = _find_with_method(child, method_name)
		if found != null:
			return found
	return null


func _run() -> void:
	_test_configs_and_quirks()
	_test_tool_service()
	_test_director()
	_test_social_cheating()
	await _test_scene_integration()

	print("=== stage5_variety: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_configs_and_quirks() -> void:
	var levels: Array = ConfigLoaderScript.load_levels()
	_check(levels.size() == 1, "levels.json содержит ровно 1 базовый уровень")
	if not levels.is_empty():
		var l1: Dictionary = levels[0]
		_check(
			int(l1.get("level", 0)) == 1
			and not bool(l1.get("events_enabled", true))
			and (l1.get("tools", []) as Array).is_empty()
			and not bool(l1.get("social_cheating", true)),
			"Базовый уровень упрощён: без событий, инструментов и социального списывания"
		)

	var bal: Dictionary = ConfigLoaderScript.load_balance()
	var presets: Dictionary = bal.get("presets", {})
	var calm: Dictionary = presets.get("calm", {})
	var normal: Dictionary = presets.get("normal", {})
	var hard: Dictionary = presets.get("hard", {})
	_check(
		int(calm.get("cheaters_count", 0)) == 4 and int(calm.get("max_concurrent_cheaters", 0)) == 2
		and int(normal.get("cheaters_count", 0)) == 6 and int(normal.get("max_concurrent_cheaters", 0)) == 2
		and int(hard.get("cheaters_count", 0)) == 9 and int(hard.get("max_concurrent_cheaters", 0)) == 3,
		"balance.json содержит 3 пресета сложности calm/normal/hard (4/6/9 читеров)"
	)

	var events_cfg: Dictionary = ConfigLoaderScript.load_events()
	_check(
		events_cfg.has("deans_check")
		and events_cfg.has("network_outage")
		and events_cfg.has("teacher_call")
		and events_cfg.has("checkpoint"),
		"events.json содержит все 4 события Director"
	)

	var all_students: Array[Dictionary] = StudentRegistryScript.all()
	var quirks_ok: bool = all_students.size() == 15
	for st_d in all_students:
		if str(st_d.get("quirk", "")).strip_edges().is_empty():
			quirks_ok = false
			break
	_check(quirks_ok, "у всех 15 учеников заданы непустые особенности (quirk)")

	if not all_students.is_empty():
		var sample_d: Dictionary = all_students[0]
		var sample_st := StudentStateScript.new(sample_d)
		_check(sample_st.quirk == str(sample_d.get("quirk", "")), "StudentState сохраняет quirk из реестра")


func _test_tool_service() -> void:
	var c1 := StudentStateScript.new({"place": "C1", "name": "Полина Г.", "risk": 2, "skill": 3, "methods": ["google"]})
	var c2 := StudentStateScript.new({"place": "C2", "name": "Тимур А.", "risk": 3, "skill": 4, "methods": ["gpt"]})
	var c3 := StudentStateScript.new({"place": "C3", "name": "Даша Ф.", "risk": 4, "skill": 2, "methods": ["phone"]})
	var r1 := StudentStateScript.new({"place": "R1", "name": "Соня Л.", "risk": 3, "skill": 2, "methods": ["phone"]})

	c2.set_state(StudentStateScript.State.CHEAT_GPT, 12.0)
	c2.lab_progress = 15.0
	c2.copied = 12.0
	r1.set_state(StudentStateScript.State.CHEAT_PHONE, 15.0)
	r1.lab_progress = 8.0
	r1.copied = 5.0

	var base_honest: float = c1.honest_rate()
	var ts := ToolServiceScript.new(42, ["wifi_off", "strict_glare", "bluff", "mirror"])

	var wifi_res: Dictionary = ts.use_tool("wifi_off", [c1, c2, c3, r1])
	_check(bool(wifi_res.get("ok", false)) and int(wifi_res.get("trust_delta", 0)) == -8, "wifi_off срабатывает и стоит -8 доверия")
	_check(int(c2.state) == StudentStateScript.State.WORK and absf(c2.copied - 12.0) < 0.01, "wifi_off прерывает GPT, сохраняя copied")
	_check(int(r1.state) == StudentStateScript.State.CHEAT_PHONE, "wifi_off не прерывает списывание с телефона")
	_check(c1.wifi_blocked and c1.honest_rate() < base_honest, "wifi_off замедляет честный прогресс")
	_check(ts.is_wifi_down() and ts.get_cooldown("wifi_off") >= 149.0, "wifi_off активен 20 с и на КД 150 с")

	ts.tick(20.5, [c1, c2, c3, r1])
	_check(not ts.is_wifi_down() and not c1.wifi_blocked, "после 20 с блокировка Wi-Fi снимается")
	var wifi_again: Dictionary = ts.use_tool("wifi_off", [c1, c2, c3, r1])
	_check(not bool(wifi_again.get("ok", true)), "повторный wifi_off на перезарядке отклонён")

	c2.set_state(StudentStateScript.State.CHEAT_GPT, 10.0)
	var glare_res: Dictionary = ts.use_tool("strict_glare", [c1, c2, c3, r1], c2)
	_check(bool(glare_res.get("ok", false)) and int(c2.state) == StudentStateScript.State.HIDE, "strict_glare прячет цель C2")
	_check(c2.risk_cooldown >= 25.0 and c1.temp_risk_bonus == 1 and c3.temp_risk_bonus == 1, "strict_glare даёт КД цели и +риск соседям C1/C3")

	c1.set_state(StudentStateScript.State.WORK)
	c2.set_state(StudentStateScript.State.WORK)
	c3.set_state(StudentStateScript.State.WORK)
	r1.set_state(StudentStateScript.State.WORK)
	var false_bluff: Dictionary = ts.use_tool("bluff", [c1, c2, c3, r1])
	_check(bool(false_bluff.get("ok", false)) and bool(false_bluff.get("false_bluff", false)) and int(false_bluff.get("trust_delta", 0)) == -10, "ложный блеф без читеров стоит -10 доверия")
	var second_bluff: Dictionary = ts.use_tool("bluff", [c1, c2, c3, r1])
	_check(not bool(second_bluff.get("ok", true)), "повторный блеф за одну пару запрещён")

	var ts2 := ToolServiceScript.new(7, ["wifi_off", "strict_glare", "bluff", "mirror"])
	var l2 := StudentStateScript.new({"place": "L2", "name": "Дима С.", "risk": 3, "methods": ["google"]})
	l2.set_state(StudentStateScript.State.CHEAT_SEARCH, 8.0)
	var hit_bluff: Dictionary = ts2.use_tool("bluff", [c1, l2])
	_check(bool(hit_bluff.get("ok", false)) and not bool(hit_bluff.get("false_bluff", true)) and int(hit_bluff.get("trust_delta", -1)) == 0, "блеф при наличии читера без штрафа доверия")
	_check(int(l2.state) == StudentStateScript.State.HIDE, "блеф спугнул читера с risk < 4")

	var mir_res: Dictionary = ts2.use_tool("mirror", [c1])
	_check(bool(mir_res.get("ok", false)) and ts2.is_mirror_active() and ts2.get_cooldown("mirror") >= 59.0, "mirror активируется на 5 с с КД 60 с")
	ts2.tick(5.5, [c1])
	_check(not ts2.is_mirror_active(), "через 5 с карманное зеркало выключается")


func _test_director() -> void:
	var lvl_ev: Dictionary = {"level": 1, "events_enabled": true}
	var dir := DirectorScript.new(15, lvl_ev)

	var tr1: Dictionary = dir.trigger_event("network_outage")
	var tr2: Dictionary = dir.trigger_event("deans_check")
	_check(bool(tr1.get("started", false)) and dir.is_network_outage(), "network_outage запускается сразу")
	_check(not bool(tr2.get("started", true)) and bool(tr2.get("queued", false)) and not dir.is_event_active("deans_check"), "второе тяжёлое событие deans_check становится в очередь")

	var step1: Dictionary = dir.tick(20.5, {"teacher_busy": false, "teacher_busy_ui": false, "time_left": 200.0})
	var ended1: Array = step1.get("ended", [])
	var started1: Array = step1.get("started", [])
	_check(ended1.size() == 1 and str((ended1[0] as Dictionary).get("id", "")) == "network_outage", "по истечении 20 с сбой сети завершается")
	_check(started1.has("deans_check") and dir.is_event_active("deans_check"), "после завершения тяжёлого события из очереди стартует deans_check")

	dir.tick(16.0, {"teacher_busy": true, "teacher_busy_ui": false, "time_left": 180.0})
	var step2: Dictionary = dir.tick(10.0, {"teacher_busy": false, "teacher_busy_ui": false, "time_left": 170.0})
	var ended2: Array = step2.get("ended", [])
	var dean_pen_ok := false
	for ev_v in ended2:
		if ev_v is Dictionary and str((ev_v as Dictionary).get("id", "")) == "deans_check":
			dean_pen_ok = int((ev_v as Dictionary).get("trust_delta", 0)) == -5
	_check(dean_pen_ok, "проверка деканата при сидении за ПК > 50% времени даёт -5 доверия")

	dir.reset(15, lvl_ev)
	dir.trigger_event("deans_check")
	var step_walk: Dictionary = dir.tick(25.5, {"teacher_busy": false, "teacher_busy_ui": false, "time_left": 150.0})
	var dean_bonus_ok := false
	for ev_v in step_walk.get("ended", []):
		if ev_v is Dictionary and str((ev_v as Dictionary).get("id", "")) == "deans_check":
			dean_bonus_ok = int((ev_v as Dictionary).get("trust_delta", 0)) == 5
	_check(dean_bonus_ok, "проверка деканата при работе в аудитории даёт +5 доверия")

	dir.trigger_event("teacher_call")
	_check(dir.is_teacher_call_active() and dir.dismiss_teacher_call() and not dir.is_teacher_call_active(), "звонок преподавателю активируется и сбрасывается")

	dir.trigger_event("checkpoint")
	_check(dir.get_checkpoint_risk_bonus() > 0, "событие checkpoint повышает риск")


func _test_social_cheating() -> void:
	var sm := StudentManagerScript.new()
	sm.setup()
	var nbs: Array[String] = sm.get_neighbor_places("R2")
	_check(nbs.has("R1") and nbs.has("R3"), "соседями R2 по ряду определяются R1 и R3")

	var donor = sm.by_place("R2")
	var recv = sm.by_place("R1")
	donor.lab_progress = 60.0
	recv.lab_progress = 20.0
	recv.copied = 0.0
	var ok_wh: bool = sm.trigger_social_whisper(donor, recv)
	_check(ok_wh and donor.whisper_partner == "R1" and recv.whisper_partner == "R2", "социальное перешептывание связывает соседей R2 и R1")
	_check(absf(recv.lab_progress - 24.0) < 0.01 and absf(recv.copied - 4.0) < 0.01, "получатель получает +4% к прогрессу и +4% copied")
	_check(donor.check_invariants() and recv.check_invariants(), "социальное списывание сохраняет инвариант I1")
	sm.free()


func _test_scene_integration() -> void:
	await process_frame
	var game_scene := load("res://scenes/game/game.tscn") as PackedScene
	var game_root: Node = game_scene.instantiate()
	root.add_child(game_root)
	await process_frame
	await process_frame

	var session: Node = get_first_node_in_group("game_session")
	var tools_hud: Node = get_first_node_in_group("tools_hud")
	var dbg: Node = get_first_node_in_group("debug_overlay")
	var ny: Node = game_root.find_child("NewYearDecor", true, false)

	_check(session != null and session.get("student_manager") != null, "в GameSession создан student_manager")
	_check(tools_hud == null and dbg != null and ny != null, "ToolsHud отключён, на сцене найдены DebugOverlay и NewYearDecor")

	if session != null:
		session.set("lesson_started", true)
		session.set("finished", false)
		session.set("lab_published", true)
		session.call("_apply_difficulty_preset", "hard")
		var sm: Node = session.get("student_manager")
		var max_conc: int = int(sm.get("_max_concurrent_cheaters")) if sm != null else 0
		var cheaters_assigned: int = 0
		if sm != null:
			for st in sm.get("students"):
				if not (st.methods as Array).is_empty():
					cheaters_assigned += 1
		_check(max_conc == 3 and cheaters_assigned == 9, "Пресет сложности hard задаёт 9 читеров и max_concurrent_cheaters = 3")

	if ny != null:
		ny.call("set_enabled", true)
		await process_frame
		_check(bool(ny.get("enabled")), "NewYearDecor включается через set_enabled(true)")
		ny.call("set_enabled", false)
		await process_frame
		_check(not bool(ny.get("enabled")), "NewYearDecor выключается через set_enabled(false)")

	if dbg != null:
		dbg.call("toggle")
		var dbg_vis: bool = bool(dbg.get("visible"))
		var lbl: Label = dbg.get("_info_lbl")
		var txt: String = lbl.text if lbl != null else ""
		_check(dbg_vis and txt.contains("Seed:") and txt.contains("I1:OK"), "DebugOverlay по toggle отображает Seed и проверку инварианта I1")
		dbg.call("toggle")
		_check(not bool(dbg.get("visible")), "повторный toggle скрывает DebugOverlay")

	game_root.queue_free()
	await process_frame
