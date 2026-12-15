class_name Hud
extends CanvasLayer
## All on-screen UI: title screen, HUD bar, chat, skill buttons, panels (bag, character, skills, shops, gatekeeper) and the death screen.

const CHAT_COL := {"sys": "#ff8070", "info": "#93c6ff", "shout": "#ffe169", "say": "#ffffff", "whisper": "#ff9fd8", "guild": "#8ff08f", "loot": "#e9c97f"}
const SLOTS := [["weapon", "Weapon"], ["armor", "Armour"], ["helmet", "Helmet"], ["neck", "Necklace"], ["brace1", "Left bracelet"], ["brace2", "Right bracelet"], ["ring1", "Left ring"], ["ring2", "Right ring"], ["belt", "Belt"], ["boots", "Boots"], ["light", "Candle / torch"]]

var root: Control
var hud: Control
var loc: RichTextLabel
var mini: HW.MiniMap
var tgt: PanelContainer
var tgt_txt: RichTextLabel
var tgt_bar: ColorRect
var chat_box: VBoxContainer
var skills_box: Control
var gold_lbl: Label
var btns := {}
var panel_wrap: PanelContainer
var panel_body: VBoxContainer
var panel_scroll: ScrollContainer
var panel := ""
var sel := -1
var sel_s := -1
var title: Control
var cards: Array = []
var pick := "warrior"
var name_edit: LineEdit
var start_btn: Button
var cont_btn: Button
var restore_btn: Button
var start_armed := 0.0
var dead_scr: Control
var dead_txt: Label
var hud_t := 0.0
var fps_a := 60.0

func _ready() -> void:
	layer = 5
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = W.make_theme()
	add_child(root)
	_build_hud()
	_build_panel()
	_build_title()
	_build_dead()
	G.msg_added.connect(_render_chat)
	G.panel_request.connect(open_panel)
	G.player_died.connect(_on_dead)
	G.skills_changed.connect(build_skill_bar)
	G.entered_game.connect(_on_enter)

func _build_vignette() -> void:
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.set_color(1, Color(0, 0, 0, 0.55))
	g.add_point(0.45, Color(0, 0, 0, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.48)
	t.fill_to = Vector2(1.05, 0.48)
	t.width = 256
	t.height = 256
	var r := TextureRect.new()
	r.texture = t
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(r)

# ---------- HUD ----------
func _build_hud() -> void:
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.visible = false
	root.add_child(hud)
	var locp := PanelContainer.new()
	locp.add_theme_stylebox_override("panel", W.sb(Color(0.047, 0.035, 0.024, 0.72), W.BRONZE, 5, 1, 10))
	locp.position = Vector2(10, 8)
	locp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	loc = W.rich("", 13)
	loc.autowrap_mode = TextServer.AUTOWRAP_OFF
	locp.add_child(loc)
	hud.add_child(locp)
	mini = HW.MiniMap.new()
	mini.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mini.position = Vector2(-186, 8)
	mini.size = Vector2(176, 122)
	hud.add_child(mini)
	tgt = PanelContainer.new()
	tgt.add_theme_stylebox_override("panel", W.sb(Color(0.047, 0.035, 0.024, 0.75), W.BRONZE, 5, 1, 12))
	tgt.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tgt.custom_minimum_size = Vector2(190, 0)
	tgt.position = Vector2(-95, 8)
	tgt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tv := VBoxContainer.new()
	tgt_txt = W.rich("", 13)
	tgt_txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(tgt_txt)
	var hb := ColorRect.new()
	hb.color = Color(0.19, 0, 0)
	hb.custom_minimum_size = Vector2(0, 6)
	tgt_bar = ColorRect.new()
	tgt_bar.color = Color.html("#dd2222")
	tgt_bar.size = Vector2(100, 6)
	hb.add_child(tgt_bar)
	tv.add_child(hb)
	tgt.add_child(tv)
	tgt.visible = false
	hud.add_child(tgt)
	chat_box = VBoxContainer.new()
	chat_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	chat_box.position = Vector2(10, -134 - 190)
	chat_box.size = Vector2(540, 190)
	chat_box.alignment = BoxContainer.ALIGNMENT_END
	chat_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chat_box.add_theme_constant_override("separation", 1)
	hud.add_child(chat_box)
	skills_box = Control.new()
	skills_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	skills_box.position = Vector2(-122, -128)
	skills_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(skills_box)
	# bottom bar
	var bar := Control.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -124
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(bar)
	var shade := TextureRect.new()
	var sg := Gradient.new()
	sg.set_color(0, Color(0, 0, 0, 0))
	sg.set_color(1, Color(0, 0, 0, 0.75))
	sg.add_point(0.45, Color(0, 0, 0, 0.6))
	var st := GradientTexture2D.new()
	st.gradient = sg
	st.fill_from = Vector2(0, 0)
	st.fill_to = Vector2(0, 1)
	st.width = 4
	st.height = 64
	shade.texture = st
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(shade)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 8
	row.offset_right = -8
	row.offset_bottom = -6
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(row)
	var hpo := HW.Orb.new(true)
	hpo.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(hpo)
	var spl := Control.new()
	spl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spl)
	var mid := VBoxContainer.new()
	mid.custom_minimum_size = Vector2(660, 0)
	mid.size_flags_vertical = Control.SIZE_SHRINK_END
	mid.add_theme_constant_override("separation", 6)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(mid)
	var spr_ := Control.new()
	spr_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spr_.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spr_)
	var mpo := HW.Orb.new(false)
	mpo.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(mpo)
	var belt := HBoxContainer.new()
	belt.alignment = BoxContainer.ALIGNMENT_CENTER
	belt.add_theme_constant_override("separation", 5)
	belt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in range(D.BELT.size()):
		belt.add_child(HW.BeltSlot.new(D.BELT[i], i))
	mid.add_child(belt)
	mid.add_child(HW.ExpBar.new())
	var bl := HFlowContainer.new()
	bl.alignment = FlowContainer.ALIGNMENT_CENTER
	bl.add_theme_constant_override("h_separation", 5)
	bl.add_theme_constant_override("v_separation", 5)
	bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for d in [["char", "Character"], ["bag", "Bag"], ["skill", "Skills"], ["run", "Run"], ["music", "Music"], ["hq", "HD"], ["res", "Res"], ["auto", "Auto-pot"], ["save", "Save"]]:
		var k: String = d[0]
		var b := W.button(d[1], func(): _on_btn(k))
		b.custom_minimum_size = Vector2(0, 34)
		bl.add_child(b)
		btns[k] = b
	gold_lbl = W.label("", 12, W.GOLD)
	gold_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	gold_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	gold_lbl.custom_minimum_size = Vector2(0, 34)
	bl.add_child(gold_lbl)
	mid.add_child(bl)

