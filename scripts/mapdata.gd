class_name MapData
extends RefCounted
## One playable area: overworld or a dungeon.

var id := ""
var name := ""
var w := 0
var h := 0
var t := PackedByteArray()
var v := PackedByteArray()
var dist := PackedInt32Array()
var seen := PackedByteArray()
var occ := {}            # tile index -> Ent
var mons: Array = []
var items: Array = []
var npcs: Array = []
var fires: Array = []
var portals: Array = []
var spawns: Array = []
var storms: Array = []
var dark := false
var safe = null          # [x0,y0,x1,y1]
var start = null
var far = null
var far_d := 0
var spawn = null
var tint := ""
var mult := 0
var crystal := false
var floors := PackedInt32Array()
var astar: AStarGrid2D
var filled := false
var sp_t := 0.0
var tk_t := 0.0

func idx(x: int, y: int) -> int:
	return y * w + x

func tile(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= w or y >= h:
		return -1
	return t[y * w + x]

func in_safe(x: int, y: int) -> bool:
	return safe != null and x >= safe[0] and y >= safe[1] and x <= safe[2] and y <= safe[3]

func build_astar() -> void:
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, w, h)
	astar.cell_size = Vector2(1, 1)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	for i in range(w * h):
		if D.SOLID[t[i]]:
			astar.set_point_solid(Vector2i(i % w, i / w), true)

func finalize() -> void:
	var f := PackedInt32Array()
	for i in range(w * h):
		var tt := t[i]
		if not D.SOLID[tt] and tt != D.PORTAL and not in_safe(i % w, i / w) and dist[i] >= 0:
			f.append(i)
	floors = f
