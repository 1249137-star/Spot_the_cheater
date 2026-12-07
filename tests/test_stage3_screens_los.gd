extends SceneTree

## Headless-тесты Этапа 3: отображение экранов строго по FSM (без AI_PLACES),
## честные окна (Microsoft Learn, Консоль) и проверка прямой видимости лучом (Raycast).
## Запуск: Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_stage3_screens_los.gd

const StudentStateScript = preload("res://scripts/students/student_state.gd")

var _failed: int = 0
var _passed: int = 0


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		push_error("[FAIL] %s" % label)


func _initialize() -> void:
	var game_packed := load("res://scenes/game/game.tscn") as PackedScene
	_check(game_packed != null, "Загружена сцена res://scenes/game/game.tscn")
	if game_packed == null:
		quit(1)
		return

	var game_root: Node = game_packed.instantiate()
	root.add_child(game_root)
	await process_frame
	await physics_frame
	await physics_frame

	await _test_fsm_screens_and_benign(game_root)
	await _test_raycast_line_of_sight(game_root)

	game_root.queue_free()
	await process_frame
	print("[Итого Этап 3] Пройдено: %d, Провалено: %d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_fsm_screens_and_benign(game_root: Node) -> void:
	var session := game_root.find_child("GameSession", true, false)
	var sim := game_root.find_child("StudentScreensSim", true, false)
	var overlay := game_root.find_child("CCTVOverlay", true, false)
	_check(session != null and sim != null and overlay != null, "Найдены GameSession, StudentScreensSim и CCTVOverlay")
	if session == null or sim == null or overlay == null:
		return

	session.set("lesson_started", true)
	session.set("lab_published", true)
	sim.call("set_powered_on", true)

	var sm = session.get("student_manager")
	var st_t3 = sm.call("by_place", "T3")
	var st_c2 = sm.call("by_place", "C2")
	_check(st_t3 != null and st_c2 != null, "Получены состояния студентов T3 и C2")
	if st_t3 == null or st_c2 == null:
		return

	# 1. Статический список AI_PLACES больше не решает, кто списывает.
	st_t3.set("state", StudentStateScript.State.WORK)
	st_t3.set("copied", 0.0)
	_check(not bool(sim.call("is_ai_cheater", "T3")), "T3 в State.WORK без copied не помечается читером (нет AI_PLACES)")

	# 2. Честные окна Microsoft Learn и Консоль работают и скрываются при переходе к списыванию.
	var scr_map: Dictionary = sim.get("_screen_by_place")
	var c2_entry: Dictionary = scr_map.get("C2", {})
	var c2_ovs: Dictionary = c2_entry.get("overlays", {})
	c2_entry["in_ide"] = true
	c2_entry["boot_stage"] = 3
	st_c2.set("state", StudentStateScript.State.WORK)
	st_c2.set("copied", 0.0)

	sim.call("set_benign_window", "C2", "docs", 8.0)
	var docs_ov := c2_ovs.get("docs") as Control
	var con_ov := c2_ovs.get("console") as Control
	var gpt_ov := c2_ovs.get("gpt") as Control
	_check(docs_ov != null and docs_ov.visible, "Оверлей Microsoft Learn (docs) отображается у честного ученика C2")

	# Скриншот честного ученика с окном документации создаёт невалидную запись без доказательства.
	var pc_desk: Node = overlay.get("desktop") as Node
	var ev_store = session.get("evidence_store")
	if pc_desk != null and ev_store != null:
		var proofs_before: int = int(ev_store.call("count_for", "C2"))
		pc_desk.call("_on_veyon_screenshot_to_gpt", "C2", str(st_c2.name), sim.call("get_screen_texture", "C2"))
		var proofs_after: int = int(ev_store.call("count_for", "C2"))
		_check(proofs_after == proofs_before and not bool(ev_store.call("has_proof", "C2")), "Скриншот окна Microsoft Learn у честного ученика не создаёт валидную улику")

	sim.call("set_benign_window", "C2", "console", 8.0)
	_check(con_ov != null and con_ov.visible and not docs_ov.visible, "Переключение на консоль отладки скрывает документацию и открывает терминал")

	# Переход в CHEAT_GPT должен автоматически спрятать честные окна и показать ChatGPT.
	if not (st_c2.methods as Array).has("gpt"):
		(st_c2.methods as Array).append("gpt")
	st_c2.call("start_cheat", "gpt")
	sim.call("_process", 0.05)
	_check(gpt_ov != null and gpt_ov.visible and not con_ov.visible and not docs_ov.visible, "При старте CHEAT_GPT честные окна автоматически скрываются и показывается ChatGPT")
	_check(bool(sim.call("is_ai_cheater", "C2")), "is_ai_cheater(C2) возвращает true только по живому состоянию FSM")


func _test_raycast_line_of_sight(game_root: Node) -> void:
	var sm := game_root.find_child("StudentManager", true, false)
	_check(sm != null and sm.has_method("_has_line_of_sight"), "StudentManager содержит метод проверки видимости _has_line_of_sight")
	if sm == null:
		return

	var desks: Dictionary = sm.get("_desk_positions")
	var target_c2: Vector3 = desks.get("C2", Vector3.ZERO)
	_check(target_c2 != Vector3.ZERO, "Собраны 3D-координаты парты C2")
	if target_c2 == Vector3.ZERO:
		return

	# Свободный обзор с расстояния 1.4 м перед партой C2 (на уровне глаз 1.55 м).
	var origin_clear: Vector3 = target_c2 + Vector3(0.0, 1.10, 1.40)
	var clear_ok: bool = bool(sm.call("_has_line_of_sight", origin_clear, target_c2, "C2"))
	_check(clear_ok, "При отсутствии препятствий луч видимости до C2 свободен")

	# Ставим сплошной коллайдер-стену ровно между точкой наблюдения и партой C2.
	var wall := StaticBody3D.new()
	wall.name = "TestLosBlockingWall"
	var col_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 3.0, 0.35)
	col_shape.shape = box
	wall.add_child(col_shape)
	game_root.add_child(wall)
	wall.global_position = origin_clear.lerp(target_c2 + Vector3(0.0, 0.35, 0.0), 0.5)

	await physics_frame
	await physics_frame
	var blocked_ok: bool = bool(sm.call("_has_line_of_sight", origin_clear, target_c2, "C2"))
	_check(not blocked_ok, "При наличии стены-препятствия луч видимости блокируется (ученик не видит сквозь стену)")
	wall.queue_free()
