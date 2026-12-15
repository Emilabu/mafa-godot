class_name Drawer
extends Node2D
## A node whose drawing is supplied by a callable; redrawn every frame when live.

var fn: Callable
var live := true

func _process(_d: float) -> void:
	if live:
		queue_redraw()

static var prof := {}
static var profiling := false
var pname := ""

func _draw() -> void:
	if fn.is_valid():
		if not profiling:
			fn.call(self)
			return
		var t := Time.get_ticks_usec()
		fn.call(self)
		var k: String = pname if pname != "" else String(fn.get_method())
		prof[k] = prof.get(k, 0) + Time.get_ticks_usec() - t
