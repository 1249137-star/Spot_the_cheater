class_name UiStyle
extends RefCounted

## Единые дизайн-токены и фабрики стилей UI (Windows 11 Fluent 2, Excel 365,
## ChatGPT Dark, Google Classroom M3, Telegram Night, Veyon Master).

# Windows 11 / Fluent 2
const FLUENT_BG_BASE := Color("#0a0a0d")
const FLUENT_BG_PANEL := Color("#121217")
const FLUENT_BG_CARD := Color("#18181f")
const FLUENT_BG_HOVER := Color("#26161a")
const FLUENT_STROKE_1 := Color("#ef4444")
const FLUENT_STROKE_2 := Color("#7f1d1d")
const FLUENT_STROKE_3 := Color("#2c1d21")
const FLUENT_ACCENT := Color("#dc2626")
const FLUENT_ACCENT_LIGHT := Color("#ef4444")
const FLUENT_NY_ACCENT := Color("#dc2626")

# Excel 365
const EXCEL_GREEN := Color("#107c41")
const EXCEL_GREEN_DARK := Color("#0c5c30")
const EXCEL_RIBBON := Color("#f5f5f5")
const EXCEL_HEAD := Color("#fafafa")
const EXCEL_BORDER := Color("#e0e0e0")
const EXCEL_TEXT := Color("#242424")

# ChatGPT Dark
const GPT_SIDEBAR := Color("#171717")
const GPT_CANVAS := Color("#212121")
const GPT_BUBBLE := Color("#2f2f2f")
const GPT_TEXT := Color("#ececec")
const GPT_MUTED := Color("#b4b4b4")
const GPT_GREEN := Color("#10a37f")

# Google Classroom (Material 3)
const CLS_SHELL := Color("#f0f4f9")
const CLS_WHITE := Color("#ffffff")
const CLS_BLUE := Color("#0b57d0")
const CLS_BLUE_SOFT := Color("#c2e7ff")
const CLS_BLUE_TEXT := Color("#001d35")
const CLS_BORDER := Color("#dadce0")
const CLS_GREEN := Color("#0f9d58")

# Telegram Desktop Night
const TG_SIDEBAR := Color("#17212b")
const TG_CHAT_BG := Color("#0e1621")
const TG_BUBBLE_IN := Color("#182533")
const TG_BUBBLE_OUT := Color("#2b5278")
const TG_SELECT := Color("#2b5278")
const TG_BLUE := Color("#2aabee")
const TG_BORDER := Color("#0f1c26")
const TG_ONLINE := Color("#4dcd5e")
const TG_TEXT := Color("#f5f5f5")
const TG_MUTED := Color("#7f8b99")


static func make_panel(
	bg: Color,
	border: Color = FLUENT_STROKE_3,
	radius: int = 10,
	border_w: int = 1,
	shadow: int = 12,
	pad_h: float = 12.0,
	pad_v: float = 10.0
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	if shadow > 0:
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.34)
		sb.shadow_size = shadow
		sb.shadow_offset = Vector2(0.0, float(shadow) * 0.25)
	return sb


static func style_button(
	btn: Button,
	bg_normal: Color,
	bg_hover: Color,
	bg_pressed: Color,
	border_col: Color = Color(1, 1, 1, 0.14),
	text_col: Color = Color(0.96, 0.97, 0.99),
	radius: int = 6,
	pad_h: float = 14.0,
	pad_v: float = 8.0,
	shadow: int = 4
) -> void:
	if btn == null:
		return
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var n := make_panel(bg_normal, border_col, radius, 1, shadow, pad_h, pad_v)
	var h := make_panel(bg_hover, Color(border_col.r, border_col.g, border_col.b, minf(border_col.a + 0.32, 1.0)), radius, 1, maxi(shadow + 4, 4), pad_h, pad_v)
	var p := make_panel(bg_pressed, border_col, radius, 1, maxi(shadow / 2, 0), pad_h, pad_v)
	var d := make_panel(Color(bg_normal.r, bg_normal.g, bg_normal.b, 0.45), Color(border_col.r, border_col.g, border_col.b, 0.12), radius, 1, 0, pad_h, pad_v)

	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("focus", h)
	btn.add_theme_stylebox_override("pressed", p)
	btn.add_theme_stylebox_override("disabled", d)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_disabled_color", Color(text_col.r, text_col.g, text_col.b, 0.42))