func _toggle_style(b: Button, on: bool) -> void:
	if on:
		b.add_theme_stylebox_override("normal", W.sb(Color(0.42, 0.31, 0.13), W.BRONZE, 6, 1, 10))
		b.add_theme_color_override("font_color", Color.WHITE)
	else:
		b.remove_theme_stylebox_override("normal")
		b.remove_theme_color_override("font_color")

func _refresh_toggles() -> void:
	if G.P == null:
		return
	_toggle_style(btns["run"], G.P.run)
	_toggle_style(btns["music"], G.music_on)
	_toggle_style(btns["hq"], G.hq)
	btns["res"].text = "Res: " + G.RES_NAMES[G.res_mode]
	_toggle_style(btns["auto"], G.P.auto.get("on", false))

func _on_btn(k: String) -> void:
	var P := G.P
	if P == null:
		return
	match k:
		"run":
			P.run = not P.run
		"music":
			G.music_on = not G.music_on
			G.save_settings()
		"res":
			G.res_mode = (G.res_mode + 1) % 3
			G.apply_res()
			G.save_settings()
			G.msg("Resolution: %s%s" % [G.RES_NAMES[G.res_mode], " (full Retina pixels, heaviest)" if G.res_mode == 0 else (" (fewer pixels, much faster)" if G.res_mode == 2 else " (recommended)")], "info")
		"hq":
			G.hq = not G.hq
			G.save_settings()
			G.msg("High quality graphics on (bloom, dynamic lights)." if G.hq else "Performance mode: no bloom or dynamic lights, fewer particles.", "info")
		"auto":
			P.auto["on"] = not P.auto.get("on", false)
			G.msg("Auto-potion %s (HP below %d%%, MP below %d%%). Adjust in Character." % ["on" if P.auto["on"] else "off", int(P.auto["hp"]), int(P.auto["mp"])], "info")
		"save":
			G.save()
			G.msg("Game saved in this browser.", "loot")
		_:
			toggle_panel(k)
	_refresh_toggles()

func build_skill_bar() -> void:
	if skills_box == null or G.P == null:
		return
	for c in skills_box.get_children():
		c.queue_free()
	var list := G.active_skills()
	for i in range(list.size()):
		var b := HW.SkillBtn.new(list[i], D.KEYS[i] if i < D.KEYS.size() else "")
		b.position = Vector2(-(i % 5 + 1) * 68, -(i / 5 + 1) * 62)
		b.size = Vector2(62, 56)
		skills_box.add_child(b)
	if panel == "skill" or panel == "char":
		render_panel()

func _render_chat() -> void:
	for c in chat_box.get_children():
		c.queue_free()
	for l in G.chat:
		var lb := W.label(l["t"], 13, Color.html(CHAT_COL.get(l["c"], "#ffffff")))
		lb.add_theme_constant_override("outline_size", 4)
		lb.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chat_box.add_child(lb)

