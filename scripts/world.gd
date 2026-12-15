class_name World
extends Node2D
## Renders the current map: cached ground chunks, y-sorted tall tiles and entities, effects, lights and labels.

const SEG := 32
var map_id := ""
var m: MapData
var ground: Node2D
var shadow_layer: Node2D
var floor_add: Drawer
var floor_norm: Drawer
var ysort: Node2D
var fx_norm: Drawer
var fx_add: Drawer
var labels: Drawer
var darkn: Drawer
var lights_add: Drawer
var texts_node: Drawer
var ff_node: Drawer
var chunks := {}
var segs := {}
var views := {}
var fire_nodes := {}
var static_lights: Array = []
var light_bands := {}
var parts_n: Array = []
var parts_a: Array = []
var parts_f: Array = []
var smoke: Array = []
var water: Array = []
var W := 1180.0
var H := 820.0
var cam_s := Vector2(40, 40)
var cam_map := ""
var last_ptile := Vector2i(-999, -999)
var frame_lights: Array = []
var vis: Array = []
var tint := Color.WHITE
var lights_pool: Array = []
var water_node: Node2D
var shake_off := Vector2.ZERO
static var water_mat: ShaderMaterial
static var grass_mat: ShaderMaterial
var sun: DirectionalLight2D
var fog: Drawer
var fog_mat: ShaderMaterial

func _ready() -> void:
	ground = Node2D.new(); ground.z_index = -20; add_child(ground)
	shadow_layer = Node2D.new(); shadow_layer.z_index = -19; add_child(shadow_layer)
	floor_add = _drawer(-12, true, _draw_floor_add)
	floor_norm = _drawer(-11, false, _draw_floor)
	_drawer(-10, false, _draw_ent_shadows)
	ysort = Node2D.new(); ysort.y_sort_enabled = true; add_child(ysort)
	fx_norm = _drawer(10, false, _draw_fx_norm)
	fx_add = _drawer(11, true, _draw_fx_add)
	labels = _drawer(12, false, _draw_labels)
	texts_node = _drawer(13, false, _draw_texts)
	darkn = _drawer(14, false, _draw_dark)
	lights_add = _drawer(15, true, _draw_lights)
	ff_node = _drawer(16, true, _draw_ff)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	var lt := GradientTexture2D.new()
	lt.gradient = g
	lt.fill = GradientTexture2D.FILL_RADIAL
	lt.fill_from = Vector2(0.5, 0.5)
	lt.fill_to = Vector2(1.0, 0.5)
	lt.width = 256
	lt.height = 256
	for i in range(6):
		var l := PointLight2D.new()
		l.texture = lt
		l.enabled = false
		l.blend_mode = Light2D.BLEND_MODE_ADD
		l.height = 70.0
		add_child(l)
		lights_pool.append(l)
	sun = DirectionalLight2D.new()
	sun.rotation_degrees = -45
	sun.height = 0.62
	sun.blend_mode = Light2D.BLEND_MODE_ADD
	add_child(sun)
	fog_mat = ShaderMaterial.new()
	fog_mat.shader = load("res://scripts/fog.gdshader")
	fog = _drawer(9, false, func(ci: CanvasItem): ci.draw_rect(Rect2(-G.ox - 64, -G.oy - 64, W + 128, H + 128), Color.WHITE))
	fog.material = fog_mat
	reset_map()

func _drawer(z: int, add: bool, f: Callable) -> Drawer:
	var d := Drawer.new()
	d.z_index = z
	d.fn = f
	if add:
		var mt := CanvasItemMaterial.new()
		mt.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		d.material = mt
	add_child(d)
	return d

func reset_map() -> void:
	for k in chunks:
		for n in chunks[k]:
			n.queue_free()
	chunks.clear()
	for k in segs:
		segs[k].queue_free()
	segs.clear()
	for k in views:
		views[k].queue_free()
	views.clear()
	for k in fire_nodes:
		fire_nodes[k].queue_free()
	fire_nodes.clear()
	map_id = G.cur_id
	m = G.cm()
	_prep_static()
	light_bands = {}
	for l in static_lights:
		var bnd := floori(l[1] / 128.0)
		if not light_bands.has(bnd):
			light_bands[bnd] = []
		light_bands[bnd].append(l)
	if water_node:
		water_node.queue_free()
		water_node = null
	if not water.is_empty():
		if water_mat == null:
			water_mat = ShaderMaterial.new()
			water_mat.shader = load("res://scripts/water.gdshader")
		water_node = Drawer.new()
		water_node.live = false
		water_node.z_index = -18
		water_node.material = water_mat
		var wl := water
		water_node.fn = func(ci: CanvasItem):
			for wt in wl:
				var sp := D.iso(wt.x, wt.y)
				ci.draw_colored_polygon(PackedVector2Array([sp + Vector2(0, -16), sp + Vector2(32, 0), sp + Vector2(0, 16), sp + Vector2(-32, 0)]), Color.WHITE)
		add_child(water_node)

