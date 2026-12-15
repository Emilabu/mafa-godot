class_name HW
extends RefCounted
## Custom-drawn HUD controls: health/mana orbs, EXP bar, belt slots, skill buttons, item cells and the minimap.

class Orb extends Control:
	var is_hp := true
	func _init(hp: bool) -> void:
		is_hp = hp
		custom_minimum_size = Vector2(104, 104)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	var _sig := []
	func _process(_d: float) -> void:
		var P := G.P
		var sig := [] if P == null else ([ceili(P.hp), P.max_hp] if is_hp else [floori(P.mp), P.max_mp])
		if sig != _sig:
			_sig = sig
			queue_redraw()
	func _draw() -> void:
		var P := G.P
		var c := size / 2
		var r := 50.0
		draw_circle(c, r + 3, Color(0.1, 0.07, 0.04))
		draw_circle(c, r, Color(0.07, 0.03, 0.03))
		if P == null:
			return
		var f := clampf(P.hp / P.max_hp if is_hp else P.mp / P.max_mp, 0, 1)
		var circle := PackedVector2Array()
		for i in range(48):
			var a := i / 48.0 * TAU
			circle.append(c + Vector2(cos(a), sin(a)) * r)
		var top := c.y + r - f * 2 * r
		var rect := PackedVector2Array([Vector2(0, top), Vector2(size.x, top), Vector2(size.x, size.y), Vector2(0, size.y)])
		var cols := [Color.html("#ff5a4a"), Color.html("#a3100c"), Color.html("#4a0304")] if is_hp else [Color.html("#6aa8ff"), Color.html("#1636a8"), Color.html("#06104a")]
		for poly in Geometry2D.intersect_polygons(circle, rect):
			draw_colored_polygon(poly, cols[1])
		# inner highlight for a glassy look
		A.glow_at(self, c.x - 8, c.y - 12, r * 0.8, Color(cols[0].r, cols[0].g, cols[0].b, 0.55 * f))
		draw_arc(c, r + 1.5, 0, TAU, 64, Color.html("#5b4423"), 3.0, true)
		var hl := PackedVector2Array()
		for i in range(17):
			var a := PI + i / 16.0 * PI
			hl.append(c + Vector2(cos(a) * r * 0.45 - 4, sin(a) * r * 0.28 - r * 0.42))
		draw_colored_polygon(hl, Color(1, 1, 1, 0.2))
		var txt := ("%d/%d" % [ceili(P.hp), P.max_hp]) if is_hp else ("%d/%d" % [floori(P.mp), P.max_mp])
		var fs := 13
		var w := A.font_b.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string_outline(A.font_b, Vector2(c.x - w / 2, c.y + 5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color.BLACK)
		draw_string(A.font_b, Vector2(c.x - w / 2, c.y + 5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)

class ExpBar extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(200, 13)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	var _sig := []
	func _process(_d: float) -> void:
		var P := G.P
		var sig := [] if P == null else [P.lv, P.xp, size]
		if sig != _sig:
			_sig = sig
			queue_redraw()
	func _draw() -> void:
		var P := G.P
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.043, 0.031, 0.02))
		draw_rect(Rect2(Vector2.ZERO, size), Color.html("#4d3a1f"), false, 1.0)
		if P == null:
			return
		var ne := D.need_exp(P.lv)
		var f := clampf(float(P.xp) / ne, 0, 1)
		draw_rect(Rect2(1, 1, (size.x - 2) * f, size.y - 2), Color.html("#d9a83e"))
		draw_rect(Rect2(1, 1, (size.x - 2) * f, (size.y - 2) * 0.45), Color(1, 0.91, 0.63, 0.6))
		var txt := "Lv %d  ·  %.1f%%" % [P.lv, f * 100]
		var w := A.font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string_outline(A.font, Vector2(size.x / 2 - w / 2, 10), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 2, Color.BLACK)
		draw_string(A.font, Vector2(size.x / 2 - w / 2, 10), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)

static func draw_pot(ci: CanvasItem, c: Vector2, col: Color, s: float = 1.0) -> void:
	var r := Rect2(c.x - 7 * s, c.y - 8 * s, 14 * s, 20 * s)
	var sbx := StyleBoxFlat.new()
	sbx.bg_color = col
	sbx.corner_radius_top_left = int(3 * s)
	sbx.corner_radius_top_right = int(3 * s)
	sbx.corner_radius_bottom_left = int(7 * s)
	sbx.corner_radius_bottom_right = int(7 * s)
	sbx.anti_aliasing = true
	ci.draw_style_box(sbx, r)
	ci.draw_rect(Rect2(r.position.x + 2 * s, r.position.y + 2 * s, 3 * s, 8 * s), Color(1, 1, 1, 0.35))
	ci.draw_rect(Rect2(c.x - 3 * s, c.y - 13 * s, 6 * s, 5 * s), Color.html("#c9b48a"))

