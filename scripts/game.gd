extends Node
## Game state and rules: a GDScript port of the browser version's logic.

signal msg_added
signal panel_request(kind: String)
signal player_died(lost: int)
signal skills_changed
signal entered_game

const KEY_SAVE := "user://mafa_save.json"
const KEY_BACKUP := "user://mafa_save_backup.json"
const GOLD_R := 3
const IDLEANIM := ["worm", "centi", "naga", "jelly", "imp", "turret", "ghost", "shard", "eagle"]

var now := 0.0
var state := "title"
var P: Ent = null
var pets: Array = []
var cur_id := "over"
var effects: Array = []
var texts: Array = []
var projs: Array = []
var parts: Array = []
var timers: Array = []
var chat: Array = []
var kdir := -1
var ptr_down := false
var ptr_pos := Vector2.ZERO
var ox := 0.0
var oy := 0.0
var cam := Vector2(40, 40)
var hq := true
var music_on := true
var next_note := 0.0
var next_shout := 0.0
var tier_pool := {}
var shop_npc: Ent = null
var _col_cache := {}
var _bfs_prev := PackedInt32Array()
var _bfs_gen := PackedInt32Array()
var _gen := 0
var players: Array = []
var streams := {}
var shake := 0.0
var res_mode := 1
const RES_NAMES := ["Sharp", "Balanced", "Fast"]
const RES_F := [1.0, 0.72, 0.5]

## Render resolution: Sharp = full Retina pixels, Balanced/Fast render fewer pixels and upscale (much less GPU work).
func apply_res() -> void:
	var win := get_tree().root
	var ws := Vector2(DisplayServer.window_get_size())
	var base := Vector2(1180, 820)
	var sharp := minf(ws.x / base.x, ws.y / base.y)
	if res_mode == 0 or sharp <= 1.05:
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		win.content_scale_size = Vector2i(base)
		win.content_scale_factor = 1.0
		return
	var q := maxf(1.0, sharp * RES_F[res_mode])
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	win.content_scale_size = Vector2i(roundi(base.x * q), roundi(base.y * q))
	win.content_scale_factor = q

func save_settings() -> void:
	var f := FileAccess.open("user://settings.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"res": res_mode, "hq": hq, "music": music_on}))

func load_settings() -> void:
	if not FileAccess.file_exists("user://settings.json"):
		return
	var o = JSON.parse_string(FileAccess.open("user://settings.json", FileAccess.READ).get_as_text())
	if o is Dictionary:
		res_mode = clampi(int(o.get("res", 1)), 0, 2)
		hq = o.get("hq", true)
		music_on = o.get("music", true)
var near: Array = []
var near_t := 0.0
var near_map := ""
const NEAR_R := 24

## Monsters close enough to matter (simulated, drawn, hit by storms). Rebuilt every 200 ms.
func refresh_near(m: MapData) -> void:
	near_t = now + 200
	near_map = m.id
	var cx := int(cam.x)
	var cy := int(cam.y)
	if P != null and state == "play":
		cx = P.x
		cy = P.y
	var keep := []
	var nr := []
	for e in m.mons:
		if e.dead and not e.will_revive and now - e.dead_t > 1600:
			continue
		keep.append(e)
		if absi(e.x - cx) <= NEAR_R and absi(e.y - cy) <= NEAR_R:
			nr.append(e)
	if keep.size() != m.mons.size():
		m.mons = keep
	near = nr
var rain_amt := 0.0
var rain_until := 0.0
var next_weather := 120000.0
var flash := 0.0
var next_thunder := 0.0

func upd_weather(dt: float) -> void:
	if now > next_weather:
		next_weather = now + 180000 + randf() * 120000
		if randf() < 0.35:
			rain_until = now + 70000 + randf() * 60000
	var target := 1.0 if now < rain_until else 0.0
	rain_amt = move_toward(rain_amt, target, dt / 6000.0)
	flash = maxf(0.0, flash - dt / 260.0)
	if rain_amt > 0.6 and cur_id == "over" and now > next_thunder:
		next_thunder = now + 7000 + randf() * 14000
		flash = 0.55
		later(250 + randf() * 900, func(): sfx("roar"))

func add_shake(v: float) -> void:
	shake = maxf(shake, v)

func _ready() -> void:
	for k in D.ITEMS:
		var d: Dictionary = D.ITEMS[k]
		if d.get("t", "") == "gear" and d.get("slot", "") != "light":
			var t := int(d.get("tier", 0))
			if not tier_pool.has(t):
				tier_pool[t] = []
			tier_pool[t].append(k)
	for i in range(10):
		var ap := AudioStreamPlayer.new()
		add_child(ap)
		players.append(ap)
	for f in DirAccess.get_files_at("res://audio"):
		var n := f.trim_suffix(".import")
		if n.ends_with(".wav"):
			streams[n.trim_suffix(".wav")] = load("res://audio/" + n)
	do_spawns(cm(), true)
	cm().filled = true
	load_settings()
	apply_res.call_deferred()
	get_tree().root.size_changed.connect(func(): apply_res.call_deferred())

# ---------- small helpers ----------
func cm() -> MapData:
	return D.MAPS[cur_id]

func col(s) -> Color:
	if s is Color:
		return s
	if _col_cache.has(s):
		return _col_cache[s]
	var c := Color.WHITE
	var t: String = s
	if t.begins_with("rgba(") or t.begins_with("rgb("):
		var inner := t.substr(t.find("(") + 1).trim_suffix(")")
		var p := inner.split(",")
		c = Color(float(p[0]) / 255.0, float(p[1]) / 255.0, float(p[2]) / 255.0, float(p[3]) if p.size() > 3 else 1.0)
	else:
		c = Color.html(t)
	_col_cache[s] = c
	return c

func cheb(a: Ent, b: Ent) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))

func cheb_xy(ax: int, ay: int, bx: int, by: int) -> int:
	return maxi(absi(ax - bx), absi(ay - by))

func pick(a: Array):
	return a[randi_range(0, a.size() - 1)]

func later(ms: float, fn: Callable) -> void:
	timers.append([now + ms, fn])

func sfx(n: String) -> void:
	var s = streams.get("sfx_" + n)
	if s == null:
		return
	_play(s, 0.0)

func _play(s, db: float) -> void:
	for ap in players:
		if not ap.playing:
			ap.stream = s
			ap.volume_db = db
			ap.play()
			return

func music() -> void:
	if not music_on or P == null or now < next_note:
		return
	var dark := cm().dark
	var i := randi_range(0, 7)
	_play(streams.get(("mtl" if dark else "mt") + str(i)), 0.0)
	if randf() < 0.35:
		later(250, func(): _play(streams.get(("msl" if dark else "ms") + str(i)), 0.0))
	if randf() < 0.15:
		_play(streams.get("mlowl" if dark else "mlow"), 0.0)
	next_note = now + (1800.0 if dark else 1100.0) + randf() * 2200.0

func msg(t: String, c: String = "say") -> void:
	chat.append({"t": t, "c": c, "t0": Time.get_ticks_msec()})
	if chat.size() > 8:
		chat.pop_front()
	msg_added.emit()

func ftxt(e: Ent, txt: String, c) -> void:
	var p := e.rpos()
	texts.append({"x": p.x, "y": p.y, "txt": txt, "col": col(c), "t0": now, "h": e.size() if e.kind == "mon" else 1.0})

func emit_p(x: float, y: float, z: float, n: int, c, o: Dictionary = {}) -> void:
	var cap := 450 if hq else 140
	for i in range(n):
		if parts.size() >= cap:
			return
		var p := Part.new()
		var a := randf() * TAU
		var sp: float = o.get("sp", 1.5) * (0.35 + randf() * 0.65)
		p.x = x; p.y = y; p.z = z
		p.vx = cos(a) * sp; p.vy = sin(a) * sp
		p.vz = o.get("up", 60.0) * (0.5 + randf())
		p.g = o.get("g", 160.0)
		p.life = o.get("life", 600.0) * (0.6 + randf() * 0.5)
		p.t0 = now
		p.col = col(pick(c) if c is Array else c)
		p.sz = o.get("sz", 2.5)
		p.add = o.get("add", true)
		p.shrink = o.get("shrink", true)
		p.ff = o.get("ff", false)
		p.mote = o.get("mote", false)
		parts.append(p)

func fx(d: Dictionary) -> void:
	d["t0"] = d.get("t0", now)
	effects.append(d)

# ---------- movement ----------
func blocked(m: MapData, x: int, y: int) -> bool:
	return x < 0 or y < 0 or x >= m.w or y >= m.h or D.SOLID[m.t[y * m.w + x]] or m.occ.has(y * m.w + x)

func can_step(m: MapData, e: Ent, nx: int, ny: int) -> bool:
	if blocked(m, nx, ny):
		return false
	var dx := nx - e.x
	var dy := ny - e.y
	if dx != 0 and dy != 0 and (D.SOLID[m.t[e.y * m.w + nx]] or D.SOLID[m.t[ny * m.w + e.x]]):
		return false
	if e.kind == "mon" and m.in_safe(nx, ny):
		return false
	return true

func set_face(e: Ent, dx: int, dy: int) -> void:
	var s := dx - dy
	if s > 0:
		e.face = 1
	elif s < 0:
		e.face = -1
	if dx != 0 or dy != 0:
		e.dir = D.dir_index(dx, dy)

func face_to(e: Ent, t: Ent) -> void:
	set_face(e, t.x - e.x, t.y - e.y)

func move_ent(m: MapData, e: Ent, nx: int, ny: int, dur: float) -> void:
	var dx := nx - e.x
	var dy := ny - e.y
	if absi(dx) <= 1 and absi(dy) <= 1 and dur > 100:
		dur *= Vector2((dx - dy) * 32, (dx + dy) * 16).length() / 41.9
	var over := 0.0
	if e.move_t > e.move_dur and e.move_t - e.move_dur < dur * 0.6:
		over = e.move_t - e.move_dur
	if m.occ.get(e.y * m.w + e.x) == e:
		m.occ.erase(e.y * m.w + e.x)
	e.fx = e.x
	e.fy = e.y
	set_face(e, dx, dy)
	e.x = nx
	e.y = ny
	m.occ[ny * m.w + nx] = e
	e.move_t = over
	e.move_dur = dur
	if e == P:
		P.arrive = true
		if P.buffs.get("hide", 0.0) > now:
			P.buffs["hide"] = 0.0
			msg("You step out of hiding.", "info")

func step_toward(m: MapData, e: Ent, tx: int, ty: int, dur: float) -> bool:
	var di := D.dir_index(tx - e.x, ty - e.y)
	for o in [0, 1, -1, 2, -2]:
		var d: Vector2i = D.DIRS[(di + o + 8) % 8]
		if can_step(m, e, e.x + d.x, e.y + d.y):
			move_ent(m, e, e.x + d.x, e.y + d.y, dur)
			return true
	return false

