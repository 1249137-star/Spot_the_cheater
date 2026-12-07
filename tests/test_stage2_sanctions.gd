extends SceneTree

## Headless-тесты Этапа 2: валидность улик, SanctionService (условия, кулдауны, лимиты, доверие) и влияние доверия.
## Запуск: Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_stage2_sanctions.gd

const EvidenceStoreScript = preload("res://scripts/core/evidence_store.gd")
const SanctionServiceScript = preload("res://scripts/core/sanction_service.gd")
const SessionControllerScript = preload("res://scripts/core/session_controller.gd")
const StudentStateScript = preload("res://scripts/students/student_state.gd")

var _failed: int = 0
var _passed: int = 0


func _initialize() -> void:
	_test_evidence_validity()
	_test_sanction_service_rules()
	_test_trust_bounds_and_behavior()

	print("[Итого Этап 2] Пройдено: %d, Провалено: %d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		push_error("[FAIL] %s" % label)


func _test_evidence_validity() -> void:
	var store = EvidenceStoreScript.new()
	store.add("C2", "clean", 200.0, null, "Ученик работал сам", "screenshot", false)
	_check(store.entries.size() == 1, "Невалидная запись сохраняется в истории журнала")
	_check(store.count_for("C2") == 0 and not store.has_proof("C2"), "Невалидная улика не даёт доказательства (count=0)")
	_check(store.count_for("C2", false) == 1, "Невалидная улика видна при подсчёте с учётом пустышек")

	store.add("C2", "gpt", 190.0, null, "Найден ChatGPT", "screenshot", true)
	_check(store.count_for("C2") == 1 and store.has_proof("C2"), "Валидная улика даёт доказательство (count=1)")
	store.free()


func _test_sanction_service_rules() -> void:
	var svc = SanctionServiceScript.new()

	var clean_st = StudentStateScript.new({
		"place": "C1", "name": "Тест Чистый", "skill": 3, "diligence": 3, "risk": 2, "attention": 3,
		"methods": ["gpt"],
	})
	var r_false: Dictionary = svc.apply(clean_st, "warning")
	_check(bool(r_false.get("ok")) and not bool(r_false.get("valid_hit")) and int(r_false.get("trust_delta")) < 0, "Ложное замечание чистому ученику снижает доверие")
	_check(svc.cooldown_left("C1", "warning") > 0.0, "После замечания включается кулдаун на ученика")

	var r_cd: Dictionary = svc.apply(clean_st, "warning")
	_check(not bool(r_cd.get("ok")) and "Перезарядка" in str(r_cd.get("reason", "")), "Повторная санкция на кулдауне отклоняется с текстом причины")

	svc.tick(25.0)
	_check(is_zero_approx(svc.cooldown_left("C1", "warning")), "tick() сбрасывает истекший кулдаун санкции")

	var r_no_proof: Dictionary = svc.apply(clean_st, "return_to_work", {"has_proof": false})
	_check(not bool(r_no_proof.get("ok")) and "доказательство" in str(r_no_proof.get("reason", "")), "Вернуть к работе без доказательства нельзя")

	clean_st.lab_progress = 60.0
	clean_st.copied = 40.0
	var r_warn_hit: Dictionary = svc.apply(clean_st, "warning")
	_check(bool(r_warn_hit.get("ok")) and bool(r_warn_hit.get("valid_hit")) and int(r_warn_hit.get("trust_delta")) > 0 and is_equal_approx(clean_st.copied, 30.0), "Замечание нарушителю снижает списанное на 25% и даёт доверие")

	var r_ret: Dictionary = svc.apply(clean_st, "return_to_work", {"has_proof": true})
	_check(bool(r_ret.get("ok")) and is_zero_approx(clean_st.copied) and is_equal_approx(clean_st.lab_progress, 30.0), "Вернуть к работе сбрасывает списанное и оставляет честный прогресс")

	var ph_st = StudentStateScript.new({
		"place": "L4", "name": "С телефоном", "skill": 2, "diligence": 2, "risk": 4, "attention": 2,
		"methods": ["phone"], "phones_hidden": 1,
	})
	ph_st.copied = 25.0
	ph_st.lab_progress = 50.0
	var r_search_hit: Dictionary = svc.apply(ph_st, "search_desk")
	_check(bool(r_search_hit.get("ok")) and bool(r_search_hit.get("valid_hit")) and not ph_st.has_second_phone and int(r_search_hit.get("trust_delta")) > 0, "Обыск находит и изымает второй телефон у нарушителя")

	var empty_st = StudentStateScript.new({
		"place": "R1", "name": "Без телефона", "skill": 2, "diligence": 3, "risk": 2, "attention": 3,
		"methods": ["google"], "has_second_phone": false,
	})
	var r_search_miss: Dictionary = svc.apply(empty_st, "search_desk")
	_check(bool(r_search_miss.get("ok")) and not bool(r_search_miss.get("valid_hit")) and int(r_search_miss.get("trust_delta")) < 0, "Ложный обыск парты снижает доверие")

	var r_no_perm: Dictionary = svc.apply(empty_st, "extra_variant", {"extra_allowed": false})
	_check(not bool(r_no_perm.get("ok")), "Доп. вариант без разрешения отклонён")

	for i in range(10):
		svc.tick(100.0)
		var r_ex: Dictionary = svc.apply(empty_st, "extra_variant", {"extra_allowed": true, "perm_reason": "evidence"})
		if not bool(r_ex.get("ok")):
			_check(false, "Выдача доп. варианта #%d должна пройти" % (i + 1))
			return
	svc.tick(100.0)
	var r_limit: Dictionary = svc.apply(empty_st, "extra_variant", {"extra_allowed": true, "perm_reason": "evidence"})
	_check(not bool(r_limit.get("ok")) and (empty_st.extra_variants as Array).size() == 10, "Единый SanctionService держит лимит +10 доп. вариантов")

	empty_st.set_state(StudentStateScript.State.DONE)
	var r_done: Dictionary = svc.apply(empty_st, "warning")
	_check(not bool(r_done.get("ok")) and "уже сдал" in str(r_done.get("reason", "")), "Санкции к уже сдавшему ученику отклоняются")


func _test_trust_bounds_and_behavior() -> void:
	var ctrl = SessionControllerScript.new(1)
	_check(ctrl.trust == 7, "Стартовое доверие равно 7")
	_check(ctrl.change_trust(-100) == 1, "Доверие не опускается ниже 1")
	_check(ctrl.change_trust(150) == 10, "Доверие не поднимается выше 10")

	var low_trust_cheats: int = 0
	var high_trust_cheats: int = 0
	for seed_i in range(1, 25):
		var rng_low := RandomNumberGenerator.new()
		rng_low.seed = seed_i
		var st_low = StudentStateScript.new({
			"place": "C3", "name": "Т1", "skill": 2, "diligence": 2, "risk": 3, "attention": 2, "methods": ["gpt"]
		}, rng_low)
		var rng_high := RandomNumberGenerator.new()
		rng_high.seed = seed_i
		var st_high = StudentStateScript.new({
			"place": "C3", "name": "Т1", "skill": 2, "diligence": 2, "risk": 3, "attention": 2, "methods": ["gpt"]
		}, rng_high)
		for _step in range(12):
			st_low.tick(0.5, {"teacher_at_pc": true, "teacher_distance": 7.0, "teacher_looking": false, "time_left": 180.0, "trust": 1})
			st_high.tick(0.5, {"teacher_at_pc": true, "teacher_distance": 7.0, "teacher_looking": false, "time_left": 180.0, "trust": 10})
		if st_low.cheat_attempts > 0:
			low_trust_cheats += 1
		if st_high.cheat_attempts > 0:
			high_trust_cheats += 1
	_check(low_trust_cheats >= high_trust_cheats, "Низкое доверие повышает активность списывания (%d >= %d)" % [low_trust_cheats, high_trust_cheats])