func _process(dt: float) -> void:
	if dt > 0:
		fps_a = fps_a * 0.95 + (1.0 / dt) * 0.05
	hud_t += dt
	if G.state != "play" or G.P == null or hud_t < 0.1:
		return
	hud_t = 0
	var P := G.P
	var m := G.cm()
	var nn := "[color=#e8b86a]candlelit[/color]" if m.dark else ("[color=#9ab0ff]night[/color]" if G.night() > 0.3 else "[color=#ffe08a]day[/color]")
	loc.text = "[font=res://fonts/Cardo-Bold.ttf][color=#d9b46a]%s[/color][/font]  %d:%d  %s[color=#9a8462]  %d fps[/color]  %s" % [W.esc(m.name), P.x, P.y, nn, roundi(fps_a), "[color=#8ff08f]Safe zone[/color]" if m.in_safe(P.x, P.y) else "[color=#ff9a7a][Peace][/color]"]
	gold_lbl.text = "%s gold" % W.fmt(P.gold)
	var t := P.focus
	if t != null and not t.dead:
		tgt.visible = true
		var s := "[b][color=%s]%s[/color][/b] [color=#9a8462]Lv %d[/color]" % ["#ff7a6a" if t.def.get("boss", false) else "#ffe7a8", W.esc(t.def["n"]), t.lv]
		if t.poison != null and t.poison["until"] > G.now:
			s += " [color=#66ff66]☠[/color]"
		if t.red_p > G.now:
			s += " [color=#ff6666]☠[/color]"
		tgt_txt.text = "[center]" + s + "[/center]"
		tgt_bar.size = Vector2(tgt_bar.get_parent().size.x * clampf(t.hp / t.max_hp, 0, 1), 6)
	else:
		tgt.visible = false
	var cut := Time.get_ticks_msec() - 30000
	if not G.chat.is_empty() and G.chat[0]["t0"] < cut:
		G.chat.pop_front()
		_render_chat()

# ---------- panels ----------
func _build_panel() -> void:
	panel_wrap = PanelContainer.new()
	panel_wrap.set_anchors_preset(Control.PRESET_CENTER)
	panel_wrap.visible = false
	root.add_child(panel_wrap)
	panel_scroll = ScrollContainer.new()
	panel_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel_wrap.add_child(panel_scroll)
	panel_body = VBoxContainer.new()
	panel_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_body.add_theme_constant_override("separation", 6)
	panel_scroll.add_child(panel_body)

func _layout_panel() -> void:
	var vs := root.get_viewport_rect().size
	var w := minf(720, vs.x * 0.94)
	var h := vs.y * 0.78
	panel_wrap.size = Vector2(w, h)
	panel_wrap.position = Vector2((vs.x - w) / 2, (vs.y - h) / 2 - vs.y * 0.02)
	panel_scroll.custom_minimum_size = Vector2(w - 32, h - 24)

func toggle_panel(k: String) -> void:
	if panel == k:
		close_panel()
	else:
		G.shop_npc = null
		open_panel(k)

func open_panel(k: String) -> void:
	panel = k
	sel = -1
	sel_s = -1
	panel_wrap.visible = true
	_layout_panel()
	render_panel()

func close_panel() -> void:
	panel = ""
	G.shop_npc = null
	panel_wrap.visible = false

func _clear() -> void:
	for c in panel_body.get_children():
		panel_body.remove_child(c)
		c.queue_free()

func _header(t: String, sub: String = "") -> void:
	var h := HBoxContainer.new()
	var l := W.label(t, 22, W.GOLD, A.font_title)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	h.add_child(l)
	if sub != "":
		var s := W.label(sub, 13, W.SOFT)
		s.autowrap_mode = TextServer.AUTOWRAP_OFF
		s.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		s.size_flags_vertical = Control.SIZE_FILL
		h.add_child(s)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(sp)
	var x := W.button("×", close_panel, 40)
	x.add_theme_font_size_override("font_size", 22)
	x.custom_minimum_size = Vector2(40, 40)
	h.add_child(x)
	panel_body.add_child(h)

func _h3(t: String, parent: Control = null) -> void:
	var l := W.label(t, 15, Color.html("#cfa660"), A.font_title)
	(parent if parent else panel_body).add_child(l)

func _row(left: Control, right: Array, parent: Control = null) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(left)
	for r in right:
		h.add_child(r)
	(parent if parent else panel_body).add_child(h)
	var sep := ColorRect.new()
	sep.color = Color(0.18, 0.13, 0.075)
	sep.custom_minimum_size = Vector2(0, 1)
	(parent if parent else panel_body).add_child(sep)

func render_panel() -> void:
	if panel == "" or G.P == null:
		return
	var sc := panel_scroll.scroll_vertical
	_clear()
	match panel:
		"bag": _panel_bag()
		"char": _panel_char()
		"gate": _panel_gate()
		"skill": _panel_skill()
		"shop": _panel_shop()
	await get_tree().process_frame
	panel_scroll.scroll_vertical = sc

