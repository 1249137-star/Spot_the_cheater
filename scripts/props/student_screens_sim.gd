extends Node

## Симулятор 15 экранов учеников: каждый студент в реальном времени
## печатает свой уникальный код на C# в интерфейсе Visual Studio (тёмная тема).
## Единые текстуры SubViewport выводятся на 3D-мониторы и напрямую в Veyon Master.

const StudentRegistry = preload("res://scripts/students/student_registry.gd")
const StudentStateScript = preload("res://scripts/students/student_state.gd")

const SNIPPETS_BY_PLACE: Dictionary = {
	"T1": "using System;\n\nclass Program {\n    static void Main() {\n        int n = int.Parse(Console.ReadLine());\n        int sum = 0;\n        for (int i = 1; i <= n; i++) {\n            if (i % 2 == 0) {\n                sum += i;\n            }\n        }\n        Console.WriteLine(\"Sum = \" + sum);\n    }\n}",
	"T3": "using System;\nusing System.Linq;\nusing System.Collections.Generic;\n\n/// <summary>\n/// Вычисляет нормализованное среднее чётных элементов.\n/// </summary>\npublic sealed class SequenceAnalyzer {\n    public static double CalculateMean(IEnumerable<int> source) {\n        ArgumentNullException.ThrowIfNull(source);\n        return source.Where(x => x % 2 == 0).DefaultIfEmpty(0).Average();\n    }\n}",
	"L1": "using System;\nusing System.Collections.Generic;\n\nclass WordListTask {\n    static void Main() {\n        List<string> words = new List<string>();\n        bool exit = false;\n        while (!exit) {\n            string input = Console.ReadLine();\n            if (input == \"exit\") {\n                exit = true;\n            }\n            words.Add(input);\n        }\n    }\n}",
	"L2": "using System;\n\nnamespace LabWork {\n    class Solver {\n        static int Factorial(int n) {\n            if (n <= 1) return 1;\n            return n * Factorial(n - 1);\n        }\n        static void Main() {\n            for (int i = 1; i <= 5; i++) {\n                Console.WriteLine(Factorial(i));\n            }\n        }\n    }\n}",
	"L3": "using System;\nusing System.Text;\n\n/// <summary>\n/// Оптимизированный построитель инвертированных строк.\n/// </summary>\npublic static class StringFormatter {\n    public static string ReverseEfficiently(ReadOnlySpan<char> input) {\n        var builder = new StringBuilder(input.Length);\n        for (int i = input.Length - 1; i >= 0; i--)\n            builder.Append(input[i]);\n        return builder.ToString();\n    }\n}",
	"L4": "using System;\n\nclass MaxFinder {\n    static void Main() {\n        int[] nums = { 4, 8, 15, 16, 23, 42 };\n        int max = nums[0];\n        for (int i = 1; i < nums.Length; i++) {\n            if (nums[i] > max) {\n                max = nums[i];\n            }\n        }\n        Console.WriteLine(\"Max = \" + max);\n    }\n}",
	"R1": "using System;\n\nclass StudentData {\n    public string Name { get; set; }\n    public int Variant { get; set; }\n    static void Main() {\n        var st = new StudentData();\n        st.Name = \"Ivanov\";\n        st.Variant = 7;\n        bool found = st.Variant > 0;\n        Console.WriteLine(found);\n    }\n}",
	"R2": "using System;\nusing System.Collections.Generic;\n\n/// <summary>\n/// Универсальный репозиторий сущностей в памяти.\n/// </summary>\npublic class InMemoryRepository<T> where T : class {\n    private readonly List<T> _storage = new();\n    public void AddEntity(T entity) => _storage.Add(entity ?? throw new ArgumentNullException(nameof(entity)));\n    public IReadOnlyList<T> GetAll() => _storage.AsReadOnly();\n}",
	"R3": "using System;\n\nclass ReverseTask {\n    static void Main() {\n        string text = Console.ReadLine();\n        string rev = \"\";\n        for (int i = text.Length - 1; i >= 0; i--) {\n            rev += text[i];\n        }\n        Console.WriteLine(rev);\n    }\n}",
	"R4": "using System;\n\nclass CountPositive {\n    static void Main() {\n        int[] arr = { -3, 5, 0, 12, -1, 8 };\n        int pos = 0;\n        foreach (int x in arr) {\n            if (x > 0) {\n                pos++;\n            }\n        }\n        Console.WriteLine(pos);\n    }\n}",
	"C1": "using System;\nusing System.Linq;\n\n/// <summary>\n/// Генератор и агрегатор матричных последовательностей.\n/// </summary>\npublic static class MatrixTransformer {\n    public static int[] FlattenPositive(int[][] matrix) {\n        ArgumentNullException.ThrowIfNull(matrix);\n        return matrix.SelectMany(row => row).Where(v => v > 0).ToArray();\n    }\n}",
	"C2": "using System;\n\nclass BubbleSortTask {\n    static void Main() {\n        int[] a = { 9, 2, 7, 1, 5 };\n        for (int i = 0; i < a.Length - 1; i++) {\n            for (int j = 0; j < a.Length - i - 1; j++) {\n                if (a[j] > a[j + 1]) {\n                    int t = a[j]; a[j] = a[j + 1]; a[j + 1] = t;\n                }\n            }\n        }\n    }\n}",
	"C3": "using System;\nusing System.Linq;\nusing System.Collections.Generic;\n\n/// <summary>\n/// Группировка академической успеваемости по вариантам.\n/// </summary>\npublic sealed class GradeAggregator {\n    public static Dictionary<int, double> GroupAverages(IEnumerable<(int Var, int Mark)> items) {\n        return items.GroupBy(x => x.Var).ToDictionary(g => g.Key, g => g.Average(x => x.Mark));\n    }\n}",
	"C4": "using System;\n\nclass PrimeChecker {\n    static bool IsPrime(int n) {\n        if (n < 2) return false;\n        for (int i = 2; i * i <= n; i++) {\n            if (n % i == 0) return false;\n        }\n        return true;\n    }\n    static void Main() { Console.WriteLine(IsPrime(17)); }\n}",
	"C5": "using System;\n\nclass AverageMarkTask {\n    static void Main() {\n        double[] marks = { 8.0, 9.5, 7.0, 10.0 };\n        double total = 0;\n        for (int i = 0; i < marks.Length; i++) {\n            total += marks[i];\n        }\n        Console.WriteLine(total / marks.Length);\n    }\n}",
}

var _screens: Array[Dictionary] = []
var _screen_by_place: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _manager = null
var powered_on: bool = true
var _config_preset: String = "normal"
var _config_tutorial: bool = false
var _config_applied: bool = false
var _paint_cursor: int = 0