func find_path(m: MapData, sx: int, sy: int, tx: int, ty: int, adj: bool, cap: int = 3500):
	var w := m.w
	var h := m.h
	if (cheb_xy(sx, sy, tx, ty) <= 1) if adj else (sx == tx and sy == ty):
		return []
	if _bfs_prev.size() < w * h:
		_bfs_prev.resize(w * h)
		_bfs_gen.resize(w * h)
		_bfs_gen.fill(0)
	_gen += 1
	var gen := _gen
	var s := sy * w + sx
	_bfs_gen[s] = gen
	_bfs_prev[s] = -1
	var q := PackedInt32Array([s])
	var qi := 0
	var found := -1
	var best := s
	var best_d := cheb_xy(sx, sy, tx, ty)
	var t := m.t
	var occ := m.occ
	while qi < q.size() and qi < cap and found < 0:
		var c := q[qi]
		qi += 1
		var cx := c % w
		var cy := c / w
		for d in range(8):
			var dv: Vector2i = D.DIRS[d]
			var nx := cx + dv.x
			var ny := cy + dv.y
			if nx < 0 or ny < 0 or nx >= w or ny >= h:
				continue
			var ni := ny * w + nx
			if _bfs_gen[ni] == gen:
				continue
			if D.SOLID[t[ni]]:
				_bfs_gen[ni] = gen
				_bfs_prev[ni] = -3
				continue
			if (d & 1) == 1 and (D.SOLID[t[cy * w + nx]] or D.SOLID[t[ny * w + cx]]):
				continue
			if occ.has(ni):
				_bfs_gen[ni] = gen
				_bfs_prev[ni] = -3
				continue
			_bfs_gen[ni] = gen
			_bfs_prev[ni] = c
			if (maxi(absi(nx - tx), absi(ny - ty)) <= 1) if adj else (nx == tx and ny == ty):
				found = ni
				break
			var dd := maxi(absi(nx - tx), absi(ny - ty))
			if dd < best_d:
				best_d = dd
				best = ni
			q.append(ni)
	var end := found if found >= 0 else best
	if end == s:
		return null
	var path := []
	while end != s:
		path.append(Vector2i(end % w, end / w))
		end = _bfs_prev[end]
	path.reverse()
	return path

func path_step(m: MapData, e: Ent, tx: int, ty: int, adj: bool, dur: float, cap: int = 3500) -> bool:
	var p = find_path(m, e.x, e.y, tx, ty, adj, cap)
	if p == null or p.is_empty():
		return false
	var n: Vector2i = p[0]
	if not can_step(m, e, n.x, n.y):
		return false
	move_ent(m, e, n.x, n.y, dur)
	return true

func free_near(m: MapData, x: int, y: int) -> Vector2i:
	for r in range(12):
		for yy in range(-r, r + 1):
			for xx in range(-r, r + 1):
				if maxi(absi(xx), absi(yy)) != r:
					continue
				var nx := x + xx
				var ny := y + yy
				if not blocked(m, nx, ny) and m.t[ny * m.w + nx] != D.PORTAL:
					return Vector2i(nx, ny)
	return Vector2i(x, y)

# ---------- player ----------
func new_player(cls: String, nm: String) -> Ent:
	var p := Ent.new("player", 40, 41)
	p.cls = cls
	p.name = nm
	p.lv = 1
	p.gold = 120
	P = p
	pets = []
	p.eq["weapon"] = mk_item("wood_sword")
	p.eq["armor"] = mk_item("base_dress")
	add_item("hp1", 8)
	add_item("mp1", 2 if cls == "warrior" else 8)
	add_item("tele", 1)
	if cls == "taoist":
		add_item("amulet", 100)
		add_item("poison", 60)
	recompute()
	p.hp = p.max_hp
	p.mp = p.max_mp
	return p

func mk_item(id: String) -> Dictionary:
	var d: Dictionary = D.ITEMS[id]
	if d.get("t", "") == "gear":
		return {"id": id, "dura": float(d.get("dura", 10)), "max": float(d.get("dura", 10))}
	return {"id": id, "n": 1}

func add_item(id: String, n: int = 1) -> bool:
	var d: Dictionary = D.ITEMS[id]
	if d.get("t", "") != "gear":
		for s in P.inv:
			if s["id"] == id:
				s["n"] = int(s["n"]) + n
				return true
		if P.inv.size() >= D.MAXINV:
			return false
		P.inv.append({"id": id, "n": n})
		return true
	for i in range(n):
		if P.inv.size() >= D.MAXINV:
			return false
		P.inv.append(mk_item(id))
	return true

func count_item(id: String) -> int:
	for s in P.inv:
		if s["id"] == id:
			return int(s.get("n", 1))
	return 0

func use_stack(id: String, n: int = 1) -> bool:
	for s in P.inv:
		if s["id"] == id:
			if int(s.get("n", 1)) < n:
				return false
			s["n"] = int(s.get("n", 1)) - n
			if s["n"] <= 0:
				P.inv.erase(s)
			return true
	return false

func rng2(r: Array, lv: int) -> Array:
	return [floori(r[0][0] + r[0][1] * lv), floori(r[1][0] + r[1][1] * lv)]

func recompute() -> void:
	var c: Dictionary = D.CL[P.cls]
	var lv := P.lv
	var st := {"dc": rng2(c["dc"], lv), "mc": rng2(c["mc"], lv), "sc": rng2(c["sc"], lv), "ac": rng2(c["ac"], lv), "mac": rng2(c["mac"], lv),
		"acc": int(c["acc"]) + lv / 6, "agi": int(c["agi"]) + lv / 8, "luck": 0, "hp": 0, "mp": 0, "special": {}}
	for k in P.eq:
		var it: Dictionary = P.eq[k]
		var d: Dictionary = D.ITEMS[it["id"]]
		if d.get("slot", "") == "light" or float(it.get("dura", 1)) <= 0:
			continue
		var ds: Dictionary = d.get("st", {})
		for s in ds:
			var v = ds[s]
			if v is Array:
				st[s][0] += int(v[0])
				st[s][1] += int(v[1])
			else:
				st[s] += int(v)
		if k == "weapon" and int(it.get("up", 0)) > 0:
			for s in ["dc", "mc", "sc"]:
				if ds.has(s):
					st[s][1] += int(it["up"]) * 2
		if d.has("special"):
			st["special"][d["special"]] = 1
	if P.cls == "warrior" and lv >= 3:
		st["acc"] += 2
	P.st = st
	P.max_hp = floori(c["hp"][0] + c["hp"][1] * lv) + st["hp"]
	P.max_mp = floori(c["mp"][0] + c["mp"][1] * lv) + st["mp"]
	P.hp = minf(P.hp, P.max_hp)
	P.mp = minf(P.mp, P.max_mp)
	skills_changed.emit()

func equip(inst: Dictionary) -> void:
	var d: Dictionary = D.ITEMS[inst["id"]]
	if P.lv < int(d.get("lv", 1)):
		msg("%s requires level %d." % [d["n"], int(d["lv"])], "sys")
		return
	var slot: String = d["slot"]
	if slot == "ring":
		slot = "ring1" if not P.eq.has("ring1") else ("ring2" if not P.eq.has("ring2") else "ring1")
	if slot == "brace":
		slot = "brace1" if not P.eq.has("brace1") else ("brace2" if not P.eq.has("brace2") else "brace1")
	var old = P.eq.get(slot)
	P.inv.erase(inst)
	P.eq[slot] = inst
	if old != null:
		P.inv.append(old)
	recompute()
	sfx("clink")

func unequip(slot: String) -> void:
	if P.inv.size() >= D.MAXINV:
		msg("Your bag is full.", "sys")
		return
	P.inv.append(P.eq[slot])
	P.eq.erase(slot)
	recompute()

func gain_exp(n: int) -> void:
	P.xp += n
	var up := false
	while P.xp >= D.need_exp(P.lv):
		P.xp -= D.need_exp(P.lv)
		P.lv += 1
		up = true
	if up:
		recompute()
		P.hp = P.max_hp
		P.mp = P.max_mp
		sfx("level")
		fx({"type": "lvl", "e": P, "dur": 1400.0})
		emit_p(P.x, P.y, 10, 46, ["#ffe7a8", "#ffcf5a", "#ffffff"], {"sp": 1.6, "up": 190.0, "g": 130.0, "life": 1300.0})
		msg("Level up! You are now level %d." % P.lv, "loot")
		for s in D.SK[P.cls]:
			if int(s["lv"]) == P.lv:
				msg("New skill learned: " + s["n"], "guild")
		for e in pets:
			pet_stats(e)
		save()

func atk_delay() -> float:
	return float(D.CL[P.cls]["atk"])

# ---------- monsters & pets ----------
func spawn_mon(m: MapData, k: String, x: int, y: int) -> Ent:
	var d: Dictionary = D.MON[k]
	var e := Ent.new("mon", x, y)
	e.k = k
	e.def = d
	e.lv = int(d["lv"])
	e.hp = float(d["hp"])
	e.max_hp = int(d["hp"])
	e.home = Vector2i(x, y)
	e.st = {"dc": d["dc"], "mc": [0, 0], "ac": d.get("ac", [0, 0]), "mac": d.get("mac", [0, 0]), "acc": 5 + e.lv / 3,
		"agi": int(d.get("agi", 3 + e.lv / 5)), "luck": 0}
	m.mons.append(e)
	m.occ[y * m.w + x] = e
	if d.get("boss", false):
		msg("[System] %s has awakened deep in %s!" % [d["n"], m.name], "shout")
	return e

func do_spawns(m: MapData, instant: bool) -> void:
	var counts := {}
	for e in m.mons:
		if not e.dead:
			counts[e.k] = counts.get(e.k, 0) + 1
	for s in m.spawns:
		var mult := m.mult if m.mult > 0 else (4 if m.id == "over" else 24)
		var N: int = s["n"] * mult if s["n"] > 1 else 1
		var alive: int = counts.get(s["k"], 0)
		if alive >= N:
			s["ready"] = 0.0
			continue
		if not instant:
			if s["ready"] == 0.0:
				s["ready"] = now + (s["resp"] if s["resp"] > 0 else randf_range(2000, 4000))
				continue
			if now < s["ready"]:
				continue
			s["ready"] = 0.0
		var need: int = N - alive if instant else mini(6 if m.id == "over" else 10, N - alive)
		var amin: int = maxi(s["a"], 0 if m.id == "over" else 10)
		for j in range(need):
			for tries in range(40):
				var i: int = m.floors[randi_range(0, m.floors.size() - 1)]
				var dd := m.dist[i]
				if dd < amin or dd > s["b"]:
					continue
				var x := i % m.w
				var y := i / m.w
				if blocked(m, x, y):
					continue
				if P != null and cur_id == m.id and cheb_xy(x, y, P.x, P.y) < 6:
					continue
				spawn_mon(m, s["k"], x, y)
				break

func mk_pet(kind: String) -> Ent:
	for e in pets.duplicate():
		remove_pet(e)
	var m := cm()
	var f := free_near(m, P.x + 1, P.y + 1)
	var e := Ent.new("pet", f.x, f.y)
	e.pk = kind
	pet_stats(e)
	e.hp = e.max_hp
	m.occ[f.y * m.w + f.x] = e
	pets = [e]
	fx({"type": "summon", "x": f.x, "y": f.y, "dur": 700.0})
	return e