func _prep_static() -> void:
	static_lights = []
	smoke = []
	water = []
	for y in range(m.h):
		for x in range(m.w):
			var i := y * m.w + x
			var t := m.t[i]
			var v := m.v[i]
			var sp := D.iso(x, y)
			if t == D.WATER:
				water.append(Vector2i(x, y))
			elif t == D.HOUSE:
				if m.tile(x + 1, y) != D.HOUSE and m.tile(x, y + 1) != D.HOUSE:
					var hp := D.iso(x - 1, y - 1)
					static_lights.append([hp.x, hp.y + 12, 70.0, 1])
					if x == 45:
						smoke.append(Vector2(x, y))
			elif t == D.ROCK or t == D.PILLAR:
				var cr := t == D.ROCK and ((v == 5 or v == 2) if m.crystal else (v == 5 and (x * 5 + y * 3) % 11 == 0))
				if cr:
					static_lights.append([sp.x, sp.y - 44, 80.0, 2])
				if (x * 73 + y * 151) % 13 == 0 and v != 5:
					var a := m.tile(x, y + 1)
					var b := m.tile(x + 1, y)
					var fx = null
					if a >= 0 and not D.SOLID[a]:
						fx = sp.x - 16
					elif b >= 0 and not D.SOLID[b]:
						fx = sp.x + 16
					if fx != null:
						static_lights.append([fx, sp.y - 24, 120.0, 1])

# ---------- per-frame ----------
func tick(dt: float) -> void:
	W = get_viewport_rect().size.x
	H = get_viewport_rect().size.y
	if G.cur_id != map_id or A.lit != G.hq:
		A.lit = G.hq
		reset_map()
	var P := G.P
	var c: Vector2
	if P != null and G.state != "title":
		c = P.rpos()
	else:
		c = Vector2(40 + cos(G.now / 9000.0) * 7, 40 + sin(G.now / 9000.0) * 7)
	if cam_map != m.id or c.distance_to(cam_s) > 4:
		cam_s = c
		cam_map = m.id
	else:
		var k := 1.0 - exp(-dt / 85.0)
		cam_s += (c - cam_s) * k
	G.cam = cam_s
	var ip := D.iso(cam_s.x, cam_s.y)
	G.ox = roundf(W / 2 - ip.x)
	G.oy = roundf(H * 0.46 - ip.y)
	if G.shake > 0.2:
		shake_off = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * G.shake
		G.shake *= exp(-dt / 90.0)
	else:
		shake_off = Vector2.ZERO
		G.shake = 0
	position = Vector2(G.ox, G.oy) + shake_off
	_update_chunks()
	_update_segs()
	_update_ents()
	_update_fires()
	if P != null:
		var pt := Vector2i(P.x, P.y)
		if pt != last_ptile:
			_refade(last_ptile)
			_refade(pt)
			last_ptile = pt
	for s in smoke:
		if randf() < 0.06:
			G.emit_p(s.x - 1.6, s.y - 1.2, 118, 1, "rgba(150,145,140,.45)", {"sp": 0.12, "up": 22.0, "g": -6.0, "life": 3200.0, "sz": 7.0, "add": false, "shrink": false})
	_split_parts()
	_update_tint()
	_update_lights()

func _update_lights() -> void:
	var nt := 1.0 if m.dark else G.night()
	frame_lights = _collect_lights(nt)
	var use: Array = []
	if G.hq:
		var c := Vector2(W / 2 - G.ox, H / 2 - G.oy)
		var cand := []
		for l in frame_lights:
			var en: float = l[5] if l[5] > 0 else l[6] * nt
			if en > 0.03:
				cand.append([Vector2(l[0], l[1]).distance_squared_to(c), l, en])
		cand.sort_custom(func(a, b): return a[0] < b[0])
		use = cand.slice(0, lights_pool.size())
	for i in range(lights_pool.size()):
		var L: PointLight2D = lights_pool[i]
		if i < use.size():
			var l: Array = use[i][1]
			L.enabled = true
			L.position = Vector2(l[0], l[1])
			L.color = l[4]
			L.energy = use[i][2] * (1 + 0.05 * sin(G.now / 90.0 + l[0]))
			L.texture_scale = l[2] * 2.6 / 256.0
		else:
			L.enabled = false

func _update_tint() -> void:
	var nt := 1.0 if m.dark else G.night()
	var tc := Color.WHITE
	if m.dark:
		tc = Color.html(m.tint) if m.tint != "" else Color.html("#c9b59a")
	elif nt > 0.005:
		if nt < 0.4:
			tc = Color8(255, 255, 255).lerp(Color8(255, 186, 140), sin(nt / 0.4 * PI / 2))
		else:
			tc = Color8(255, 186, 140).lerp(Color8(92, 108, 186), (nt - 0.4) / 0.6)
	if m.dark:
		tc = tc * 0.97
	elif nt > 0.005:
		tc = tc * (1.0 - nt * 0.32)
	var rain := G.rain_amt if m.id == "over" else 0.0
	tc = tc.lerp(tc * Color(0.72, 0.76, 0.86), rain)
	if G.hq:
		# ambient + sun: lower ambient so the directional light carves relief from the normal maps
		var amb := 0.86 if m.dark else lerpf(0.64, 0.9, nt)
		tint = Color(tc.r * amb, tc.g * amb, tc.b * amb, 1.0)
		sun.enabled = true
		if m.dark:
			sun.color = Color(tc.r, tc.g * 0.97, tc.b * 0.95)
			sun.energy = 0.2
		else:
			sun.color = Color(1.0, 0.95, 0.84).lerp(Color(0.55, 0.65, 1.0), nt) * tc
			sun.energy = lerpf(0.55, 0.16, nt) * (1.0 - rain * 0.5)
		var fc := Color(0.62, 0.58, 0.52) * tc if m.dark else Color(0.85, 0.88, 0.9).lerp(Color(0.35, 0.42, 0.65), nt)
		fog_mat.set_shader_parameter("fog_col", fc)
		fog_mat.set_shader_parameter("density", 0.2 if m.dark else lerpf(0.07, 0.13, nt) + rain * 0.1)
		fog.visible = true
	else:
		tc.a = 1.0
		tint = tc
		sun.enabled = false
		fog.visible = false
	A.lit = G.hq

