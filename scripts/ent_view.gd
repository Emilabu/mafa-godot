class_name EntView
extends Node2D
## Draws one entity (player, monster, pet or NPC) from the baked frames, plus its status overlays.
## Redraws only when its frame or state changes; overlays live in child nodes so the sprite batches.

var e: Ent
var mat: ShaderMaterial
var under: Drawer
var over: Drawer
var wnode: Drawer
var wglow: Drawer
var _tint := Color(-1, 0, 0)
var anim := "s"
var wanim := "s"
var flip := false
var fl := 0.0
var alpha := 1.0
var _sig := []
var _dyn_over := false

func setup(ent: Ent) -> void:
	e = ent
	if e.kind == "player":
		mat = ShaderMaterial.new()
		mat.shader = A.ent_shader
		mat.set_shader_parameter("tinted", true)
		mat.set_shader_parameter("wtex", A.tex["pw_0"])
		material = mat
	else:
		material = A.shared_mat
	if e.kind == "player":
		under = Drawer.new()
		under.live = false
		under.show_behind_parent = true
		under.fn = _draw_under
		add_child(under)
		wglow = Drawer.new()
		var am := CanvasItemMaterial.new()
		am.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		wglow.material = am
		wglow.fn = _draw_wglow
		wglow.live = false
		add_child(wglow)
		wnode = Drawer.new()
		wnode.material = A.shared_mat
		wnode.fn = _draw_weapon
		wnode.live = false
		add_child(wnode)

func weapon_variant() -> String:
	var w = e.eq.get("weapon")
	if w == null:
		return ""
	var wt: String = D.ITEMS[w["id"]].get("wt", "sword")
	if wt == "staff" and e.cls == "taoist":
		return "staffg"
	return wt

func armor_col() -> Color:
	var a = e.eq.get("armor")
	if a != null and D.ITEMS[a["id"]].has("col"):
		return Color.html(D.ITEMS[a["id"]]["col"])
	match e.cls:
		"warrior": return Color.html("#6a5a48")
		"wizard": return Color.html("#3a3a7a")
	return Color.html("#d8d0b8")

func update_view() -> void:
	var now := G.now
	var mv := e.moving()
	var ak := (now - e.atk_t) / 300.0 if now - e.atk_t < 300 else -1.0
	var frame := int(now / 75.0 / TAU * 8.0) % 8 if mv else -1
	var akq := mini(5, int(ak * 6)) if ak >= 0 else -1
	var cast := e.kind == "player" and now - e.cast_t < 350
	var idle_ok := false
	if not mv and akq < 0:
		idle_ok = e.kind == "player" or e.pk == "shinsu" or (e.kind == "mon" and G.IDLEANIM.has(e.def.get("shape", "")))
	var idle := int(now / 160.0) % 6 if idle_ok else 0
	if akq >= 0:
		anim = ("f" if (e.kind == "player" and e.flame > now and e.cls == "warrior") else "a") + str(akq)
		wanim = "a" + str(akq)
	elif frame >= 0:
		anim = "w" + str(frame)
		wanim = anim
	elif cast:
		anim = "c" + str(idle)
		wanim = "c"
	elif idle > 0:
		anim = "i" + str(idle)
		wanim = "s"
	else:
		anim = "s"
		wanim = "s"
	flip = e.face < 0
	fl = 0.55 if now - e.hit_t < 120 else 0.0
	alpha = 0.35 if (e.kind == "player" and e.buffs.get("hide", 0.0) > now) else 1.0
	var sig := [anim, flip, fl, alpha, e.dead, e.awake, e.rank]
	if e.kind == "player":
		var w = e.eq.get("weapon")
		sig.append_array([wanim, weapon_variant(), int(w.get("up", 0)) if w != null else 0, e.flame > now, e.eq.has("helmet")])
		var c := armor_col()
		if c != _tint:
			_tint = c
			mat.set_shader_parameter("tint", c)
	if e.dead or sig != _sig:
		_sig = sig
		queue_redraw()
		if wnode:
			wnode.queue_redraw()
			wglow.queue_redraw()
	# overlays that animate need redrawing every frame while active
	if under:
		if now - e.cast_t < 700:
			under.queue_redraw()
		under.visible = not e.dead
	var dyn := _over_active(now)
	if dyn and over == null:
		over = Drawer.new()
		over.live = false
		over.fn = _draw_over
		add_child(over)
	if over:
		if dyn:
			over.queue_redraw()
		elif _dyn_over:
			over.queue_free()
			over = null
	_dyn_over = dyn

func _over_active(now: float) -> bool:
	if e.dead:
		return false
	if e.curse > now:
		return true
	if e.kind == "player":
		return e.buffs.get("shield", 0.0) > now or e.buffs.get("blessed", 0.0) > now
	if e.kind == "mon":
		return e.para > now or (e.poison != null and e.poison["until"] > now) or e.red_p > now or e.def.get("boss", false)
	return false

func body_key(a: String) -> String:
	match e.kind:
		"player":
			return "P:%s:%d:%s" % [e.cls, 1 if e.eq.has("helmet") else 0, a]
		"mon":
			if e.def.get("dormant", false) and not e.awake:
				return "M:%s:d" % e.k
			return "M:%s:%s" % [e.k, a]
		"pet":
			return "T:%s%d:%s" % [e.pk, e.rank, a]
	return "N:%s|%s:s" % [e.name, e.role]