func pet_stats(e: Ent) -> void:
	var L := P.lv
	var r := e.rank
	if e.pk == "skel":
		e.max_hp = 40 + L * 6 + r * 30
		e.st = {"dc": [2 + r * 2 + L / 3, 6 + r * 3 + L / 2], "mc": [0, 0], "ac": [1 + r, 3 + r * 2], "mac": [0, r], "acc": 7 + r, "agi": 4, "luck": 0}
		e.spd = 480; e.cd_a = 1300; e.rng = 1; e.name = "Skeleton"
	else:
		e.max_hp = 160 + L * 12 + r * 70
		e.st = {"dc": [8 + r * 4 + L / 3, 18 + r * 6 + L / 2], "mc": [0, 0], "ac": [4 + r * 2, 8 + r * 3], "mac": [2 + r, 5 + r * 2], "acc": 9 + r, "agi": 5, "luck": 0}
		e.spd = 500; e.cd_a = 1500; e.rng = 2; e.name = "Shinsu"
	e.hp = minf(e.hp, e.max_hp)

func remove_pet(e: Ent) -> void:
	var m := cm()
	if m.occ.get(e.y * m.w + e.x) == e:
		m.occ.erase(e.y * m.w + e.x)
	pets.erase(e)

func pet_kill(e: Ent) -> void:
	e.kills += 1
	var nr := -1
	for t in D.PET_RANK:
		if e.kills >= t:
			nr += 1
	if nr > e.rank:
		e.rank = nr
		pet_stats(e)
		e.hp = e.max_hp
		msg("Your %s reached rank %d!" % [e.name, nr], "guild")
		fx({"type": "lvl", "e": e, "dur": 1000.0})

# ---------- combat ----------
func b(e: Ent, k: String) -> bool:
	return e.buffs.get(k, 0.0) > now

func pdc() -> Array:
	var a: int = P.st["dc"][0]
	var bb: int = P.st["dc"][1]
	if b(P, "rage"):
		a = int(a * 1.33); bb = int(bb * 1.33)
	if b(P, "enh"):
		a += 2; bb += 4 + P.lv / 8
	return [a, bb]

func pmc() -> Array:
	var a: int = P.st["mc"][0]
	var bb: int = P.st["mc"][1]
	if b(P, "enh"):
		a += 2; bb += 4 + P.lv / 8
	return [a, bb]

func psc() -> Array:
	var a: int = P.st["sc"][0]
	var bb: int = P.st["sc"][1]
	if b(P, "enh"):
		a += 2; bb += 4 + P.lv / 8
	return [a, bb]

func mroll() -> int:
	var r := pmc()
	return D.roll(r[0], r[1], P.st["luck"])

func sroll() -> int:
	var r := psc()
	return D.roll(r[0], r[1], P.st["luck"])

func in_circle(o: Ent, st: Dictionary, r: float) -> bool:
	var dx: float = o.x - st["x"]
	var dy: float = o.y - st["y"]
	if st.get("sq", false):
		return absf(dx) <= r and absf(dy) <= r
	return dx * dx + dy * dy <= r * r + 0.5

func meteor_strike(m: MapData, st: Dictionary, x: int, y: int, big: bool) -> void:
	fx({"type": "meteor", "x": x, "y": y, "dur": 800.0 if big else 650.0, "big": big})
	var cb := func():
		if cm() != m or P == null:
			return
		sfx("fire")
		add_shake(9.0 if big else 2.0)
		fx({"type": "flamehit", "x": x, "y": y, "dur": 800.0 if big else 500.0})
		emit_p(x, y, 10, 60 if big else 18, ["#ff7020", "#ffd040", "#ff4010"], {"sp": 4.0 if big else 2.2, "up": 170.0 if big else 110.0, "g": 260.0, "life": 800.0 if big else 550.0})
		for o in near.duplicate():
			if o.dead:
				continue
			var inside: bool = in_circle(o, st, st["r"]) if big else in_circle(o, {"x": x, "y": y}, 1.5)
			if inside:
				apply_damage(P, o, mag_hit(o, (mroll() * 1.8 + 30 + P.lv) if big else (mroll() * 0.9 + 15 + P.lv * 0.5)))
	later(700 if big else 560, cb)

func upd_storms(m: MapData) -> void:
	if m.storms.is_empty():
		return
	for st in m.storms:
		var kind: String = st.get("kind", "")
		if kind == "bolt" and now >= st["next"] and now < st["until"] - 300:
			st["next"] = now + 130
			var a := randf() * TAU
			var d: float = sqrt(randf()) * st["r"]
			var x := roundi(st["x"] + cos(a) * d)
			var y := roundi(st["y"] + sin(a) * d)
			fx({"type": "bolt", "x": x, "y": y, "dur": 260.0, "col": "#cfe6ff"})
			if randf() < 0.4:
				sfx("zap")
			emit_p(x, y, 8, 6, ["#cfe6ff", "#ffffff"], {"sp": 2.0, "up": 80.0, "g": 240.0, "life": 350.0})
			for o in near.duplicate():
				if not o.dead and in_circle(o, {"x": x, "y": y}, 1.5):
					apply_damage(P, o, mag_hit(o, mroll() * 0.8 + 14 + P.lv * 0.5))
		elif kind == "" and now >= st["next"] and now < st["until"] - 600:
			st["next"] = now + (110 if st.get("sq", false) else 240)
			if st.get("sq", false):
				meteor_strike(m, st, st["x"] + randi_range(-st["r"], st["r"]), st["y"] + randi_range(-st["r"], st["r"]), false)
			else:
				var a := randf() * TAU
				var d: float = sqrt(randf()) * st["r"]
				meteor_strike(m, st, roundi(st["x"] + cos(a) * d), roundi(st["y"] + sin(a) * d), false)
		if kind == "ice":
			if now >= st["tick"] and now < st["until"]:
				st["tick"] += 350
				if randf() < 0.5:
					sfx("ice")
				for o in near.duplicate():
					if not o.dead and in_circle(o, st, st["r"]):
						o.slow = now + 2000
						apply_damage(P, o, mag_hit(o, mroll() * 0.55 + 9 + P.lv * 0.3))
				for i in range(6):
					emit_p(st["x"] + randi_range(-st["r"], st["r"]), st["y"] + randi_range(-st["r"], st["r"]), 110, 2, ["#e8f8ff", "#bfe6ff"], {"sp": 0.3, "up": -120.0, "g": 60.0, "life": 900.0, "sz": 2.2})
		elif now >= st["tick"] and now < st["until"]:
			st["tick"] += 1000
			for o in near.duplicate():
				if not o.dead and in_circle(o, st, st["r"]):
					apply_damage(P, o, mag_hit(o, mroll() * 0.6 + 10 + P.lv * 0.3))
	m.storms = m.storms.filter(func(s): return now < s["until"])

func g_ac(e: Ent) -> Array:
	var a: int = int(e.st["ac"][0])
	var bb: int = int(e.st["ac"][1])
	var plv := P.lv if P else 1
	if b(e, "protect"):
		a += 3 + plv / 10; bb += 7 + plv / 6
	if e.curse > now:
		a = int(a * 0.7); bb = int(bb * 0.7)
	if b(e, "blessed"):
		a += 2 + plv / 8; bb += 4 + plv / 5
	if e.red_p > now:
		a = int(a * 0.5); bb = int(bb * 0.5)
	return [a, bb]

func g_mac(e: Ent) -> Array:
	var a: int = int(e.st["mac"][0])
	var bb: int = int(e.st["mac"][1])
	var plv := P.lv if P else 1
	if b(e, "protect"):
		a += 2; bb += 5 + plv / 8
	if e.curse > now:
		a = int(a * 0.7); bb = int(bb * 0.7)
	if b(e, "blessed"):
		a += 1; bb += 3 + plv / 6
	if e.red_p > now:
		a = int(a * 0.5); bb = int(bb * 0.5)
	return [a, bb]

func phys_hit(src: Ent, tgt: Ent, mn: int, mx: int, acc_b: int = 0) -> int:
	var ch := clampf(0.72 + ((int(src.st["acc"]) + acc_b) - int(tgt.st["agi"])) * 0.04, 0.3, 0.97)
	if randf() > ch:
		ftxt(tgt, "miss", "#bbb")
		return 0
	var ac := g_ac(tgt)
	return maxi(1, D.roll(mn, mx, int(src.st.get("luck", 0))) - D.roll(ac[0], ac[1], 0))

func mag_hit(tgt: Ent, base: float) -> int:
	var m := g_mac(tgt)
	return maxi(1, roundi(base - D.roll(m[0], m[1], 0)))

func apply_damage(src: Ent, tgt: Ent, amt: float) -> void:
	if tgt.dead or amt <= 0:
		return
	if tgt == P:
		if b(P, "shield"):
			amt = maxf(1, roundf(amt * (1.0 - P.shield_pct)))
		if P.st["special"].has("protect") and P.mp > 0:
			var s := minf(P.mp, roundf(amt * 0.3))
			P.mp -= s
			amt -= s
		var a = P.eq.get("armor")
		if a != null and a["dura"] > 0:
			a["dura"] = maxf(0.0, a["dura"] - 0.04)
			if a["dura"] == 0.0:
				msg("Your armour is broken! Repair it at the Blacksmith.", "sys")
				recompute()
		if b(P, "hide"):
			P.buffs["hide"] = 0.0
		P.dmg_log.append([now, amt])
		if src != null and src.kind == "mon" and src.def.get("boss", false):
			add_shake(4.0)
	tgt.hp -= amt
	tgt.hit_t = now
	var rp := tgt.rpos()
	var s_ := tgt.size() if tgt.kind == "mon" else 1.0
	emit_p(rp.x, rp.y, 26 * s_, 7, ["#ff6050", "#ff9a80"] if tgt == P else ["#ffffff", "#ffe09a", "#ff9a4a"], {"sp": 2.2, "up": 80.0, "g": 240.0, "life": 380.0, "sz": 2.4})
	ftxt(tgt, str(roundi(amt)), "#ff5a4a" if tgt == P else ("#ffb0b0" if tgt.kind == "pet" else "#ffffff"))
	if tgt.kind == "mon" and (tgt.aggro == null or randf() < 0.3):
		tgt.aggro = src
	if tgt.hp <= 0:
		tgt.hp = 0
		die(tgt, src)

func die(e: Ent, src: Ent) -> void:
	var m := cm()
	if e == P:
		player_death()
		return
	if e.kind == "pet":
		msg("Your %s has fallen." % e.name, "sys")
		remove_pet(e)
		return
	e.dead = true
	e.dead_t = now
	emit_p(e.x, e.y, 8, 12, "rgba(140,128,110,.5)", {"sp": 0.9, "up": 25.0, "g": 0.0, "life": 900.0, "sz": 6.0, "add": false, "shrink": false})
	emit_p(e.x, e.y, 20, 6, "#bfe8ff", {"sp": 0.3, "up": 60.0, "g": -30.0, "life": 1200.0, "sz": 2.0})
	if m.occ.get(e.y * m.w + e.x) == e:
		m.occ.erase(e.y * m.w + e.x)
	e.aggro = null
	sfx("mon")
	if e.def.get("revive", false) and not e.revived and randf() < 0.45:
		e.will_revive = true
	var killer: Ent = P if (src != null and src.kind == "pet") else src
	if src != null and src.kind == "pet":
		pet_kill(src)
	if killer == P:
		gain_exp(int(e.def["exp"]))
	if P.focus == e:
		P.focus = null
		P.attacking = false
	drop_loot(m, e)

func pick_tier(t: int) -> String:
	return pick(tier_pool[t])

func roll_gear(tier: int) -> String:
	var r := randf()
	var t := tier
	if r < 0.07 and (tier < 4 or (tier >= 5 and tier < 18)):
		t = tier + 1
	elif r < 0.35 and tier > 0:
		t = tier - 1
	return pick(tier_pool[t])

