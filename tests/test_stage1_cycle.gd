extends SceneTree

## Headless-тесты Этапа 1: казуальный баланс, окно 15 с (I7), лимит 2 читеров, анти-спам, победа и поражение.
## Запуск: Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_stage1_cycle.gd

const SessionControllerScript = preload("res://scripts/core/session_controller.gd")
const StudentManagerScript = preload("res://scripts/students/student_manager.gd")
const StudentRegistry = preload("res://scripts/students/student_registry.gd")
const StudentStateScript = preload("res://scripts/students/student_state.gd")
const RngServiceScript = preload("res://scripts/core/rng_service.gd")
const ConfigLoaderScript = preload("res://scripts/core/config_loader.gd")
const SaveServiceScript = preload("res://scripts/core/save_service.gd")

var _failed: int = 0
var _passed: int = 0


func _initialize() -> void:
	_test_reaction_window_i7()
	_test_casual_pace_and_no_spam()
	_test_invariants_i1_i2()
	_test_win_loss_and_resolving()
	_test_tutorial_json()
	_test_tutorial_setting_toggle()

	print("[Итого Этап 1] Пройдено: %d, Провалено: %d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		push_error("[FAIL] %s" % label)


func _test_reaction_window_i7() -> void:
	# Ученик уже сделал 80%, открывает Classroom (+25%) и набирает 100%,
	# но из-за I7 не должен сдавать раньше 15 с видимого списывания.
	var st = StudentStateScript.new({
		"place": "L4",
		"name": "Артём Ж.",
		"skill": 2,
		"diligence": 1,
		"risk": 4,
		"attention": 1,
		"methods": ["classroom"],
	})
	st.lab_progress = 80.0
	st.start_cheat("classroom")

	var ctx := {"teacher_at_pc": true, "teacher_distance": 6.0, "teacher_looking": false, "time_left": 250.0}
	var submitted_early := false
	for _i in range(28): # 28 * 0.5 = 14.0 с
		st.tick(0.5, ctx)
		if st.state == StudentStateScript.State.SUBMIT or st.state == StudentStateScript.State.DONE:
			submitted_early = true

	_check(not submitted_early and is_equal_approx(st.lab_progress, 100.0), "I7: при 100% от Classroom сдача не стартует до 15 с")

	# Доберём ещё 1.5 с (всего 15.5 с) -> должен войти в SUBMIT.
	for _i in range(3):
		st.tick(0.5, ctx)
	_check(st.state == StudentStateScript.State.SUBMIT, "I7: после 15 с видимого списывания ученик начинает сдачу")


func _test_casual_pace_and_no_spam() -> void:
	var rng = RngServiceScript.new(1)
	var manager = StudentManagerScript.new()
	manager.setup(rng)

	# 1. Первые 15 с разогрева (grace_period) никто не начинает списывать.
	var grace_cheats := 0
	for _i in range(30): # 15.0 с
		manager.tick(0.5, {"time_left": 290.0})
		for st in manager.students:
			if st.is_cheating():
				grace_cheats += 1
	_check(grace_cheats == 0, "Баланс: первые 15 с разогрева никто не списывает")

	# 2. В следующие 60 с одновременно списывают максимум 2, и нет спама из 20+ попыток.
	var max_concurrent := 0
	for _i in range(120): # 60.0 с
		manager.tick(0.5, {"time_left": 250.0})
		var active_now := 0
		for st in manager.students:
			if st.is_cheating():
				active_now += 1
		max_concurrent = maxi(max_concurrent, active_now)

	var total_attempts := 0
	for st in manager.students:
		total_attempts += st.cheat_attempts

	_check(max_concurrent <= 2, "Баланс: одновременно списывает не более 2 учеников (было %d)" % max_concurrent)
	_check(total_attempts > 0 and total_attempts <= 8, "Анти-спам: попыток за 75 с разумное число (%d)" % total_attempts)
	manager.free()


func _test_invariants_i1_i2() -> void:
	var rng = RngServiceScript.new(123)
	var students: Array = []
	for data in StudentRegistry.all():
		students.append(StudentStateScript.new(data, rng.stream("student_" + str(data["place"]))))

	var ctx := {"teacher_at_pc": true, "teacher_distance": 6.0, "teacher_looking": false, "time_left": 300.0}
	var all_ok := true
	for step_idx in range(400): # 200 с симуляции
		ctx["time_left"] = 300.0 - float(step_idx) * 0.5
		for st in students:
			st.tick(0.5, ctx)
			if not st.check_invariants():
				all_ok = false
	_check(all_ok, "I1: инвариант 0 <= copied <= lab_progress <= lab_target держится у всех 15 учеников")

	var test_st = StudentStateScript.new({"place": "T1", "name": "Аня К."})
	for idx in range(15):
		test_st.apply_extra_variant(str(idx + 10))
	_check(test_st.extra_variants.size() == 10 and test_st.check_invariants(), "I2: лимит +10 доп. вариантов не превышается")


func _test_win_loss_and_resolving() -> void:
	var win_ctrl = SessionControllerScript.new(1)
	win_ctrl.start_playing(10.0)
	win_ctrl.step(10.0, true) # звонок при активной сдаче -> Resolving 4.0 с
	_check(win_ctrl.phase == SessionControllerScript.PHASE_RESOLVING, "Resolving: звонок при активной сдаче ждёт окно 4.0 с")
	win_ctrl.step(4.0, false)
	var win_res: Dictionary = win_ctrl.build_result()
	_check(win_ctrl.phase == SessionControllerScript.PHASE_RESULT and bool(win_res["win"]), "Победа: по истечении Resolving без списаний win=true")

	var loss_ctrl = SessionControllerScript.new(2)
	loss_ctrl.start_playing(300.0)
	loss_ctrl.register_cheat_submit("R2", "gpt", 0.0)
	var loss_res: Dictionary = loss_ctrl.build_result()
	_check(loss_ctrl.phase == SessionControllerScript.PHASE_RESULT and not bool(loss_res["win"]) and loss_res["culprit_place"] == "R2", "Поражение: сдача списанного сразу переводит в Result с виновником")


func _test_tutorial_json() -> void:
	var data: Dictionary = ConfigLoaderScript.load_json("res://data/tutorial.json", {})
	var slides: Array = data.get("slides", [])
	_check(slides.size() == 8, "Tutorial: в tutorial.json 8 слайдов")


func _test_tutorial_setting_toggle() -> void:
	var path := "user://test_stage1_tut.json"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var d: Dictionary = SaveServiceScript.load_data(path)
	d = SaveServiceScript.set_setting(d, "tutorial_enabled", false)
	SaveServiceScript.save_data(d, path)
	var reloaded: Dictionary = SaveServiceScript.load_data(path)
	_check(not bool(SaveServiceScript.get_setting(reloaded, "tutorial_enabled", true)), "SaveService: настройка сохраняется")
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if FileAccess.file_exists(path + ".bak"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + ".bak"))