func _ready() -> void:
	add_to_group("student_screens_sim")
	_rng.randomize()
	_setup_screens.call_deferred()


func _get_manager():
	if _manager == null:
		_manager = get_tree().get_first_node_in_group("student_manager")
	return _manager


func _setup_screens() -> void:
	var root: Node = get_tree().current_scene
	if root == null and get_parent() != null:
		root = get_parent().get_parent()
	if root == null:
		return

	for place in StudentRegistry.places():
		var vp := SubViewport.new()
		vp.name = "Viewport_" + place
		vp.size = Vector2i(480, 270)
		vp.disable_3d = true
		vp.gui_disable_input = true
		vp.handle_input_locally = false
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		add_child(vp)

		var student_name: String = StudentRegistry.by_place(place).get("name", place)
		var ui_refs := _build_vs_ui(vp, place, student_name)
		var code_label: RichTextLabel = ui_refs["code_label"]
		var lock_overlay: ColorRect = ui_refs["lock_overlay"]
		var overlays: Dictionary = ui_refs["overlays"]
		var ide_bar: ColorRect = ui_refs["ide_bar"]

		var screen_node := root.find_child("ScreenFace_" + place, true, false) as MeshInstance3D
		if screen_node != null:
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_texture = vp.get_texture()
			screen_node.material_override = mat

		var full_code: String = SNIPPETS_BY_PLACE[place]
		var start_pos := _rng.randi_range(24, mini(85, full_code.length()))

		var entry := {
			"place": place,
			"viewport": vp,
			"texture": vp.get_texture(),
			"label": code_label,
			"lock_overlay": lock_overlay,
			"overlays": overlays,
			"ide_bar": ide_bar,
			"state": -1,
			"code": full_code,
			"pos": start_pos,
			"powered": powered_on,
			"broken": false,
			"locked": false,
			"in_ide": true,
			"boot_stage": 3 if powered_on else 0,
			"boot_t": 0.0,
			"dur_boot": 5.0,
			"dur_desktop": 6.0,
			"dur_ide": 4.0,
			"benign_mode": "",
			"benign_timer": 0.0,
			"benign_cd": _rng.randf_range(14.0, 32.0),
			"timer": _rng.randf_range(0.05, 0.25),
			"speed": _rng.randf_range(0.18, 0.32),
			"dirty": true,
		}
		_screens.append(entry)
		_screen_by_place[place] = entry

		if not powered_on:
			_show_special_overlay(entry, "off")

		code_label.text = _highlight_csharp(full_code.substr(0, start_pos)) + "[color=#dcdcaa]|[/color]"
		_request_redraw(entry, true)

	if _config_applied:
		configure_for_difficulty(_config_preset, _config_tutorial)