func drop_loot(m: MapData, e: Ent) -> void:
	var d := e.def
	var t := int(d.get("tier", 0))
	var drops := []
	var lv := int(d["lv"])
	if randf() < 0.9:
		drops.append({"gold": randi_range(lv * 5, lv * 14) + 5})
	if randf() < 0.2:
		var sz := 5 if t >= 10 else (4 if t >= 6 else (3 if t >= 4 else (2 if t >= 2 else 1)))
		drops.append({"id": ("hp" if randf() < 0.5 else "mp") + str(sz if randf() < 0.65 else maxi(1, sz - 1))})
	if randf() < 0.03 + t * 0.01:
		drops.append({"id": "sun"})
	if randf() < 0.02:
		drops.append({"id": "tele"})
	if (d.get("shape", "") == "bird" or d.get("shape", "") == "deer") and randf() < 0.4:
		drops.append({"id": "meat"})
	if randf() < 0.035 + t * 0.012:
		drops.append({"gear": roll_gear(t)})
	if t >= 2 and randf() < 0.05 + (t - 2) * 0.025:
		drops.append({"id": "ore"})
	if d.get("boss", false):
		drops.append({"gold": lv * 80})
		for bd in d.get("bd", [[3, 4]]):
			for i in range(int(bd[1])):
				if randf() < (float(bd[2]) if bd.size() > 2 else 1.0):
					drops.append({"gear": pick_tier(int(bd[0]))})
		drops.append_array([{"id": "sun"}, {"id": "sun"}, {"id": "ore"}, {"id": "ore"}])
	var i := 0
	var tier_drop := false
	for dr in drops:
		var x := e.x
		var y := e.y
		for k in range(20):
			var o: Vector2i = Vector2i.ZERO if k == 0 else D.DIRS[(i + k) % 8]
			var nx := e.x + o.x * (1 + k / 8)
			var ny := e.y + o.y * (1 + k / 8)
			if nx >= 0 and ny >= 0 and nx < m.w and ny < m.h and not D.SOLID[m.t[ny * m.w + nx]]:
				var taken := false
				for it in m.items:
					if it["x"] == nx and it["y"] == ny:
						taken = true
						break
				if not taken:
					x = nx; y = ny
					break
		i += 1
		var it := {"x": x, "y": y, "t0": now}
		if dr.has("gold"):
			it["gold"] = dr["gold"]
		elif dr.has("gear"):
			it["inst"] = mk_item(dr["gear"])
			if D.tier(dr["gear"]) >= 2:
				tier_drop = true
		else:
			it["id"] = dr["id"]
		m.items.append(it)
	if not drops.is_empty():
		later(60, func(): sfx("clink"))
	if tier_drop:
		later(120, func(): sfx("clink"))

func player_melee(t: Ent) -> void:
	var p := P
	var m := cm()
	p.atk_t = now
	face_to(p, t)
	sfx("swing")
	var r := pdc()
	var mn: int = r[0]
	var mx: int = r[1]
	var acc_b := 0
	var mult := 1.0
	if p.cls == "warrior" and p.lv >= 3 and randf() < 0.25:
		acc_b = 4
		mn += 2 + p.lv / 4
		mx += 2 + p.lv / 4
		ftxt(p, "Slaying!", "#ffd76a")
	var flame := false
	if p.flame > now:
		flame = true
		p.flame = 0
		mult = 2.6
		mn += 4
	var targets := [t]
	if p.tog.get("halfmoon", false) and p.lv >= 8 and p.mp >= 2:
		p.mp -= 2
		for o in near:
			if not o.dead and o != t and cheb(p, o) == 1:
				targets.append(o)
		fx({"type": "halfmoon", "e": p, "dur": 320.0})
	if p.tog.get("crossmoon", false) and p.lv >= 36 and p.mp >= 4:
		p.mp -= 4
		for o in near:
			if not o.dead and not targets.has(o) and cheb(p, o) <= 2:
				targets.append(o)
		fx({"type": "ring", "x": p.x, "y": p.y, "dur": 350.0, "col": "#a0d0ff"})
	if p.tog.get("thrust", false) and p.lv >= 5:
		var dx := signi(t.x - p.x)
		var dy := signi(t.y - p.y)
		var o = m.occ.get((p.y + dy * 2) * m.w + p.x + dx * 2)
		if o != null and o.kind == "mon" and not targets.has(o):
			targets.append(o)
		var o1 = m.occ.get((p.y + dy) * m.w + p.x + dx)
		if o1 != null and o1.kind == "mon" and not targets.has(o1):
			targets.append(o1)
		fx({"type": "thrust", "x": p.x, "y": p.y, "dx": dx, "dy": dy, "dur": 260.0})
	for o in targets:
		var d := phys_hit(p, o, mn, mx, acc_b)
		if d > 0:
			d = roundi(d * mult * (1.0 if o == t else 0.75))
			apply_damage(p, o, d)
			sfx("hit")
			if p.st["special"].has("para") and randf() < 0.15 and not o.def.get("boss", false) and not o.dead:
				o.para = now + 2000
				ftxt(o, "Paralysed", "#d6a0ff")
	if flame:
		emit_p(t.x, t.y, 22, 22, ["#ff7020", "#ffd040"], {"sp": 2.0, "up": 90.0, "g": 120.0, "life": 600.0})
		fx({"type": "flamehit", "x": t.x, "y": t.y, "dur": 500.0})
		add_shake(4.0)
		sfx("fire")
	var w = p.eq.get("weapon")
	if w != null and w["dura"] > 0:
		w["dura"] = maxf(0.0, w["dura"] - 0.025)
		if w["dura"] == 0.0:
			msg("Your weapon is broken! Repair it at the Blacksmith.", "sys")
			recompute()

func in_reach(p: Ent, t: Ent) -> bool:
	var d := cheb(p, t)
	if d <= 1:
		return true
	if p.tog.get("thrust", false) and p.lv >= 5 and d == 2:
		var dx := t.x - p.x
		var dy := t.y - p.y
		if (dx == 0 or absi(dx) == 2) and (dy == 0 or absi(dy) == 2):
			var m := cm()
			return not D.SOLID[m.t[(p.y + dy / 2) * m.w + p.x + dx / 2]]
	return false

func mon_attack(e: Ent, t: Ent) -> void:
	e.atk_t = now
	face_to(e, t)
	var d := e.def
	if d.get("range", 0) and cheb(e, t) > 1:
		if d.get("bolt", false):
			fx({"type": "bolt", "x": t.x, "y": t.y, "dur": 280.0, "col": "#c8a0ff"})
			sfx("zap")
			apply_damage(e, t, mag_hit(t, D.roll(int(d["dc"][0]), int(d["dc"][1]), 0) * 0.8))
		else:
			var spear: bool = d.get("spear", false)
			var hitm := func(): apply_damage(e, t, mag_hit(t, D.roll(int(d["dc"][0]), int(d["dc"][1]), 0)))
			projs.append({"x": float(e.x), "y": float(e.y), "tgt": t, "spd": 10.0 if spear else 7.0, "col": d.get("proj", "#b070ff"), "kind": "spear" if spear else "orb", "hit": hitm})
		return
	var k_ := 0.7 if e.curse > now else 1.0
	var dmg := phys_hit(e, t, int(d["dc"][0] * k_), int(d["dc"][1] * k_))
	if dmg > 0:
		apply_damage(e, t, dmg)
		sfx("hit")

# ---------- skills ----------
func nearest_mon(r: int) -> Ent:
	var best: Ent = null
	var bd := 1000000000
	for o in cm().mons:
		if o.dead:
			continue
		var d := cheb(P, o)
		if d <= r and d < bd:
			bd = d
			best = o
	return best

func sk_def(id: String) -> Dictionary:
	for s in D.SK[P.cls]:
		if s["id"] == id:
			return s
	return {}

