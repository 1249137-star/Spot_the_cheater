class_name WhiteboardNyArtist
extends RefCounted

## Процедурный генератор случайных новогодних рисунков маркерами на маркерной доске.
## Рисует только графику (ёлки, снеговики, подарки, шары, снежинки, трости, гирлянду) без текста.

const TEX_W: int = 640
const TEX_H: int = 320

const BG_COLOR := Color(0.945, 0.955, 0.975, 1.0)
const MARKER_PALETTE: Array[Color] = [
	Color(0.10, 0.34, 0.78, 1.0), # синий маркер
	Color(0.11, 0.56, 0.27, 1.0), # зелёный маркер
	Color(0.80, 0.16, 0.18, 1.0), # красный маркер
	Color(0.24, 0.62, 0.88, 1.0), # голубой маркер
	Color(0.90, 0.48, 0.10, 1.0), # оранжевый маркер
	Color(0.62, 0.24, 0.72, 1.0), # фиолетовый маркер
	Color(0.84, 0.64, 0.10, 1.0), # золотой маркер
]


static func create_random_board_material(seed_val: int = -1) -> StandardMaterial3D:
	var rng := RandomNumberGenerator.new()
	if seed_val >= 0:
		rng.seed = seed_val
	else:
		rng.randomize()

	var img := Image.create(TEX_W, TEX_H, false, Image.FORMAT_RGB8)
	img.fill(BG_COLOR)

	# Лёгкая потёртость маркерной доски
	for _i in range(18):
		var sx: int = rng.randi_range(20, TEX_W - 20)
		var sy: int = rng.randi_range(20, TEX_H - 20)
		var sw: int = rng.randi_range(35, 110)
		var sh: int = rng.randi_range(8, 22)
		var tint := Color(0.915, 0.93, 0.955, 1.0)
		_fill_ellipse(img, sx, sy, sw / 2, sh / 2, tint)

	# Верхняя гирлянда или ниточки с шарами
	if rng.randf() < 0.85:
		_draw_top_garland(img, rng)

	# Выбираем 3-4 крупных новогодних рисунка в разных слотах по ширине доски
	var slots: Array[int] = [105, 250, 395, 535]
	var kinds: Array[String] = ["tree", "snowman", "gifts", "ornament", "cane", "sock"]
	_shuffle_strings(kinds, rng)

	var num_big: int = rng.randi_range(3, 4)
	var chosen_slots: Array[int] = slots.duplicate()
	if num_big == 3:
		chosen_slots.remove_at(rng.randi_range(0, chosen_slots.size() - 1))

	# Гарантируем хотя бы ёлку или снеговика в композиции
	var used_kinds: Array[String] = []
	for i in range(chosen_slots.size()):
		var k: String = kinds[i % kinds.size()]
		used_kinds.append(k)
	if not ("tree" in used_kinds) and not ("snowman" in used_kinds):
		used_kinds[0] = "tree" if rng.randf() < 0.5 else "snowman"

	for i in range(chosen_slots.size()):
		var cx: int = chosen_slots[i] + rng.randi_range(-18, 18)
		var cy: int = rng.randi_range(165, 215)
		var sc: float = rng.randf_range(0.82, 1.15)
		match used_kinds[i]:
			"tree":
				_draw_tree(img, rng, cx, cy, sc)
			"snowman":
				_draw_snowman(img, rng, cx, cy, sc)
			"gifts":
				_draw_gifts(img, rng, cx, cy + 25, sc)
			"ornament":
				_draw_big_ornament(img, rng, cx, cy - 25, sc)
			"cane":
				_draw_candy_cane(img, rng, cx, cy, sc)
			"sock":
				_draw_stocking(img, rng, cx, cy - 5, sc)

	# Снежинки и звёздочки по свободному пространству
	var snow_count: int = rng.randi_range(6, 11)
	for _s in range(snow_count):
		var fx: int = rng.randi_range(28, TEX_W - 28)
		var fy: int = rng.randi_range(44, TEX_H - 28)
		var fr: int = rng.randi_range(9, 21)
		var fcol := Color(0.24, 0.62, 0.88, 1.0) if rng.randf() < 0.75 else Color(0.10, 0.34, 0.78, 1.0)
		_draw_snowflake(img, fx, fy, fr, fcol, rng.randf_range(0.0, PI / 3.0))

	var star_count: int = rng.randi_range(3, 6)
	for _st in range(star_count):
		var stx: int = rng.randi_range(30, TEX_W - 30)
		var sty: int = rng.randi_range(45, 130)
		var str_r: int = rng.randi_range(6, 11)
		var scol: Color = MARKER_PALETTE[rng.randi_range(0, MARKER_PALETTE.size() - 1)]
		_draw_star(img, stx, sty, str_r, scol, 2)

	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.26
	return mat