func _vis_range() -> Rect2i:
	var cs := [G.screen_to_tile_f(Vector2(0, 0)), G.screen_to_tile_f(Vector2(W, 0)), G.screen_to_tile_f(Vector2(0, H)), G.screen_to_tile_f(Vector2(W, H))]
	var x0 := 1.0e9
	var x1 := -1.0e9
	var y0 := 1.0e9
	var y1 := -1.0e9
	for p in cs:
		x0 = minf(x0, p.x); x1 = maxf(x1, p.x); y0 = minf(y0, p.y); y1 = maxf(y1, p.y)
	return Rect2i(maxi(0, floori(x0) - 2), maxi(0, floori(y0) - 2), mini(m.w - 1, ceili(x1) + 4) - maxi(0, floori(x0) - 2), mini(m.h - 1, ceili(y1) + 4) - maxi(0, floori(y0) - 2))

func _update_chunks() -> void:
	var r := _vis_range()
	var need := {}
	for cy in range(r.position.y / 16, (r.position.y + r.size.y) / 16 + 1):
		for cx in range(r.position.x / 16, (r.position.x + r.size.x) / 16 + 1):
			# skip chunks whose diamond is fully off-screen
			var c0 := D.iso(cx * 16, cy * 16)
			var cxm := c0.x + G.ox
			var cym := c0.y + G.oy
			if cym > H + 40 or cym + 16 * 32 < -40 or cxm - 16 * 32 > W + 80 or cxm + 16 * 32 < -80:
				continue
			var k := Vector2i(cx, cy)
			need[k] = true
			if not chunks.has(k):
				var g := GroundChunk.new()
				g.m = m; g.cx = cx; g.cy = cy
				if m.id == "over":
					if grass_mat == null:
						grass_mat = ShaderMaterial.new()
						grass_mat.shader = load("res://scripts/grass.gdshader")
					g.material = grass_mat
				ground.add_child(g)
				var s := GroundChunk.new()
				s.m = m; s.cx = cx; s.cy = cy; s.shadows = true
				shadow_layer.add_child(s)
				chunks[k] = [g, s]
	for k in chunks.keys():
		if not need.has(k):
			for n in chunks[k]:
				n.queue_free()
			chunks.erase(k)

func _update_segs() -> void:
	var r0 := maxi(0, ceili((-G.oy - 32) / 16.0))
	var r1 := mini(m.w + m.h - 2, floori((H + 200 - G.oy) / 16.0))
	var d0 := floori((-160 - G.ox) / 32.0)
	var d1 := ceili((W + 160 - G.ox) / 32.0)
	var s0 := floori(float(d0 + m.h) / SEG)
	var s1 := floori(float(d1 + m.h) / SEG)
	var need := {}
	for r in range(r0, r1 + 1):
		for s in range(s0, s1 + 1):
			var k := Vector2i(r, s)
			need[k] = true
			if not segs.has(k):
				var n := TallSeg.new()
				n.setup(m, r, s * SEG - m.h, SEG)
				ysort.add_child(n)
				segs[k] = n
	for k in segs.keys():
		if not need.has(k):
			segs[k].queue_free()
			segs.erase(k)

func _refade(pt: Vector2i) -> void:
	if pt.x < -100:
		return
	var r := pt.x + pt.y
	for rr in range(r + 1, r + 8):
		for s in range(floori(float(pt.x - pt.y - 8 + m.h) / SEG), floori(float(pt.x - pt.y + 8 + m.h) / SEG) + 1):
			var k := Vector2i(rr, s)
			if segs.has(k):
				segs[k].queue_redraw()

func _update_ents() -> void:
	vis = []
	var ents: Array = G.near + m.npcs + G.pets
	if G.P != null and G.state != "title" and not G.P.dead:
		ents.append(G.P)
	var seen := {}
	for e in ents:
		var rp: Vector2 = e.rpos()
		var sp := D.iso(rp.x, rp.y)
		var sx := sp.x + G.ox
		var sy := sp.y + G.oy
		if sx < -140 or sx > W + 140 or sy < -60 or sy > H + 200:
			continue
		vis.append(e)
		seen[e.id] = true
		var v: EntView = views.get(e.id)
		if v == null:
			v = EntView.new()
			v.setup(e)
			ysort.add_child(v)
			views[e.id] = v
		v.position = sp + Vector2(0, 0.16)
		v.update_view()
	for id in views.keys():
		if not seen.has(id):
			views[id].queue_free()
			views.erase(id)

func _update_fires() -> void:
	var seen := {}
	for f in m.fires:
		var k := Vector2i(f["x"], f["y"])
		seen[k] = true
		if not fire_nodes.has(k):
			var d := Drawer.new()
			var mt := CanvasItemMaterial.new()
			mt.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			d.material = mt
			d.position = D.iso(k.x, k.y) + Vector2(0, 0.32)
			var kk := k
			d.fn = func(ci: CanvasItem):
				var fr := int(G.now / 62.0 + kk.x * 3 + kk.y * 5) % 8
				var f2 = A.frames.get("FIRE:%d" % fr)
				if f2 != null:
					ci.draw_texture_rect_region(A.page_tex(f2), Rect2(-36, -48, 72, 64), Rect2(f2[2], f2[3], f2[4], f2[5]))
			ysort.add_child(d)
			fire_nodes[k] = d
	for k in fire_nodes.keys():
		if not seen.has(k):
			fire_nodes[k].queue_free()
			fire_nodes.erase(k)

# ---------- helpers ----------
func on_screen(p: Vector2, pad: float) -> bool:
	var x := p.x + G.ox
	var y := p.y + G.oy
	return x > -pad and x < W + pad and y > -pad and y < H + pad