func cast_skill(id: String) -> void:
	var p := P
	if p == null or p.dead:
		return
	var df := sk_def(id)
	if df.is_empty() or p.lv < int(df["lv"]) or df.get("passive", false):
		return
	if df.get("toggle", false):
		p.tog[id] = not p.tog.get(id, false)
		msg("%s %s." % [df["n"], "enabled" if p.tog[id] else "disabled"], "info")
		skills_changed.emit()
		return
	if now < p.cd.get(id, 0.0):
		return
	if p.mp < float(df.get("mp", 0)):
		msg("Not enough MP.", "sys")
		return
	var m := cm()
	var t: Ent = null
	if df.get("tgt", false):
		t = p.focus if (p.focus != null and not p.focus.dead and cheb(p, p.focus) <= 9) else nearest_mon(8)
		if t == null:
			msg("No target in range.", "sys")
			return
		p.focus = t
		face_to(p, t)
	var amu: int = {"soulfire": 1, "skeleton": 1, "blessed": 1, "shinsu": 5, "enhance": 1}.get(id, 0)
	if amu > 0 and count_item("amulet") < amu:
		msg("You need Amulets (buy them from the Merchant).", "sys")
		return
	if (id == "poison" and count_item("poison") < 1) or (id == "plague" and count_item("poison") < 3):
		msg("You need Poison Pouches.", "sys")
		return
	if amu > 0:
		use_stack("amulet", amu)
	p.mp -= float(df.get("mp", 0))
	p.cd[id] = now + float(df.get("cd", 0))
	p.cast_t = now
	emit_p(p.x, p.y, 40, 10, {"warrior": "#ffb060", "wizard": "#9ad0ff", "taoist": "#ffe46a"}[p.cls], {"sp": 0.7, "up": 50.0, "g": -20.0, "life": 650.0, "sz": 2.0})
	match id:
		"fireball":
			var hitf := func():
				apply_damage(p, t, mag_hit(t, mroll() + 6 + p.lv * 0.4))
				fx({"type": "burst", "x": t.x, "y": t.y, "dur": 350.0, "col": "#ff8a2a"})
			projs.append({"x": float(p.x), "y": float(p.y), "tgt": t, "spd": 9.0, "col": "#ff8a2a", "kind": "fire", "hit": hitf})
			sfx("fire")
		"chain":
			var hit := [t]
			var cur := t
			for j in range(4):
				var nx: Ent = null
				var bd := 99
				for o in near:
					if o.dead or hit.has(o):
						continue
					var dd := cheb(cur, o)
					if dd <= 3 and dd < bd:
						bd = dd
						nx = o
				if nx == null:
					break
				hit.append(nx)
				cur = nx
			fx({"type": "bolt", "x": t.x, "y": t.y, "dur": 260.0, "col": "#cfe6ff"})
			var pts := [p.rpos()]
			for h in hit:
				pts.append(h.rpos())
			fx({"type": "chain", "pts": pts, "dur": 320.0})
			sfx("zap")
			later(80, func(): sfx("zap"))
			for j in range(hit.size()):
				var o: Ent = hit[j]
				apply_damage(p, o, mag_hit(o, (mroll() * 1.05 + 11 + p.lv * 0.55) * pow(0.85, j)))
				emit_p(o.x, o.y, 20, 8, ["#cfe6ff", "#ffffff"], {"sp": 2.0, "up": 90.0, "g": 240.0, "life": 400.0})
		"lightning":
			emit_p(t.x, t.y, 10, 20, ["#cfe6ff", "#8ab8ff", "#ffffff"], {"sp": 2.6, "up": 130.0, "g": 280.0, "life": 500.0})
			fx({"type": "bolt", "x": t.x, "y": t.y, "dur": 260.0, "col": "#cfe6ff"})
			sfx("zap")
			apply_damage(p, t, mag_hit(t, mroll() * 1.15 + 12 + p.lv * 0.6))
		"repulse":
			fx({"type": "ring", "x": p.x, "y": p.y, "dur": 400.0, "col": "#a0c8ff"})
			sfx("ice")
			for o in near:
				if o.dead or cheb(p, o) != 1 or o.lv >= p.lv or o.def.get("boss", false):
					continue
				var dx := signi(o.x - p.x)
				var dy := signi(o.y - p.y)
				for k in range(2):
					if can_step(m, o, o.x + dx, o.y + dy):
						move_ent(m, o, o.x + dx, o.y + dy, 120)
				o.next_act = now + 900
		"teleport":
			emit_p(p.x, p.y, 20, 24, ["#c8a0ff", "#ffffff"], {"sp": 1.0, "up": 130.0, "g": -40.0, "life": 800.0})
			fx({"type": "tele", "x": p.x, "y": p.y, "dur": 600.0})
			for k in range(60):
				var i: int = m.floors[randi_range(0, m.floors.size() - 1)]
				var x := i % m.w
				var y := i / m.w
				if not blocked(m, x, y):
					m.occ.erase(p.y * m.w + p.x)
					p.x = x; p.fx = x; p.y = y; p.fy = y
					p.move_t = 1; p.move_dur = 1
					m.occ[y * m.w + x] = p
					break
			p.dest = null
			p.attacking = false
			fx({"type": "tele", "x": p.x, "y": p.y, "dur": 600.0})
			sfx("chime")
			for o in near:
				if o.aggro == p:
					o.aggro = null
		"firewall":
			for dy in range(-4, 5):
				for dx in range(-4, 5):
					var x := p.x + dx
					var y := p.y + dy
					if x < 0 or y < 0 or x >= m.w or y >= m.h or D.SOLID[m.t[y * m.w + x]]:
						continue
					m.fires = m.fires.filter(func(f): return not (f["x"] == x and f["y"] == y))
					m.fires.append({"x": x, "y": y, "until": now + 12000 + p.lv * 200, "next": now + 300})
			sfx("fire")
		"shield":
			emit_p(p.x, p.y, 30, 24, ["#ffe08a", "#fff6d0"], {"sp": 1.2, "up": 60.0, "g": 0.0, "life": 800.0})
			p.buffs["shield"] = now + (25 + p.lv) * 1000.0
			p.shield_pct = 0.3 + minf(0.3, p.lv * 0.01)
			msg("Magic Shield surrounds you.", "info")
			sfx("chime")
		"ice":
			var st := {"kind": "ice", "x": t.x, "y": t.y, "r": 7, "sq": true, "until": now + 2100, "tick": now + 350, "dur": 2100.0}
			m.storms.append(st)
			emit_p(t.x, t.y, 120, 40, ["#e8f8ff", "#bfe6ff"], {"sp": 3.0, "up": -90.0, "g": 60.0, "life": 900.0, "sz": 2.2})
			sfx("ice")
			for o in near.duplicate():
				if o.dead or not in_circle(o, st, st["r"]):
					continue
				o.slow = now + 2000
				apply_damage(p, o, mag_hit(o, mroll() * 1.3 + 16 + p.lv * 0.6))
		"dash":
			p.dash_steps = 3
			sfx("swing")
		"flame":
			p.flame = now + 6000
			msg("Your blade bursts into flame!", "info")
			sfx("fire")
		"roar":
			fx({"type": "ring", "x": p.x, "y": p.y, "dur": 600.0, "col": "#ffd76a"})
			sfx("roar")
			for o in near:
				if o.dead or o.def.get("boss", false) or cheb(p, o) > 3:
					continue
				o.para = now + 3000 + p.lv * 100
				ftxt(o, "Paralysed", "#d6a0ff")
		"heal":
			var tg: Ent = p
			if p.hp >= p.max_hp * 0.95 and not pets.is_empty():
				tg = pets[0]
				for e in pets:
					if e.hp / e.max_hp < tg.hp / tg.max_hp:
						tg = e
			var amt := sroll() * 2 + 14 + p.lv
			tg.heal_pool += amt
			fx({"type": "heal", "e": tg, "dur": 900.0})
			var hp_ := tg.rpos()
			emit_p(hp_.x, hp_.y, 8, 18, ["#a0ffb8", "#e0ffe8"], {"sp": 0.8, "up": 70.0, "g": -30.0, "life": 1000.0})
			sfx("chime")
		"poison":
			use_stack("poison")
			if not (t.poison != null and t.poison["until"] > now):
				t.poison = {"until": now + 15000, "dps": 2 + sroll() * 0.45 + p.lv * 0.15, "next": now + 1000}
				ftxt(t, "Green poison", "#6aff6a")
			else:
				t.red_p = now + 15000
				ftxt(t, "Red poison", "#ff6a6a")
			if t.aggro == null:
				t.aggro = p
			fx({"type": "burst", "x": t.x, "y": t.y, "dur": 400.0, "col": "#5aff5a"})
			emit_p(t.x, t.y, 16, 14, ["#70ff70", "#b0ffb0"], {"sp": 0.8, "up": 50.0, "g": -10.0, "life": 900.0, "sz": 3.0})
		"soulfire":
			var hits := func():
				apply_damage(p, t, mag_hit(t, sroll() * 1.2 + 8 + p.lv * 0.4))
				fx({"type": "burst", "x": t.x, "y": t.y, "dur": 350.0, "col": "#ffd040"})
			projs.append({"x": float(p.x), "y": float(p.y), "tgt": t, "spd": 8.0, "col": "#ffe46a", "kind": "tali", "hit": hits})
		"skeleton":
			mk_pet("skel")
			sfx("roar")
			msg("A Skeleton rises from the earth.", "info")
		"hide":
			p.buffs["hide"] = now + 20000 + p.lv * 500
			for o in near:
				if o.aggro == p and not o.def.get("boss", false):
					o.aggro = null
			msg("You are hidden. Do not move.", "info")
			sfx("chime")
		"blessed":
			p.buffs["blessed"] = now + 60000
			for e in pets:
				e.buffs["blessed"] = now + 60000
			fx({"type": "ring", "x": p.x, "y": p.y, "dur": 600.0, "col": "#9ad0ff"})
			sfx("chime")
			msg("Blessed Armour protects your party.", "info")
		"avalanche":
			var dv: Vector2i = D.DIRS[p.dir]
			fx({"type": "halfmoon", "e": p, "dur": 320.0})
			fx({"type": "ring", "x": p.x + dv.x, "y": p.y + dv.y, "dur": 400.0, "col": "#bfe0ff"})
			sfx("swing")
			later(90, func(): sfx("swing"))
			var r := pdc()
			for o in near.duplicate():
				if o.dead or cheb(p, o) > 2:
					continue
				var vx: int = o.x - p.x
				var vy: int = o.y - p.y
				if vx * dv.x + vy * dv.y <= 0:
					continue
				var d := phys_hit(p, o, r[0], r[1], 4)
				if d > 0:
					apply_damage(p, o, roundi(d * 1.5 + p.lv * 0.5))
			emit_p(p.x + dv.x, p.y + dv.y, 20, 18, ["#e0f0ff", "#9ad0ff"], {"sp": 2.0, "up": 60.0, "g": 150.0, "life": 450.0})
		"protect":
			p.buffs["protect"] = now + 40000
			msg("Protection Field hardens your armour.", "info")
			fx({"type": "ring", "x": p.x, "y": p.y, "dur": 600.0, "col": "#9ad0ff"})
			sfx("chime")
		"rage":
			p.buffs["rage"] = now + 30000
			msg("Rage fills you!", "info")
			fx({"type": "ring", "x": p.x, "y": p.y, "dur": 600.0, "col": "#ff6040"})
			sfx("roar")
			emit_p(p.x, p.y, 30, 24, ["#ff6040", "#ffb060"], {"sp": 1.0, "up": 80.0, "g": 0.0, "life": 700.0})
		"thunder":
			var n := 0
			sfx("zap")
			later(120, func(): sfx("zap"))
			for o in near.duplicate():
				if o.dead or cheb(p, o) > 4:
					continue
				n += 1
				if n <= 16:
					fx({"type": "bolt", "x": o.x, "y": o.y, "dur": 280.0, "col": "#cfe6ff"})
				apply_damage(p, o, mag_hit(o, mroll() + 14 + p.lv * 0.5))
			fx({"type": "ring", "x": p.x, "y": p.y, "dur": 600.0, "col": "#9ac8ff", "big": true})
			add_shake(5.0)
		"frost":
			fx({"type": "ice", "x": t.x, "y": t.y, "dur": 500.0})
			sfx("ice")
			t.slow = now + 4000
			apply_damage(p, t, mag_hit(t, mroll() * 1.5 + 22 + p.lv * 0.6))
			emit_p(t.x, t.y, 20, 16, ["#e8f8ff", "#9ad8ff"], {"sp": 1.5, "up": 60.0, "g": 120.0, "life": 600.0})
		"tempest":
			var st := {"kind": "bolt", "x": p.x, "y": p.y, "r": 8, "until": now + 6500, "next": now + 300, "tick": now + 1000}
			m.storms.append(st)
			sfx("zap")
			later(90, func(): sfx("zap"))
			later(200, func(): sfx("zap"))
			fx({"type": "ring", "x": p.x, "y": p.y, "dur": 700.0, "col": "#9ac8ff", "big": true})
			add_shake(7.0)
			var n := 0
			for o in near.duplicate():
				if o.dead or not in_circle(o, st, st["r"]):
					continue
				n += 1
				if n <= 24:
					fx({"type": "bolt", "x": o.x, "y": o.y, "t0": now + randf() * 150, "dur": 320.0, "col": "#cfe6ff"})
				apply_damage(p, o, mag_hit(o, mroll() * 1.6 + 28 + p.lv))
			emit_p(p.x, p.y, 20, 40, ["#cfe6ff", "#ffffff", "#8ab8ff"], {"sp": 3.5, "up": 120.0, "g": 200.0, "life": 600.0})
		"meteor":
			var st := {"x": t.x, "y": t.y, "r": 7, "sq": true, "until": now + 6500, "next": now + 400, "tick": now + 1000}
			m.storms.append(st)
			meteor_strike(m, st, t.x, t.y, true)
		"massheal":
			var amt := sroll() * 2 + 20 + p.lv
			for e in [p] + pets:
				e.heal_pool += amt
				fx({"type": "heal", "e": e, "dur": 900.0})
				var hp_: Vector2 = e.rpos()
				emit_p(hp_.x, hp_.y, 8, 14, ["#a0ffb8", "#e0ffe8"], {"sp": 0.8, "up": 70.0, "g": -30.0, "life": 1000.0})
			sfx("chime")
		"curse":
			t.curse = now + 20000
			ftxt(t, "Cursed", "#c080ff")
			fx({"type": "summon", "x": t.x, "y": t.y, "dur": 700.0})
			if t.aggro == null:
				t.aggro = p
		"plague":
			use_stack("poison", 3)
			for o in near:
				if o.dead or absi(o.x - t.x) > 1 or absi(o.y - t.y) > 1:
					continue
				o.poison = {"until": now + 15000, "dps": 2 + sroll() * 0.45 + p.lv * 0.15, "next": now + 1000}
				if o.aggro == null:
					o.aggro = p
				ftxt(o, "Green poison", "#6aff6a")
			fx({"type": "burst", "x": t.x, "y": t.y, "dur": 500.0, "col": "#5aff5a"})
			emit_p(t.x, t.y, 16, 30, ["#70ff70", "#b0ffb0"], {"sp": 1.4, "up": 50.0, "g": -10.0, "life": 1000.0, "sz": 3.0})
		"enhance":
			p.buffs["enh"] = now + 60000
			for e in pets:
				e.buffs["enh"] = now + 60000
			msg("Ultimate Enhancer empowers your party.", "info")
			fx({"type": "ring", "x": p.x, "y": p.y, "dur": 600.0, "col": "#ffe08a"})
			sfx("chime")
		"shinsu":
			mk_pet("shinsu")
			sfx("roar")
			msg("The divine Shinsu answers your call!", "info")