static func _draw_top_garland(img: Image, rng: RandomNumberGenerator) -> void:
	var wire_col := Color(0.18, 0.26, 0.38, 1.0)
	var sag: float = rng.randf_range(14.0, 26.0)
	var base_y: float = rng.randf_range(16.0, 24.0)
	var steps: int = 24
	var prev_pt := Vector2i(14, int(base_y))
	for i in range(1, steps + 1):
		var t: float = float(i) / float(steps)
		var x: int = int(lerpf(14.0, float(TEX_W - 14), t))
		var y: int = int(base_y + sin(t * PI) * sag)
		var cur_pt := Vector2i(x, y)
		_draw_line(img, prev_pt.x, prev_pt.y, cur_pt.x, cur_pt.y, wire_col, 2)
		if i % 2 == 1 and i < steps:
			var bcol: Color = MARKER_PALETTE[rng.randi_range(0, MARKER_PALETTE.size() - 1)]
			_draw_line(img, cur_pt.x, cur_pt.y, cur_pt.x, cur_pt.y + 6, wire_col, 1)
			_fill_circle(img, cur_pt.x, cur_pt.y + 11, 5, bcol)
		prev_pt = cur_pt


static func _draw_tree(img: Image, rng: RandomNumberGenerator, cx: int, cy: int, sc: float) -> void:
	var green := Color(0.11, 0.56, 0.27, 1.0)
	var trunk := Color(0.45, 0.26, 0.14, 1.0)
	var star_col := Color(0.88, 0.64, 0.08, 1.0)

	var h: int = int(125.0 * sc)
	var w: int = int(96.0 * sc)
	var top_y: int = cy - int(float(h) * 0.65)
	var bot_y: int = cy + int(float(h) * 0.35)

	# Ствол
	_draw_rect(img, cx - int(8 * sc), bot_y, cx + int(8 * sc), bot_y + int(18 * sc), trunk, 2)

	# 3 яруса ёлки
	var tiers: int = 3
	for t in range(tiers):
		var t0: float = float(t) / float(tiers)
		var t1: float = float(t + 1) / float(tiers)
		var ty0: int = int(lerpf(float(top_y), float(bot_y), t0 * 0.72))
		var ty1: int = int(lerpf(float(top_y), float(bot_y), t1))
		var tw: int = int(float(w) * (0.42 + 0.58 * t1) * 0.5)
		_draw_line(img, cx, ty0, cx - tw, ty1, green, 3)
		_draw_line(img, cx, ty0, cx + tw, ty1, green, 3)
		_draw_line(img, cx - tw, ty1, cx + tw, ty1, green, 3)

	# Шарики на ёлке
	var balls: int = rng.randi_range(5, 8)
	for _b in range(balls):
		var frac: float = rng.randf_range(0.22, 0.92)
		var by: int = int(lerpf(float(top_y), float(bot_y), frac))
		var max_dx: int = maxi(int(float(w) * 0.38 * frac), 4)
		var bx: int = cx + rng.randi_range(-max_dx, max_dx)
		var bcol: Color = MARKER_PALETTE[rng.randi_range(0, MARKER_PALETTE.size() - 1)]
		_draw_circle(img, bx, by, maxi(int(5 * sc), 3), bcol, 2)

	# Звезда на макушке
	_draw_star(img, cx, top_y - int(8 * sc), maxi(int(12 * sc), 7), star_col, 2)


