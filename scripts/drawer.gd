class_name Drawer
extends Node2D
## A node whose drawing is supplied by a callable; redrawn every frame when live.

var fn: Callable
var live := true

func _process(_d: float) -> void:
	if live:
		queue_redraw()

func _draw() -> void:
	if fn.is_valid():
		fn.call(self)
