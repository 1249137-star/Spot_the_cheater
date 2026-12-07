extends SceneTree

## Headless-тесты фундамента Этапа 0 (SimClock, RngService, SessionController, ConfigLoader, SaveService).
## Запуск: Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_foundation.gd

const SimClockScript = preload("res://scripts/core/sim_clock.gd")
const RngServiceScript = preload("res://scripts/core/rng_service.gd")
const ConfigLoaderScript = preload("res://scripts/core/config_loader.gd")
const SessionControllerScript = preload("res://scripts/core/session_controller.gd")
const SaveServiceScript = preload("res://scripts/core/save_service.gd")
const StudentRegistry = preload("res://scripts/students/student_registry.gd")
const StudentStateScript = preload("res://scripts/students/student_state.gd")

var _failed: int = 0
var _passed: int = 0


func _initialize() -> void:
	_test_sim_clock()
	_test_session_controller()
	_test_rng_determinism()
	_test_config_loader()
	_test_save_service()

	print("[Итого] Пройдено: %d, Провалено: %d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		push_error("[FAIL] %s" % label)


func _test_sim_clock() -> void:
	var clock = SimClockScript.new()
	clock.set_paused(true)
	_check(is_zero_approx(clock.step(1.0)), "SimClock: пауза обнуляет шаг времени (I10)")
	_check(is_zero_approx(clock.elapsed), "SimClock: elapsed не растёт на паузе")

	clock.set_paused(false)
	clock.set_time_scale(2.0)
	var dt: float = clock.step(0.5)
	_check(is_equal_approx(dt, 1.0) and is_equal_approx(clock.elapsed, 1.0), "SimClock: time_scale масштабирует шаг")


func _test_session_controller() -> void:
	var ctrl = SessionControllerScript.new(10)
	_check(ctrl.phase == SessionControllerScript.PHASE_MENU, "SessionController: старт в фазе Menu")
	_check(not ctrl.transition_to(SessionControllerScript.PHASE_PLAYING), "SessionController: запрещённый переход Menu -> Playing отклонён")
	_check(ctrl.phase == SessionControllerScript.PHASE_MENU, "SessionController: фаза осталась Menu после отказа")

	ctrl.start_playing(100.0)
	_check(ctrl.phase == SessionControllerScript.PHASE_PLAYING and is_equal_approx(ctrl.time_left, 100.0), "SessionController: старт игры переводит в Playing")

	ctrl.set_paused(true)
	var paused_dt: float = ctrl.step(5.0)
	_check(ctrl.phase == SessionControllerScript.PHASE_PAUSED and is_zero_approx(paused_dt) and is_equal_approx(ctrl.time_left, 100.0), "SessionController: пауза замораживает time_left (I10)")

	ctrl.set_paused(false)
	ctrl.step(5.0)
	_check(ctrl.phase == SessionControllerScript.PHASE_PLAYING and is_equal_approx(ctrl.time_left, 95.0), "SessionController: снятие паузы продолжает отсчёт")

	ctrl.step(95.0, false)
	_check(ctrl.phase == SessionControllerScript.PHASE_RESULT, "SessionController: обнуление времени завершает пару в Result")
	_check(not ctrl.transition_to(SessionControllerScript.PHASE_PLAYING), "SessionController: из Result нельзя сразу вернуться в Playing (I9)")

	ctrl.change_trust(999)
	_check(ctrl.trust == 10, "SessionController: доверие ограничено сверху 10 (I12)")
	ctrl.change_trust(-999)
	_check(ctrl.trust == 1, "SessionController: доверие ограничено снизу 1 (I12)")
	var res_low := ctrl.build_result()
	_check(not bool(res_low.get("win", true)) and str(res_low.get("lose_reason", "")) == "low_trust", "SessionController: при trust == 1 поражение (low_trust)")
	ctrl.trust = 5
	var res_mid := ctrl.build_result()
	_check(not bool(res_mid.get("win", true)) and str(res_mid.get("lose_reason", "")) == "low_trust_end", "SessionController: при trust <= 5 нет победы")
	ctrl.trust = 6
	var res_ok := ctrl.build_result()
	_check(bool(res_ok.get("win", false)), "SessionController: при trust > 5 и без списавших - победа")


func _test_rng_determinism() -> void:
	var snap_a := _run_students_sim(42)
	var snap_b := _run_students_sim(42)
	_check(snap_a == snap_b and snap_a.size() == 15, "RngService + StudentState: прогон с seed=42 полностью детерминирован (I11)")


func _run_students_sim(seed_val: int) -> Array:
	var rng = RngServiceScript.new(seed_val)
	var students: Array = []
	for data in StudentRegistry.all():
		var s_rng: RandomNumberGenerator = rng.stream("student_" + str(data.get("place", "")))
		students.append(StudentStateScript.new(data, s_rng))

	var ctx := {
		"teacher_at_pc": true,
		"teacher_distance": 5.0,
		"teacher_looking": false,
		"time_left": 400.0,
	}
	for step_idx in range(200):
		ctx["time_left"] = 400.0 - float(step_idx) * 0.25
		for st in students:
			st.tick(0.25, ctx)

	var out: Array = []
	for st in students:
		out.append({
			"place": st.place,
			"state": st.state,
			"progress": snappedf(st.lab_progress, 0.0001),
			"copied": snappedf(st.copied, 0.0001),
		})
	return out


func _test_config_loader() -> void:
	ConfigLoaderScript.clear_cache()
	var bal: Dictionary = ConfigLoaderScript.load_balance()
	var methods: Dictionary = ConfigLoaderScript.load_methods()
	var sanctions: Dictionary = ConfigLoaderScript.load_sanctions()

	_check(is_equal_approx(float(bal.get("session_duration_seconds", 0.0)), 300.0), "ConfigLoader: загружен balance.json (300 с)")
	_check(methods.has("gpt") and methods.has("google") and methods.has("classroom") and methods.has("phone"), "ConfigLoader: загружен methods.json")
	_check(sanctions.size() == 6 and sanctions.has("extra_variant"), "ConfigLoader: загружен sanctions.json")


func _test_save_service() -> void:
	var path := "user://test_save_foundation.json"
	var bak_path := path + ".bak"
	_remove_user_file(path)
	_remove_user_file(bak_path)

	var data: Dictionary = SaveServiceScript.load_data(path)
	_check(bool(SaveServiceScript.get_setting(data, "tutorial_enabled", false)), "SaveService: tutorial_enabled по умолчанию true")
	_check(SaveServiceScript.save_data(data, path), "SaveService: первое сохранение успешно")

	var updated: Dictionary = SaveServiceScript.set_setting(data, "tutorial_enabled", false)
	_check(SaveServiceScript.save_data(updated, path), "SaveService: второе сохранение (создаёт .bak) успешно")

	var loaded: Dictionary = SaveServiceScript.load_data(path)
	_check(not bool(SaveServiceScript.get_setting(loaded, "tutorial_enabled", true)), "SaveService: обновлённая настройка прочитана")

	# Портим основной файл и проверяем откат к .bak
	var broken := FileAccess.open(path, FileAccess.WRITE)
	if broken != null:
		broken.store_string("{broken json")
		broken.close()

	var recovered: Dictionary = SaveServiceScript.load_data(path)
	_check(bool(SaveServiceScript.get_setting(recovered, "tutorial_enabled", false)), "SaveService: восстановление из .bak при битом файле")

	_remove_user_file(path)
	_remove_user_file(bak_path)


func _remove_user_file(user_path: String) -> void:
	if FileAccess.file_exists(user_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(user_path))