# ---------- belt / items ----------
func resolve_pot(k: String, mo = null):
	if not D.POTS.has(k):
		return k
	var have := []
	for i in D.POTS[k]:
		if count_item(i) > 0:
			have.append(i)
	if have.is_empty():
		return null
	var miss: float = mo if mo != null else ((P.max_hp - P.hp - P.heal_pool) if k == "HP" else (P.max_mp - P.mp - P.mana_pool))
	for i in have:
		var amt := float(D.ITEMS[i].get("hp", D.ITEMS[i].get("mp", 0)))
		if amt >= miss * 0.8:
			return i
	return have[have.size() - 1]

func belt_count(k: String) -> int:
	if D.POTS.has(k):
		var n := 0
		for i in D.POTS[k]:
			n += count_item(i)
		return n
	return count_item(k)

func use_item(id: String) -> void:
	if D.POTS.has(id):
		var r = resolve_pot(id)
		if r == null:
			msg("You have no %s potions." % id, "sys")
			return
		id = r
	var d: Dictionary = D.ITEMS.get(id, {})
	if d.is_empty() or P == null or P.dead:
		return
	if d.get("t", "") == "pot":
		if not use_stack(id):
			return
		if d.get("inst", false):
			P.hp = minf(P.max_hp, P.hp + float(d.get("hp", 0)))
			P.mp = minf(P.max_mp, P.mp + float(d.get("mp", 0)))
		else:
			P.heal_pool += float(d.get("hp", 0))
			P.mana_pool += float(d.get("mp", 0))
		sfx("chime")
		return
	if id == "tele":
		if not use_stack(id):
			return
		fx({"type": "tele", "x": P.x, "y": P.y, "dur": 600.0})
		var sp: Array = D.MAPS["over"].spawn
		change_map("over", sp[0], sp[1])
		sfx("chime")

func pickup(m: MapData, area: bool) -> void:
	var i := m.items.size() - 1
	while i >= 0:
		var it: Dictionary = m.items[i]
		i -= 1
		if area:
			if it.get("dropped", false) or now - it["t0"] < 250 or cheb_xy(it["x"], it["y"], P.x, P.y) > 1:
				continue
		elif it["x"] != P.x or it["y"] != P.y:
			continue
		if it.has("gold"):
			P.gold += int(it["gold"])
			msg("Picked up %d gold." % int(it["gold"]), "loot")
			m.items.erase(it)
			sfx("clink")
			continue
		var stackable := it.has("id") and count_item(it["id"]) > 0
		if P.inv.size() >= D.MAXINV and not stackable:
			if not it.get("full_msg", false):
				it["full_msg"] = true
				msg("Your bag is full.", "sys")
			continue
		if it.has("inst"):
			P.inv.append(it["inst"])
			var d: Dictionary = D.ITEMS[it["inst"]["id"]]
			var t2 := int(d.get("tier", 0)) >= 2
			msg("Picked up %s%s." % [d["n"], " ✦" if t2 else ""], "shout" if t2 else "loot")
		else:
			add_item(it["id"])
			msg("Picked up %s." % D.ITEMS[it["id"]]["n"], "loot")
		m.items.erase(it)
		sfx("clink")

func gold_magnet(m: MapData) -> void:
	var got := 0
	var i := m.items.size() - 1
	while i >= 0:
		var it: Dictionary = m.items[i]
		i -= 1
		if not it.has("gold") or now - it["t0"] < 250:
			continue
		if cheb_xy(it["x"], it["y"], P.x, P.y) > GOLD_R:
			continue
		got += int(it["gold"])
		emit_p(it["x"], it["y"], 6, 6, ["#ffd860", "#fff0a0"], {"sp": 0.6, "up": 70.0, "g": 200.0, "life": 400.0, "sz": 2.0})
		m.items.erase(it)
	if got > 0:
		P.gold += got
		ftxt(P, "+%dg" % got, "#ffd860")
		msg("Picked up %d gold." % got, "loot")
		sfx("clink")

func change_map(id: String, x: int, y: int) -> void:
	var old := cm()
	if old.occ.get(P.y * old.w + P.x) == P:
		old.occ.erase(P.y * old.w + P.x)
	for e in pets:
		if old.occ.get(e.y * old.w + e.x) == e:
			old.occ.erase(e.y * old.w + e.x)
	cur_id = id
	P.map = id
	var m := cm()
	var f := free_near(m, x, y)
	P.x = f.x; P.fx = f.x; P.y = f.y; P.fy = f.y
	P.move_t = 1; P.move_dur = 1
	m.occ[f.y * m.w + f.x] = P
	for e in pets:
		var pp := free_near(m, f.x + 1, f.y)
		e.x = pp.x; e.fx = pp.x; e.y = pp.y; e.fy = pp.y
		e.move_t = 1; e.move_dur = 1
		m.occ[pp.y * m.w + pp.x] = e
		e.tgt = null
	P.focus = null
	P.attacking = false
	P.dest = null
	P.talk = null
	if not m.filled:
		do_spawns(m, true)
		m.filled = true
	msg("You entered %s." % m.name, "info")
	mark_seen()
	save()

func mark_seen() -> void:
	var m := cm()
	for y in range(P.y - 9, P.y + 10):
		for x in range(P.x - 9, P.x + 10):
			if x >= 0 and y >= 0 and x < m.w and y < m.h:
				m.seen[y * m.w + x] = 1

func on_arrive() -> void:
	var m := cm()
	P.arrive = false
	mark_seen()
	pickup(m, false)
	for po in m.portals:
		if po["x"] == P.x and po["y"] == P.y:
			fx({"type": "tele", "x": P.x, "y": P.y, "dur": 600.0})
			change_map(po["dest"][0], po["dest"][1], po["dest"][2])
			return

func shouts() -> void:
	if now < next_shout:
		return
	next_shout = now + 22000 + randf() * 30000
	var s: Array = pick(D.SHOUTS)
	var t: String = s[1]
	msg("%s: %s" % [s[0], t], "guild" if t.begins_with("[Guild]") else ("whisper" if randf() < 0.2 else "shout"))

# ---------- update ----------
func update(dt: float) -> void:
	now += dt
	var m := cm()
	if now >= near_t or near_map != m.id:
		refresh_near(m)
	for e in near:
		if e.move_t < e.move_dur:
			e.move_t += dt
	for e in m.npcs:
		if e.move_t < e.move_dur:
			e.move_t += dt
	for e in pets:
		if e.move_t < e.move_dur:
			e.move_t += dt
	if P != null and P.move_t < P.move_dur:
		P.move_t += dt
	upd_weather(dt)
	if state == "play" and P != null and not P.dead:
		gold_magnet(m)
		if not m.items.is_empty():
			pickup(m, true)
		upd_storms(m)
		upd_player(dt)
		for e in pets.duplicate():
			upd_pet(m, e)
		music()
		shouts()
	if cm() != m:
		m = cm()
		refresh_near(m)
	for e in near:
		if not e.dead and e.moving() == false and now >= e.next_act:
			upd_mon(m, e)
	for e in near:
		if e.dead and e.will_revive and now - e.dead_t > 3200:
			if not blocked(m, e.x, e.y):
				e.dead = false
				e.will_revive = false
				e.revived = true
				e.hp = int(e.max_hp * 0.6)
				m.occ[e.y * m.w + e.x] = e
				ftxt(e, "rises again!", "#9f9")
			else:
				e.will_revive = false
	for f in m.fires:
		if now >= f["next"]:
			f["next"] = now + 900
			var o = m.occ.get(f["y"] * m.w + f["x"])
			if o != null and o.kind == "mon" and not o.dead and P != null:
				apply_damage(P, o, mag_hit(o, mroll() * 0.55 + 4 + P.lv * 0.3))
	var fr := 0.0015 if m.fires.size() > 30 else 0.006
	for f in m.fires:
		if randf() < dt * fr:
			emit_p(f["x"] + (randf() - 0.5) * 0.7, f["y"] + (randf() - 0.5) * 0.7, 8, 1, ["#ffb040", "#ff7020", "#ffe080"], {"sp": 0.15, "up": 80.0, "g": -30.0, "life": 900.0, "sz": 2.0})
	m.fires = m.fires.filter(func(f): return f["until"] > now)
	for pr in projs:
		var tg: Ent = pr["tgt"]
		if tg.dead:
			pr["done"] = true
			continue
		var tp := tg.rpos()
		var dx: float = tp.x - pr["x"]
		var dy: float = tp.y - pr["y"]
		var d := sqrt(dx * dx + dy * dy)
		var s: float = pr["spd"] * dt / 1000.0
		if d <= s + 0.2:
			pr["done"] = true
			pr["hit"].call()
		else:
			pr["x"] += dx / d * s
			pr["y"] += dy / d * s
			if randf() < 0.8:
				emit_p(pr["x"], pr["y"], 24, 1, "#ffe46a" if pr["kind"] == "tali" else pr["col"], {"sp": 0.25, "up": 10.0, "g": -10.0, "life": 380.0, "sz": 3.0})
	projs = projs.filter(func(p): return not p.get("done", false))
	if not timers.is_empty():
		var due := []
		var rest := []
		for t in timers:
			if now >= t[0]:
				due.append(t)
			else:
				rest.append(t)
		timers = rest
		for t in due:
			t[1].call()
	upd_parts(dt)
	effects = effects.filter(func(e): return now - e["t0"] < e["dur"])
	texts = texts.filter(func(t): return now - t["t0"] < 1000)
	if not m.items.is_empty():
		m.items = m.items.filter(func(it): return now - it["t0"] < 240000)
	if now > m.sp_t:
		m.sp_t = now + 1500
		do_spawns(m, false)
	if now > m.tk_t:
		m.tk_t = now + 1000
		for e in near.duplicate():
			if e.dead:
				continue
			if e.poison != null and e.poison["until"] > now and P != null:
				apply_damage(P, e, roundi(e.poison["dps"]))
			elif e.aggro == null and e.hp < e.max_hp and now - e.hit_t > 5000:
				e.hp = minf(e.max_hp, e.hp + maxf(1, e.max_hp * 0.03))
		if P != null and now - P.sv_t > 20000:
			P.sv_t = now
			save()
	for e in pets:
		if e.heal_pool > 0:
			var a := minf(e.heal_pool, maxf(0.02 * dt, e.heal_pool * dt / 900.0))
			e.heal_pool -= a
			e.hp = minf(e.max_hp, e.hp + a)