static func draw_item_icon(ci: CanvasItem, id: String, r: Rect2) -> void:
	var d: Dictionary = D.ITEMS[id]
	if d.get("t", "") == "pot":
		draw_pot(ci, r.get_center() + Vector2(0, 2), Color.html(d.get("c", "#d33")), r.size.y / 30.0)
	else:
		A.icon(ci, A.ic_txt(id), r)

static func frame_box(ci: CanvasItem, r: Rect2, border: Color, bg_top: Color, bg_bot: Color, radius: int = 6) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = bg_bot.lerp(bg_top, 0.5)
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	ci.draw_style_box(s, r)

class BeltSlot extends Control:
	var key := ""
	var idx := 0
	func _init(k: String, i: int) -> void:
		key = k
		idx = i
		custom_minimum_size = Vector2(48, 48)
		mouse_filter = Control.MOUSE_FILTER_STOP
	var _sig := []
	var _t := 0.0
	func _process(d: float) -> void:
		_t += d
		if _t < 0.15:
			return
		_t = 0
		var sig := [G.belt_count(key), G.resolve_pot(key) if G.P and D.POTS.has(key) else key] if G.P else []
		if sig != _sig:
			_sig = sig
			queue_redraw()
	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			G.use_item(key)
			accept_event()
	func _draw() -> void:
		var P := G.P
		var n := G.belt_count(key) if P else 0
		var a := 1.0 if n > 0 else 0.4
		HW.frame_box(self, Rect2(Vector2.ZERO, size), Color(W.BRONZE, a), Color(0.165, 0.125, 0.086, a), Color(0.07, 0.047, 0.027, a))
		var id := key
		var lbl := ""
		if D.POTS.has(key):
			var r = G.resolve_pot(key) if P else null
			id = r if r != null else D.POTS[key][1]
			var nm: String = D.ITEMS[id]["n"]
			var o := nm.find("(")
			if o >= 0:
				lbl = nm.substr(o + 1, nm.find(")") - o - 1)
		var col := Color(1, 1, 1, a)
		if D.ITEMS[id].get("t", "") == "pot":
			HW.draw_pot(self, size / 2 + Vector2(0, 2), Color(Color.html(D.ITEMS[id].get("c", "#d33")), a))
		else:
			A.icon(self, A.ic_txt(id), Rect2(10, 10, 28, 28), col)
		draw_string(A.font, Vector2(3, 11), str(idx + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.66, 0.56, 0.44))
		if lbl != "":
			draw_string(A.font, Vector2(3, size.y - 3), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.8, 0.71, 0.54, a))
		if n > 0:
			var t := str(n)
			var w := A.font_b.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string_outline(A.font_b, Vector2(size.x - w - 3, size.y - 3), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 2, Color.BLACK)
			draw_string(A.font_b, Vector2(size.x - w - 3, size.y - 3), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)

class SkillBtn extends Control:
	var sk: Dictionary
	var key := ""
	func _init(s: Dictionary, k: String) -> void:
		sk = s
		key = k
		custom_minimum_size = Vector2(62, 56)
		mouse_filter = Control.MOUSE_FILTER_STOP
	var _sig := []
	func _process(_d: float) -> void:
		var P := G.P
		if P == null:
			return
		var left: float = P.cd.get(sk["id"], 0.0) - G.now
		var cdq := 0 if left <= 0 or float(sk.get("cd", 0)) <= 0 else ceili(clampf(left / float(sk["cd"]), 0, 1) * 40)
		var sig := [P.tog.get(sk["id"], false), sk.get("mp", 0) > 0 and P.mp < float(sk["mp"]), cdq]
		if sig != _sig:
			_sig = sig
			queue_redraw()
	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			G.cast_skill(sk["id"])
			accept_event()
	func _draw() -> void:
		var P := G.P
		if P == null:
			return
		var on: bool = sk.get("toggle", false) and P.tog.get(sk["id"], false)
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.17, 0.12, 0.07)
		s.border_color = Color.html("#ffd76a") if on else Color.html("#8a6a36")
		s.set_border_width_all(2 if on else 1)
		s.set_corner_radius_all(8)
		s.anti_aliasing = true
		draw_style_box(s, Rect2(Vector2.ZERO, size))
		A.glow_at(self, size.x / 2, size.y * 0.35, size.x * 0.55, Color(0.35, 0.25, 0.14, 0.6))
		if on:
			A.glow_at(self, size.x / 2, size.y / 2, size.x * 0.6, Color(0.79, 0.54, 0.1, 0.45))
		var nomp: bool = sk.get("mp", 0) > 0 and P.mp < float(sk["mp"])
		var fc := Color(0.48, 0.48, 0.6) if nomp else Color(0.93, 0.87, 0.71)
		var words: PackedStringArray = String(sk["n"]).split(" ")
		var lines := []
		var cur := ""
		for wd in words:
			var test := wd if cur == "" else cur + " " + wd
			if A.font_b.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x > size.x - 6 and cur != "":
				lines.append(cur)
				cur = wd
			else:
				cur = test
		lines.append(cur)
		var y0 := size.y / 2 - lines.size() * 6.5 + 10
		for i in range(lines.size()):
			var w := A.font_b.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string(A.font_b, Vector2(size.x / 2 - w / 2, y0 + i * 13), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, fc)
		draw_string(A.font, Vector2(size.x - 11, 11), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.63, 0.5, 0.31))
		var cd: float = P.cd.get(sk["id"], 0.0)
		var left := cd - G.now
		if left > 0 and float(sk.get("cd", 0)) > 0:
			var h := size.y * clampf(left / float(sk["cd"]), 0, 1)
			draw_rect(Rect2(1, size.y - h, size.x - 2, h - 1), Color(0, 0, 0, 0.65))

