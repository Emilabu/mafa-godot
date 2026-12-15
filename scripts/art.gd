extends Node
## Baked sprite atlases (made from the browser version's procedural art) and drawing helpers.

var frames := {}
var spr := {}
var looks := {}
var tex := {}
var ctex := {}
var glow: Texture2D
var vgrad: Texture2D
var ent_shader: Shader
var shared_mat: ShaderMaterial
var font: Font
var font_b: Font
var font_title: Font

func _ready() -> void:
	var f := FileAccess.open("res://art/atlas.json", FileAccess.READ)
	var j: Dictionary = JSON.parse_string(f.get_as_text())
	frames = j["frames"]
	spr = j["spr"]
	looks = j["looks"]
	for fn in DirAccess.get_files_at("res://art"):
		var n := fn.trim_suffix(".import")
		if n.ends_with(".png") and not tex.has(n.get_basename()):
			tex[n.get_basename()] = load("res://art/" + n)
	for k in tex.keys():
		if tex.has(k + "_n"):
			var c := CanvasTexture.new()
			c.diffuse_texture = tex[k]
			c.normal_texture = tex[k + "_n"]
			c.specular_color = Color(1, 0.95, 0.85, 0.1)
			c.specular_shininess = 0.5
			ctex[k] = c
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	glow = gt
	var g2 := Gradient.new()
	g2.set_color(0, Color(1, 1, 1, 0))
	g2.set_color(1, Color(1, 1, 1, 1))
	var vt := GradientTexture2D.new()
	vt.gradient = g2
	vt.fill_from = Vector2(0, 0)
	vt.fill_to = Vector2(0, 1)
	vt.width = 8
	vt.height = 64
	vgrad = vt
	ent_shader = load("res://scripts/ent.gdshader")
	shared_mat = ShaderMaterial.new()
	shared_mat.shader = ent_shader
	font = load("res://fonts/FiraSans-SemiBold.ttf")
	font_b = load("res://fonts/FiraSans-Bold.ttf")
	font_title = load("res://fonts/Cardo-Bold.ttf")

func has(key: String) -> bool:
	return frames.has(key)

func page_tex(fr: Array) -> Texture2D:
	var k: String = fr[0] + "_" + str(int(fr[1]))
	if lit and ctex.has(k):
		return ctex[k]
	return tex[k]

var lit := true

## Draw a baked entity frame anchored at pos. scale is world units per logical unit (ES).
func draw_frame(ci: CanvasItem, key: String, pos: Vector2, scale: float, flip: bool, mod: Color = Color.WHITE, rot: float = 0.0, shift: Vector2 = Vector2.ZERO) -> bool:
	var fr = frames.get(key)
	if fr == null:
		return false
	var k: float = scale / float(fr[8])
	var src := Rect2(fr[2], fr[3], fr[4], fr[5])
	var w: float = fr[4] * k
	var h: float = fr[5] * k
	var ox: float = fr[6] * k
	var oy: float = fr[7] * k
	ci.draw_set_transform(pos, rot, Vector2(-1, 1) if flip else Vector2.ONE)
	ci.draw_texture_rect_region(page_tex(fr), Rect2(ox + shift.x, oy + shift.y, w, h), src, mod)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true

## Draw a tile sprite (baked at 2x) with its anchor at (sx, sy).
func blit(ci: CanvasItem, key: String, sx: float, sy: float, mod: Color = Color.WHITE) -> void:
	var fr = frames.get("T:" + key)
	if fr == null:
		return
	var s: Array = spr[key]
	ci.draw_texture_rect_region(page_tex(fr), Rect2(sx - s[2], sy - s[3], s[0], s[1]), Rect2(fr[2], fr[3], fr[4], fr[5]), mod)

func blit_rect(ci: CanvasItem, key: String, r: Rect2, mod: Color = Color.WHITE) -> void:
	var fr = frames.get("T:" + key)
	if fr == null:
		return
	ci.draw_texture_rect_region(page_tex(fr), r, Rect2(fr[2], fr[3], fr[4], fr[5]), mod)

func icon(ci: CanvasItem, glyph: String, r: Rect2, mod: Color = Color.WHITE) -> void:
	var fr = frames.get("I:" + glyph)
	if fr == null:
		fr = frames.get("I:❔")
	ci.draw_texture_rect_region(page_tex(fr), r, Rect2(fr[2], fr[3], fr[4], fr[5]), mod)

func icon_tex(glyph: String) -> AtlasTexture:
	var fr = frames.get("I:" + glyph)
	if fr == null:
		fr = frames.get("I:❔")
	var a := AtlasTexture.new()
	a.atlas = page_tex(fr)
	a.region = Rect2(fr[2], fr[3], fr[4], fr[5])
	return a

func glow_at(ci: CanvasItem, x: float, y: float, r: float, c: Color, ry: float = -1.0) -> void:
	if ry < 0:
		ry = r
	ci.draw_texture_rect(glow, Rect2(x - r, y - ry, r * 2, ry * 2), false, c)

func ic_txt(id: String) -> String:
	var d: Dictionary = D.ITEMS[id]
	if d.has("ic"):
		return d["ic"]
	match d.get("wt", ""):
		"mace": return "🔨"
		"axe": return "🪓"
		"staff": return "🪄"
		"fan": return "🪭"
	return D.SLOTIC.get(d.get("slot", ""), "❔")