func _bag_grid(parent: Control) -> void:
	var g := HFlowContainer.new()
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	var P := G.P
	for i in range(P.inv.size()):
		var ii := i
		g.add_child(HW.ItemCell.new(P.inv[i], i == sel, func():
			sel = ii
			render_panel()))
	if P.inv.is_empty():
		g.add_child(W.label("Empty", 14, Color.html("#8f7d60")))
	parent.add_child(g)

func item_desc(it: Dictionary) -> String:
	var P := G.P
	var d: Dictionary = D.ITEMS[it["id"]]
	var tier := int(d.get("tier", 0))
	var s := "[b][color=#ffe7a8]%s[/color][/b]" % W.esc(D.iname(it))
	if tier > 0:
		s += " [color=#%s]%s[/color]" % [W.hx(D.tcol(tier)), D.TNAME[tier]]
	s += "\n"
	if d.get("t", "") == "gear":
		var sl := D.stat_line(it["id"], int(it.get("up", 0)))
		s += sl if sl != "" else "No stats"
		if it.has("dura"):
			s += "\nDurability %d/%d" % [ceili(it["dura"]), ceili(it["max"])]
		if int(d.get("lv", 1)) > 1:
			s += "\n" + ("[color=#ff7a6a]" if P.lv < int(d["lv"]) else "") + "Requires level %d" % int(d["lv"]) + ("[/color]" if P.lv < int(d["lv"]) else "")
		if not P.eq.values().has(it):
			var worn := _worn_in(d.get("slot", ""))
			var ws := []
			for x in worn:
				var xs := D.stat_line(x["id"], int(x.get("up", 0)))
				ws.append("%s (%s)" % [W.esc(D.iname(x)), xs if xs != "" else "no stats"])
			s += "\n[color=#9a8462]Worn now: %s[/color]" % ("; ".join(ws) if not ws.is_empty() else "nothing")
	elif d.get("t", "") == "pot":
		s += ("Restores %d HP " % int(d["hp"]) if d.has("hp") else "") + ("Restores %d MP " % int(d["mp"]) if d.has("mp") else "") + ("instantly" if d.get("inst", false) else "over a few seconds")
	elif it["id"] == "tele":
		s += "Returns you to Bichon City."
	elif it["id"] == "ore":
		s += "Smith Bak uses it to upgrade weapons."
	elif d.get("t", "") == "mat":
		s += "Consumed by Taoist spells."
	else:
		s += "Sells to any merchant."
	return s

func _worn_in(slot: String) -> Array:
	var P := G.P
	var out := []
	if slot == "ring":
		for k in ["ring1", "ring2"]:
			if P.eq.has(k): out.append(P.eq[k])
	elif slot == "brace":
		for k in ["brace1", "brace2"]:
			if P.eq.has(k): out.append(P.eq[k])
	elif P.eq.has(slot):
		out.append(P.eq[slot])
	return out

func _sel_detail(parent: Control) -> void:
	var P := G.P
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", W.sb(Color(0, 0, 0, 0.3), Color.html("#4a361c"), 6, 1, 10))
	var v := VBoxContainer.new()
	box.add_child(v)
	if sel < 0 or sel >= P.inv.size():
		v.add_child(W.label("Tap an item for details.", 14, Color.html("#8f7d60")))
		parent.add_child(box)
		return
	var it: Dictionary = P.inv[sel]
	var d: Dictionary = D.ITEMS[it["id"]]
	v.add_child(W.rich(item_desc(it)))
	var acts := HFlowContainer.new()
	acts.add_theme_constant_override("h_separation", 6)
	if d.get("t", "") == "gear":
		acts.add_child(W.button("Equip", func():
			G.equip(it)
			sel = -1
			render_panel()))
	if d.get("t", "") == "pot" or it["id"] == "tele":
		acts.add_child(W.button("Use", func():
			G.use_item(it["id"])
			if not G.P.inv.has(it):
				sel = -1
			render_panel()))
	if G.shop_npc != null:
		acts.add_child(W.button("Sell for %dg" % (D.sell_price(it["id"]) * int(it.get("n", 1))), func():
			G.sell(it)
			sel = -1
			render_panel()))
	acts.add_child(W.button("Drop", func():
		G.drop_item(it)
		if not G.P.inv.has(it):
			sel = -1
		render_panel()))
	v.add_child(acts)
	parent.add_child(box)

func _panel_bag() -> void:
	var P := G.P
	_header("Bag", "  %d/%d · %s gold" % [P.inv.size(), D.MAXINV, W.fmt(P.gold)])
	_bag_grid(panel_body)
	_sel_detail(panel_body)

