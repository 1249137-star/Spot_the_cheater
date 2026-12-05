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
			"state": -1,
			"code": full_code,
			"pos": start_pos,
			"is_ai": is_ai,
			"locked": false,
			"timer": _rng.randf_range(0.05, 0.25),
			"speed": _rng.randf_range(0.08, 0.18),
			"paste_cd": _rng.randf_range(1.0, 2.4),
		}
		_screens.append(entry)
		_screen_by_place[place] = entry

		code_label.text = _highlight_csharp(full_code.substr(0, start_pos)) + "[color=#dcdcaa]|[/color]"


func _process(delta: float) -> void:
	for item in _screens:
		if item["locked"]:
			continue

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

	var overlays := {
		"gpt": _make_gpt_overlay(state_layer),
		"search": _make_search_overlay(state_layer),
		"classroom": _make_classroom_overlay(state_layer),
		"submit": _make_submit_overlay(state_layer),
		"done": _make_done_overlay(state_layer),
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