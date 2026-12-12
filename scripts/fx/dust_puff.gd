class_name DustPuff
extends Node2D
## Koşarken ayak altında çıkan küçük toz bulutu.

var radius: float = 2.5
var life: float = 0.35
var drift: Vector2 = Vector2.ZERO
var tint: Color = Color(0.85, 0.85, 0.9)

var _t: float = 0.0


func _process(delta: float) -> void:
	_t += delta
	position += drift * delta
	if _t >= life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k: float = _t / life
	draw_circle(Vector2.ZERO, radius * (1.0 + k * 1.3), Color(tint.r, tint.g, tint.b, 0.4 * (1.0 - k)))