func _panel_char() -> void:
	var P := G.P
	var s := P.st
	_header(P.name, "  Lv %d %s" % [P.lv, D.CL[P.cls]["n"]])
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 18)
	var ac := G.g_ac(P)
	var mac := G.g_mac(P)
	for r in [["HP", "%d/%d" % [ceili(P.hp), P.max_hp]], ["MP", "%d/%d" % [floori(P.mp), P.max_mp]], ["DC", "%d–%d" % [s["dc"][0], s["dc"][1]]], ["MC", "%d–%d" % [s["mc"][0], s["mc"][1]]], ["SC", "%d–%d" % [s["sc"][0], s["sc"][1]]], ["AC", "%d–%d" % [ac[0], ac[1]]], ["MAC", "%d–%d" % [mac[0], mac[1]]], ["Accuracy", str(s["acc"])], ["Agility", str(s["agi"])], ["Luck", str(s["luck"])], ["EXP", "%d/%d" % [P.xp, D.need_exp(P.lv)]], ["Gold", W.fmt(P.gold)]]:
		var h := HBoxContainer.new()
		h.custom_minimum_size = Vector2(190, 0)
		var a := W.label(r[0], 14, W.INK)
		a.autowrap_mode = TextServer.AUTOWRAP_OFF
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(a)
		var bv := W.label(r[1], 14, Color.html("#ffe7a8"), A.font_b)
		bv.autowrap_mode = TextServer.AUTOWRAP_OFF
		h.add_child(bv)
		grid.add_child(h)
	panel_body.add_child(grid)
	_h3("Equipment")
	var eqf := HFlowContainer.new()
	eqf.add_theme_constant_override("h_separation", 6)
	eqf.add_theme_constant_override("v_separation", 6)
	for sl in SLOTS:
		var k: String = sl[0]
		var it = P.eq.get(k)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(215, 54)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		if it == null:
			b.text = "%s — empty" % sl[1]
			b.disabled = true
		else:
			var d: Dictionary = D.ITEMS[it["id"]]
			b.icon = A.icon_tex(A.ic_txt(it["id"]))
			b.expand_icon = false
			b.add_theme_constant_override("icon_max_width", 24)
			b.text = "%s\n%s · %d/%d%s" % [D.iname(it), sl[1], ceili(it["dura"]), ceili(it["max"]), " broken" if it["dura"] <= 0 else ""]
			b.tooltip_text = D.stat_line(it["id"], int(it.get("up", 0)))
			b.pressed.connect(func():
				G.unequip(k)
				render_panel())
		eqf.add_child(b)
	panel_body.add_child(eqf)
	panel_body.add_child(W.label("Tap equipped gear to take it off. Equip from the Bag.", 12, Color.html("#8f7d60")))
	_h3("Auto-potion")
	var l1 := W.rich("Drink potions automatically\n[color=#9a8462][font_size=12]Picks the potion size that fits the damage you are taking, drinks faster under heavy attack, and uses Sun Potions below 30% HP[/font_size][/color]")
	_row(l1, [W.button("On" if P.auto.get("on", false) else "Off", func():
		P.auto["on"] = not P.auto.get("on", false)
		_refresh_toggles()
		render_panel()
		G.save(), 70)])
	for kk in [["hp", "HP potion below", 10, Color.html("#dd2222")], ["mp", "MP potion below", 0, Color.html("#3366ff")]]:
		var key: String = kk[0]
		var lab := W.label("%s %d%%" % [kk[1], int(P.auto[key])], 14)
		var sl := HSlider.new()
		sl.min_value = kk[2]
		sl.max_value = 90
		sl.step = 5
		sl.value = P.auto[key]
		sl.custom_minimum_size = Vector2(280, 32)
		sl.focus_mode = Control.FOCUS_NONE
		var nm: String = kk[1]
		sl.value_changed.connect(func(v):
			P.auto[key] = int(v)
			lab.text = "%s %d%%" % [nm, int(v)])
		_row(lab, [sl])

func _panel_gate() -> void:
	var P := G.P
	_header("Gatekeeper Mun")
	panel_body.add_child(W.label("I can open a gate to any dungeon on the continent. Choose wisely, traveller.", 14, W.SOFT))
	for gt in D.GATES:
		var id: String = gt[0]
		var m: MapData = D.MAPS[id]
		var low: bool = P.lv < int(gt[1]) - 5
		var l := W.rich("[b][color=#ffe7a8]%s[/color][/b] [font_size=12][color=%s]Lv %d–%d[/color][/font_size]\n[font_size=12][color=#bca988]%s[/color][/font_size]" % [W.esc(m.name), "#ff7a6a" if low else "#9a8462", int(gt[1]), int(gt[2]), W.esc(gt[3])])
		var b := W.button("Here" if G.cur_id == id else "Travel", func():
			if G.cur_id == id:
				return
			close_panel()
			G.travel(id), 80)
		_row(l, [b])

