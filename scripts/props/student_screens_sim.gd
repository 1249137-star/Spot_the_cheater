extends Node

## Симулятор 15 экранов учеников: каждый студент в реальном времени
## печатает свой уникальный код на C# в интерфейсе Visual Studio (тёмная тема).
## Единые текстуры SubViewport выводятся на 3D-мониторы и напрямую в Veyon Master.

const StudentRegistry = preload("res://scripts/students/student_registry.gd")
const StudentStateScript = preload("res://scripts/students/student_state.gd")

const AI_PLACES: PackedStringArray = ["T3", "L3", "R2", "C1", "C3"]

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


func _ready() -> void:
	add_to_group("student_screens_sim")
	_rng.randomize()
	_setup_screens.call_deferred()


func _get_manager():
	if _manager == null:
		_manager = get_tree().get_first_node_in_group("student_manager")
	return _manager


func _setup_screens() -> void:
	var root := get_tree().current_scene
	if root == null:
		return

	for place in StudentRegistry.places():
		var vp := SubViewport.new()
		vp.name = "Viewport_" + place
		vp.size = Vector2i(480, 270)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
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
		var is_ai: bool = place in AI_PLACES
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
			"is_ai": is_ai,
			"powered": powered_on,
			"broken": false,
			"locked": false,
			"in_ide": true,
			"boot_stage": 3 if powered_on else 0,
			"boot_t": 0.0,
			"dur_boot": 5.0,
			"dur_desktop": 6.0,
			"dur_ide": 4.0,
			"timer": _rng.randf_range(0.05, 0.25),
			"speed": _rng.randf_range(0.08, 0.18),
			"paste_cd": _rng.randf_range(1.0, 2.4),
		}
		_screens.append(entry)
		_screen_by_place[place] = entry

		if not powered_on:
			_show_special_overlay(entry, "off")

		code_label.text = _highlight_csharp(full_code.substr(0, start_pos)) + "[color=#dcdcaa]|[/color]"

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
	for item in _screens:
		if not powered_on:
			_apply_item_power(item, false)
		elif not bool(item.get("powered", false)):
			_apply_item_power(item, true)


func set_screen_powered(place: String, value: bool) -> void:
	if not _screen_by_place.has(place):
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


func _show_special_overlay(item: Dictionary, overlay_key: String) -> void:
	var overlays: Dictionary = item["overlays"]
	for key in overlays:
		(overlays[key] as Control).visible = (key == overlay_key)


func _process(delta: float) -> void:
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
				if bt < float(item.get("dur_desktop", 6.0)):
					continue
				item["boot_stage"] = 2
				item["boot_t"] = 0.0
				_show_special_overlay(item, "ide_loading")
				continue
			elif stage == 2:
				var dur_ide: float = maxf(float(item.get("dur_ide", 4.0)), 0.1)
				var bar := item.get("ide_bar") as ColorRect
				if bar != null:
					bar.size.x = 240.0 * clampf(bt / dur_ide, 0.0, 1.0)
				if bt < dur_ide:
					continue
				item["boot_stage"] = 3
				item["in_ide"] = true
				_show_special_overlay(item, "")

		var state := _current_state(item["place"])
		_sync_state_overlays(item, state)

		if state != StudentStateScript.State.WORK:
			continue

		var code: String = item["code"]
		var pos: int = item["pos"]

		if item["is_ai"]:
			item["paste_cd"] -= delta
			if item["paste_cd"] <= 0.0:
				pos += _rng.randi_range(35, 70)
				item["paste_cd"] = _rng.randf_range(1.6, 3.0)
			else:
				continue
		else:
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


func is_locked(place: String) -> bool:
	if _screen_by_place.has(place):
		return bool(_screen_by_place[place]["locked"])
	return false


func is_in_ide(place: String) -> bool:
	if _screen_by_place.has(place):
		return bool(_screen_by_place[place].get("in_ide", false))
	return false


func is_ai_cheater(place: String) -> bool:
	return place in AI_PLACES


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


func _make_off_overlay(parent: Control) -> ColorRect:
	return _make_overlay(parent, Color(0.015, 0.015, 0.02))


func _make_boot_overlay(parent: Control) -> ColorRect:
	var bg := _make_overlay(parent, Color(0.02, 0.025, 0.035))
	var logo_color := Color(0.18, 0.62, 0.95)
	for r in range(2):
		for c in range(2):
			var sq := ColorRect.new()
			sq.color = logo_color
			sq.position = Vector2(216 + c * 25, 72 + r * 25)
			sq.size = Vector2(21, 21)
			bg.add_child(sq)
	var lbl := _overlay_label(bg, "Загрузка Windows...", 0, 148, 480, 26, 13, Color(0.85, 0.88, 0.92))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return bg