func configure_for_difficulty(preset: String, is_tutorial: bool = false) -> void:
	_config_preset = preset
	_config_tutorial = is_tutorial
	_config_applied = true
	if _screens.is_empty():
		return

	var broken_count: int = 0
	var boot_min: float = 5.0
	var boot_max: float = 8.0
	var desk_min: float = 6.0
	var desk_max: float = 10.0
	var ide_min: float = 4.0
	var ide_max: float = 7.0

	if is_tutorial:
		broken_count = 0
		boot_min = 0.8
		boot_max = 1.2
		desk_min = 1.0
		desk_max = 1.6
		ide_min = 0.8
		ide_max = 1.2
	elif preset == "calm":
		broken_count = _rng.randi_range(3, 4)
		boot_min = 6.0
		boot_max = 10.0
		desk_min = 8.0
		desk_max = 12.0
		ide_min = 5.0
		ide_max = 8.0
	elif preset == "hard":
		broken_count = 0
		boot_min = 3.0
		boot_max = 5.0
		desk_min = 4.0
		desk_max = 7.0
		ide_min = 3.0
		ide_max = 5.0
	else:
		broken_count = 1
		boot_min = 5.0
		boot_max = 8.0
		desk_min = 6.0
		desk_max = 10.0
		ide_min = 4.0
		ide_max = 7.0

	var indices: Array[int] = []
	for i in range(_screens.size()):
		indices.append(i)
		var item: Dictionary = _screens[i]
		item["broken"] = false
		item["dur_boot"] = _rng.randf_range(boot_min, boot_max)
		item["dur_desktop"] = _rng.randf_range(desk_min, desk_max)
		item["dur_ide"] = _rng.randf_range(ide_min, ide_max)

	for i in range(indices.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: int = indices[i]
		indices[i] = indices[j]
		indices[j] = tmp

	var broken_places: Dictionary = {}
	for k in range(mini(broken_count, indices.size())):
		var item: Dictionary = _screens[indices[k]]
		item["broken"] = true
		broken_places[str(item["place"])] = true

	var manager = _get_manager()
	if manager != null:
		for st in manager.students:
			st.pc_broken = broken_places.has(str(st.place))


func set_powered_on(value: bool) -> void:
	powered_on = value
	var manager = _get_manager()
	for item in _screens:
		var pl := str(item.get("place", ""))
		var st = manager.by_place(pl) if manager != null else null
		if st != null and bool(st.absent):
			_apply_item_power(item, false)
			continue
		if not powered_on:
			_apply_item_power(item, false)
		elif not bool(item.get("powered", false)):
			_apply_item_power(item, true)


func set_screen_powered(place: String, value: bool) -> void:
	if not _screen_by_place.has(place):
		return
	var manager = _get_manager()
	var st = manager.by_place(place) if manager != null else null
	if st != null and bool(st.absent):
		_apply_item_power(_screen_by_place[place], false)
		return
	var item: Dictionary = _screen_by_place[place]
	if bool(item.get("powered", false)) == value:
		return
	if value:
		powered_on = true
	_apply_item_power(item, value)


func _apply_item_power(item: Dictionary, value: bool) -> void:
	item["powered"] = value
	item["in_ide"] = false
	item["boot_t"] = 0.0
	item["state"] = -1
	if not value:
		item["boot_stage"] = 0
		_show_special_overlay(item, "off")
	else:
		item["pos"] = 0
		(item["label"] as RichTextLabel).text = "[color=#dcdcaa]|[/color]"
		if bool(item.get("broken", false)):
			item["boot_stage"] = -1
			_show_special_overlay(item, "boot_fail")
		else:
			item["boot_stage"] = 0
			_show_special_overlay(item, "boot")


func _request_redraw(item: Dictionary, immediate: bool = false) -> void:
	if immediate:
		var vp: SubViewport = item.get("viewport") as SubViewport
		if vp != null:
			vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		item["dirty"] = false
	else:
		item["dirty"] = true


func _show_special_overlay(item: Dictionary, overlay_key: String) -> void:
	var overlays: Dictionary = item["overlays"]
	var changed: bool = false
	for key in overlays:
		var vis: bool = (key == overlay_key)
		var ctrl := overlays[key] as Control
		if ctrl.visible != vis:
			ctrl.visible = vis
			changed = true
	if changed:
		_request_redraw(item, true)


func _is_lab_published() -> bool:
	var session := get_tree().get_first_node_in_group("game_session")
	if session == null:
		return true
	return bool(session.get("lab_published"))


func _process(delta: float) -> void:
	var lab_ready: bool = _is_lab_published()
	for item in _screens:
		if not powered_on or not bool(item.get("powered", false)):
			continue
		if item["locked"]:
			continue
		if bool(item.get("broken", false)):
			continue
		if not bool(item["in_ide"]):
			var stage: int = int(item.get("boot_stage", 0))
			item["boot_t"] = float(item.get("boot_t", 0.0)) + delta
			var bt: float = float(item["boot_t"])
			if stage == 0:
				if bt < float(item.get("dur_boot", 5.0)):
					continue
				item["boot_stage"] = 1
				item["boot_t"] = 0.0
				_show_special_overlay(item, "desktop")
				continue
			elif stage == 1:
				var d_desk: float = float(item.get("dur_desktop", 6.0))
				if not lab_ready:
					# Пока преподаватель не отправил лабу в Google Класс, ученик сидит на рабочем столе
					item["boot_t"] = minf(bt, d_desk * 0.72)
					continue
				if bt < d_desk:
					continue
				item["boot_stage"] = 2
				item["boot_t"] = 0.0
				_show_special_overlay(item, "ide_loading")
				continue
			elif stage == 2:
				var dur_ide: float = maxf(float(item.get("dur_ide", 4.0)), 0.1)
				var bar := item.get("ide_bar") as ColorRect
				if bar != null:
					var next_w: float = 240.0 * clampf(bt / dur_ide, 0.0, 1.0)
					if absf(bar.size.x - next_w) >= 6.0 or bt >= dur_ide:
						bar.size.x = next_w
						_request_redraw(item, false)
				if bt < dur_ide:
					continue
				item["boot_stage"] = 3
				item["in_ide"] = true
				_show_special_overlay(item, "")

		var state := _current_state(item["place"])
		_sync_state_overlays(item, state)

		if state != StudentStateScript.State.WORK:
			continue

		var benign_mode: String = str(item.get("benign_mode", ""))
		if not benign_mode.is_empty():
			item["benign_timer"] = float(item.get("benign_timer", 0.0)) - delta
			if float(item["benign_timer"]) <= 0.0:
				item["benign_mode"] = ""
				item["benign_cd"] = _rng.randf_range(20.0, 38.0)
				_show_special_overlay(item, "")
		else:
			item["benign_cd"] = float(item.get("benign_cd", 20.0)) - delta
			if float(item["benign_cd"]) <= 0.0:
				var next_benign: String = "docs" if _rng.randf() < 0.55 else "console"
				item["benign_mode"] = next_benign
				item["benign_timer"] = _rng.randf_range(6.0, 11.0)
				_show_special_overlay(item, next_benign)

		var code: String = item["code"]
		var pos: int = item["pos"]

		item["timer"] -= delta
		if item["timer"] > 0.0:
			continue
		item["timer"] = item["speed"]
		pos += _rng.randi_range(1, 3)

		if pos >= code.length():
			pos = _rng.randi_range(10, 24)

		item["pos"] = pos
		var lbl: RichTextLabel = item["label"]
		lbl.text = _highlight_csharp(code.substr(0, pos)) + "[color=#dcdcaa]|[/color]"
		_request_redraw(item, false)

	# Батчинг перерисовки вьюпортов: не более 1 экрана за кадр, чтобы держать стабильно высокий FPS
	if not _screens.is_empty():
		var budget: int = 1
		var total: int = _screens.size()
		for step in range(total):
			if budget <= 0:
				break
			var idx: int = (_paint_cursor + step) % total
			var it: Dictionary = _screens[idx]
			if bool(it.get("dirty", false)):
				var vp: SubViewport = it.get("viewport") as SubViewport
				if vp != null:
					vp.render_target_update_mode = SubViewport.UPDATE_ONCE
				it["dirty"] = false
				budget -= 1
		_paint_cursor = (_paint_cursor + 1) % total


func _current_state(place: String) -> int:
	var manager = _get_manager()
	if manager == null:
		return StudentStateScript.State.WORK
	var student = manager.by_place(place)
	if student == null:
		return StudentStateScript.State.WORK
	return student.state


func _sync_state_overlays(item: Dictionary, state: int) -> void:
	if int(item["state"]) == state:
		return
	item["state"] = state
	item["benign_mode"] = ""
	item["benign_timer"] = 0.0

	var overlays: Dictionary = item["overlays"]
	for key in overlays:
		(overlays[key] as Control).visible = false

	match state:
		StudentStateScript.State.CHEAT_GPT:
			overlays["gpt"].visible = true
		StudentStateScript.State.CHEAT_SEARCH:
			overlays["search"].visible = true
		StudentStateScript.State.CHEAT_CLASSROOM:
			overlays["classroom"].visible = true
		StudentStateScript.State.SUBMIT:
			overlays["submit"].visible = true
		StudentStateScript.State.DONE:
			overlays["done"].visible = true
		StudentStateScript.State.SLEEP:
			overlays["sleep"].visible = true
	_request_redraw(item, true)


func set_benign_window(place: String, mode: String, duration: float = 8.0) -> void:
	if not _screen_by_place.has(place):
		return
	var item: Dictionary = _screen_by_place[place]
	if _current_state(place) != StudentStateScript.State.WORK or not bool(item.get("in_ide", false)):
		return
	if mode.is_empty():
		item["benign_mode"] = ""
		item["benign_timer"] = 0.0
		_show_special_overlay(item, "")
	elif mode == "docs" or mode == "console":
		item["benign_mode"] = mode
		item["benign_timer"] = duration
		_show_special_overlay(item, mode)


func get_screen_texture(place: String) -> Texture2D:
	if _screen_by_place.has(place):
		return _screen_by_place[place]["texture"] as Texture2D
	return null


func set_locked(place: String, locked: bool) -> void:
	if not _screen_by_place.has(place):
		return
	var entry: Dictionary = _screen_by_place[place]
	entry["locked"] = locked
	var overlay: ColorRect = entry["lock_overlay"]
	if overlay != null:
		overlay.visible = locked
	_request_redraw(entry, true)


func is_locked(place: String) -> bool:
	if _screen_by_place.has(place):
		return bool(_screen_by_place[place]["locked"])
	return false


func is_in_ide(place: String) -> bool:
	if _screen_by_place.has(place):
		return bool(_screen_by_place[place].get("in_ide", false))
	return false


func is_ai_cheater(place: String) -> bool:
	var manager = _get_manager()
	if manager == null:
		return false
	var st = manager.by_place(place)
	if st == null:
		return false
	return bool(st.is_cheating()) or float(st.copied) > 0.0


func _build_vs_ui(vp: SubViewport, place: String, student_name: String) -> Dictionary:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp.add_child(root)

	# Фон Visual Studio (#1E1E1E)
	var bg := ColorRect.new()
	bg.color = Color(0.118, 0.118, 0.118)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)

	# Верхняя панель заголовка
	var top_bar := ColorRect.new()
	top_bar.color = Color(0.18, 0.18, 0.2)
	top_bar.anchor_right = 1.0
	top_bar.offset_bottom = 24.0
	root.add_child(top_bar)

	var title := Label.new()
	title.text = "ConsoleApp (%s · %s) - Microsoft Visual Studio" % [place, student_name]
	title.offset_left = 8.0
	title.offset_top = 3.0
	title.add_theme_font_size_override("font_size", 11)
	title.add_theme_color_override("font_color", Color(0.84, 0.84, 0.88))
	root.add_child(title)

	# Вкладка Program.cs*
	var tab := ColorRect.new()
	tab.color = Color(0.0, 0.48, 0.8)
	tab.offset_left = 30.0
	tab.offset_top = 24.0
	tab.offset_right = 128.0
	tab.offset_bottom = 44.0
	root.add_child(tab)

	var tab_lbl := Label.new()
	tab_lbl.text = "Program.cs*"
	tab_lbl.offset_left = 38.0
	tab_lbl.offset_top = 26.0
	tab_lbl.add_theme_font_size_override("font_size", 11)
	tab_lbl.add_theme_color_override("font_color", Color(1, 1, 1))
	root.add_child(tab_lbl)

	# Левая полоса номеров строк
	var gutter := ColorRect.new()
	gutter.color = Color(0.145, 0.145, 0.145)
	gutter.offset_top = 44.0
	gutter.offset_right = 28.0
	gutter.anchor_bottom = 1.0
	gutter.offset_bottom = -18.0
	root.add_child(gutter)

	var nums := Label.new()
	nums.text = "1\n2\n3\n4\n5\n6\n7\n8\n9\n10\n11\n12\n13"
	nums.offset_left = 6.0
	nums.offset_top = 46.0
	nums.offset_bottom = 248.0
	nums.clip_text = true
	nums.add_theme_font_size_override("font_size", 10)
	nums.add_theme_color_override("font_color", Color(0.35, 0.6, 0.68))
	root.add_child(nums)

	# Solution Explorer справа
	var explorer := ColorRect.new()
	explorer.color = Color(0.145, 0.145, 0.15)
	explorer.anchor_left = 1.0
	explorer.anchor_right = 1.0
	explorer.anchor_bottom = 1.0
	explorer.offset_left = -102.0
	explorer.offset_top = 24.0
	explorer.offset_bottom = -18.0
	root.add_child(explorer)

	var exp_lbl := Label.new()
	exp_lbl.text = "Solution\n▼ ConsoleApp\n  Properties\n  References\n  App.config\n  Program.cs"
	exp_lbl.anchor_left = 1.0
	exp_lbl.anchor_right = 1.0
	exp_lbl.offset_left = -96.0
	exp_lbl.offset_top = 30.0
	exp_lbl.add_theme_font_size_override("font_size", 10)
	exp_lbl.add_theme_color_override("font_color", Color(0.75, 0.78, 0.8))
	root.add_child(exp_lbl)

	# Нижняя синяя полоса статуса VS
	var status := ColorRect.new()
	status.color = Color(0.0, 0.48, 0.8)
	status.anchor_top = 1.0
	status.anchor_right = 1.0
	status.anchor_bottom = 1.0
	status.offset_top = -18.0
	root.add_child(status)

	var st_lbl := Label.new()
	st_lbl.text = "Ready   C#   Ln 12"
	st_lbl.anchor_top = 1.0
	st_lbl.anchor_bottom = 1.0
	st_lbl.offset_left = 8.0
	st_lbl.offset_top = -17.0
	st_lbl.add_theme_font_size_override("font_size", 10)
	st_lbl.add_theme_color_override("font_color", Color(1, 1, 1))
	root.add_child(st_lbl)

	# Основное окно кода
	var code_lbl := RichTextLabel.new()
	code_lbl.bbcode_enabled = true
	code_lbl.scroll_following = true
	code_lbl.offset_left = 34.0
	code_lbl.offset_top = 46.0
	code_lbl.anchor_right = 1.0
	code_lbl.anchor_bottom = 1.0
	code_lbl.offset_right = -106.0
	code_lbl.offset_bottom = -20.0
	code_lbl.add_theme_font_size_override("normal_font_size", 11)
	root.add_child(code_lbl)

	# Состояния ученика: GPT, поиск, Classroom, сдача, готово
	var state_layer := Control.new()
	state_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	state_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(state_layer)

	var ide_pack: Dictionary = _make_ide_loading_overlay(state_layer, student_name)
	var overlays := {
		"off": _make_off_overlay(state_layer),
		"boot": _make_boot_overlay(state_layer),
		"boot_fail": _make_boot_fail_overlay(state_layer),
		"desktop": _make_desktop_overlay(state_layer, student_name),
		"ide_loading": ide_pack["root"],
		"gpt": _make_gpt_overlay(state_layer),
		"search": _make_search_overlay(state_layer),
		"classroom": _make_classroom_overlay(state_layer),
		"docs": _make_docs_overlay(state_layer),
		"console": _make_console_overlay(state_layer, place),
		"submit": _make_submit_overlay(state_layer),
		"done": _make_done_overlay(state_layer),
		"sleep": _make_sleep_overlay(state_layer),
	}

	# Оверлей блокировки ПК (синхронно отображается и на 3D-мониторе, и в Veyon)
	var lock_overlay := ColorRect.new()
	lock_overlay.visible = false
	lock_overlay.color = Color(0.05, 0.06, 0.08, 0.90)
	lock_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(lock_overlay)

	var lock_lbl := Label.new()
	lock_lbl.text = "🔒 ЗАБЛОКИРОВАНО"
	lock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lock_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lock_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lock_lbl.add_theme_font_size_override("font_size", 20)
	lock_lbl.add_theme_color_override("font_color", Color(0.95, 0.35, 0.35))
	lock_overlay.add_child(lock_lbl)

	return {
		"code_label": code_lbl,
		"lock_overlay": lock_overlay,
		"overlays": overlays,
		"ide_bar": ide_pack["bar"],
	}


