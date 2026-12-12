class_name RoomOverlay
extends Node2D
## Oda tiplerini ayırt etmek için zeminin üstüne çizilen hafif renk tonu.

var _rects: Array = []   ## [Rect2, Color]


func clear_rects() -> void:
	_rects.clear()
	queue_redraw()


func add_rect(rect: Rect2, color: Color) -> void:
	_rects.append([rect, color])
	queue_redraw()


func _draw() -> void:
	for e: Array in _rects:
		draw_rect(e[0], e[1])
