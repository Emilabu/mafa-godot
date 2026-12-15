class_name TallSeg
extends Node2D
## Tall tiles (trees, walls, rocks, pillars, houses) along one screen row segment, y-sorted with entities.

var m: MapData
var row := 0
var d0 := 0
var dn := 32
var tiles: Array = []      # [x, y, t, v]
var torches: Array = []    # [fx, fy, x]
var crystals: Array = []   # [sx, x]
var glow_node: Drawer
var crys_node: Drawer
static var crys_mat: ShaderMaterial
var tree_node: Drawer
var trees: Array = []
static var sway_mat: ShaderMaterial

func setup(map: MapData, r: int, d_start: int, d_count: int) -> void:
	m = map
	row = r
	d0 = d_start
	dn = d_count
	position = Vector2(0, r * 16.0)
	material = A.shared_mat
	for d in range(d0, d0 + dn):
		if ((r + d) & 1) != 0:
			continue
		var x := (r + d) / 2
		var y := (r - d) / 2
		if x < 0 or y < 0 or x >= m.w or y >= m.h:
			continue
		var i := y * m.w + x
		var t := m.t[i]
		if not D.TALL[t]:
			continue
		var v := m.v[i]
		tiles.append([x, y, t, v])
		var sx := d * 32.0
		if t == D.ROCK:
			var cr := (v == 5 or v == 2) if m.crystal else (v == 5 and (x * 5 + y * 3) % 11 == 0)
			if cr:
				crystals.append([sx, x])
		if (t == D.ROCK or t == D.PILLAR) and (x * 73 + y * 151) % 13 == 0 and v != 5:
			var a := m.tile(x, y + 1)
			var b := m.tile(x + 1, y)
			var fx = null
			if a >= 0 and not D.SOLID[a]:
				fx = sx - 16
			elif b >= 0 and not D.SOLID[b]:
				fx = sx + 16
			if fx != null:
				torches.append([fx, -30.0, x, y])
	for td in tiles:
		if td[2] == D.TREE or td[2] == D.WILLOW:
			trees.append(td)
	if not trees.is_empty():
		if sway_mat == null:
			sway_mat = ShaderMaterial.new()
			sway_mat.shader = load("res://scripts/sway.gdshader")
		tree_node = Drawer.new()
		tree_node.live = false
		tree_node.material = sway_mat
		tree_node.fn = _draw_trees
		add_child(tree_node)
	if not crystals.is_empty():
		if crys_mat == null:
			crys_mat = ShaderMaterial.new()
			crys_mat.shader = load("res://scripts/pulse.gdshader")
		crys_node = Drawer.new()
		crys_node.live = false
		crys_node.material = crys_mat
		crys_node.fn = func(ci: CanvasItem):
			for c in crystals:
				A.glow_at(ci, c[0], -50, 22, Color(90 / 255.0, 190 / 255.0, 1.0, 0.42))
		add_child(crys_node)
	if not torches.is_empty():
		glow_node = Drawer.new()
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		glow_node.material = mat
		glow_node.fn = _draw_glow
		add_child(glow_node)

func _fade(x: int, y: int, t: int) -> float:
	var P := G.P
	if P == null or G.state != "play":
		return 1.0
	var s := x + y - (P.x + P.y)
	var big := t == D.PILLAR or t == D.ROCK or t == D.WALL
	if s > 0 and s <= (4 if big else 3) and absi((x - y) - (P.x - P.y)) <= (3 if big else 2):
		return 0.42
	return 1.0

func _draw_trees(ci: CanvasItem) -> void:
	for td in trees:
		var x: int = td[0]
		var y: int = td[1]
		var v: int = td[3]
		var key := "willow" if td[2] == D.WILLOW else ("pine" + str(v & 1) if (m.id == "over" and (x * 7 + y * 13) % 5 == 0) else "tree" + str(v % 6))
		A.blit(ci, key, (x - y) * 32.0, 0, Color(1, 1, 1, _fade(x, y, td[2])))

func _draw() -> void:
	var P := G.P
	var play := P != null and G.state == "play"
	if tree_node:
		tree_node.queue_redraw()
	for td in tiles:
		var x: int = td[0]
		var y: int = td[1]
		var t: int = td[2]
		var v: int = td[3]
		var sx := (x - y) * 32.0
		var a := 1.0
		if play:
			var s := x + y - (P.x + P.y)
			var big := t == D.PILLAR or t == D.ROCK or t == D.WALL
			if s > 0 and s <= (4 if big else 3) and absi((x - y) - (P.x - P.y)) <= (3 if big else 2):
				a = 0.42
		if t == D.HOUSE:
			if m.tile(x + 1, y) == D.HOUSE or m.tile(x, y + 1) == D.HOUSE:
				continue
			var hp := D.iso(x - 1, y - 1) - position
			var ha := 1.0
			if play and P.x + P.y < x + y and absi(P.x - (x - 1)) <= 3 and absi(P.y - (y - 1)) <= 3:
				ha = 0.5
			A.blit(self, "house", hp.x, hp.y, Color(1, 1, 1, ha))
			continue
		var mod := Color(1, 1, 1, a)
		if t == D.TREE or t == D.WILLOW:
			continue
		elif t == D.WALL:
			A.blit(self, "wall" + str(v & 1), sx, 0, mod)
		elif t == D.ROCK:
			var cr := (v == 5 or v == 2) if m.crystal else (v == 5 and (x * 5 + y * 3) % 11 == 0)
			A.blit(self, "rock5" if cr else "rock" + str(v % 5), sx, 0, mod)
		elif t == D.PILLAR:
			A.blit(self, "pil" + str(v & 3), sx, 0, mod)
	for tc in torches:
		var fx: float = tc[0]
		var fy: float = tc[1]
		draw_line(Vector2(fx, fy + 12), Vector2(fx, fy + 2), Color8(0x3a, 0x2a, 0x1a), 3)
		draw_rect(Rect2(fx - 3, fy, 6, 3), Color8(0x2a, 0x1e, 0x14))

func _draw_glow(ci: CanvasItem) -> void:
	var now := G.now
	for tc in torches:
		var fr := int(now / 62.0 + tc[2]) % 8
		var f = A.frames.get("FIRE:%d" % fr)
		if f != null:
			ci.draw_texture_rect_region(A.page_tex(f), Rect2(tc[0] - 13, tc[1] - 21, 26, 23), Rect2(f[2], f[3], f[4], f[5]))
		if randf() < 0.05:
			var left: bool = tc[0] < (tc[2] - tc[3]) * 32.0
			G.emit_p(tc[2] + (-0.1 if left else 0.6), tc[3] + (0.6 if left else -0.1), 46, 1, ["#ffb040", "#ff7020"], {"sp": 0.1, "up": 40.0, "g": -20.0, "life": 700.0, "sz": 1.6})
