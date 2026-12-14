class_name W
extends RefCounted
## Small custom-drawn UI widgets and theme helpers for the HUD.

const GOLD := Color(0.851, 0.706, 0.416)
const BRONZE := Color(0.478, 0.353, 0.180)
const INK := Color(0.918, 0.875, 0.769)
const DIM := Color(0.604, 0.518, 0.384)
const SOFT := Color(0.737, 0.663, 0.533)

static func sb(bg: Color, border: Color, radius: int = 6, bw: int = 1, pad: int = 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.6
	s.content_margin_bottom = pad * 0.6
	s.anti_aliasing = true
	return s

static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = A.font
	t.default_font_size = 14
	t.set_color("font_color", "Label", INK)
	t.set_constant("outline_size", "Label", 0)
	var nb := sb(Color(0.16, 0.12, 0.075), BRONZE, 6, 1, 10)
	var hb := sb(Color(0.24, 0.17, 0.09), Color(0.8, 0.6, 0.3), 6, 1, 10)
	var pb := sb(Color(0.33, 0.24, 0.1), Color(1, 0.84, 0.42), 6, 1, 10)
	var db := sb(Color(0.1, 0.08, 0.05), Color(0.3, 0.22, 0.12), 6, 1, 10)
	for st in ["normal", "focus"]:
		t.set_stylebox(st, "Button", nb)
	t.set_stylebox("hover", "Button", hb)
	t.set_stylebox("pressed", "Button", pb)
	t.set_stylebox("disabled", "Button", db)
	t.set_color("font_color", "Button", Color(0.925, 0.863, 0.706))
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.45, 0.38))
	t.set_font_size("font_size", "Button", 13)
	t.set_stylebox("panel", "PanelContainer", sb(Color(0.13, 0.094, 0.059, 0.97), BRONZE, 10, 2, 14))
	t.set_stylebox("normal", "LineEdit", sb(Color(0.078, 0.055, 0.031), BRONZE, 6, 1, 10))
	t.set_stylebox("focus", "LineEdit", sb(Color(0.078, 0.055, 0.031), GOLD, 6, 1, 10))
	t.set_color("font_color", "LineEdit", Color.WHITE)
	t.set_font_size("font_size", "LineEdit", 16)
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_font("normal_font", "RichTextLabel", A.font)
	t.set_font("bold_font", "RichTextLabel", A.font_b)
	t.set_font_size("normal_font_size", "RichTextLabel", 14)
	t.set_font_size("bold_font_size", "RichTextLabel", 14)
	t.set_stylebox("slider", "HSlider", sb(Color(0.1, 0.07, 0.04), BRONZE, 4, 1, 3))
	return t

static func label(text: String, size: int = 14, col: Color = INK, f: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if f:
		l.add_theme_font_override("font", f)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func rich(bb: String, size: int = 14) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.text = bb
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return r

static func button(text: String, cb: Callable, minw: int = 0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(minw, 36)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b

static func hx(c: Color) -> String:
	return c.to_html(false)

static func esc(s: String) -> String:
	return s.replace("[", "[lb]")

static func fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out
