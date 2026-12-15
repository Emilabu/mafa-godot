extends Node2D
## Root scene: runs the game loop, renders the world and routes input to the game and HUD.

const ARROW := {KEY_UP: Vector2i(0, -1), KEY_DOWN: Vector2i(0, 1), KEY_LEFT: Vector2i(-1, 0), KEY_RIGHT: Vector2i(1, 0)}
var world: World
var cmod: CanvasModulate
var hud: Hud
var keyset := {}
var post: ColorRect

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color.BLACK)
	world = World.new()
	add_child(world)
	cmod = CanvasModulate.new()
	add_child(cmod)
	var pl := CanvasLayer.new()
	pl.layer = 2
	add_child(pl)
	post = ColorRect.new()
	post.set_anchors_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pm := ShaderMaterial.new()
	pm.shader = load("res://scripts/post.gdshader")
	post.material = pm
	pl.add_child(post)
	hud = Hud.new()
	add_child(hud)
	get_tree().auto_accept_quit = false
	_test_hooks.call_deferred()

## Test hooks for automated screenshots: ?autoplay=wizard&lv=40&map=zuma&fight=1 (web) or -- autoplay=wizard (desktop).
var _fight := false
var _perf := false
var _pt := 0.0
var _tu := 0
var _tw := 0
var _tn := 0
var _ft := 0.0
func _test_hooks() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("location.search", true)
		if q is String and q.length() > 1:
			for part in q.substr(1).split("&"):
				var kv: PackedStringArray = part.split("=")
				args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if not args.has("autoplay"):
		return
	G.start_new(args["autoplay"], "Tester")
	if args.has("lv"):
		G.P.lv = int(args["lv"])
		G.recompute()
		G.P.hp = G.P.max_hp
		G.P.mp = G.P.max_mp
		G.add_item("hp4", 50)
		G.add_item("mp4", 50)
	if args.has("map"):
		G.travel(args["map"])
	if args.has("night"):
		G.now = 180000.0
	_fight = args.has("fight")
	_perf = args.has("perf")
	Drawer.profiling = _perf
	if args.has("hq"):
		G.hq = args["hq"] == "1"
	if args.has("res"):
		G.res_mode = int(args["res"])
		G.apply_res()
	if args.has("rain"):
		G.rain_until = G.now + 600000
		G.rain_amt = 1.0
	if args.has("panel"):
		hud.open_panel(args["panel"])
	if args.has("npc"):
		for n in G.cm().npcs:
			if n.role == args["npc"]:
				G.open_npc(n)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		G.save()
		keyset.clear()
		G.kdir = -1
		G.ptr_down = false
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		get_tree().quit()

func _process(delta: float) -> void:
	var dt := minf(50.0, delta * 1000.0)
	var t0 := Time.get_ticks_usec()
	G.update(dt)
	var t1 := Time.get_ticks_usec()
	world.tick(dt)
	var t2 := Time.get_ticks_usec()
	_tu += t1 - t0
	_tw += t2 - t1
	_tn += 1
	cmod.color = world.tint
	if _perf:
		_pt += dt
		if _pt > 2000:
			_pt = 0
			var line := ("PERF fps=%d process_ms=%.1f draw_calls=%d items=%d nodes=%d mons=%d views=%d segs=%d parts=%d" % [Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), G.cm().mons.size(), world.views.size(), world.segs.size(), G.parts.size()])
			line += " update_ms=%.2f world_ms=%.2f" % [_tu / 1000.0 / maxf(1, _tn), _tw / 1000.0 / maxf(1, _tn)]
			_tu = 0
			_tw = 0
			_tn = 0
			print(line)
			var pr: Array = []
			for k in Drawer.prof:
				pr.append([Drawer.prof[k], k])
			pr.sort()
			pr.reverse()
			print("  DRAW ", pr.slice(0, 8))
			Drawer.prof.clear()
			if OS.has_feature("web"):
				JavaScriptBridge.eval("console.log(%s)" % JSON.stringify(line))
	var pm := post.material as ShaderMaterial
	pm.set_shader_parameter("hq", 1.0 if G.hq else 0.0)
	var over := G.cur_id == "over"
	var day := 1.0 - G.night()
	pm.set_shader_parameter("rays", 1.0 * day * (1.0 - G.rain_amt) if (over and G.hq) else 0.0)
	pm.set_shader_parameter("rain", G.rain_amt if over else 0.0)
	pm.set_shader_parameter("flash", G.flash if over else 0.0)
	if _fight and G.P != null and not G.P.dead:
		_ft += dt
		if _ft > 900:
			_ft = 0
			var t := G.nearest_mon(8)
			if t != null:
				G.P.focus = t
				G.P.attacking = true
				var list := G.active_skills()
				if not list.is_empty():
					G.cast_skill(list[randi() % list.size()]["id"])

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		var p := make_input_local(ev) as InputEventMouseButton
		if ev.pressed:
			if hud.panel != "":
				hud.close_panel()
			G.pointer_down(p.position)
		else:
			G.ptr_down = false
	elif ev is InputEventMouseMotion and G.ptr_down:
		G.ptr_pos = (make_input_local(ev) as InputEventMouseMotion).position
	elif ev is InputEventKey:
		_key(ev)

func _key(ev: InputEventKey) -> void:
	if G.state != "play" or G.P == null:
		return
	var k := ev.keycode
	if ARROW.has(k):
		if ev.pressed:
			keyset[k] = true
		else:
			keyset.erase(k)
		_upd_kdir()
		get_viewport().set_input_as_handled()
		return
	if not ev.pressed or ev.echo:
		return
	if k >= KEY_1 and k <= KEY_4:
		G.use_item(D.BELT[k - KEY_1])
		return
	var ch := OS.get_keycode_string(k).to_upper()
	var si := D.KEYS.find(ch)
	if si >= 0:
		var list := G.active_skills()
		if si < list.size():
			G.cast_skill(list[si]["id"])
		return
	match k:
		KEY_B: hud.toggle_panel("bag")
		KEY_C: hud.toggle_panel("char")
		KEY_K: hud.toggle_panel("skill")
		KEY_ESCAPE: hud.close_panel()

func _upd_kdir() -> void:
	var sx := 0
	var sy := 0
	for k in keyset:
		sx += ARROW[k].x
		sy += ARROW[k].y
	if sx == 0 and sy == 0:
		G.kdir = -1
		return
	G.kdir = D.dir_index(sx + sy, sy - sx)