func _panel_skill() -> void:
	var P := G.P
	_header("Skills — " + D.CL[P.cls]["n"])
	_h3("Skill bar")
	panel_body.add_child(W.label("Tap a skill to select it, then tap another to swap them. The letter is its keyboard key; the first skill sits nearest the mana orb.", 12, W.DIM))
	var list := G.active_skills()
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 6)
	for i in range(list.size()):
		var ii := i
		var b := W.button("%s  %s" % [D.KEYS[i] if i < D.KEYS.size() else "", list[i]["n"]], func(): _chip(ii), 90)
		b.custom_minimum_size = Vector2(90, 46)
		if sel_s == i:
			b.add_theme_stylebox_override("normal", W.sb(Color(0.3, 0.22, 0.1), Color.html("#ffd76a"), 8, 2, 10))
		chips.add_child(b)
	if list.is_empty():
		chips.add_child(W.label("Empty", 14, Color.html("#8f7d60")))
	panel_body.add_child(chips)
	if sel_s >= 0 and sel_s < list.size():
		var acts := HFlowContainer.new()
		acts.add_theme_constant_override("h_separation", 6)
		acts.add_child(W.button("◀ Earlier", func(): _move(-1)))
		acts.add_child(W.button("Later ▶", func(): _move(1)))
		acts.add_child(W.button("Remove from bar", func():
			var s_ = list[sel_s]
			P.bar.erase(s_["id"])
			P.bar_hidden.append(s_["id"])
			sel_s = -1
			build_skill_bar()
			G.save()
			render_panel()))
		panel_body.add_child(acts)
	var off := []
	for s in D.SK[P.cls]:
		if not s.get("passive", false) and P.lv >= int(s["lv"]) and not list.has(s):
			off.append(s)
	if not off.is_empty():
		_h3("Not on the bar")
		var oc := HFlowContainer.new()
		oc.add_theme_constant_override("h_separation", 6)
		for s in off:
			var id: String = s["id"]
			oc.add_child(W.button("+ " + s["n"], func():
				P.bar_hidden.erase(id)
				if not P.bar.has(id):
					P.bar.append(id)
				build_skill_bar()
				G.save()
				render_panel()))
		panel_body.add_child(oc)
	_h3("All skills")
	for s in D.SK[P.cls]:
		var lock := P.lv < int(s["lv"])
		var info := "Lv %d" % int(s["lv"])
		if s.get("mp", 0) > 0:
			info += " · %d MP" % int(s["mp"])
		if s.get("passive", false):
			info += " · passive"
		if s.get("toggle", false):
			info += " · toggle"
		var l := W.rich("[b][color=#ffe7a8]%s[/color][/b] [color=#9a8462]%s[/color]\n[font_size=12][color=#bca988]%s[/color][/font_size]" % [s["n"], info, W.esc(s["d"])])
		l.modulate.a = 0.45 if lock else 1.0
		var right := []
		if s.get("toggle", false) and not lock:
			var id: String = s["id"]
			right.append(W.button("On" if P.tog.get(id, false) else "Off", func():
				G.cast_skill(id)
				render_panel(), 60))
		_row(l, right)

func _chip(i: int) -> void:
	var P := G.P
	var list := G.active_skills()
	if sel_s >= 0 and sel_s != i and sel_s < list.size():
		var a: int = P.bar.find(list[sel_s]["id"])
		var bb: int = P.bar.find(list[i]["id"])
		var tmp = P.bar[a]
		P.bar[a] = P.bar[bb]
		P.bar[bb] = tmp
		sel_s = -1
		build_skill_bar()
		G.save()
	else:
		sel_s = -1 if sel_s == i else i
	render_panel()

func _move(dirn: int) -> void:
	var P := G.P
	var list := G.active_skills()
	var j := sel_s + dirn
	if sel_s >= 0 and j >= 0 and j < list.size():
		var a: int = P.bar.find(list[sel_s]["id"])
		var bb: int = P.bar.find(list[j]["id"])
		var tmp = P.bar[a]
		P.bar[a] = P.bar[bb]
		P.bar[bb] = tmp
		sel_s = j
		build_skill_bar()
		G.save()
	render_panel()