func ell_pts(c: Vector2, rx: float, ry: float, a0: float = 0.0, a1: float = TAU, n: int = 32) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(n + 1):
		var a := a0 + (a1 - a0) * i / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts

func vgrad_rect(ci: CanvasItem, r: Rect2, c: Color) -> void:
	ci.draw_texture_rect(A.vgrad, r, false, c)

func text_outline(ci: CanvasItem, f: Font, pos: Vector2, s: String, size: int, c: Color, oc: Color = Color(0, 0, 0, 0.85), ow: int = 3) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := Vector2(pos.x - w / 2, pos.y)
	ci.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ow, oc)
	ci.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)

# ---------- floor layers ----------
func _draw_floor_add(ci: CanvasItem) -> void:
	var now := G.now
	for wt in water:
		var sp := D.iso(wt.x, wt.y)
		if not on_screen(sp, 40):
			continue
		var s := sin(now / 700.0 + wt.x * 1.3 + wt.y * 0.7)
		var al := 0.1 + 0.09 * s
		var c := Color(110 / 255.0, 180 / 255.0, 220 / 255.0, al)
		ci.draw_polyline(PackedVector2Array([sp + Vector2(-14 + s * 5, -2 + s), sp + Vector2(-6 + s * 5, -3.5 + s), sp + Vector2(2 + s * 5, -2 + s)]), c, 1.2, true)
		if ((wt.x * 31 + wt.y * 17 + int(now / 400)) % 23) == 0:
			ci.draw_rect(Rect2(sp.x + (wt.x % 5) * 4 - 8, sp.y - 3, 2, 1.5), Color(1, 1, 1, 0.7))
	for p in m.portals:
		var sp := D.iso(p["x"], p["y"])
		if not on_screen(sp, 120):
			continue
		var a := now / 400.0
		A.glow_at(ci, sp.x, sp.y, 34, Color(220 / 255.0, 170 / 255.0, 1, 0.65), 17)
		for k in range(3):
			var dir := 1.0 if k % 2 == 1 else -1.0
			var c := Color((200 - k * 30) / 255.0, (130 + k * 25) / 255.0, 1, 0.7 - k * 0.15)
			ci.draw_polyline(ell_pts(sp + Vector2(0, -k * 6), 24 - k * 6 + sin(a + k) * 2, 12 - k * 3, a * dir, a * dir + PI * 1.4, 24), c, 2.5, true)
		vgrad_rect(ci, Rect2(sp.x - 10, sp.y - 70, 20, 70), Color(200 / 255.0, 150 / 255.0, 1, 0.35))
		if randf() < 0.15:
			G.emit_p(p["x"] + (randf() - 0.5) * 0.6, p["y"] + (randf() - 0.5) * 0.6, 4, 1, ["#d8b0ff", "#ffffff"], {"sp": 0.1, "up": 50.0, "g": -10.0, "life": 1100.0, "sz": 1.8})

func _draw_floor(ci: CanvasItem) -> void:
	var now := G.now
	for p in m.portals:
		var sp := D.iso(p["x"], p["y"])
		if on_screen(sp, 120):
			text_outline(ci, A.font_title, sp + Vector2(0, -30), p["label"], 13, Color.html("#ecdcff"), Color.BLACK, 3)
	for it in m.items:
		var sp := D.iso(it["x"], it["y"])
		if not on_screen(sp, 40):
			continue
		_draw_item(ci, it, sp.x, sp.y)
	var P := G.P
	if P != null and P.focus != null and not P.focus.dead:
		var rp := P.focus.rpos()
		var sp := D.iso(rp.x, rp.y)
		var s := P.focus.size() * D.ES
		var off := -now / 400.0
		for i in range(18):
			var a0 := off + i / 18.0 * TAU
			ci.draw_polyline(ell_pts(sp, 20 * s, 9 * s, a0, a0 + TAU / 18.0 * 0.6, 3), Color(1, 0.31, 0.24, 0.9), 2.0, true)
	if P != null and P.dest != null and not P.attacking:
		var sp := D.iso(P.dest.x, P.dest.y)
		ci.draw_polyline(ell_pts(sp, 12, 6, 0, TAU, 24), Color(1, 1, 1, 0.3), 1.5, true)

func _draw_item(ci: CanvasItem, it: Dictionary, sx: float, sy: float) -> void:
	if it.has("gold"):
		for k in range(mini(5, 1 + int(it["gold"]) / 40)):
			var pts := ell_pts(Vector2(sx - 6 + k * 3, sy - 2 - k * 1.5), 5, 2.5, 0, TAU, 12)
			ci.draw_colored_polygon(pts, Color.html("#e8c040") if k % 2 == 1 else Color.html("#ffd860"))
		return
	var id: String = it["inst"]["id"] if it.has("inst") else it["id"]
	var d: Dictionary = D.ITEMS[id]
	var tier := int(d.get("tier", 0))
	if tier >= 2:
		var p := 0.5 + 0.5 * sin(G.now / 250.0)
		var c := D.tcol(tier)
		c.a = 0.45 + p * 0.4
		A.glow_at(ci, sx, sy - 4, 18, c)
		if randf() < 0.04:
			G.emit_p(it["x"] + (randf() - 0.5) * 0.3, it["y"] + (randf() - 0.5) * 0.3, 8, 1, D.TCOL[tier], {"sp": 0.05, "up": 30.0, "g": 0.0, "life": 700.0, "sz": 2.0})
	if d.get("t", "") == "pot":
		ci.draw_rect(Rect2(sx - 4, sy - 12, 8, 10), Color.html(d.get("c", "#d33")))
		ci.draw_rect(Rect2(sx - 2, sy - 15, 4, 3), Color.html("#c9b48a"))
		return
	A.icon(ci, A.ic_txt(id), Rect2(sx - 10, sy - 15, 20, 20))
	if tier >= 2:
		text_outline(ci, A.font_b, Vector2(sx, sy - 16), d["n"], 11, D.tcol(tier), Color.BLACK, 3)