func _make_boot_fail_overlay(parent: Control) -> ColorRect:
	var bg := _make_overlay(parent, Color(0.06, 0.24, 0.48))
	var t1 := _overlay_label(bg, "Подготовка Windows (не выключайте ПК)...", 30, 96, 420, 48, 14, Color(0.95, 0.97, 1.0))
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var t2 := _overlay_label(bg, "Профиль не загрузился", 30, 150, 420, 24, 12, Color(0.75, 0.86, 0.98))
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return bg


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


func _make_desktop_overlay(parent: Control, student_name: String) -> ColorRect:
	var bg := _make_overlay(parent, Color(0.05, 0.18, 0.36))
	var wall_tex := load("res://assets/ui/carpet_wallpaper.jpg") as Texture2D
	if wall_tex != null:
		var wall := TextureRect.new()
		wall.texture = wall_tex
		wall.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		wall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		wall.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.add_child(wall)

	var icon := ColorRect.new()
	icon.color = Color(0.36, 0.18, 0.65, 0.95)
	icon.position = Vector2(18, 18)
	icon.size = Vector2(36, 36)
	bg.add_child(icon)
	_overlay_label(bg, "VS", 22, 23, 30, 24, 16, Color.WHITE)
	_overlay_label(bg, "Visual Studio", 10, 56, 84, 18, 10, Color.WHITE)

	var taskbar := ColorRect.new()
	taskbar.color = Color(0.05, 0.05, 0.07, 0.94)
	taskbar.anchor_top = 1.0
	taskbar.anchor_right = 1.0
	taskbar.anchor_bottom = 1.0
	taskbar.offset_top = -22.0
	bg.add_child(taskbar)

	_overlay_label(bg, "Запуск среды разработки... (%s)" % student_name, 14, 250, 440, 18, 11, Color(0.88, 0.92, 0.96))
	return bg


func _make_gpt_overlay(parent: Control) -> ColorRect:
	var bg := _make_overlay(parent, Color(0.129, 0.129, 0.129))
	_overlay_label(bg, "ChatGPT", 12, 6, 220, 24, 15, Color(0.9, 0.9, 0.9))
	_overlay_label(bg, "Ты: объясни, как работает рекурсия", 12, 34, 440, 20, 11, Color(0.6, 0.8, 1.0))
	_overlay_label(bg, "GPT: рекурсия – это когда функция вызывает саму себя. Главное – условие выхода, иначе будет переполнение стека.", 12, 60, 440, 60, 11, Color(0.85, 0.85, 0.85))
	_overlay_label(bg, "Ты: приведи пример на C#", 12, 128, 440, 20, 11, Color(0.6, 0.8, 1.0))
	_overlay_label(bg, "GPT: int Fact(int n) { if (n <= 1) return 1; return n * Fact(n - 1); }", 12, 154, 440, 40, 11, Color(0.85, 0.85, 0.85))
	return bg


func _make_search_overlay(parent: Control) -> ColorRect:
	var bg := _make_overlay(parent, Color(0.97, 0.97, 0.97))
	_overlay_label(bg, "Google", 12, 6, 220, 24, 15, Color(0.2, 0.35, 0.7))
	_overlay_label(bg, "рекурсия c# пример функции", 12, 36, 440, 22, 12, Color(0.15, 0.15, 0.15))
	_overlay_label(bg, "Пример рекурсивной функции в C#", 12, 70, 440, 20, 12, Color(0.1, 0.3, 0.8))
	_overlay_label(bg, "stackoverflow.com › questions › recursion", 12, 92, 440, 16, 10, Color(0.2, 0.5, 0.2))
	_overlay_label(bg, "Рекурсия в C#: примеры и объяснение", 12, 116, 440, 20, 12, Color(0.1, 0.3, 0.8))
	_overlay_label(bg, "metanit.com › sharp › recursion", 12, 138, 440, 16, 10, Color(0.2, 0.5, 0.2))
	return bg


func _make_classroom_overlay(parent: Control) -> ColorRect:
	var bg := _make_overlay(parent, Color(0.97, 0.98, 0.97))
	_overlay_label(bg, "Google Classroom", 12, 6, 260, 24, 15, Color(0.15, 0.4, 0.25))
	_overlay_label(bg, "Лабораторная 3 · готовое решение", 12, 36, 440, 20, 12, Color(0.15, 0.15, 0.15))
	_overlay_label(bg, "Вариант 12 · 100%", 12, 58, 440, 18, 10, Color(0.45, 0.45, 0.45))
	var code_bg := ColorRect.new()
	code_bg.color = Color(0.12, 0.12, 0.12)
	code_bg.position = Vector2(12, 84)
	code_bg.size = Vector2(440, 130)
	code_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(code_bg)
	_overlay_label(code_bg, "using System;\n\nclass Program {\n    static void Main() {\n        int n = int.Parse(Console.ReadLine());\n        Console.WriteLine(Fact(n));\n    }\n}", 10, 8, 420, 120, 10, Color(0.8, 0.85, 0.8))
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