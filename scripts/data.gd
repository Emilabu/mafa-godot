extends Node
## Static game data (monsters, items, skills, classes, maps) loaded from data/game.json.

const GRASS := 0
const TREE := 1
const WATER := 2
const ROAD := 3
const WALL := 4
const STONE := 5
const CAVE := 6
const ROCK := 7
const PORTAL := 8
const TFLOOR := 9
const PILLAR := 10
const HOUSE := 11
const WILLOW := 12
const SOLID := [false, true, true, false, true, false, false, true, false, false, true, true, true]
const TALL := [false, true, false, false, true, false, false, true, false, false, true, true, true]
const DIRS := [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)]
const TW := 64.0
const TH := 32.0
const ES := 1.15
const MAXINV := 40

var MON := {}
var ITEMS := {}
var SK := {}
var CL := {}
var KEYS: Array = []
var GATES: Array = []
var SHOP := {}
var SHOUTS: Array = []
var ELDER: Array = []
var UPC: Array = []
var PET_RANK: Array = []
var BELT: Array = []
var POTS := {}
var TCOL: Array = []
var TRGB: Array = []
var TNAME: Array = []
var SLOTIC := {}
var MAPS := {}

func _ready() -> void:
	var f := FileAccess.open("res://data/game.json", FileAccess.READ)
	var j: Dictionary = JSON.parse_string(f.get_as_text())
	MON = j["MON"]; ITEMS = j["ITEMS"]; SK = j["SK"]; CL = j["CL"]; KEYS = j["KEYS"]
	GATES = j["GATES"]; SHOP = j["SHOP"]; SHOUTS = j["SHOUTS"]; ELDER = j["ELDER"]; UPC = j["UPC"]
	PET_RANK = j["PET_RANK"]; BELT = j["BELT"]; POTS = j["POTS"]; TCOL = j["TCOL"]; TRGB = j["TRGB"]
	TNAME = j["TNAME"]; SLOTIC = j["SLOTIC"]
	for id in j["maps"]:
		MAPS[id] = _load_map(j["maps"][id])

func _load_map(o: Dictionary) -> MapData:
	var m := MapData.new()
	m.id = o["id"]; m.name = o["name"]; m.w = int(o["w"]); m.h = int(o["h"])
	m.t = Marshalls.base64_to_raw(o["t"])
	m.v = Marshalls.base64_to_raw(o["v"])
	var db := Marshalls.base64_to_raw(o["dist"])
	var dist := PackedInt32Array()
	dist.resize(m.w * m.h)
	for i in range(m.w * m.h):
		dist[i] = db.decode_s16(i * 2)
	m.dist = dist
	m.seen = PackedByteArray()
	m.seen.resize(m.w * m.h)
	m.dark = o["dark"]
	m.safe = _ints(o["safe"])
	m.start = _ints(o["start"])
	m.far = _ints(o["far"])
	m.far_d = int(o["farD"])
	m.spawn = _ints(o["spawn"])
	m.tint = o["tint"] if o["tint"] != null else ""
	m.mult = int(o["mult"])
	m.crystal = o["crystal"]
	for p in o["portals"]:
		m.portals.append({"x": int(p["x"]), "y": int(p["y"]), "to": p["to"], "label": p["label"], "dest": [p["dest"][0], int(p["dest"][1]), int(p["dest"][2])]})
	for s in o["spawns"]:
		m.spawns.append({"k": s["k"], "n": int(s["n"]), "a": int(s["a"]), "b": int(s["b"]), "resp": float(s["resp"]), "ready": 0.0})
	for n in o["npcs"]:
		var e := Ent.new("npc", int(n["x"]), int(n["y"]))
		e.name = n["name"]; e.role = n["role"]; e.col = n["col"]; e.col2 = n["col2"]; e.hat = n["hat"]
		m.npcs.append(e)
		m.occ[m.idx(e.x, e.y)] = e
	m.finalize()
	m.build_astar()
	return m

func _ints(a):
	if a == null:
		return null
	var r := []
	for v in a:
		r.append(int(v))
	return r

# ---------- helpers ----------
func need_exp(lv: int) -> int:
	return int(floor(8.0 * pow(lv, 1.75)))

func roll(a: int, b: int, luck: int = 0) -> int:
	if b < a:
		b = a
	if luck >= 9:
		return b
	if luck > 0 and randf() < luck / 10.0:
		return b
	if luck < 0 and randf() < -luck / 10.0:
		return a
	return randi_range(a, b)

func iso(x: float, y: float) -> Vector2:
	return Vector2((x - y) * TW * 0.5, (x + y) * TH * 0.5)

func cheb(a: Ent, b: Ent) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))

func dir_index(dx: int, dy: int) -> int:
	var v := Vector2i(signi(dx), signi(dy))
	for i in range(8):
		if DIRS[i] == v:
			return i
	return 4

func item(id: String) -> Dictionary:
	return ITEMS.get(id, {})

func tier(id: String) -> int:
	return int(ITEMS.get(id, {}).get("tier", 0))

func iname(it: Dictionary) -> String:
	var n: String = ITEMS[it["id"]]["n"]
	if int(it.get("up", 0)) > 0:
		n += " +" + str(int(it["up"]))
	return n

func sell_price(id: String) -> int:
	var d: Dictionary = ITEMS[id]
	if float(d.get("price", 0)) > 0:
		return maxi(1, int(float(d["price"]) / 2.0))
	var t := int(d.get("tier", 0))
	var table := [10, 60, 320, 1600, 5000, 15000, 30000, 60000, 120000]
	return table[t] if t <= 8 else 120000 * (t - 7)

func tcol(t: int) -> Color:
	return Color.html(TCOL[clampi(t, 0, TCOL.size() - 1)])

const SLN := {"dc": "Attack (DC)", "mc": "Magic (MC)", "sc": "Spirit (SC)", "ac": "Armour (AC)", "mac": "Magic def (MAC)"}

func stat_line(id: String, up: int = 0) -> String:
	var d: Dictionary = ITEMS.get(id, {})
	if d.is_empty():
		return ""
	var t: String = d.get("t", "")
	if t == "pot":
		var s := ""
		if d.has("hp"): s += "+%d HP " % int(d["hp"])
		if d.has("mp"): s += "+%d MP " % int(d["mp"])
		return s + ("instantly" if d.has("inst") else "over time")
	if id == "tele": return "Teleports you to town"
	if id == "amulet": return "Fuel for Taoist talisman spells"
	if id == "poison": return "Fuel for Poisoning and Plague"
	if id == "ore": return "Used to upgrade weapons"
	if t != "gear": return ""
	var parts: Array = []
	var st: Dictionary = d.get("st", {})
	for k in ["dc", "mc", "sc", "ac", "mac"]:
		if st.has(k):
			var mx := int(st[k][1])
			if up > 0 and k != "ac" and k != "mac":
				mx += up * 2
			parts.append("%s %d–%d" % [SLN[k], int(st[k][0]), mx])
	if st.has("acc"): parts.append("Accuracy +%d" % int(st["acc"]))
	if st.has("agi"): parts.append("Agility +%d" % int(st["agi"]))
	if st.has("hp"): parts.append("Max HP +%d" % int(st["hp"]))
	if st.has("mp"): parts.append("Max MP +%d" % int(st["mp"]))
	if st.has("luck"): parts.append("Luck +%d" % int(st["luck"]))
	match d.get("special", ""):
		"para": parts.append("15% chance to paralyse on hit")
		"revive": parts.append("Revive on death (5 min cooldown)")
		"protect": parts.append("MP absorbs 30% of HP damage")
	return " · ".join(parts)
