extends SceneTree

## Массовый headless-прогон симуляций по бот-стратегиям и уровням (без 3D-сцены).
## Пример: --headless -s res://tests/run_sessions.gd -- --count=1000 --seed=1

const ConfigLoaderScript := preload("res://scripts/core/config_loader.gd")
const SessionControllerScript := preload("res://scripts/core/session_controller.gd")
const StudentManagerScript := preload("res://scripts/students/student_manager.gd")
const StudentStateScript := preload("res://scripts/students/student_state.gd")
const SanctionServiceScript := preload("res://scripts/core/sanction_service.gd")
const ToolServiceScript := preload("res://scripts/core/tool_service.gd")
const DirectorScript := preload("res://scripts/core/director.gd")

const DT := 0.5
const STRATEGIES: PackedStringArray = ["always_seated", "always_walking", "active_teacher"]


func _init() -> void:
	call_deferred("_run")


func _parse_arg(prefix: String, default_val: int) -> int:
	var all_args := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		all_args.append(a)
	for a in OS.get_cmdline_args():
		all_args.append(a)
	for a in all_args:
		if a.begins_with(prefix):
			var raw: String = a.substr(prefix.length())
			if raw.is_valid_int():
				return int(raw)
	return default_val


func _run() -> void:
	var count: int = maxi(_parse_arg("--count=", 100), 1)
	var base_seed: int = _parse_arg("--seed=", 1)
	var level_num: int = _parse_arg("--level=", 1)

	var levels: Array = ConfigLoaderScript.load_levels()
	var level_cfg: Dictionary = {}
	for lv_v in levels:
		if lv_v is Dictionary and int((lv_v as Dictionary).get("level", 0)) == level_num:
			level_cfg = lv_v
			break
	if level_cfg.is_empty() and not levels.is_empty():
		level_cfg = levels[0]

	var balance_cfg: Dictionary = ConfigLoaderScript.load_balance()
	var methods_cfg: Dictionary = ConfigLoaderScript.load_methods()
	var sanctions_cfg: Dictionary = ConfigLoaderScript.load_sanctions()
	var events_cfg: Dictionary = ConfigLoaderScript.load_events()

	var violations: int = 0
	var wins_by_strat: Dictionary = {"always_seated": 0, "always_walking": 0, "active_teacher": 0}
	var runs_by_strat: Dictionary = {"always_seated": 0, "always_walking": 0, "active_teacher": 0}
	var first_cheat_sum: float = 0.0
	var first_cheat_cnt: int = 0

	var sm := StudentManagerScript.new()
	var ctrl := SessionControllerScript.new(base_seed, null, balance_cfg)
	var sanctions := SanctionServiceScript.new(sanctions_cfg, balance_cfg)
	var tools := ToolServiceScript.new(base_seed, level_cfg.get("tools", []))
	var director := DirectorScript.new(base_seed, level_cfg, events_cfg)

	var allowed_methods: Array = level_cfg.get("allowed_methods", ["phone", "google"])
	var target_cheaters: int = int(level_cfg.get("cheaters_count", 3))

	for idx in range(count):
		var s_seed: int = base_seed + idx
		var strat: String = STRATEGIES[idx % STRATEGIES.size()]
		runs_by_strat[strat] = int(runs_by_strat[strat]) + 1

		ctrl.reset_session(s_seed)
		ctrl.start_playing(float(balance_cfg.get("session_duration_seconds", 300.0)))
		sm.setup(ctrl.rng)
		sm._max_concurrent_cheaters = int(level_cfg.get("max_concurrent_cheaters", 2))
		sm.social_cheating_enabled = bool(level_cfg.get("social_cheating", false))
		var sorted_st: Array = (sm.students as Array).duplicate()
		sorted_st.sort_custom(func(a, b) -> bool:
			var ah: int = 0 if (a.methods as Array).is_empty() else 1
			var bh: int = 0 if (b.methods as Array).is_empty() else 1
			if ah != bh:
				return ah > bh
			return int(a.risk) > int(b.risk)
		)
		var assigned_cnt: int = 0
		for st in sorted_st:
			if assigned_cnt >= target_cheaters:
				st.methods = []
				continue
			var filt: Array = []
			for mv in st.methods:
				if allowed_methods.has(str(mv)):
					filt.append(str(mv))
			if filt.is_empty() and not allowed_methods.is_empty():
				filt.append(str(allowed_methods[assigned_cnt % allowed_methods.size()]))
			st.methods = filt
			assigned_cnt += 1

		sanctions.reset()
		tools.reset(s_seed, level_cfg.get("tools", []))
		director.reset(s_seed, level_cfg, events_cfg)

		var bot_rng: RandomNumberGenerator = ctrl.rng.stream("bot")
		var elapsed: float = 0.0
		var first_cheat_at: float = -1.0
		var bot_action_cd: float = 4.0

		var max_ticks: int = 800
		var ticks_done: int = 0
		while ctrl.phase != SessionControllerScript.PHASE_RESULT and ticks_done < max_ticks:
			ticks_done += 1
			var sim_dt: float = ctrl.step(DT, false)
			if sim_dt <= 0.0:
				break
			elapsed += sim_dt

			var teacher_busy := false
			var teacher_looking := false
			var teacher_dist := 9.0
			if strat == "always_seated":
				teacher_busy = true
			elif strat == "always_walking":
				teacher_dist = 4.2
			else:
				var cycle: float = fmod(elapsed, 24.0)
				teacher_busy = cycle < 6.0
				teacher_looking = (not teacher_busy) and bot_rng.randf() < 0.25
				teacher_dist = 3.2 if not teacher_busy else 8.5

			bot_action_cd -= sim_dt
			if strat == "active_teacher" and bot_action_cd <= 0.0:
				bot_action_cd = 2.5
				var acted := false
				for st in sm.students:
					if st.is_cheating() and float(st.cheat_visible_elapsed) >= 3.0 and bot_rng.randf() < 0.78:
						var kind: String = "extra_variant" if float(st.copied) >= 20.0 else "return_to_work"
						var res_s: Dictionary = sanctions.apply(st, kind, {"has_proof": true, "extra_allowed": true})
						if bool(res_s.get("ok", false)):
							ctrl.change_trust(int(res_s.get("trust_delta", 0)))
							acted = true
							break
				if not acted and tools.allowed_tools.has("wifi_off") and tools.get_cooldown("wifi_off") <= 0.0:
					for st in sm.students:
						if int(st.state) in [StudentStateScript.State.CHEAT_GPT, StudentStateScript.State.CHEAT_SEARCH]:
							var res_t: Dictionary = tools.use_tool("wifi_off", sm.students)
							if bool(res_t.get("ok", false)):
								ctrl.change_trust(int(res_t.get("trust_delta", 0)))
							break
				if not acted and tools.allowed_tools.has("strict_glare") and tools.get_cooldown("strict_glare") <= 0.0:
					for st in sm.students:
						if st.is_cheating() and float(st.cheat_visible_elapsed) >= 1.5:
							var res_g: Dictionary = tools.use_tool("strict_glare", sm.students, st)
							if bool(res_g.get("ok", false)):
								ctrl.change_trust(int(res_g.get("trust_delta", 0)))
							break

			var dir_res: Dictionary = director.tick(sim_dt, {
				"teacher_busy": teacher_busy,
				"teacher_busy_ui": false,
				"time_left": ctrl.time_left,
			})
			for end_v in dir_res.get("ended", []):
				if end_v is Dictionary:
					ctrl.change_trust(int((end_v as Dictionary).get("trust_delta", 0)))

			sanctions.tick(sim_dt)
			tools.tick(sim_dt, sm.students)

			var active_cheaters: int = 0
			for st in sm.students:
				if st.is_cheating():
					active_cheaters += 1
					if first_cheat_at < 0.0:
						first_cheat_at = elapsed

			var cp_bonus: int = director.get_checkpoint_risk_bonus()
			for st in sm.students:
				var blocked: bool = (elapsed <= 15.0) or (active_cheaters >= sm._max_concurrent_cheaters)
				var was_cheating: bool = st.is_cheating()
				var s_ctx: Dictionary = {
					"teacher_at_pc": teacher_busy,
					"teacher_distance": teacher_dist,
					"teacher_looking": teacher_looking,
					"time_left": ctrl.time_left,
					"cheat_blocked": blocked,
					"sleep_blocked": true,
					"teacher_busy_ui": false,
					"trust": ctrl.trust,
					"checkpoint_risk_bonus": cp_bonus,
				}
				st.tick(sim_dt, s_ctx)
				if not was_cheating and st.is_cheating():
					active_cheaters += 1
					if first_cheat_at < 0.0:
						first_cheat_at = elapsed

				if not st.check_invariants():
					violations += 1
				if int(st.state) == StudentStateScript.State.DONE and float(st.copied) > 0.0:
					ctrl.register_cheat_submit(st.place, st.last_cheat_method, 0.0)
					break

			if ctrl.trust < 1 or ctrl.trust > 10:
				violations += 1

		var result: Dictionary = ctrl.build_result()
		if bool(result.get("win", false)):
			wins_by_strat[strat] = int(wins_by_strat[strat]) + 1
		if first_cheat_at >= 0.0:
			first_cheat_sum += first_cheat_at
			first_cheat_cnt += 1

	var avg_first_cheat: float = (first_cheat_sum / float(first_cheat_cnt)) if first_cheat_cnt > 0 else 0.0
	var seated_wr: float = 100.0 * float(wins_by_strat["always_seated"]) / float(maxi(int(runs_by_strat["always_seated"]), 1))
	var walk_wr: float = 100.0 * float(wins_by_strat["always_walking"]) / float(maxi(int(runs_by_strat["always_walking"]), 1))
	var active_wr: float = 100.0 * float(wins_by_strat["active_teacher"]) / float(maxi(int(runs_by_strat["active_teacher"]), 1))

	print("=== run_sessions: count=%d seed=%d level=%d violations=%d ===" % [count, base_seed, level_num, violations])
	print("win_rate: always_seated=%.1f%% | always_walking=%.1f%% | active_teacher=%.1f%%" % [seated_wr, walk_wr, active_wr])
	print("avg_first_cheat=%.1fs (sessions_with_cheat=%d/%d)" % [avg_first_cheat, first_cheat_cnt, count])

	sm.free()
	if violations > 0:
		push_error("[FAIL] Найдены нарушения инвариантов: %d" % violations)
		quit(1)
	quit(0)