func auto_pot(p: Ent) -> void:
	var A := p.auto
	if not A.get("on", false):
		return
	p.dmg_log = p.dmg_log.filter(func(d): return now - d[0] < 2000)
	var dps := 0.0
	for d in p.dmg_log:
		dps += d[1]
	dps /= 2.0
	var proj := p.hp + p.heal_pool - dps * 1.2
	var thr: float = A["hp"] / 100.0 * p.max_hp
	if proj < thr and now >= p.next_pot_h:
		var crit := p.hp < p.max_hp * 0.3
		var sun_ok := count_item("sun") > 0 and now >= p.next_sun
		var id = null
		if crit and sun_ok:
			id = "sun"
		else:
			id = resolve_pot("HP", p.max_hp - proj + dps * 2)
			if id == null and sun_ok:
				id = "sun"
		if id != null:
			if id == "sun":
				p.next_sun = now + 800
			use_item(id)
			p.next_pot_h = now + (220.0 if crit else (380.0 if dps > 0 else 900.0))
			if count_item(id) == 0:
				msg("Out of %s!" % D.ITEMS[id]["n"], "sys")
	if p.mp + p.mana_pool < A["mp"] / 100.0 * p.max_mp and now >= p.next_pot_m:
		var id = resolve_pot("MP")
		if id != null:
			use_item(id)
			p.next_pot_m = now + 600
			if count_item(id) == 0:
				msg("Out of %s!" % D.ITEMS[id]["n"], "sys")

func upd_player(dt: float) -> void:
	var p := P
	var m := cm()
	auto_pot(p)
	if p.heal_pool > 0:
		var a := minf(p.heal_pool, maxf(0.02 * dt, p.heal_pool * dt / (380.0 if p.hp < p.max_hp * 0.35 else 900.0)))
		p.heal_pool -= a
		p.hp = minf(p.max_hp, p.hp + a)
	if p.mana_pool > 0:
		var a := minf(p.mana_pool, maxf(0.02 * dt, p.mana_pool * dt / 900.0))
		p.mana_pool -= a
		p.mp = minf(p.max_mp, p.mp + a)
	if now > p.next_regen:
		p.next_regen = now + 3000
		p.hp = minf(p.max_hp, p.hp + maxf(1, p.max_hp * 0.015))
		p.mp = minf(p.max_mp, p.mp + maxf(1, p.max_mp * 0.025))
	if p.moving():
		return
	if p.arrive:
		on_arrive()
		if cm() != m:
			return
	var dur := 190.0 if p.run else 360.0
	if p.dash_steps > 0:
		p.dash_steps -= 1
		var dv: Vector2i = D.DIRS[p.dir]
		var nx := p.x + dv.x
		var ny := p.y + dv.y
		var o = m.occ.get(ny * m.w + nx)
		if o != null and o.kind == "mon":
			if o.lv < p.lv and not o.def.get("boss", false) and can_step(m, o, nx + dv.x, ny + dv.y):
				move_ent(m, o, nx + dv.x, ny + dv.y, 90)
				move_ent(m, p, nx, ny, 90)
			else:
				if not o.def.get("boss", false) and o.lv < p.lv:
					o.para = now + 1500
					apply_damage(p, o, int(D.roll(p.st["dc"][0], p.st["dc"][1], 0) * 0.5 + 3))
					ftxt(o, "Stunned", "#ffd76a")
				p.dash_steps = 0
		elif can_step(m, p, nx, ny):
			move_ent(m, p, nx, ny, 90)
		else:
			p.dash_steps = 0
		return
	if kdir >= 0:
		p.attacking = false
		p.dest = null
		p.talk = null
		var dv: Vector2i = D.DIRS[kdir]
		if can_step(m, p, p.x + dv.x, p.y + dv.y):
			move_ent(m, p, p.x + dv.x, p.y + dv.y, dur)
		else:
			var o = m.occ.get((p.y + dv.y) * m.w + p.x + dv.x)
			if o != null and o.kind == "mon":
				p.focus = o
				p.attacking = true
			else:
				set_face(p, dv.x, dv.y)
		return
	if ptr_down and not p.attacking and p.talk == null:
		p.dest = screen_to_tile(ptr_pos)
	var t := p.focus
	if p.attacking:
		if t == null or t.dead:
			p.attacking = false
		else:
			if in_reach(p, t):
				face_to(p, t)
				if now >= p.next_atk:
					player_melee(t)
					p.next_atk = now + atk_delay()
			else:
				path_step(m, p, t.x, t.y, true, dur)
			return
	if p.talk != null:
		if cheb(p, p.talk) <= 1:
			face_to(p, p.talk)
			open_npc(p.talk)
			p.talk = null
		elif not path_step(m, p, p.talk.x, p.talk.y, true, dur):
			p.talk = null
		return
	if p.dest != null:
		if p.dest.x == p.x and p.dest.y == p.y:
			if not ptr_down:
				p.dest = null
		elif not path_step(m, p, p.dest.x, p.dest.y, false, dur):
			if not ptr_down:
				p.dest = null

func upd_mon(m: MapData, e: Ent) -> void:
	if e.dead or e.moving() or now < e.next_act or e.para > now:
		return
	var d := e.def
	var hidden := P != null and b(P, "hide")
	if d.get("dormant", false) and not e.awake:
		if e.aggro != null or (P != null and state == "play" and not P.dead and cheb(e, P) <= 2 and not hidden):
			e.awake = true
			ftxt(e, "awakens!", "#ffb070")
			emit_p(e.x, e.y, 20, 16, "rgba(170,170,160,.7)", {"sp": 1.2, "up": 60.0, "g": 150.0, "life": 700.0, "sz": 3.0, "add": false})
			e.next_act = now + 700
		else:
			e.next_act = now + 400
		return
	var slow_ := 1.6 if (e.slow > now or e.curse > now) else 1.0
	var boss: bool = d.get("boss", false)
	if e.aggro != null:
		var a := e.aggro
		if a.dead or cheb(e, a) > 14 or (a.kind == "pet" and not pets.has(a)) or (a == P and (state != "play" or (hidden and not boss))):
			e.aggro = null
	var t := e.aggro
	if t == null and P != null and state == "play" and not P.dead and not d.get("passive", false) and not (hidden and not boss) and cheb(e, P) <= int(d.get("sight", 6)) and not m.in_safe(P.x, P.y):
		t = P
		e.aggro = P
	var spd := float(d.get("spd", 800))
	if t != null:
		var dist := cheb(e, t)
		var rg := int(d.get("range", 1))
		if dist <= rg and (dist <= 1 or d.get("range", 0)):
			face_to(e, t)
			if now >= e.next_atk:
				mon_attack(e, t)
				e.next_atk = now + float(d["cd"]) * slow_
			e.next_act = now + 120
			if d.get("range", 0) and dist > 1 and dist <= 2 and randf() < 0.3:
				step_toward(m, e, t.x, t.y, spd)
			return
		if d.get("static", false):
			e.next_act = now + 150
			return
		if step_toward(m, e, t.x, t.y, spd * slow_):
			e.next_act = now + 40
			return
		if dist <= 8 and randf() < 0.35 and path_step(m, e, t.x, t.y, true, spd * slow_, 600):
			e.next_act = now + 40
			return
		e.next_act = now + 200 + randf() * 200
		return
	if not d.get("static", false) and randf() < 0.3:
		var dv: Vector2i = D.DIRS[randi_range(0, 7)]
		var nx := e.x + dv.x
		var ny := e.y + dv.y
		if absi(nx - e.home.x) <= 6 and absi(ny - e.home.y) <= 6 and can_step(m, e, nx, ny):
			move_ent(m, e, nx, ny, spd * 1.3)
	e.next_act = now + 700 + randf() * 1600

func upd_pet(m: MapData, e: Ent) -> void:
	if e.moving() or now < e.next_act or e.para > now:
		return
	var t := e.tgt
	if t != null and (t.dead or cheb(e, t) > 10 or not near.has(t)):
		t = null
		e.tgt = null
	if P.attacking and P.focus != null and not P.focus.dead:
		t = P.focus
		e.tgt = t
	if t == null:
		for o in near:
			if not o.dead and (o.aggro == P or o.aggro == e) and cheb(o, e) <= 8:
				t = o
				e.tgt = o
				break
	if t != null:
		if cheb(e, t) <= e.rng:
			face_to(e, t)
			if now >= e.next_atk:
				e.atk_t = now
				e.next_atk = now + e.cd_a
				if e.pk == "shinsu":
					fx({"type": "breath", "e": e, "x": t.x, "y": t.y, "dur": 450.0})
					sfx("fire")
					for o in near.duplicate():
						if not o.dead and cheb(o, t) <= 1 and (o == t or randf() < 0.6):
							apply_damage(e, o, mag_hit(o, D.roll(e.st["dc"][0], e.st["dc"][1], 0)))
				else:
					var d := phys_hit(e, t, e.st["dc"][0], e.st["dc"][1])
					if d > 0:
						apply_damage(e, t, roundi(d * 1.3) if b(e, "enh") else d)
						sfx("hit")
			e.next_act = now + 120
		else:
			if not step_toward(m, e, t.x, t.y, e.spd):
				path_step(m, e, t.x, t.y, true, e.spd, 800)
			e.next_act = now + 40
		return
	var d := cheb(e, P)
	if d > 12:
		var f := free_near(m, P.x + 1, P.y + 1)
		if m.occ.get(e.y * m.w + e.x) == e:
			m.occ.erase(e.y * m.w + e.x)
		e.x = f.x; e.fx = f.x; e.y = f.y; e.fy = f.y
		e.move_t = 1; e.move_dur = 1
		m.occ[f.y * m.w + f.x] = e
	elif d > 2:
		path_step(m, e, P.x, P.y, true, 200.0 if P.run else 360.0, 800)
	e.next_act = now + 150

func player_death() -> void:
	var p := P
	if p.st["special"].has("revive") and now > p.revive_at:
		p.revive_at = now + 300000
		p.hp = p.max_hp * 0.4
		fx({"type": "lvl", "e": p, "dur": 1200.0})
		msg("Your Revival Ring flares — you rise again!", "shout")
		sfx("level")
		return
	p.dead = true
	p.attacking = false
	p.dest = null
	sfx("die")
	var lost := floori(p.gold * 0.1)
	p.gold -= lost
	for o in cm().mons:
		if o.aggro == p:
			o.aggro = null
	player_died.emit(lost)

func revive() -> void:
	P.dead = false
	recompute()
	P.hp = maxf(1, P.max_hp * 0.5)
	P.mp = P.max_mp * 0.5
	P.poison = null
	P.heal_pool = 0
	var m := cm()
	if m.occ.get(P.y * m.w + P.x) == P:
		m.occ.erase(P.y * m.w + P.x)
	var sp: Array = D.MAPS["over"].spawn
	change_map("over", sp[0], sp[1])
	save()

func night() -> float:
	var ph := fmod(now / 1000.0 + 60.0, 480.0) / 480.0
	var n := 0.5 - 0.5 * cos(ph * TAU)
	return clampf((n - 0.55) / 0.35, 0.0, 1.0)