## All entity shadows in one batch (they sit on the ground, so they never need sorting).
func _draw_ent_shadows(ci: CanvasItem) -> void:
	var ES := D.ES
	for e in vis:
		if e.dead:
			continue
		var rp: Vector2 = e.rpos()
		var sp := D.iso(rp.x, rp.y)
		var s: float = e.size()
		A.blit_rect(ci, "shadow", Rect2(sp.x - 19 * s * ES, sp.y - 7 * s * ES, 38 * s * ES, 14 * s * ES))

# ---------- effects ----------
func _draw_fx_norm(ci: CanvasItem) -> void:
	var now := G.now
	_draw_parts(ci, false, false)
	if not m.dark and G.hq:
		var nt := G.night()
		for k in range(4):
			var wx := fmod(now / 1000.0 * 0.3 + k * 31, 120.0) - 20
			var wy := float((k * 37 + 11) % 95) - 8
			var sp := D.iso(wx, wy)
			if not on_screen(sp, 320):
				continue
			A.glow_at(ci, sp.x, sp.y, 230 * 1.3, Color(0, 6 / 255.0, 25 / 255.0, 0.17 * (1 - nt)), 230 * 0.55)
	for pr in G.projs:
		if pr["kind"] == "tali":
			var sp := D.iso(pr["x"], pr["y"]) + Vector2(0, -24)
			ci.draw_set_transform(sp, now / 60.0, Vector2.ONE)
			ci.draw_rect(Rect2(-4, -6, 8, 12), Color.html("#ffe46a"))
			ci.draw_rect(Rect2(-2, -3, 4, 6), Color.html("#cc2222"))
			ci.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _split_parts() -> void:
	parts_n = []
	parts_a = []
	parts_f = []
	for p in G.parts:
		if p.ff:
			parts_f.append(p)
		elif p.add:
			parts_a.append(p)
		else:
			parts_n.append(p)

func _draw_parts(ci: CanvasItem, add: bool, ffonly: bool) -> void:
	var now := G.now
	for p in (parts_f if ffonly else (parts_a if add else parts_n)):
		var k: float = (now - p.t0) / p.life
		var sp := D.iso(p.x, p.y)
		var x := sp.x
		var y: float = sp.y - p.z
		if x + G.ox < -20 or x + G.ox > W + 20 or y + G.oy < -20 or y + G.oy > H + 20:
			continue
		var a: float
		if p.ff:
			a = (0.55 + 0.45 * sin(now / 180.0 + p.t0)) * minf(1, (1 - k) * 4)
		elif p.mote:
			a = sin(k * PI) * 0.8
		else:
			a = 1 - k
		if a <= 0:
			continue
		var s: float = p.sz * (1 - k * 0.6) if p.shrink else p.sz
		var c: Color = p.col
		var ca := c.a
		if p.ff:
			A.glow_at(ci, x, y, s * 3, Color(c.r, c.g, c.b, ca * a * 0.5))
		c.a = ca * a
		ci.draw_rect(Rect2(x - s / 2, y - s / 2, s, s), c)

func _glow(ci: CanvasItem, x: float, y: float, r: float, c: Color, ry: float = -1.0) -> void:
	if r <= 0:
		return
	A.glow_at(ci, x, y, r, c, ry)

