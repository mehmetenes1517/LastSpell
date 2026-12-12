class_name Bonfire
extends StaticBody2D
## Dark Souls tarzı dinlenme noktası. E ile yak -> checkpoint olur, karanlık barı sıfırlanır.

signal lit(bonfire: Bonfire)

@export var spawn_offset: Vector2 = Vector2(0, 20)

var is_lit: bool = false
var _t: float = 0.0
var _flare: float = 0.0


func _ready() -> void:
	add_to_group("bonfire")


func _process(delta: float) -> void:
	_t += delta
	_flare = maxf(_flare - delta, 0.0)
	queue_redraw()


func interact(player: Node) -> void:
	var p: Player = player as Player
	if p == null:
		return
	# Diğer bonfire'ları söndür, tek aktif checkpoint
	for b: Node in get_tree().get_nodes_in_group("bonfire"):
		if b != self and b is Bonfire:
			(b as Bonfire).is_lit = false
	var first_time: bool = not is_lit
	is_lit = true
	_flare = 0.6
	p.set_checkpoint(global_position + spawn_offset)
	lit.emit(self)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.35 if first_time else 0.15)


func _draw() -> void:
	# Taş halka
	draw_rect(Rect2(-9, -4, 18, 5), Color(0.55, 0.55, 0.6))
	draw_rect(Rect2(-9, -4, 18, 5), Color(0.25, 0.25, 0.3), false, 1.0)
	# Saplanmış kılıç
	draw_rect(Rect2(-1, -22, 2, 18), Color(0.85, 0.85, 0.9))
	draw_rect(Rect2(-4, -19, 8, 2), Color(0.4, 0.3, 0.2))
	if not is_lit:
		draw_rect(Rect2(-5, -6, 10, 3), Color(0.3, 0.3, 0.3))  # kül
		return
	# Alev (titreşen)
	var f: float = sin(_t * 12.0) * 1.2 + sin(_t * 7.3) * 0.8
	var h: float = 12.0 + f + _flare * 10.0
	draw_circle(Vector2(0, -6), 9.0 + _flare * 6.0, Color(1.0, 0.6, 0.2, 0.18))
	draw_colored_polygon(PackedVector2Array([Vector2(-6, -3), Vector2(6, -3), Vector2(f * 0.5, -3 - h)]), Color(1.0, 0.55, 0.15))
	draw_colored_polygon(PackedVector2Array([Vector2(-3, -3), Vector2(3, -3), Vector2(-f * 0.4, -3 - h * 0.6)]), Color(1.0, 0.9, 0.5))