func upd_parts(dt: float) -> void:
	var ds := dt / 1000.0
	var keep := []
	for p in parts:
		p.x += p.vx * ds
		p.y += p.vy * ds
		p.z += p.vz * ds
		p.vz -= p.g * ds
		if p.z < 0 and p.g > 0:
			p.z = 0
			p.vz *= -0.3
			p.vx *= 0.5
			p.vy *= 0.5
		if p.ff:
			p.vx += (randf() - 0.5) * ds * 3
			p.vy += (randf() - 0.5) * ds * 3
			p.vx *= 0.97
			p.vy *= 0.97
			p.vz += (randf() - 0.5) * ds * 40
		if now - p.t0 < p.life:
			keep.append(p)
	parts = keep
	var m := cm()
	if not hq or randf() > 0.25:
		return
	if m.dark:
		if P != null and state == "play":
			emit_p(P.x + (randf() - 0.5) * 7, P.y + (randf() - 0.5) * 7, 10 + randf() * 60, 1, "rgba(255,225,180,.8)", {"sp": 0.15, "up": 4.0, "g": 0.0, "life": 3500.0, "sz": 1.4, "mote": true})
	elif night() > 0.35:
		var n := 0
		for p in parts:
			if p.ff:
				n += 1
		if n < 34:
			emit_p(cam.x + (randf() - 0.5) * 22, cam.y + (randf() - 0.5) * 22, 8 + randf() * 30, 1, ["#d8ff70", "#f0ff9a"], {"sp": 0.2, "up": 0.0, "g": 0.0, "life": 6000.0, "sz": 2.0, "ff": true})
	elif randf() < 0.4:
		emit_p(cam.x + (randf() - 0.5) * 20, cam.y + (randf() - 0.5) * 20, 20 + randf() * 60, 1, "rgba(255,250,215,.7)", {"sp": 0.12, "up": -3.0, "g": 0.0, "life": 4500.0, "sz": 1.3, "mote": true, "add": false})

# ---------- input helpers ----------
func screen_to_tile_f(s: Vector2) -> Vector2:
	var wx := s.x - ox
	var wy := s.y - oy
	return Vector2((wx / (D.TW / 2) + wy / (D.TH / 2)) / 2.0, (wy / (D.TH / 2) - wx / (D.TW / 2)) / 2.0)

func screen_to_tile(s: Vector2) -> Vector2i:
	var t := screen_to_tile_f(s)
	return Vector2i(roundi(t.x), roundi(t.y))

func pick_ent(s: Vector2) -> Ent:
	var m := cm()
	var best: Ent = null
	var bd := 1.0e9
	for e in near + m.npcs:
		if e.dead:
			continue
		var r: Vector2 = e.rpos()
		var i := D.iso(r.x, r.y)
		var sz: float = e.size() if e.kind == "mon" else 1.0
		var ex := i.x + ox
		var ey: float = i.y + oy - 20 * sz
		var d := Vector2(s.x - ex, (s.y - ey) * 0.8).length()
		if d < 30 * sz + 6 and d < bd:
			bd = d
			best = e
	return best

func pointer_down(s: Vector2) -> void:
	if state != "play" or P == null or P.dead:
		return
	ptr_down = true
	ptr_pos = s
	var e := pick_ent(s)
	if e != null and e.kind == "mon":
		P.focus = e
		P.attacking = true
		P.dest = null
		P.talk = null
	elif e != null and e.kind == "npc":
		P.talk = e
		P.attacking = false
		P.dest = null
	else:
		P.attacking = false
		P.talk = null
		P.dest = screen_to_tile(s)

# ---------- NPCs & panels ----------
func open_npc(n: Ent) -> void:
	match n.role:
		"elder":
			msg("%s: %s" % [n.name, pick(D.ELDER)], "say")
		"gate":
			shop_npc = n
			panel_request.emit("gate")
		"guard":
			msg("%s: Keep the peace inside these walls, citizen." % n.name, "say")
		_:
			shop_npc = n
			panel_request.emit("shop")

func active_skills() -> Array:
	var un := []
	for s in D.SK[P.cls]:
		if not s.get("passive", false) and P.lv >= int(s["lv"]):
			un.append(s)
	if P.bar == null:
		P.bar = []
	for s in un:
		if not P.bar.has(s["id"]) and not P.bar_hidden.has(s["id"]):
			P.bar.append(s["id"])
	var out := []
	for id in P.bar:
		for s in un:
			if s["id"] == id:
				out.append(s)
	return out

func buy(id: String, n: int) -> void:
	var d: Dictionary = D.ITEMS[id]
	var pr: int = int(d["price"]) * n
	if P.gold < pr:
		return
	if not add_item(id, n):
		msg("Your bag is full.", "sys")
		return
	P.gold -= pr
	sfx("clink")
	msg("Bought %s%s." % [d["n"], (" ×%d" % n) if n > 1 else ""], "loot")

func repair_need() -> float:
	var miss := 0.0
	for k in P.eq:
		var it: Dictionary = P.eq[k]
		var d: Dictionary = D.ITEMS[it["id"]]
		if d.get("slot", "") == "light":
			continue
		miss += (it["max"] - it["dura"]) * (1 + int(d.get("tier", 0)) * 2)
	return miss

func repair(kind: int) -> void:
	var n := repair_need()
	var c := ceili(n * (6 if kind == 1 else 18))
	if P.gold < c:
		msg("Not enough gold.", "sys")
		return
	P.gold -= c
	for k in P.eq:
		var it: Dictionary = P.eq[k]
		if D.ITEMS[it["id"]].get("slot", "") == "light":
			continue
		if kind == 1 and it["dura"] < it["max"]:
			it["max"] = maxf(1.0, it["max"] - 0.5)
		it["dura"] = it["max"]
	recompute()
	sfx("clink")
	msg("Your gear has been repaired.", "info")

func upgrade() -> void:
	var w = P.eq.get("weapon")
	if w == null:
		return
	var n := int(w.get("up", 0))
	var gold := 500 * (n + 1) * (n + 1)
	var ore := n + 1
	if n >= 7 or P.gold < gold or count_item("ore") < ore:
		return
	P.gold -= gold
	use_stack("ore", ore)
	if randf() < float(D.UPC[n]):
		w["up"] = n + 1
		msg("Success! Your weapon is now %s." % D.iname(w), "shout")
		sfx("level")
		emit_p(P.x, P.y, 30, 30, ["#9ad0ff", "#ffffff"], {"sp": 1.4, "up": 120.0, "g": 100.0, "life": 900.0})
	elif n >= 3 and randf() < 0.5:
		msg("The upgrade failed and your %s shattered!" % D.ITEMS[w["id"]]["n"], "sys")
		P.eq.erase("weapon")
		sfx("die")
	else:
		msg("The upgrade failed. The ore was lost.", "sys")
		sfx("hit")
	recompute()
	save()

func travel(id: String) -> void:
	if cur_id == id:
		return
	fx({"type": "tele", "x": P.x, "y": P.y, "dur": 600.0})
	sfx("chime")
	var s: Array = D.MAPS[id].start
	change_map(id, s[0], s[1])

func drop_item(it: Dictionary) -> void:
	var m := cm()
	var g_ := {"x": P.x, "y": P.y, "t0": now, "dropped": true}
	if D.ITEMS[it["id"]].get("t", "") == "gear":
		g_["inst"] = it
	else:
		g_["id"] = it["id"]
		if int(it.get("n", 1)) > 1:
			it["n"] = int(it["n"]) - 1
			m.items.append(g_)
			return
	P.inv.erase(it)
	m.items.append(g_)

func sell(it: Dictionary) -> void:
	P.gold += D.sell_price(it["id"]) * int(it.get("n", 1))
	P.inv.erase(it)
	sfx("clink")

# ---------- save / load ----------
func save_obj() -> Dictionary:
	return {"cls": P.cls, "name": P.name, "lv": P.lv, "exp": P.xp, "gold": P.gold, "hp": P.hp, "mp": P.mp, "inv": P.inv, "eq": P.eq,
		"tog": P.tog, "auto": P.auto, "bar": P.bar, "barHidden": P.bar_hidden, "map": P.map, "x": P.x, "y": P.y, "run": P.run,
		"ts": Time.get_unix_time_from_system() * 1000.0}

func save() -> void:
	if P == null or state != "play":
		return
	_write(KEY_SAVE, save_obj())

func _write(path: String, o: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(o))
		f.close()

func load_file(path: String):
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var o = JSON.parse_string(f.get_as_text())
	if o is Dictionary and D.CL.has(o.get("cls", "")):
		return o
	return null

func load_save():
	return load_file(KEY_SAVE)

func load_backup():
	return load_file(KEY_BACKUP)

func backup_current() -> void:
	var cur = load_save()
	if cur != null:
		_write(KEY_BACKUP, cur)

func _fix_items(a) -> Array:
	var out := []
	for it in a:
		var d: Dictionary = it
		if not D.ITEMS.has(d.get("id", "")):
			continue
		if d.has("n"):
			d["n"] = int(d["n"])
		if d.has("up"):
			d["up"] = int(d["up"])
		out.append(d)
	return out

func load_into(s: Dictionary) -> void:
	new_player(s["cls"], s["name"])
	P.lv = int(s["lv"]); P.xp = int(s["exp"]); P.gold = int(s["gold"])
	P.inv = _fix_items(s.get("inv", []))
	P.eq = {}
	var eq: Dictionary = s.get("eq", {})
	for k in eq:
		if D.ITEMS.has(eq[k].get("id", "")):
			P.eq[k] = eq[k]
			if eq[k].has("up"):
				eq[k]["up"] = int(eq[k]["up"])
	P.tog = s.get("tog", {}) if s.get("tog") is Dictionary else {}
	P.run = s.get("run", true) != false
	P.auto = s.get("auto", {"on": true, "hp": 50, "mp": 30})
	P.bar = s.get("bar")
	P.bar_hidden = s.get("barHidden", []) if s.get("barHidden") is Array else []
	var mid: String = s.get("map", "over")
	if not D.MAPS.has(mid):
		mid = "over"
	recompute()
	P.hp = maxf(1, minf(float(s["hp"]), P.max_hp))
	P.mp = minf(float(s["mp"]), P.max_mp)
	P.x = 40; P.fx = 40; P.y = 41; P.fy = 41
	P.map = "over"
	enter_game()
	if mid != "over":
		change_map(mid, int(s["x"]), int(s["y"]))
	else:
		var m := cm()
		m.occ.erase(P.y * m.w + P.x)
		var f := free_near(m, int(s["x"]), int(s["y"]))
		P.x = f.x; P.fx = f.x; P.y = f.y; P.fy = f.y
		m.occ[f.y * m.w + f.x] = P

func start_new(cls: String, nm: String) -> void:
	var ex = load_save()
	if ex != null:
		_write(KEY_BACKUP, ex)
	new_player(cls, nm)
	enter_game()

func enter_game() -> void:
	state = "play"
	cur_id = "over"
	var m := cm()
	var f := free_near(m, P.x, P.y)
	P.x = f.x; P.fx = f.x; P.y = f.y; P.fy = f.y
	m.occ[P.y * m.w + P.x] = P
	msg("Welcome to the Mafa Continent.", "info")
	msg("Tap the ground to walk, tap monsters to fight. The Zombie Mine portal is in the north-east.", "info")
	mark_seen()
	save()
	next_shout = now + 8000
	entered_game.emit()
	skills_changed.emit()