func _panel_shop() -> void:
	var P := G.P
	var npc := G.shop_npc
	if npc == null:
		close_panel()
		return
	var kind := npc.role
	_header(npc.name)
	panel_body.add_child(W.rich("[color=#bca988]%s You have [b][color=#ffd76a]%s gold[/color][/b].[/color]" % ["Potions, scrolls and talismans." if kind == "shop" else "Arms, armour and repairs.", W.fmt(P.gold)]))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left)
	cols.add_child(right)
	panel_body.add_child(cols)
	_h3("Buy", left)
	for id in D.SHOP[kind]:
		var d: Dictionary = D.ITEMS[id]
		var n := int(d.get("bundle", 1))
		var pr := int(d["price"]) * n
		var ic := TextureRect.new()
		var l := W.rich("%s%s%s\n[font_size=12][color=#bca988]%s[/color][/font_size]" % [W.esc(d["n"]), " ×%d" % n if n > 1 else "", (" [font_size=12][color=%s]Lv %d[/color][/font_size]" % ["#ff7a6a" if P.lv < int(d["lv"]) else "#9a8462", int(d["lv"])]) if int(d.get("lv", 1)) > 1 else "", D.stat_line(id)])
		var buttons := []
		var b1 := W.button(W.fmt(pr) + "g", func():
			G.buy(id, n)
			render_panel(), 70)
		b1.disabled = P.gold < pr
		buttons.append(b1)
		if d.get("t", "") == "pot":
			var b2 := W.button("×10 · %sg" % W.fmt(pr * 10), func():
				G.buy(id, 10)
				render_panel(), 70)
			b2.disabled = P.gold < pr * 10
			buttons.append(b2)
		var h := HBoxContainer.new()
		var icon := Control.new()
		icon.custom_minimum_size = Vector2(26, 26)
		var iid: String = id
		icon.draw.connect(func(): HW.draw_item_icon(icon, iid, Rect2(0, 2, 24, 24)))
		h.add_child(icon)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		_row(h, buttons, left)
		ic.queue_free()
	if kind == "smith":
		_h3("Repair", left)
		var n := G.repair_need()
		if n < 0.5:
			left.add_child(W.label("Your gear is in good condition.", 14, Color.html("#8f7d60")))
		else:
			var c1 := ceili(n * 6)
			var c2 := ceili(n * 18)
			_row(W.rich("Repair all\n[font_size=12][color=#9a8462]Max durability drops slightly[/color][/font_size]"), [W.button(W.fmt(c1) + "g", func():
				G.repair(1)
				render_panel(), 70)], left)
			_row(W.rich("Special repair\n[font_size=12][color=#9a8462]Keeps max durability[/color][/font_size]"), [W.button(W.fmt(c2) + "g", func():
				G.repair(2)
				render_panel(), 70)], left)
		_h3("Upgrade weapon", left)
		var w = P.eq.get("weapon")
		if w == null:
			left.add_child(W.label("Equip a weapon to upgrade it.", 14, Color.html("#8f7d60")))
		elif int(w.get("up", 0)) >= 7:
			left.add_child(W.label("%s is fully upgraded." % D.iname(w), 14, Color.html("#8f7d60")))
		else:
			var un := int(w.get("up", 0))
			var gold := 500 * (un + 1) * (un + 1)
			var ore := un + 1
			var l := W.rich("%s → +%d\n[font_size=12][color=#9a8462]+2 max attack · %d%% success · %d Black Iron Ore (you have %d)%s[/color][/font_size]" % [W.esc(D.iname(w)), un + 1, roundi(float(D.UPC[un]) * 100), ore, G.count_item("ore"), " · [color=#ff7a6a]failure may shatter it[/color]" if un >= 3 else ""])
			var b := W.button(W.fmt(gold) + "g", func():
				G.upgrade()
				render_panel(), 80)
			b.disabled = P.gold < gold or G.count_item("ore") < ore
			_row(l, [b], left)
	_h3("Sell from bag", right)
	_bag_grid(right)
	_sel_detail(right)

# ---------- title ----------
func _build_title() -> void:
	title = Control.new()
	title.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(title)
	var bg := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.25))
	g.set_color(1, Color(0, 0, 0, 0.85))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.1, 0.5)
	bg.texture = t
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.add_child(bg)
	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	title.add_child(sc)
	var cc := CenterContainer.new()
	cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(cc)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	cc.add_child(v)
	var h1 := W.label("MAFA", 82, Color.html("#f2c862"), A.font_title)
	h1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h1.add_theme_constant_override("outline_size", 10)
	h1.add_theme_color_override("font_outline_color", Color.html("#2a1606"))
	h1.add_theme_color_override("font_shadow_color", Color(1, 0.67, 0.24, 0.35))
	h1.add_theme_constant_override("shadow_outline_size", 22)
	v.add_child(h1)
	var sub := W.label("Legend of the Divine Dragon", 20, Color.html("#c9a464"), A.font_title)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var cardrow := HFlowContainer.new()
	cardrow.alignment = FlowContainer.ALIGNMENT_CENTER
	cardrow.add_theme_constant_override("h_separation", 12)
	cardrow.add_theme_constant_override("v_separation", 12)
	cardrow.custom_minimum_size = Vector2(620, 0)
	for cls in ["warrior", "wizard", "taoist"]:
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(190, 0)
		var cv := VBoxContainer.new()
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(cv)
		var tr := TextureRect.new()
		tr.texture = A.tex["portrait_" + cls]
		tr.custom_minimum_size = Vector2(120, 130)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(tr)
		var nm := W.label(D.CL[cls]["n"], 19, W.GOLD, A.font_title)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(nm)
		var ds := W.label(D.CL[cls]["desc"], 12, W.SOFT)
		ds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ds.custom_minimum_size = Vector2(166, 0)
		ds.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(ds)
		var c2: String = cls
		card.gui_input.connect(func(ev):
			if ev is InputEventMouseButton and ev.pressed:
				pick = c2
				_style_cards())
		card.set_meta("cls", cls)
		cards.append(card)
		cardrow.add_child(card)
	v.add_child(cardrow)
	_style_cards()
	var ncc := CenterContainer.new()
	name_edit = LineEdit.new()
	name_edit.placeholder_text = "Character name"
	name_edit.max_length = 14
	name_edit.custom_minimum_size = Vector2(240, 44)
	name_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	ncc.add_child(name_edit)
	v.add_child(ncc)
	var brow := HFlowContainer.new()
	brow.alignment = FlowContainer.ALIGNMENT_CENTER
	brow.add_theme_constant_override("h_separation", 10)
	start_btn = _big_button("Enter the Mafa Continent", _on_start)
	cont_btn = _big_button("Continue", _on_continue)
	brow.add_child(start_btn)
	brow.add_child(cont_btn)
	v.add_child(brow)
	var rcc := CenterContainer.new()
	restore_btn = W.button("", _on_restore)
	rcc.add_child(restore_btn)
	v.add_child(rcc)
	var note := W.label("Progress saves automatically in this browser.\nTap or click the ground to move, tap a monster to attack, tap a merchant to trade. Skill buttons sit above the mana orb. Keyboard: arrows move, Q–G skills, 1–4 belt, B bag, C character, K skills.", 12, Color.html("#8f7d60"))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.custom_minimum_size = Vector2(620, 0)
	v.add_child(note)
	refresh_cont()

