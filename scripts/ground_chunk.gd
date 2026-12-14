class_name GroundChunk
extends Node2D
## Static ground tiles for a 16×16 block of one map (drawn once, then cached by the renderer).

const NB4 := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
var m: MapData
var cx := 0
var cy := 0
var shadows := false

static func grassy(t: int) -> bool:
	return t == D.GRASS or t == D.TREE or t == D.WILLOW

static func blocky(t: int) -> bool:
	return t == D.WALL or t == D.HOUSE or t == D.ROCK or t == D.PILLAR

static func ground_key(m: MapData, t: int, v: int) -> String:
	if grassy(t): return "g" + str(v)
	if t == D.ROAD: return "r" + str(v & 3)
	if t == D.WATER: return "w" + str(v & 3)
	if t == D.STONE or t == D.WALL or t == D.HOUSE: return "s" + str(v & 3)
	if t == D.CAVE or t == D.ROCK: return "c" + str(v & 3)
	if t == D.TFLOOR or t == D.PILLAR: return "t" + str(v & 3)
	return "r0" if m.id == "over" else ("c0" if m.id == "mine" else "t0")

func _draw() -> void:
	var x0 := cx * 16
	var y0 := cy * 16
	if not shadows:
		for y in range(y0, mini(y0 + 16, m.h)):
			for x in range(x0, mini(x0 + 16, m.w)):
				var i := y * m.w + x
				var t := m.t[i]
				var sp := D.iso(x, y)
				A.blit(self, ground_key(m, t, m.v[i]), sp.x, sp.y)
				if blocky(t) or t == D.TREE or t == D.WILLOW:
					continue
				for k in range(4):
					var n := m.tile(x + NB4[k].x, y + NB4[k].y)
					if n < 0:
						continue
					if (t == D.ROAD or t == D.STONE or (t == D.PORTAL and m.id == "over")) and grassy(n):
						A.blit(self, "fg" + str(k), sp.x, sp.y)
					elif t == D.WATER:
						if n != D.WATER:
							A.blit(self, "ff" + str(k), sp.x, sp.y)
					elif blocky(n):
						A.blit(self, "fa" + str(k), sp.x, sp.y)
	else:
		for y in range(y0, mini(y0 + 16, m.h)):
			for x in range(x0, mini(x0 + 16, m.w)):
				var t := m.t[y * m.w + x]
				if not D.TALL[t]:
					continue
				var sp := D.iso(x, y)
				if t == D.TREE or t == D.WILLOW:
					A.blit_rect(self, "shadow", Rect2(sp.x - 20, sp.y - 8, 70, 24), Color(1, 1, 1, 0.6))
				elif t == D.HOUSE:
					if m.tile(x + 1, y) != D.HOUSE and m.tile(x, y + 1) != D.HOUSE:
						var h := D.iso(x - 1, y - 1)
						A.blit_rect(self, "shadow", Rect2(h.x - 90, h.y - 20, 250, 110), Color(1, 1, 1, 0.55))
				else:
					draw_colored_polygon(PackedVector2Array([sp + Vector2(32, 0), sp + Vector2(0, 16), sp + Vector2(16, 24), sp + Vector2(48, 8)]), Color(0, 0, 0, 0.2))