func _make_overlay(parent: Control, color: Color) -> ColorRect:
	var bg := ColorRect.new()
	bg.color = color
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.visible = false
	parent.add_child(bg)
	return bg


func _overlay_label(parent: Control, text: String, x: float, y: float, w: float, h: float, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.position = Vector2(x, y)
	label.size = Vector2(w, h)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


const Win10BootScript = preload("res://scripts/ui/win10_boot_screen.gd")


func _make_off_overlay(parent: Control) -> ColorRect:
	return _make_overlay(parent, Color(0.0, 0.0, 0.0, 1.0))


func _make_boot_overlay(parent: Control) -> ColorRect:
	var bg := _make_overlay(parent, Color(0.0, 0.0, 0.0, 1.0))
	var win_boot := Win10BootScript.new()
	win_boot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.add_child(win_boot)
	return bg


func _make_boot_fail_overlay(parent: Control) -> ColorRect:
	# Если ПК на уроке не включился/сломан, экран остаётся просто чёрным.
	return _make_overlay(parent, Color(0.0, 0.0, 0.0, 1.0))


func _make_ide_loading_overlay(parent: Control, student_name: String) -> Dictionary:
	var bg := _make_overlay(parent, Color(0.08, 0.06, 0.14, 0.96))
	var card := ColorRect.new()
	card.color = Color(0.24, 0.14, 0.42)
	card.position = Vector2(90, 62)
	card.size = Vector2(300, 146)
	bg.add_child(card)
	_overlay_label(card, "Visual Studio 2022", 18, 18, 264, 28, 17, Color(0.96, 0.95, 1.0))
	_overlay_label(card, "Открытие проекта... (%s)" % student_name, 18, 56, 264, 24, 11, Color(0.82, 0.78, 0.92))
	var track := ColorRect.new()
	track.color = Color(0.14, 0.08, 0.24)
	track.position = Vector2(18, 102)
	track.size = Vector2(240, 10)
	card.add_child(track)
	var bar := ColorRect.new()
	bar.color = Color(0.56, 0.38, 0.96)
	bar.position = Vector2(18, 102)
	bar.size = Vector2(0, 10)
	card.add_child(bar)
	return {"root": bg, "bar": bar}


func _overlay_panel(parent: Control, x: float, y: float, w: float, h: float, bg: Color, border: Color = Color.TRANSPARENT, radius: int = 0) -> Panel:
	var p := Panel.new()
	p.position = Vector2(x, y)
	p.size = Vector2(w, h)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	if border.a > 0.0:
		st.border_color = border
		st.set_border_width_all(1)
	if radius > 0:
		st.set_corner_radius_all(radius)
	p.add_theme_stylebox_override("panel", st)
	parent.add_child(p)
	return p


func _make_desktop_overlay(parent: Control, student_name: String) -> ColorRect:
	# Рабочий стол Windows 10 с реальными обоями из assets/ui/win10_wallpaper.png
	var bg := _make_overlay(parent, Color(0.03, 0.14, 0.30))

	var wp_tex := load("res://assets/ui/win10_wallpaper.png") as Texture2D
	if wp_tex != null:
		var wp := TextureRect.new()
		wp.texture = wp_tex
		wp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		wp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		wp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		wp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.add_child(wp)

	# Столбик ярлыков слева как на учительском ПК
	var gpt_tex := load("res://assets/ui/gpt_icon.png") as Texture2D
	var icons_cfg: Array = [
		["PC", "Этот ПК", Color(0.18, 0.50, 0.84), null],
		["VS", "Visual Studio", Color(0.45, 0.22, 0.78), null],
		["G", "Google", Color(0.12, 0.58, 0.34), null],
		["GPT", "ChatGPT", Color(0.12, 0.14, 0.16), gpt_tex],
	]
	for idx in range(icons_cfg.size()):
		var ic: Array = icons_cfg[idx]
		var y_pos: float = 10.0 + float(idx) * 56.0
		_overlay_panel(bg, 8.0, y_pos, 58.0, 50.0, Color(0.04, 0.08, 0.16, 0.45), Color(1.0, 1.0, 1.0, 0.12), 4)
		var tex: Texture2D = ic[3] as Texture2D
		if tex != null:
			var icon_rect := TextureRect.new()
			icon_rect.texture = tex
			icon_rect.position = Vector2(24.0, y_pos + 4.0)
			icon_rect.size = Vector2(26.0, 26.0)
			icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bg.add_child(icon_rect)
		else:
			_overlay_panel(bg, 24.0, y_pos + 5.0, 26.0, 24.0, ic[2], Color(1.0, 1.0, 1.0, 0.28), 5)
			var it := _overlay_label(bg, str(ic[0]), 24.0, y_pos + 9.0, 26.0, 18.0, 9, Color.WHITE)
			it.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var lbl := _overlay_label(bg, str(ic[1]), 8.0, y_pos + 32.0, 58.0, 15.0, 8, Color(0.96, 0.98, 1.0))
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# Чёрная панель задач Windows 10 с кнопкой Пуск, SVG-лупой и часами
	var taskbar := _overlay_panel(bg, 0.0, 242.0, 480.0, 28.0, Color(0.04, 0.04, 0.05, 0.98), Color(0.18, 0.20, 0.24))
	for px in [0.0, 6.0]:
		for py in [0.0, 6.0]:
			var sq := ColorRect.new()
			sq.color = Color(0.28, 0.72, 0.98)
			sq.position = Vector2(10.0 + px, 8.0 + py)
			sq.size = Vector2(5.0, 5.0)
			sq.mouse_filter = Control.MOUSE_FILTER_IGNORE
			taskbar.add_child(sq)

	var sr_tex := load("res://assets/ui/search_icon.svg") as Texture2D
	if sr_tex != null:
		var sr := TextureRect.new()
		sr.texture = sr_tex
		sr.position = Vector2(32.0, 7.0)
		sr.size = Vector2(14.0, 14.0)
		sr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		taskbar.add_child(sr)

	_overlay_panel(taskbar, 56.0, 4.0, 22.0, 20.0, Color(0.14, 0.16, 0.20), Color(0.32, 0.62, 0.95), 3)
	_overlay_label(taskbar, "VS", 56.0, 6.0, 22.0, 16.0, 8, Color(0.86, 0.90, 1.0)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_panel(taskbar, 84.0, 4.0, 22.0, 20.0, Color(0.12, 0.14, 0.18), Color.TRANSPARENT, 3)
	_overlay_label(taskbar, "G", 84.0, 6.0, 22.0, 16.0, 9, Color(0.68, 0.92, 0.78)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_overlay_label(taskbar, student_name, 120.0, 6.0, 240.0, 16.0, 9, Color(0.76, 0.80, 0.86))
	_overlay_label(taskbar, "09:05", 434.0, 6.0, 40.0, 16.0, 9, Color(0.90, 0.94, 0.98)).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return bg


func _make_gpt_overlay(parent: Control) -> ColorRect:
	# Тёмный интерфейс ChatGPT в стиле GptWindow преподавателя
	var bg := _make_overlay(parent, Color(0.129, 0.129, 0.129))

	# Левый сайдбар как у учителя
	_overlay_panel(bg, 0.0, 0.0, 108.0, 270.0, Color(0.09, 0.09, 0.09), Color(0.20, 0.20, 0.22))
	_overlay_panel(bg, 8.0, 8.0, 92.0, 22.0, Color(0.16, 0.17, 0.19), Color(0.28, 0.28, 0.30), 4)
	_overlay_label(bg, "✎  Новый чат", 14.0, 11.0, 82.0, 16.0, 9, Color(0.92, 0.92, 0.92))
	_overlay_panel(bg, 8.0, 40.0, 92.0, 22.0, Color(0.17, 0.18, 0.21), Color.TRANSPARENT, 4)
	_overlay_label(bg, "ЛР №23 (C#)", 13.0, 44.0, 84.0, 15.0, 9, Color(0.94, 0.94, 0.96))
	_overlay_label(bg, "Рекурсия факториал", 13.0, 70.0, 84.0, 15.0, 8, Color(0.62, 0.65, 0.70))
	_overlay_label(bg, "StringBuilder C#", 13.0, 90.0, 84.0, 15.0, 8, Color(0.62, 0.65, 0.70))

	# Шапка окна ChatGPT
	var gpt_tex := load("res://assets/ui/gpt_icon.png") as Texture2D
	if gpt_tex != null:
		var g_ico := TextureRect.new()
		g_ico.texture = gpt_tex
		g_ico.position = Vector2(118.0, 7.0)
		g_ico.size = Vector2(16.0, 16.0)
		g_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		g_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		g_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.add_child(g_ico)
	_overlay_label(bg, "ChatGPT · Помощник", 138.0, 6.0, 220.0, 20.0, 11, Color(0.92, 0.92, 0.92))
	_overlay_label(bg, "×", 458.0, 5.0, 16.0, 18.0, 12, Color(0.75, 0.78, 0.82))

	# Пузырь вопроса студента (справа, в стиле GPT_INPUT)
	_overlay_panel(bg, 206.0, 34.0, 260.0, 28.0, Color(0.184, 0.184, 0.184), Color(0.26, 0.26, 0.28), 8)
	_overlay_label(bg, "Напиши готовый код для ЛР №23 на C#", 214.0, 40.0, 244.0, 18.0, 9, Color(0.94, 0.95, 0.97))

	# Пузырь ответа GPT с кодом
	_overlay_panel(bg, 118.0, 70.0, 348.0, 146.0, Color(0.15, 0.155, 0.17), Color(0.24, 0.25, 0.28), 8)
	_overlay_label(bg, "Вот готовое решение по шаблонам и рекурсии:", 126.0, 75.0, 330.0, 18.0, 9, Color(0.86, 0.88, 0.92))
	_overlay_panel(bg, 126.0, 96.0, 332.0, 112.0, Color(0.085, 0.09, 0.11), Color(0.20, 0.22, 0.26), 6)
	_overlay_label(bg, "using System;\nstatic int Fact(int n) {\n    if (n <= 1) return 1;\n    return n * Fact(n - 1);\n}\nConsole.WriteLine(Fact(5));", 134.0, 102.0, 316.0, 100.0, 9, Color(0.68, 0.90, 0.78))

	# Нижняя пилюля ввода как в GptWindow
	_overlay_panel(bg, 122.0, 226.0, 342.0, 32.0, Color(0.184, 0.184, 0.184), Color(0.26, 0.26, 0.26), 14)
	_overlay_label(bg, "Спросите что-нибудь у ChatGPT...", 136.0, 234.0, 260.0, 16.0, 9, Color(0.56, 0.60, 0.65))
	_overlay_panel(bg, 434.0, 230.0, 24.0, 24.0, Color(0.32, 0.34, 0.38), Color.TRANSPARENT, 12)
	_overlay_label(bg, "↑", 434.0, 232.0, 24.0, 20.0, 11, Color.WHITE).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return bg


func _make_search_overlay(parent: Control) -> ColorRect:
	# Поиск Google в том же браузере, что и окно Google у преподавателя
	var bg := _make_overlay(parent, Color(0.985, 0.988, 0.992))
	_overlay_panel(bg, 0.0, 0.0, 480.0, 24.0, Color(0.16, 0.18, 0.22))
	_overlay_panel(bg, 12.0, 4.0, 424.0, 16.0, Color(0.11, 0.125, 0.155), Color.TRANSPARENT, 8)
	_overlay_label(bg, "https://google.com/search?q=рекурсия+c%23+пример", 22.0, 4.0, 400.0, 16.0, 8, Color(0.86, 0.90, 0.96))
	_overlay_label(bg, "×", 456.0, 3.0, 16.0, 18.0, 12, Color(0.88, 0.90, 0.94))

	_overlay_label(bg, "Google", 16.0, 32.0, 86.0, 22.0, 15, Color(0.18, 0.42, 0.85))
	_overlay_panel(bg, 98.0, 31.0, 340.0, 24.0, Color.WHITE, Color(0.78, 0.81, 0.85), 12)
	_overlay_label(bg, "рекурсия c# пример функции", 110.0, 35.0, 290.0, 16.0, 10, Color(0.14, 0.15, 0.18))
	_overlay_label(bg, "Все     Код     Форумы", 18.0, 62.0, 220.0, 16.0, 9, Color(0.14, 0.44, 0.86))
	_overlay_panel(bg, 0.0, 78.0, 480.0, 1.0, Color(0.86, 0.88, 0.90))

	_overlay_panel(bg, 16.0, 88.0, 448.0, 76.0, Color.WHITE, Color(0.86, 0.88, 0.91), 6)
	_overlay_label(bg, "stackoverflow.com › questions › recursion", 26.0, 94.0, 380.0, 14.0, 9, Color(0.14, 0.48, 0.22))
	_overlay_label(bg, "Пример рекурсивной функции в C# (готовый код)", 26.0, 110.0, 420.0, 18.0, 11, Color(0.10, 0.28, 0.78))
	_overlay_label(bg, "static int Fact(int n) => n <= 1 ? 1 : n * Fact(n - 1);", 26.0, 132.0, 420.0, 24.0, 9, Color(0.28, 0.30, 0.34))

	_overlay_panel(bg, 16.0, 174.0, 448.0, 76.0, Color.WHITE, Color(0.86, 0.88, 0.91), 6)
	_overlay_label(bg, "metanit.com › sharp › tutorial", 26.0, 180.0, 380.0, 14.0, 9, Color(0.14, 0.48, 0.22))
	_overlay_label(bg, "Рекурсия в C#: разбор и готовые задачи", 26.0, 196.0, 420.0, 18.0, 11, Color(0.10, 0.28, 0.78))
	_overlay_label(bg, "Готовый шаблон метода с проверкой базового случая и циклом...", 26.0, 218.0, 420.0, 24.0, 9, Color(0.28, 0.30, 0.34))
	return bg


func _make_classroom_overlay(parent: Control) -> ColorRect:
	# Google Класс ученика в том же интерфейсе браузера, что и GoogleWindow у преподавателя
	var bg := _make_overlay(parent, Color(0.99, 0.995, 1.0))

	# Верхняя панель браузера и URL
	_overlay_panel(bg, 0.0, 0.0, 480.0, 24.0, Color(0.16, 0.18, 0.22))
	_overlay_panel(bg, 12.0, 4.0, 424.0, 16.0, Color(0.11, 0.125, 0.155), Color.TRANSPARENT, 8)
	_overlay_label(bg, "https://classroom.google.com  |  ЛР № 23 ( шаблоны ) - Класс", 22.0, 4.0, 405.0, 16.0, 8, Color(0.86, 0.90, 0.96))
	_overlay_label(bg, "×", 456.0, 3.0, 16.0, 18.0, 12, Color(0.88, 0.90, 0.94))

	# Шапка Google Класс
	_overlay_panel(bg, 0.0, 24.0, 480.0, 28.0, Color(0.98, 0.985, 0.99), Color(0.86, 0.88, 0.90))
	_overlay_panel(bg, 12.0, 30.0, 16.0, 16.0, Color(0.12, 0.56, 0.32), Color.TRANSPARENT, 3)
	_overlay_label(bg, "Класс  >  ТРПО ПО-2409", 34.0, 29.0, 260.0, 18.0, 11, Color(0.22, 0.25, 0.28))

	# Левое мини-меню
	_overlay_label(bg, "Главная\nКалендарь\nКурсы", 10.0, 62.0, 68.0, 64.0, 9, Color(0.38, 0.40, 0.44))
	_overlay_label(bg, "Задания", 10.0, 118.0, 68.0, 16.0, 9, Color(0.11, 0.42, 0.85))

	# Центральная карточка ЛР № 23 и готовый код
	_overlay_label(bg, "ЛР № 23 ( шаблоны )", 82.0, 60.0, 240.0, 22.0, 14, Color(0.15, 0.17, 0.20))
	_overlay_label(bg, "Преподаватель · 100 баллов", 82.0, 82.0, 220.0, 14.0, 8, Color(0.42, 0.45, 0.50))
	_overlay_panel(bg, 82.0, 99.0, 236.0, 28.0, Color(0.98, 0.99, 1.0), Color(0.82, 0.85, 0.89), 5)
	_overlay_label(bg, "лр 23 порожд структ паттерны.docx", 88.0, 105.0, 224.0, 16.0, 8, Color(0.15, 0.18, 0.22))

	_overlay_panel(bg, 82.0, 134.0, 236.0, 122.0, Color(0.11, 0.12, 0.14), Color(0.22, 0.26, 0.30), 6)
	_overlay_label(bg, "using System;\nclass Program {\n    static void Main() {\n        int n = int.Parse(Console.ReadLine());\n        Console.WriteLine(Fact(n));\n    }\n}", 90.0, 140.0, 220.0, 110.0, 9, Color(0.76, 0.90, 0.82))

	# Правая карточка "Мои задания" как на референсе Classroom
	_overlay_panel(bg, 330.0, 60.0, 138.0, 120.0, Color.WHITE, Color(0.84, 0.86, 0.89), 8)
	_overlay_label(bg, "Мои задания", 340.0, 68.0, 80.0, 16.0, 10, Color(0.16, 0.18, 0.22))
	_overlay_label(bg, "Сдано", 422.0, 69.0, 38.0, 14.0, 8, Color(0.12, 0.58, 0.28))
	_overlay_panel(bg, 340.0, 90.0, 118.0, 32.0, Color(0.97, 0.98, 1.0), Color(0.84, 0.86, 0.90), 5)
	_overlay_label(bg, "ЛР23_ТРПО.docx\nMicrosoft Word", 346.0, 94.0, 108.0, 26.0, 8, Color(0.20, 0.24, 0.28))
	_overlay_panel(bg, 340.0, 134.0, 118.0, 24.0, Color(0.95, 0.96, 0.98), Color(0.78, 0.82, 0.86), 10)
	_overlay_label(bg, "Отменить отправку", 342.0, 138.0, 114.0, 16.0, 8, Color(0.16, 0.38, 0.72)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return bg


func _make_docs_overlay(parent: Control) -> ColorRect:
	# Официальная документация Microsoft Learn по C# (безобидное окно для честного ученика)
	var bg := _make_overlay(parent, Color(0.975, 0.98, 0.99))
	_overlay_panel(bg, 0.0, 0.0, 480.0, 24.0, Color(0.16, 0.18, 0.22))
	_overlay_panel(bg, 12.0, 4.0, 424.0, 16.0, Color(0.11, 0.125, 0.155), Color.TRANSPARENT, 8)
	_overlay_label(bg, "https://learn.microsoft.com/ru-ru/dotnet/csharp", 22.0, 4.0, 405.0, 16.0, 8, Color(0.82, 0.92, 0.98))
	_overlay_label(bg, "×", 456.0, 3.0, 16.0, 18.0, 12, Color(0.88, 0.90, 0.94))

	_overlay_panel(bg, 0.0, 24.0, 480.0, 28.0, Color(0.96, 0.97, 0.99), Color(0.84, 0.87, 0.91))
	_overlay_panel(bg, 12.0, 30.0, 16.0, 16.0, Color(0.15, 0.42, 0.78), Color.TRANSPARENT, 3)
	_overlay_label(bg, "Microsoft Learn · Документация C# (.NET)", 34.0, 29.0, 280.0, 18.0, 11, Color(0.16, 0.20, 0.28))
	_overlay_panel(bg, 354.0, 29.0, 114.0, 18.0, Color(0.88, 0.94, 1.0), Color(0.66, 0.80, 0.96), 4)
	_overlay_label(bg, "Справка (можно)", 356.0, 30.0, 110.0, 16.0, 8, Color(0.10, 0.36, 0.68)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_overlay_label(bg, "Класс List<T> и StringBuilder", 16.0, 60.0, 380.0, 22.0, 14, Color(0.12, 0.14, 0.18))
	_overlay_label(bg, "Пространства имён: System.Collections.Generic, System.Text", 16.0, 82.0, 440.0, 14.0, 9, Color(0.42, 0.46, 0.52))
	_overlay_panel(bg, 16.0, 102.0, 448.0, 72.0, Color.WHITE, Color(0.84, 0.86, 0.90), 5)
	_overlay_label(bg, "Синтаксис и назначение:\nСтроки в C# неизменяемы. Для частой конкатенации в цикле\nрекомендуется использовать буфер StringBuilder(capacity).", 26.0, 108.0, 428.0, 56.0, 10, Color(0.20, 0.23, 0.28))
	_overlay_panel(bg, 16.0, 182.0, 448.0, 74.0, Color(0.95, 0.96, 0.98), Color(0.82, 0.85, 0.89), 5)
	_overlay_label(bg, "// Пример из официальной документации\nvar sb = new StringBuilder();\nsb.Append(\"Результат: \").Append(value);", 26.0, 190.0, 428.0, 58.0, 10, Color(0.16, 0.28, 0.44))
	return bg


func _make_console_overlay(parent: Control, place: String) -> ColorRect:
	# Консоль отладки ConsoleApp.exe (безобидное окно тестирования кода)
	var bg := _make_overlay(parent, Color(0.055, 0.055, 0.065))
	_overlay_panel(bg, 0.0, 0.0, 480.0, 24.0, Color(0.92, 0.93, 0.95))
	_overlay_label(bg, "C:\\repos\\ConsoleApp\\bin\\Debug\\ConsoleApp.exe", 10.0, 4.0, 410.0, 16.0, 9, Color(0.12, 0.14, 0.18))
	_overlay_label(bg, "×", 458.0, 3.0, 16.0, 18.0, 12, Color(0.20, 0.22, 0.26))

	_overlay_label(bg, "=== Отладочный запуск ConsoleApp (%s) ===" % place, 14.0, 36.0, 450.0, 20.0, 11, Color(0.60, 0.88, 1.0))
	_overlay_label(bg, "[BUILD] Сборка проекта завершена (0 errors, 0 warnings)", 14.0, 64.0, 450.0, 18.0, 10, Color(0.82, 0.85, 0.88))
	_overlay_label(bg, "[TEST 1] Входные данные: 5  -> Вывод: 120   [PASS]", 14.0, 90.0, 450.0, 18.0, 10, Color(0.45, 0.92, 0.56))
	_overlay_label(bg, "[TEST 2] Входные данные: 0  -> Вывод: 1     [PASS]", 14.0, 112.0, 450.0, 18.0, 10, Color(0.45, 0.92, 0.56))
	_overlay_label(bg, "[TEST 3] Граничный случай   -> Защита OK   [PASS]", 14.0, 134.0, 450.0, 18.0, 10, Color(0.45, 0.92, 0.56))
	_overlay_label(bg, "ConsoleApp.exe (process 14820) exited with code 0.", 14.0, 174.0, 450.0, 18.0, 10, Color(0.75, 0.78, 0.82))
	_overlay_label(bg, "Press any key to close this window . . . _", 14.0, 200.0, 450.0, 18.0, 10, Color(0.88, 0.88, 0.90))
	return bg


func _make_submit_overlay(parent: Control) -> ColorRect:
	var bg := _make_overlay(parent, Color(0.05, 0.06, 0.09, 0.92))
	_overlay_label(bg, "СДАЧА РАБОТЫ", 0, 95, 480, 28, 18, Color(0.95, 0.8, 0.3))
	_overlay_label(bg, "Отправка файла...", 0, 128, 480, 20, 11, Color(0.8, 0.8, 0.8))
	return bg


func _make_done_overlay(parent: Control) -> ColorRect:
	var bg := _make_overlay(parent, Color(0.04, 0.1, 0.06, 0.92))
	_overlay_label(bg, "РАБОТА СДАНА", 0, 110, 480, 28, 18, Color(0.4, 0.95, 0.5))
	return bg


func _make_sleep_overlay(parent: Control) -> ColorRect:
	var bg := _make_overlay(parent, Color(0.03, 0.035, 0.05, 0.94))
	var t1 := _overlay_label(bg, "Режим ожидания", 0, 102, 480, 26, 16, Color(0.55, 0.65, 0.8))
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var t2 := _overlay_label(bg, "Ученик уснул на уроке (Zzz)", 0, 134, 480, 22, 12, Color(0.45, 0.52, 0.62))
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return bg


func _highlight_csharp(src: String) -> String:
	var escaped := src.replace("[", "[lb]")
	var lines := escaped.split("\n")
	var keywords := [
		"using", "namespace", "class", "static", "void", "string",
		"int", "double", "bool", "var", "new", "public", "private",
		"sealed", "readonly", "return", "true", "false", "throw",
	]
	var flow := ["while", "foreach", "for", "if", "else", "in", "where"]
	var types := ["Console", "List", "StringBuilder", "Enumerable", "ArgumentNullException", "ReadOnlySpan"]

	for i in range(lines.size()):
		var line := lines[i]
		if line.strip_edges().begins_with("//"):
			lines[i] = "[color=#6a9955]" + line + "[/color]"
			continue

		for kw in keywords:
			line = line.replace(kw + " ", "[color=#569cd6]" + kw + "[/color] ")
		for fl in flow:
			line = line.replace(fl + " ", "[color=#d8a0df]" + fl + "[/color] ")
		for tp in types:
			line = line.replace(tp, "[color=#4ec9b0]" + tp + "[/color]")
		lines[i] = line

	return "[color=#d4d4d4]" + "\n".join(lines) + "[/color]"