func _draw() -> void:
	var now := G.now
	var ES := D.ES
	if e.dead:
		var k := minf(1.0, (now - e.dead_t) / 250.0)
		var al := maxf(0.0, 1.0 - (now - e.dead_t) / 1600.0) * 0.88
		var ang := (-1.0 if e.face < 0 else 1.0) * 1.35 * k
		A.draw_frame(self, body_key("s"), Vector2.ZERO, ES, e.face < 0, Color(1, 1, 1, al), ang)
		return
	var mod := Color(1, 1, 1, 0.9 if (fl > 0 and alpha >= 1.0) else alpha)
	if not A.draw_frame(self, body_key(anim), Vector2.ZERO, ES, flip, mod):
		A.draw_frame(self, body_key("s"), Vector2.ZERO, ES, flip, mod)

func _draw_under(ci: CanvasItem) -> void:
	if e.dead:
		return
	var ES := D.ES
	var now := G.now
	if now - e.cast_t < 600:
		var k := (now - e.cast_t) / 600.0
		var c: Color = {"warrior": Color(1, 0.63, 0.31), "wizard": Color(0.47, 0.75, 1), "taoist": Color(1, 0.86, 0.39)}[e.cls]
		c.a = (1.0 - k) * 0.8
		_arc_e(ci, Vector2.ZERO, 22 * ES, 11 * ES, c, 1.5)
		_arc_e(ci, Vector2.ZERO, 16 * ES, 8 * ES, c, 1.5)
		var rot := now / 300.0
		for j in range(6):
			var a := j / 6.0 * TAU + rot
			var p := Vector2(cos(a) * 19 * ES, sin(a) * 19 * ES * 0.5)
			ci.draw_rect(Rect2(p - Vector2(1.5, 1), Vector2(3, 2)), c, false, 1.0)

func _draw_over(ci: CanvasItem) -> void:
	if e.dead:
		return
	var now := G.now
	var ES := D.ES
	var s := e.size()
	if e.kind == "player":
		if e.buffs.get("shield", 0.0) > now:
			var p := 0.5 + 0.5 * sin(now / 180.0)
			A.glow_at(ci, 0, -22 * ES, 24 * ES, Color(1, 0.85, 0.45, 0.28 + p * 0.12), 33 * ES)
			_arc_e(ci, Vector2(0, -22 * ES), 22 * ES, 31 * ES, Color(1, 0.78, 0.3, 0.35 + p * 0.2), 2.0)
		if e.buffs.get("blessed", 0.0) > now:
			_arc_e(ci, Vector2.ZERO, 19 * ES, 8 * ES, Color(0.55, 0.78, 1, 0.5), 1.5)
	elif e.kind == "mon":
		if e.para > now:
			for k in range(3):
				ci.draw_circle(Vector2((-10 + k * 10) * ES, (-46 * s + sin(now / 120.0 + k) * 3) * ES), 2.2 * ES, Color.html("#d6a0ff"))
		if e.poison != null and e.poison["until"] > now:
			for k in range(3):
				ci.draw_circle(Vector2((-8 + k * 8) * ES, (-30 * s - fmod(now / 8.0 + k * 30, 30.0)) * ES), 2.5 * ES, Color(0.35, 1, 0.35, 0.7))
		if e.red_p > now:
			_ellipse_fill(ci, Vector2(0, -18 * s * ES), 16 * s * ES, 22 * s * ES, Color(1, 0.24, 0.24, 0.18))
		if e.def.get("boss", false):
			A.glow_at(ci, 0, -40 * s * ES, 36 * s * ES, Color(1, 0.24, 0.7, 0.14 + 0.08 * sin(now / 200.0)))
	if e.curse > now:
		_arc_e(ci, Vector2.ZERO, 16 * s * ES, 7 * s * ES, Color(0.75, 0.47, 1, 0.6), 1.5)

func _draw_weapon(ci: CanvasItem) -> void:
	if e.dead:
		return
	var v := weapon_variant()
	if v == "":
		return
	var mod := Color(1, 1, 1, 0.9 if (fl > 0 and alpha >= 1.0) else alpha)
	if not A.draw_frame(ci, "W:%s:%s" % [v, wanim], Vector2.ZERO, D.ES, flip, mod):
		A.draw_frame(ci, "W:%s:s" % v, Vector2.ZERO, D.ES, flip, mod)

func _draw_wglow(ci: CanvasItem) -> void:
	if e.dead:
		return
	var v := weapon_variant()
	if v == "":
		return
	var w = e.eq.get("weapon")
	var up := int(w.get("up", 0))
	var flame := e.flame > G.now
	if not flame and up < 4:
		return
	var c := Color.html("#ff6a00") if flame else (Color.html("#c070ff") if up >= 6 else Color.html("#6ab8ff"))
	var r := 2.5 if flame else 1.0 + up * 0.25
	c.a = 0.45
	var key := "W:%s:%s" % [v, wanim]
	if not A.has(key):
		key = "W:%s:s" % v
	for o in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		A.draw_frame(ci, key, Vector2.ZERO, D.ES, flip, c, 0.0, o)

func _arc_e(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in range(33):
		var a := i / 32.0 * TAU
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_polyline(pts, col, w, true)

func _ellipse_fill(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(24):
		var a := i / 24.0 * TAU
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, col)
