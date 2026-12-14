class_name Ent
extends RefCounted
## Any living thing in the world: player, monster, pet or NPC.

static var _uid := 1

var id := 0
var kind := ""          # player | mon | pet | npc
var x := 0
var y := 0
var fx := 0.0
var fy := 0.0
var move_t := 1.0
var move_dur := 1.0
var face := 1
var dir := 4
var atk_t := -1.0e9
var hit_t := -1.0e9
var cast_t := -1.0e9
var buffs := {}
var para := 0.0
var next_act := 0.0
var next_atk := 0.0
var hp := 1.0
var max_hp := 1
var st := {}
var heal_pool := 0.0
var arrive := false
# monster
var k := ""
var def := {}
var lv := 1
var home := Vector2i.ZERO
var aggro: Ent = null
var dead := false
var dead_t := 0.0
var will_revive := false
var revived := false
var poison = null
var red_p := 0.0
var curse := 0.0
var slow := 0.0
var awake := false
# pet
var pk := ""
var rank := 0
var kills := 0
var spd := 500.0
var cd_a := 1300.0
var rng := 1
var tgt: Ent = null
# npc / names
var name := ""
var role := ""
var col := ""
var col2 := ""
var hat := ""
# player
var cls := ""
var xp := 0
var gold := 0
var mp := 0.0
var max_mp := 1
var inv: Array = []
var eq := {}
var cd := {}
var tog := {}
var mana_pool := 0.0
var run := true
var auto := {"on": true, "hp": 50, "mp": 30}
var dest = null          # Vector2i or null
var focus: Ent = null
var attacking := false
var dash_steps := 0
var map := "over"
var revive_at := 0.0
var next_regen := 0.0
var flame := 0.0
var shield_pct := 0.3
var talk: Ent = null
var dmg_log: Array = []
var bar = null
var bar_hidden: Array = []
var next_pot_h := 0.0
var next_pot_m := 0.0
var next_sun := 0.0
var sv_t := 0.0

func _init(kind_: String = "", x_: int = 0, y_: int = 0) -> void:
	id = _uid
	_uid += 1
	kind = kind_
	x = x_
	y = y_
	fx = x_
	fy = y_

func rpos() -> Vector2:
	var t := 1.0 if move_dur <= 0.0 else minf(1.0, move_t / move_dur)
	return Vector2(fx + (x - fx) * t, fy + (y - fy) * t)

func moving() -> bool:
	return move_t < move_dur

func size() -> float:
	if kind == "mon":
		return float(def.get("size", 1.0))
	if kind == "pet" and pk == "shinsu":
		return 1.4
	return 1.0
