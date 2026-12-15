extends SceneTree

## Автотесты Этапа 6: ранги S/A/B/C, репутация, улучшения, ежедневный сид,
## настройки доступности, субтитры звуков и UX-опрос после пары.

const ScoringServiceScript := preload("res://scripts/core/scoring_service.gd")
const SaveServiceScript := preload("res://scripts/core/save_service.gd")
const ToolServiceScript := preload("res://scripts/core/tool_service.gd")
const StudentStateScript := preload("res://scripts/students/student_state.gd")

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


func _run() -> void:
	_test_scoring_and_upgrades()
	_test_save_service_stage6()
	_test_tool_upgrades()
	await _test_scene_integration()

	print("=== stage6_polish: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_scoring_and_upgrades() -> void:
	var res_s: Dictionary = ScoringServiceScript.calculate_grade({
		"win": true,
		"trust": 9,
		"caught_count": 5,
		"false_sanctions": 0,
		"tools_used_count": 0,
		"cheated_students_count": 0,
	})
	_check(str(res_s.get("grade", "")) == "S" and int(res_s.get("reputation_reward", 0)) == 100, "Идеальная победа даёт ранг S и +100 репутации")
	var achs: Array = res_s.get("achievements", [])
	_check(
		achs.has("no_false_sanctions") and achs.has("caught_5") and achs.has("no_tools_win") and achs.has("perfect_trust"),
		"При выполнении всех условий выдаются все 4 достижения"
	)

	var res_a: Dictionary = ScoringServiceScript.calculate_grade({
		"win": true,
		"trust": 6,
		"caught_count": 1,
		"false_sanctions": 1,
		"tools_used_count": 1,
		"cheated_students_count": 0,
	})
	_check(str(res_a.get("grade", "")) == "A" and int(res_a.get("reputation_reward", 0)) == 65, "Победа с ложной санкцией и доверием 6 даёт ранг A (+65 реп.)")

	var res_b: Dictionary = ScoringServiceScript.calculate_grade({
		"win": false,
		"trust": 5,
		"caught_count": 3,
		"false_sanctions": 0,
		"tools_used_count": 1,
		"cheated_students_count": 1,
	})
	_check(str(res_b.get("grade", "")) == "B" and int(res_b.get("reputation_reward", 0)) == 40, "Поражение с 1 списавшим и 3 поимками даёт ранг B (+40 реп.)")

	var res_c: Dictionary = ScoringServiceScript.calculate_grade({
		"win": false,
		"trust": 3,
		"caught_count": 0,
		"false_sanctions": 2,
		"tools_used_count": 1,
		"cheated_students_count": 5,
	})
	_check(str(res_c.get("grade", "")) == "C" and int(res_c.get("reputation_reward", 0)) == 15, "Слабая партия даёт ранг C (+15 реп.)")

	var d_seed: int = ScoringServiceScript.daily_seed({"year": 2026, "month": 12, "day": 6})
	_check(d_seed == 20261206, "daily_seed детерминированно возвращает YYYYMMDD (20261206)")

	var data: Dictionary = SaveServiceScript.DEFAULT_DATA.duplicate(true)
	(data["profile"] as Dictionary)["reputation"] = 20
	var fail_buy: Dictionary = ScoringServiceScript.buy_upgrade(data, "wifi_fast_cd")
	_check(not bool(fail_buy.get("ok", true)), "Покупка улучшения при нехватке репутации отклонена")

	(data["profile"] as Dictionary)["reputation"] = 100
	var ok_buy: Dictionary = ScoringServiceScript.buy_upgrade(data, "wifi_fast_cd")
	_check(bool(ok_buy.get("ok", false)), "Покупка wifi_fast_cd за 60 при 100 репутации успешна")
	var bought_data: Dictionary = ok_buy.get("data", {})
	var bought_prof: Dictionary = SaveServiceScript.get_profile(bought_data)
	_check(int(bought_prof.get("reputation", -1)) == 40 and (bought_prof.get("upgrades", []) as Array).has("wifi_fast_cd"), "Репутация списалась до 40 и улучшение записалось")

	var dup_buy: Dictionary = ScoringServiceScript.buy_upgrade(bought_data, "wifi_fast_cd")
	_check(not bool(dup_buy.get("ok", true)), "Повторная покупка уже купленного улучшения отклонена")

	(bought_data["profile"] as Dictionary)["reputation"] = 120
	var buy_veyon: Dictionary = ScoringServiceScript.buy_upgrade(bought_data, "veyon_access")
	var buy_search: Dictionary = ScoringServiceScript.buy_upgrade(buy_veyon.get("data", {}), "search_permit")
	var ups_data: Dictionary = buy_search.get("data", {})
	_check(
		bool(buy_veyon.get("ok", false))
		and bool(buy_search.get("ok", false))
		and ScoringServiceScript.has_upgrade(ups_data, "veyon_access")
		and ScoringServiceScript.has_upgrade(ups_data, "search_permit"),
		"Покупка прокачки veyon_access (50) и search_permit (40) открывает доступы"
	)


func _test_save_service_stage6() -> void:
	var path := "user://test_save_stage6.json"
	var d: Dictionary = SaveServiceScript.DEFAULT_DATA.duplicate(true)
	d = SaveServiceScript.set_setting(d, "ui_scale", 1.25)
	d = SaveServiceScript.set_setting(d, "colorblind_mode", true)
	d = SaveServiceScript.set_setting(d, "sound_subtitles", true)
	d = SaveServiceScript.set_setting(d, "highlight_tells", true)
	d = SaveServiceScript.set_setting(d, "new_year_mode", true)
	d = SaveServiceScript.apply_session_progress(d, {"grade": "A", "reputation_reward": 65, "achievements": ["no_tools_win"]})
	d = SaveServiceScript.record_survey_rating(d, 5)
	_check(SaveServiceScript.save_data(d, path), "Сохранение Этапа 6 во временный файл успешно")

	var loaded: Dictionary = SaveServiceScript.load_data(path)
	_check(absf(float(SaveServiceScript.get_setting(loaded, "ui_scale", 1.0)) - 1.25) < 0.01, "ui_scale = 1.25 прочитан из сохранения")
	_check(
		bool(SaveServiceScript.get_setting(loaded, "colorblind_mode", false))
		and bool(SaveServiceScript.get_setting(loaded, "sound_subtitles", false))
		and bool(SaveServiceScript.get_setting(loaded, "highlight_tells", false))
		and bool(SaveServiceScript.get_setting(loaded, "new_year_mode", false)),
		"Флаги доступности и new_year_mode сохраняются и загружаются корректно"
	)
	var prof: Dictionary = SaveServiceScript.get_profile(loaded)
	_check(
		int(prof.get("reputation", 0)) == 65
		and str(prof.get("best_grade", "")) == "A"
		and int(prof.get("sessions_played", 0)) == 1
		and (prof.get("achievements", []) as Array).has("no_tools_win")
		and (prof.get("survey_ratings", []) as Array).has(5),
		"Профиль (репутация, лучший ранг, достижения и оценка опроса) корректно восстановлен"
	)

	var abs_p: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(abs_p)
	if FileAccess.file_exists(path + ".bak"):
		DirAccess.remove_absolute(abs_p + ".bak")


func _test_tool_upgrades() -> void:
	var ts := ToolServiceScript.new(11, ["wifi_off", "strict_glare", "bluff", "mirror"])
	ts.apply_upgrades(["wifi_fast_cd", "glare_range", "mirror_long"])
	var c2 := StudentStateScript.new({"place": "C2", "name": "Тимур А.", "risk": 3, "methods": ["gpt"]})

	ts.use_tool("wifi_off", [c2])
	_check(absf(ts.get_cooldown("wifi_off") - 112.5) < 0.1, "wifi_fast_cd сокращает перезарядку Wi-Fi до 112.5 с")

	ts.use_tool("strict_glare", [c2], c2)
	_check(absf(ts.get_cooldown("strict_glare") - 20.0) < 0.1 and c2.risk_cooldown >= 29.9, "glare_range сокращает КД до 20 с и удерживает цель 30 с")

	ts.use_tool("mirror", [c2])
	_check(absf(ts.get_active_left("mirror") - 8.0) < 0.1, "mirror_long увеличивает длительность зеркала до 8 с")
	_check(int(ts.get("tools_used_count")) == 3, "tools_used_count корректно считает использования инструментов (3)")


func _test_scene_integration() -> void:
	await process_frame
	var game_scene := load("res://scenes/game/game.tscn") as PackedScene
	var game_root: Node = game_scene.instantiate()
	root.add_child(game_root)
	await process_frame
	await process_frame

	var session: Node = get_first_node_in_group("game_session")
	var sub: Node = get_first_node_in_group("subtitle_overlay")
	var res_scr: Node = get_first_node_in_group("result_screen")
	var pause_m: Node = get_first_node_in_group("pause_menu")
	var markers: Node = get_first_node_in_group("cheater_markers")

	_check(
		session != null and sub != null and res_scr != null and pause_m != null and markers != null,
		"На сцене найдены GameSession, SubtitleOverlay, ResultScreen, PauseMenu и CheaterMarkers"
	)

	if sub != null:
		sub.call("set_enabled", false)
		sub.call("show_subtitle", "Скрытый звук")
		_check(not bool(sub.call("is_showing")), "При выключенных субтитрах панель не показывается")
		sub.call("set_enabled", true)
		sub.call("show_subtitle", "[Звонок: конец пары]")
		_check(bool(sub.call("is_showing")) and str(sub.call("get_current_text")) == "[Звонок: конец пары]", "При включённых субтитрах отображается текст сигнала")

	if res_scr != null:
		res_scr.set_meta("skip_profile_save", true)
		res_scr.call("show_result", {
			"win": true,
			"time_left": 12.0,
			"honest_submissions": 15,
			"cheat_attempts": 1,
			"caught_count": 3,
			"evidence_count": 3,
			"trust": 9,
			"seed": 42,
			"stars": 5,
			"stars_label": "Идеальная пара",
			"cheated_students_count": 0,
			"grade": "S",
			"reputation_reward": 100,
			"achievements_unlocked": ["no_false_sanctions"],
			"students_summary": [],
		}, true)
		var g_lbl: Label = res_scr.get("_grade_lbl")
		_check(g_lbl != null and g_lbl.text.contains("Ранг: S"), "ResultScreen отображает ранг S")

	var ny: Node = game_root.find_child("NewYearDecor", true, false)
	var vm: Node = get_first_node_in_group("voice_manager")
	var voices_ok: bool = (
		ny != null and vm != null
		and ResourceLoader.exists("res://assets/audio/voices/teacher_wake_up.mp3")
		and ResourceLoader.exists("res://assets/audio/voices/tut_0.mp3")
		and ResourceLoader.exists("res://assets/audio/voices/student_wake_sorry_f.mp3")
		and ResourceLoader.exists("res://assets/audio/voices/student_wake_sorry_m.mp3")
		and ResourceLoader.exists("res://assets/audio/greetings/m5.mp3")
	)
	_check(voices_ok, "Найдены NewYearDecor, VoiceManager и новые нейронные MP3-озвучки")

	if markers != null and session != null:
		session.set("lesson_started", true)
		session.set("finished", false)
		markers.call("refresh_accessibility_settings", true, true)
		var sm: Node = session.get("student_manager")
		if sm != null:
			var c2 = sm.call("by_place", "C2")
			if c2 != null:
				c2.set_state(StudentStateScript.State.CHEAT_GPT, 10.0)
				markers.call("_process", 0.05)
				var t_map_v = markers.get("_tell_markers")
				var tell_ok := false
				if t_map_v is Dictionary:
					var tm: Dictionary = t_map_v
					var tl = tm.get("C2", null)
					if tl != null and bool(tl.get("visible")):
						tell_ok = true
				_check(tell_ok, "При highlight_tells=true CheaterMarkers подсвечивает активный телл над C2")

	if pause_m != null:
		var g_box: Node = pause_m.get("_guide_box")
		var g_btn: Node = pause_m.get("_guide_btn")
		_check(g_box != null and g_btn != null, "В PauseMenu добавлена Памятка по механикам")

	var tools_hud: Node = get_first_node_in_group("tools_hud")
	_check(tools_hud == null, "ToolsHud отключён в упрощённом режиме")

	var tut: Node = get_first_node_in_group("interactive_tutorial")
	if tut != null:
		tut.set("_step", 5)
		var t5: PackedStringArray = tut.call("_compute_step_texts")
		tut.set("_step", 6)
		var t6: PackedStringArray = tut.call("_compute_step_texts")
		tut.set("_step", 7)
		tut.set("_question_demo_active", true)
		var t7q: PackedStringArray = tut.call("_compute_step_texts")
		tut.set("_question_demo_active", false)
		var tut_ok: bool = (
			t5.size() == 2 and t5[1].contains("Доверие")
			and t6.size() == 2 and t6[0].contains("L4") and t6[0].contains("телефон")
			and t7q.size() == 2 and t7q[0].contains("R2") and t7q[0].contains("E")
		)
		_check(tut_ok, "InteractiveTutorial обновлён: описывает санкции, обход класса и простую помощь по E")

	paused = false
	game_root.queue_free()
	await process_frame