func _draw_fx_add(ci: CanvasItem) -> void:
	var now := G.now
	_draw_parts(ci, true, false)
	for ef in G.effects:
		var k: float = (now - ef["t0"]) / ef["dur"]
		if k < 0:
			continue
		var sp: Vector2
		if ef.has("e"):
			var rp: Vector2 = ef["e"].rpos()
			sp = D.iso(rp.x, rp.y)
		else:
			sp = D.iso(ef.get("x", 0), ef.get("y", 0))
		var sx := sp.x
		var sy := sp.y
		match ef["type"]:
			"bolt":
				if not ef.has("pts"):
					var pts := []
					var x := (randf() - 0.5) * 40
					var y := -340.0
					pts.append(Vector2(x, y))
					while y < -24:
						y += 26
						x += (randf() - 0.5) * 26
						pts.append(Vector2(x, y))
					pts.append(Vector2(0, -20))
					ef["pts"] = pts
				var a := 1 - k
				var line := PackedVector2Array()
				for p in ef["pts"]:
					line.append(sp + p)
				ci.draw_polyline(line, Color(120 / 255.0, 160 / 255.0, 1, a * 0.35), 12, true)
				ci.draw_polyline(line, Color(180 / 255.0, 210 / 255.0, 1, a * 0.8), 5, true)
				ci.draw_polyline(line, Color(1, 1, 1, a), 1.8, true)
				_glow(ci, sx, sy - 14, 60 * (1 - k * 0.5), Color(170 / 255.0, 200 / 255.0, 1, a * 0.7))
			"burst":
				var c := G.col(ef["col"])
				c.a = 0.8
				_glow(ci, sx, sy - 18, 14 + k * 30, c)
				_glow(ci, sx, sy - 18, 8 + k * 10, Color(1, 1, 220 / 255.0, 1 - k))
			"flamehit":
				_glow(ci, sx, sy - 20, 20 + k * 40, Color(1, 120 / 255.0, 30 / 255.0, (1 - k) * 0.9))
				for j in range(8):
					var a := j / 8.0 * TAU
					_glow(ci, sx + cos(a) * k * 34, sy - 20 + sin(a) * k * 17, 9 * (1 - k) + 4, Color(1, 110 / 255.0, 20 / 255.0, 1 - k) if j % 2 == 1 else Color(1, 220 / 255.0, 80 / 255.0, 1 - k))
			"heal":
				vgrad_rect(ci, Rect2(sx - 16, sy - 70, 32, 70), Color(140 / 255.0, 1, 170 / 255.0, (1 - k) * 0.35))
			"halfmoon":
				ci.draw_polyline(ell_pts(Vector2(sx, sy - 14), 38 + k * 12, 19 + k * 6, PI * (0.85 + k), PI * (2.45 + k), 24), Color(120 / 255.0, 180 / 255.0, 1, (1 - k) * 0.4), 10, true)
				ci.draw_polyline(ell_pts(Vector2(sx, sy - 14), 38 + k * 12, 19 + k * 6, PI * (0.85 + k), PI * (2.45 + k), 24), Color(230 / 255.0, 245 / 255.0, 1, (1 - k) * 0.9), 3, true)
			"thrust":
				var ep := D.iso(ef["x"] + ef["dx"] * 2, ef["y"] + ef["dy"] * 2)
				ci.draw_line(Vector2(sx, sy - 24), ep + Vector2(0, -24), Color(120 / 255.0, 200 / 255.0, 1, (1 - k) * 0.4), 9, true)
				ci.draw_line(Vector2(sx, sy - 24), ep + Vector2(0, -24), Color(240 / 255.0, 250 / 255.0, 1, 1 - k), 2.5, true)
			"ring":
				var bigm := 2.0 if ef.get("big", false) else 1.0
				var c := G.col(ef["col"])
				c.a *= 1 - k
				var pts := ell_pts(Vector2(sx, sy), (20 + k * 95) * bigm, (10 + k * 48) * bigm, 0, TAU, 48)
				ci.draw_polyline(pts, c, 5, true)
				ci.draw_polyline(pts, Color(1, 1, 1, 1 - k), 1.5, true)
			"ice":
				_glow(ci, sx, sy, D.TW * 1.7, Color(140 / 255.0, 210 / 255.0, 1, (1 - k) * 0.45), D.TW * 0.85)
				for j in range(16):
					var x := sx + ((j * 37) % 110) - 55
					var y := sy - 150 + fmod(k * 170 + j * 53, 160.0)
					ci.draw_colored_polygon(PackedVector2Array([Vector2(x, y - 10), Vector2(x + 3, y), Vector2(x, y + 4), Vector2(x - 3, y)]), Color(220 / 255.0, 245 / 255.0, 1, 1 - k * 0.6))
			"tele":
				vgrad_rect(ci, Rect2(sx - 16 * (1 - k * 0.5), sy - 130, 32 * (1 - k * 0.5), 130), Color(220 / 255.0, 190 / 255.0, 1, (1 - k) * 0.85))
			"summon":
				var c := Color(160 / 255.0, 120 / 255.0, 1, 1 - k)
				ci.draw_polyline(ell_pts(Vector2(sx, sy), 34, 17), c, 2, true)
				ci.draw_polyline(ell_pts(Vector2(sx, sy), 26, 13), c, 2, true)
				for j in range(5):
					var a1 := j / 5.0 * TAU + k * 4
					var a2 := (j + 2) / 5.0 * TAU + k * 4
					ci.draw_line(Vector2(sx + cos(a1) * 26, sy + sin(a1) * 13), Vector2(sx + cos(a2) * 26, sy + sin(a2) * 13), c, 2, true)
				_glow(ci, sx, sy - 10, 40, Color(140 / 255.0, 90 / 255.0, 1, (1 - k) * 0.5))
			"lvl":
				vgrad_rect(ci, Rect2(sx - 22, sy - 170, 44, 170), Color(1, 220 / 255.0, 120 / 255.0, (1 - k) * 0.8))
			"chain":
				var a := 1 - k
				var pp := []
				for q in ef["pts"]:
					pp.append(D.iso(q.x, q.y) + Vector2(0, -24))
				var line := PackedVector2Array()
				for i in range(pp.size() - 1):
					var p1: Vector2 = pp[i]
					var p2: Vector2 = pp[i + 1]
					if i == 0:
						line.append(p1)
					for q in range(1, 7):
						var tq := q / 6.0
						var jx := sin(i * 7 + q * 13 + int(now / 40)) * 9 if q < 6 else 0.0
						var jy := cos(i * 5 + q * 11 + int(now / 40)) * 7 if q < 6 else 0.0
						line.append(p1 + (p2 - p1) * tq + Vector2(jx, jy))
				if line.size() > 1:
					ci.draw_polyline(line, Color(120 / 255.0, 160 / 255.0, 1, a * 0.35), 9, true)
					ci.draw_polyline(line, Color(190 / 255.0, 215 / 255.0, 1, a * 0.85), 3.5, true)
					ci.draw_polyline(line, Color(1, 1, 1, a), 1.4, true)
				for i in range(1, pp.size()):
					_glow(ci, pp[i].x, pp[i].y, 26 * a, Color(170 / 255.0, 200 / 255.0, 1, a * 0.6))
			"meteor":
				var q := minf(1, k / 0.88)
				var mx := sx - 180 * (1 - q)
				var my := sy - 300 * (1 - q)
				if not ef.get("big", false):
					for j in range(4, 0, -1):
						_glow(ci, mx - j * 8, my - j * 13, 10 - j * 1.5, Color(1, 100 / 255.0, 20 / 255.0, 0.45 - j * 0.08))
					_glow(ci, mx, my, 16, Color(1, 140 / 255.0, 40 / 255.0, 0.85))
					_glow(ci, mx, my, 6, Color(1, 250 / 255.0, 200 / 255.0, 1))
				else:
					for j in range(5, 0, -1):
						_glow(ci, mx - j * 9, my - j * 15, 16 - j * 2, Color(1, 100 / 255.0, 20 / 255.0, 0.5 - j * 0.08))
					_glow(ci, mx, my, 30, Color(1, 140 / 255.0, 40 / 255.0, 0.9))
					_glow(ci, mx, my, 10, Color(1, 250 / 255.0, 200 / 255.0, 1))
					ci.draw_polyline(ell_pts(Vector2(sx, sy), D.TW * 2.9, D.TH * 2.9), Color(1, 80 / 255.0, 40 / 255.0, 0.7 * (1 - k)), 2, true)
			"breath":
				var tp := D.iso(ef["x"], ef["y"])
				for j in range(7):
					var q := j / 7.0
					_glow(ci, sx + (tp.x - sx) * (q + k * 0.3), sy - 26 + (tp.y - sy + 26) * (q + k * 0.3), 8 + j * 3, Color(1, 130 / 255.0, 30 / 255.0, 1 - k) if j % 2 == 1 else Color(1, 220 / 255.0, 80 / 255.0, 1 - k))
	for pr in G.projs:
		var sp := D.iso(pr["x"], pr["y"]) + Vector2(0, -24)
		if pr["kind"] == "tali":
			_glow(ci, sp.x, sp.y, 16, Color(1, 220 / 255.0, 90 / 255.0, 0.5))
		else:
			var c := G.col(pr["col"])
			c.a = 0.85
			_glow(ci, sp.x, sp.y, 13 if pr["kind"] == "spear" else 22, c)
			_glow(ci, sp.x, sp.y, 8, Color(1, 250 / 255.0, 220 / 255.0, 1))
	for st in m.storms:
		var sp := D.iso(st["x"], st["y"])
		var left: float = (st["until"] - now) / st.get("dur", 6500.0)
		var pl := 0.5 + 0.5 * sin(now / 120.0)
		var kind: String = st.get("kind", "")
		var cc := Color(120 / 255.0, 180 / 255.0, 1) if kind == "bolt" else (Color(170 / 255.0, 225 / 255.0, 1) if kind == "ice" else Color(1, 90 / 255.0, 30 / 255.0))
		cc.a = (0.35 + pl * 0.25) * minf(1, left * 3)
		var r: float = st["r"]
		if st.get("sq", false):
			var q := r + 0.5
			ci.draw_polyline(PackedVector2Array([sp + Vector2(0, -q * D.TH), sp + Vector2(q * D.TW, 0), sp + Vector2(0, q * D.TH), sp + Vector2(-q * D.TW, 0), sp + Vector2(0, -q * D.TH)]), cc, 3, true)
		else:
			ci.draw_polyline(ell_pts(sp, r * D.TW * 0.72, r * D.TH * 0.72, 0, TAU, 48), cc, 3, true)
		if kind == "ice":
			var q := r + 0.5
			for j in range(60):
				var u := fmod(j * 0.618, 1.0) * 2 - 1
				var v := fmod(j * 0.377 + 0.13, 1.0) * 2 - 1
				var px := sp.x + (u - v) * q * D.TW / 2
				var py := sp.y + (u + v) * q * D.TH / 2
				var fall := fmod(now * 0.35 + j * 47, 160.0)
				var yy := py - 160 + fall
				var al := minf(1, fall / 40) * minf(1, left * 3)
				ci.draw_colored_polygon(PackedVector2Array([Vector2(px, yy - 9), Vector2(px + 2.5, yy), Vector2(px, yy + 3), Vector2(px - 2.5, yy)]), Color(225 / 255.0, 245 / 255.0, 1, 0.85 * al))
		var gc := Color(90 / 255.0, 150 / 255.0, 1) if kind == "bolt" else (Color(140 / 255.0, 210 / 255.0, 1) if kind == "ice" else Color(1, 70 / 255.0, 20 / 255.0))
		gc.a = 0.18 * minf(1, left * 3)
		_glow(ci, sp.x, sp.y, r * D.TW * 0.75, gc, r * D.TW * 0.375)