class ItemCell extends Control:
	var it: Dictionary
	var sel := false
	var cb: Callable
	func _init(item: Dictionary, selected: bool, on_tap: Callable) -> void:
		it = item
		sel = selected
		cb = on_tap
		custom_minimum_size = Vector2(54, 54)
		mouse_filter = Control.MOUSE_FILTER_STOP
	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			cb.call()
			accept_event()
	func _draw() -> void:
		var d: Dictionary = D.ITEMS[it["id"]]
		var tier := int(d.get("tier", 0))
		HW.frame_box(self, Rect2(Vector2.ZERO, size), Color.html("#ffd76a") if sel else Color.html("#5a4222"), Color(0.165, 0.12, 0.08), Color(0.07, 0.047, 0.027))
		if tier >= 2:
			var c := D.tcol(tier)
			c.a = 0.55
			A.glow_at(self, size.x / 2, size.y / 2, size.x * 0.55, c)
		if sel:
			A.glow_at(self, size.x / 2, size.y / 2, size.x * 0.6, Color(0.79, 0.54, 0.1, 0.35))
		HW.draw_item_icon(self, it["id"], Rect2(size.x / 2 - 15, size.y / 2 - 15, 30, 30))
		var n := int(it.get("n", 1))
		if n > 1:
			var t := str(n)
			var w := A.font_b.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string_outline(A.font_b, Vector2(size.x - w - 3, size.y - 3), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 2, Color.BLACK)
			draw_string(A.font_b, Vector2(size.x - w - 3, size.y - 3), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
		if int(it.get("up", 0)) > 0:
			draw_string(A.font_b, Vector2(3, 12), "+" + str(it["up"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.html("#9ad0ff"))

class MiniMap extends Control:
	var img_map := ""
	var tex: ImageTexture
	var t := 0.0
	func _init() -> void:
		custom_minimum_size = Vector2(176, 122)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
	func _process(d: float) -> void:
		t += d
		if t > 0.3:
			t = 0
			queue_redraw()
	func _build(m: MapData) -> void:
		var im := Image.create(m.w, m.h, false, Image.FORMAT_RGBA8)
		for i in range(m.w * m.h):
			var tt := m.t[i]
			var c := Color8(60, 95, 48)
			match tt:
				D.TREE, D.WILLOW: c = Color8(28, 60, 28)
				D.WATER: c = Color8(40, 90, 140)
				D.ROAD: c = Color8(120, 100, 70)
				D.WALL, D.HOUSE: c = Color8(150, 150, 160)
				D.STONE: c = Color8(95, 95, 95)
				D.ROCK, D.PILLAR: c = Color8(25, 22, 20)
				D.PORTAL: c = Color8(200, 120, 255)
				D.CAVE: c = Color8(90, 70, 50)
				D.TFLOOR: c = Color8(85, 78, 70)
			c.a = 220 / 255.0
			im.set_pixel(i % m.w, i / m.w, c)
		tex = ImageTexture.create_from_image(im)
		img_map = m.id
	func _draw() -> void:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.024, 0.024, 0.04, 0.6)
		s.border_color = W.BRONZE
		s.set_border_width_all(1)
		s.set_corner_radius_all(6)
		draw_style_box(s, Rect2(Vector2.ZERO, size))
		var P := G.P
		if P == null:
			return
		var m := G.cm()
		if img_map != m.id:
			_build(m)
		var k := 3.2 * size.x / 176.0
		var sc := Transform2D(0, Vector2(k, k * 0.5), 0, Vector2.ZERO)
		var rot := Transform2D(PI / 4, Vector2.ZERO)
		var xf := Transform2D(0, size / 2) * sc * rot * Transform2D(0, Vector2(-P.x - 0.5, -P.y - 0.5))
		draw_set_transform_matrix(xf)
		draw_texture(tex, Vector2.ZERO)
		for e in G.near:
			if not e.dead and G.cheb(e, P) < 14:
				draw_rect(Rect2(e.x, e.y, 1, 1), Color.html("#ff40ff") if e.def.get("boss", false) else Color.html("#ff3030"))
		for e in m.npcs:
			draw_rect(Rect2(e.x, e.y, 1, 1), Color.html("#ffd040"))
		for e in G.pets:
			draw_rect(Rect2(e.x, e.y, 1, 1), Color.html("#40a0ff"))
		draw_rect(Rect2(P.x - 0.25, P.y - 0.25, 1.5, 1.5), Color.WHITE)
		draw_set_transform_matrix(Transform2D.IDENTITY)