static func _draw_snowman(img: Image, rng: RandomNumberGenerator, cx: int, cy: int, sc: float) -> void:
	var blue := Color(0.10, 0.34, 0.78, 1.0)
	var red := Color(0.82, 0.18, 0.18, 1.0)
	var orange := Color(0.92, 0.48, 0.10, 1.0)
	var dark := Color(0.16, 0.18, 0.24, 1.0)

	var r_bot: int = int(32.0 * sc)
	var r_mid: int = int(24.0 * sc)
	var r_head: int = int(17.0 * sc)

	var y_bot: int = cy + int(28.0 * sc)
	var y_mid: int = y_bot - r_bot - r_mid + int(4.0 * sc)
	var y_head: int = y_mid - r_mid - r_head + int(3.0 * sc)

	_draw_circle(img, cx, y_bot, r_bot, blue, 3)
	_draw_circle(img, cx, y_mid, r_mid, blue, 3)
	_draw_circle(img, cx, y_head, r_head, blue, 3)

	# Глаза и пуговки
	_fill_circle(img, cx - int(6 * sc), y_head - int(4 * sc), 2, dark)
	_fill_circle(img, cx + int(6 * sc), y_head - int(4 * sc), 2, dark)
	_fill_circle(img, cx, y_mid - int(6 * sc), 2, dark)
	_fill_circle(img, cx, y_mid + int(5 * sc), 2, dark)

	# Морковка
	var dir: int = 1 if rng.randf() < 0.5 else -1
	_draw_line(img, cx, y_head + 1, cx + dir * int(14 * sc), y_head + 3, orange, 3)

	# Шапка / ведро
	var hat_col: Color = red if rng.randf() < 0.6 else dark
	var hat_y: int = y_head - r_head + 2
	_draw_line(img, cx - r_head, hat_y, cx + r_head, hat_y, hat_col, 3)
	_draw_rect(img, cx - int(11 * sc), hat_y - int(18 * sc), cx + int(11 * sc), hat_y, hat_col, 2)

	# Руки-ветки
	_draw_line(img, cx - r_mid, y_mid - 2, cx - r_mid - int(18 * sc), y_mid - int(14 * sc), dark, 2)
	_draw_line(img, cx + r_mid, y_mid - 2, cx + r_mid + int(18 * sc), y_mid - int(14 * sc), dark, 2)


static func _draw_gifts(img: Image, rng: RandomNumberGenerator, cx: int, cy: int, sc: float) -> void:
	var count: int = rng.randi_range(1, 2)
	for i in range(count):
		var gx: int = cx + (0 if count == 1 else (-24 if i == 0 else 24))
		var bw: int = int(rng.randi_range(26, 36) * sc)
		var bh: int = int(rng.randi_range(24, 34) * sc)
		var box_col: Color = MARKER_PALETTE[rng.randi_range(0, MARKER_PALETTE.size() - 1)]
		var rib_col: Color = MARKER_PALETTE[rng.randi_range(0, MARKER_PALETTE.size() - 1)]
		if rib_col == box_col:
			rib_col = Color(0.84, 0.16, 0.18, 1.0)
		_draw_rect(img, gx - bw / 2, cy - bh, gx + bw / 2, cy, box_col, 3)
		_draw_line(img, gx, cy - bh, gx, cy, rib_col, 2)
		_draw_line(img, gx - bw / 2, cy - bh / 2, gx + bw / 2, cy - bh / 2, rib_col, 2)
		_draw_circle(img, gx - 6, cy - bh - 5, 5, rib_col, 2)
		_draw_circle(img, gx + 6, cy - bh - 5, 5, rib_col, 2)