# ---------- labels & texts ----------
func _draw_labels(ci: CanvasItem) -> void:
	var P := G.P
	var now := G.now
	var jobs := []
	for e in vis:
		if e.dead:
			continue
		var rp: Vector2 = e.rpos()
		var sp := D.iso(rp.x, rp.y)
		var s: float = e.size()
		var y: float = sp.y - 62 * s * D.ES
		var sx := sp.x
		if e.kind == "npc":
			jobs.append([Vector2(sx, y), e.name, Color.html("#ffe066")])
			continue
		if e.kind == "player":
			jobs.append([Vector2(sx, y), e.name, Color.WHITE])
			continue
		if e.kind == "pet":
			jobs.append([Vector2(sx, y), "%s · rank %d" % [e.name, e.rank], Color.html("#8fc4ff")])
		var show: bool = e.kind == "pet" or (P != null and P.focus == e) or now - e.hit_t < 4000 or e.def.get("boss", false)
		if show:
			var w := 34 * minf(1.6, s)
			ci.draw_rect(Rect2(sx - w / 2 - 1, y + 4, w + 2, 5), Color(0, 0, 0, 0.7))
			ci.draw_rect(Rect2(sx - w / 2, y + 5, w * clampf(e.hp / e.max_hp, 0, 1), 3), Color.html("#4a9aff") if e.kind == "pet" else Color.html("#e02a20"))
		if e.kind == "mon" and P != null and P.focus == e:
			jobs.append([Vector2(sx, y - 2), e.def["n"], Color.html("#ff8070") if e.def.get("boss", false) else Color.html("#ffe7a8")])
	# outlines first, then fills, so text batches instead of alternating
	for j in jobs:
		j.append(Vector2(j[0].x - A.font.get_string_size(j[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x / 2, j[0].y))
		ci.draw_string_outline(A.font, j[3], j[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0, 0, 0, 0.85))
	for j in jobs:
		ci.draw_string(A.font, j[3], j[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, j[2])
	for ef in G.effects:
		if ef["type"] != "lvl" or not ef.has("e"):
			continue
		var k: float = (now - ef["t0"]) / ef["dur"]
		var rp: Vector2 = ef["e"].rpos()
		var sp := D.iso(rp.x, rp.y)
		text_outline(ci, A.font_title, Vector2(sp.x, sp.y - 90 - k * 30), "LEVEL UP", 22, Color(1, 0.906, 0.659, 1 - k), Color(0.165, 0.086, 0.024, 1 - k), 4)

func _draw_texts(ci: CanvasItem) -> void:
	var now := G.now
	var jobs := []
	for t in G.texts:
		var k: float = (now - t["t0"]) / 1000.0
		var sp := D.iso(t["x"], t["y"])
		var y: float = sp.y - 56 * t["h"] * D.ES - k * 34
		var c: Color = t["col"]
		var a := 1 - k * k
		var w := A.font_b.get_string_size(t["txt"], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		jobs.append([Vector2(sp.x - w / 2, y), t["txt"], Color(c.r, c.g, c.b, a), a])
	for j in jobs:
		ci.draw_string_outline(A.font_b, j[0], j[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 3, Color(0, 0, 0, j[3]))
	for j in jobs:
		ci.draw_string(A.font_b, j[0], j[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, j[2])

# ---------- darkness & lights ----------
func _collect_lights(nt: float) -> Array:
	var L := []
	var pad := 260.0
	var warm := Color(1, 0.66, 0.36)
	var blue := Color(0.45, 0.7, 1)
	var b0 := floori((-G.oy - 200) / 128.0)
	var b1 := floori((H - G.oy + 200) / 128.0)
	for bnd in range(b0, b1 + 1):
		for l in light_bands.get(bnd, []):
			if on_screen(Vector2(l[0], l[1]), l[2] + 80):
				L.append([l[0], l[1], l[2], l[3], blue if l[3] == 2 else warm, 0.0, 0.45 if l[3] == 2 else 0.95])
	var P := G.P
	if P != null and G.state != "title" and not P.dead:
		var rp := P.rpos()
		var sp := D.iso(rp.x, rp.y)
		L.append([sp.x, sp.y - 10, (4.5 if m.dark else 4.0) * D.TW * 0.62, 0, Color(1, 0.9, 0.75), 0.0, 0.5])
	for f in m.fires:
		var sp := D.iso(f["x"], f["y"])
		if on_screen(sp, pad):
			L.append([sp.x, sp.y - 8, 95.0, 1, Color(1, 0.5, 0.2), 0.35, 1.0])
	if not m.dark:
		for n in m.npcs:
			var sp := D.iso(n.x, n.y)
			if on_screen(sp, pad):
				L.append([sp.x, sp.y - 20, 130.0, 1, warm, 0.0, 0.9])
	for pr in G.projs:
		var sp := D.iso(pr["x"], pr["y"])
		L.append([sp.x, sp.y - 20, 75.0, 1, G.col(pr["col"]), 0.5, 1.0])
	for ef in G.effects:
		var ty: String = ef["type"]
		if ty == "bolt" or ty == "flamehit" or ty == "breath" or ty == "lvl" or ty == "ice" or ty == "meteor":
			var sp: Vector2
			if ef.has("e"):
				var rp: Vector2 = ef["e"].rpos()
				sp = D.iso(rp.x, rp.y)
			else:
				sp = D.iso(ef.get("x", 0), ef.get("y", 0))
			var k: float = clampf(1.0 - (G.now - ef["t0"]) / ef["dur"], 0, 1)
			var c := Color(0.7, 0.8, 1) if ty == "bolt" or ty == "ice" else (Color(1, 0.85, 0.5) if ty == "lvl" else Color(1, 0.5, 0.18))
			L.append([sp.x, sp.y, 220.0 if ty == "bolt" else 150.0, 0, c, 0.6 * k, 0.8 * k])
	for p in m.portals:
		var sp := D.iso(p["x"], p["y"])
		if on_screen(sp, pad):
			L.append([sp.x, sp.y, 90.0, 2, Color(0.75, 0.5, 1), 0.2, 0.9])
	return L

func _draw_dark(_ci: CanvasItem) -> void:
	pass

func _draw_lights(ci: CanvasItem) -> void:
	var nt := 1.0 if m.dark else G.night()
	if nt <= 0.01 or G.hq:
		return
	for l in frame_lights:
		if l[3] == 0:
			continue
		var r: float = l[2] * 0.85
		A.glow_at(ci, l[0], l[1], r, Color(80 / 255.0, 170 / 255.0, 1, 0.16) if l[3] == 2 else Color(1, 150 / 255.0, 50 / 255.0, 0.13))

func _draw_ff(ci: CanvasItem) -> void:
	_draw_parts(ci, true, true)