func _big_button(t: String, cb: Callable) -> Button:
	var b := W.button(t, cb)
	b.custom_minimum_size = Vector2(0, 50)
	b.add_theme_font_override("font", A.font_title)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_stylebox_override("normal", W.sb(Color(0.4, 0.28, 0.1), Color.html("#b8892e"), 8, 2, 26))
	b.add_theme_stylebox_override("hover", W.sb(Color(0.5, 0.36, 0.14), Color.html("#e0b050"), 8, 2, 26))
	b.add_theme_stylebox_override("pressed", W.sb(Color(0.3, 0.2, 0.07), Color.html("#e0b050"), 8, 2, 26))
	b.add_theme_color_override("font_color", Color.html("#fff6d8"))
	return b

func _style_cards() -> void:
	for c in cards:
		var on: bool = c.get_meta("cls") == pick
		c.add_theme_stylebox_override("panel", W.sb(Color(0.1, 0.07, 0.04), Color.html("#ffd76a") if on else Color.html("#5a4222"), 10, 2, 10))

func refresh_cont() -> void:
	var s = G.load_save()
	cont_btn.visible = s != null
	if s != null:
		cont_btn.text = "Continue · %s Lv %d %s" % [s["name"], int(s["lv"]), D.CL[s["cls"]]["n"]]
	var b = G.load_backup()
	if b != null and (s == null or b.get("ts") != s.get("ts")):
		restore_btn.visible = true
		restore_btn.text = "Restore previous character · %s Lv %d %s" % [b["name"], int(b["lv"]), D.CL[b["cls"]]["n"]]
	else:
		restore_btn.visible = false

func _on_start() -> void:
	var ex = G.load_save()
	var t := Time.get_ticks_msec()
	if ex != null and t - start_armed > 6000:
		start_armed = t
		start_btn.text = "Start new? Tap again (%s Lv %d is kept as a backup)" % [ex["name"], int(ex["lv"])]
		return
	var nm := name_edit.text.strip_edges()
	if nm == "":
		nm = {"warrior": "Ironfang", "wizard": "Starfire", "taoist": "Moonwillow"}[pick]
	G.start_new(pick, nm.substr(0, 14))

func _on_continue() -> void:
	var s = G.load_save()
	if s != null:
		G.load_into(s)

func _on_restore() -> void:
	var b = G.load_backup()
	if b == null:
		return
	G.backup_current()
	G.load_into(b)

func _on_enter() -> void:
	title.visible = false
	hud.visible = true
	_refresh_toggles()
	build_skill_bar()

# ---------- death ----------
func _build_dead() -> void:
	dead_scr = ColorRect.new()
	(dead_scr as ColorRect).color = Color(0.16, 0, 0, 0.55)
	dead_scr.set_anchors_preset(Control.PRESET_FULL_RECT)
	dead_scr.visible = false
	root.add_child(dead_scr)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	dead_scr.add_child(cc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	cc.add_child(v)
	var h := W.label("You have been slain", 42, Color.html("#ff6a5a"), A.font_title)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_constant_override("outline_size", 6)
	h.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	v.add_child(h)
	dead_txt = W.label("", 14)
	dead_txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(dead_txt)
	var bc := CenterContainer.new()
	bc.add_child(_big_button("Revive in Bichon City", func():
		dead_scr.visible = false
		G.revive()))
	v.add_child(bc)

func _on_dead(lost: int) -> void:
	dead_txt.text = "You dropped %d gold." % lost if lost > 0 else ""
	dead_scr.visible = true
	close_panel()