static func _draw_big_ornament(img: Image, rng: RandomNumberGenerator, cx: int, cy: int, sc: float) -> void:
	var r: int = int(28.0 * sc)
	var col: Color = MARKER_PALETTE[rng.randi_range(0, MARKER_PALETTE.size() - 1)]
	var accent := Color(0.88, 0.64, 0.08, 1.0)
	_draw_line(img, cx, 24, cx, cy - r - 6, Color(0.25, 0.30, 0.40, 1.0), 2)
	_draw_rect(img, cx - 7, cy - r - 8, cx + 7, cy - r, accent, 2)
	_draw_circle(img, cx, cy, r, col, 3)
	_draw_line(img, cx - r + 4, cy - 6, cx + r - 4, cy - 6, accent, 2)
	_draw_line(img, cx - r + 4, cy + 6, cx + r - 4, cy + 6, accent, 2)


static func _draw_candy_cane(img: Image, rng: RandomNumberGenerator, cx: int, cy: int, sc: float) -> void:
	var red := Color(0.82, 0.16, 0.18, 1.0)
	var blue := Color(0.10, 0.34, 0.78, 1.0)
	var col := red if rng.randf() < 0.7 else blue
	var h: int = int(74.0 * sc)
	var r: int = int(16.0 * sc)
	_draw_line(img, cx - r, cy - h / 2, cx - r, cy + h / 2, col, 4)
	# Крюк сверху
	for a_step in range(12):
		var a0: float = PI + float(a_step) / 12.0 * PI
		var a1: float = PI + float(a_step + 1) / 12.0 * PI
		var x0: int = cx + int(cos(a0) * float(r))
		var y0: int = cy - h / 2 + int(sin(a0) * float(r))
		var x1: int = cx + int(cos(a1) * float(r))
		var y1: int = cy - h / 2 + int(sin(a1) * float(r))
		_draw_line(img, x0, y0, x1, y1, col, 4)


static func _draw_stocking(img: Image, rng: RandomNumberGenerator, cx: int, cy: int, sc: float) -> void:
	var col: Color = Color(0.82, 0.16, 0.18, 1.0) if rng.randf() < 0.75 else Color(0.11, 0.56, 0.27, 1.0)
	var cuff := Color(0.24, 0.62, 0.88, 1.0)
	var w: int = int(26.0 * sc)
	var h: int = int(52.0 * sc)
	_draw_rect(img, cx - w / 2, cy - h / 2, cx + w / 2, cy - h / 2 + int(12 * sc), cuff, 2)
	_draw_line(img, cx - w / 2 + 2, cy - h / 2 + int(12 * sc), cx - w / 2 + 2, cy + h / 2, col, 3)
	_draw_line(img, cx + w / 2 - 2, cy - h / 2 + int(12 * sc), cx + w / 2 - 2, cy + h / 2 - int(14 * sc), col, 3)
	_draw_line(img, cx + w / 2 - 2, cy + h / 2 - int(14 * sc), cx + w, cy + h / 2, col, 3)
	_draw_line(img, cx - w / 2 + 2, cy + h / 2, cx + w, cy + h / 2, col, 3)


static func _draw_snowflake(img: Image, cx: int, cy: int, r: int, col: Color, angle_offset: float) -> void:
	for k in range(3):
		var ang: float = angle_offset + float(k) * (PI / 3.0)
		var dx: int = int(roundf(cos(ang) * float(r)))
		var dy: int = int(roundf(sin(ang) * float(r)))
		_draw_line(img, cx - dx, cy - dy, cx + dx, cy + dy, col, 2)
		# Веточки на концах
		if r >= 12:
			var bx: int = int(roundf(cos(ang) * float(r) * 0.65))
			var by: int = int(roundf(sin(ang) * float(r) * 0.65))
			for sign_dir in [-1, 1]:
				var a_b1: float = ang + 0.55
				var a_b2: float = ang - 0.55
				var px: int = cx + bx * sign_dir
				var py: int = cy + by * sign_dir
				_draw_line(img, px, py, px + int(cos(a_b1) * 5.0) * sign_dir, py + int(sin(a_b1) * 5.0) * sign_dir, col, 1)
				_draw_line(img, px, py, px + int(cos(a_b2) * 5.0) * sign_dir, py + int(sin(a_b2) * 5.0) * sign_dir, col, 1)


static func _draw_star(img: Image, cx: int, cy: int, r: int, col: Color, thickness: int) -> void:
	var pts: Array[Vector2i] = []
	for i in range(10):
		var rad: float = float(r) if i % 2 == 0 else float(r) * 0.42
		var ang: float = -PI * 0.5 + float(i) * (PI / 5.0)
		pts.append(Vector2i(cx + int(roundf(cos(ang) * rad)), cy + int(roundf(sin(ang) * rad))))
	for i in range(10):
		var a := pts[i]
		var b := pts[(i + 1) % 10]
		_draw_line(img, a.x, a.y, b.x, b.y, col, thickness)


static func _draw_rect(img: Image, x0: int, y0: int, x1: int, y1: int, col: Color, thickness: int) -> void:
	_draw_line(img, x0, y0, x1, y0, col, thickness)
	_draw_line(img, x1, y0, x1, y1, col, thickness)
	_draw_line(img, x1, y1, x0, y1, col, thickness)
	_draw_line(img, x0, y1, x0, y0, col, thickness)


static func _draw_circle(img: Image, cx: int, cy: int, r: int, col: Color, thickness: int) -> void:
	var steps: int = maxi(16, r * 2)
	var prev := Vector2i(cx + r, cy)
	for i in range(1, steps + 1):
		var ang: float = float(i) / float(steps) * TAU
		var cur := Vector2i(cx + int(roundf(cos(ang) * float(r))), cy + int(roundf(sin(ang) * float(r))))
		_draw_line(img, prev.x, prev.y, cur.x, cur.y, col, thickness)
		prev = cur


static func _fill_circle(img: Image, cx: int, cy: int, r: int, col: Color) -> void:
	var r2: int = r * r
	for dy in range(-r, r + 1):
		var py: int = cy + dy
		if py < 0 or py >= TEX_H:
			continue
		for dx in range(-r, r + 1):
			if dx * dx + dy * dy <= r2:
				var px: int = cx + dx
				if px >= 0 and px < TEX_W:
					img.set_pixel(px, py, col)


static func _fill_ellipse(img: Image, cx: int, cy: int, rx: int, ry: int, col: Color) -> void:
	if rx <= 0 or ry <= 0:
		return
	var rx2: float = float(rx * rx)
	var ry2: float = float(ry * ry)
	for dy in range(-ry, ry + 1):
		var py: int = cy + dy
		if py < 0 or py >= TEX_H:
			continue
		for dx in range(-rx, rx + 1):
			if float(dx * dx) / rx2 + float(dy * dy) / ry2 <= 1.0:
				var px: int = cx + dx
				if px >= 0 and px < TEX_W:
					img.set_pixel(px, py, col)


static func _draw_line(img: Image, x0: int, y0: int, x1: int, y1: int, col: Color, thickness: int) -> void:
	var dx: int = absi(x1 - x0)
	var dy: int = absi(y1 - y0)
	var steps: int = maxi(dx, dy)
	if steps == 0:
		_stamp_pixel(img, x0, y0, col, thickness)
		return
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var px: int = int(roundf(lerpf(float(x0), float(x1), t)))
		var py: int = int(roundf(lerpf(float(y0), float(y1), t)))
		_stamp_pixel(img, px, py, col, thickness)


static func _stamp_pixel(img: Image, cx: int, cy: int, col: Color, thickness: int) -> void:
	var half: int = maxi(0, (thickness - 1) / 2)
	for oy in range(-half, half + 1):
		var py: int = cy + oy
		if py < 0 or py >= TEX_H:
			continue
		for ox in range(-half, half + 1):
			var px: int = cx + ox
			if px >= 0 and px < TEX_W:
				img.set_pixel(px, py, col)


static func _shuffle_strings(arr: Array[String], rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: String = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
