@tool
class_name TestBlock
extends StaticBody2D
## Kontrol testleri için beyaz placeholder blok.
## WALL: duvar | MAGIC_BARRIER: sadece büyüyle açılır | CRATE: sadece savaşçı kırar | SIGN: E ile etkileşim

enum Kind { WALL, MAGIC_BARRIER, CRATE, SIGN }

@export var kind: Kind = Kind.WALL:
	set(value):
		kind = value
		queue_redraw()
@export var size: Vector2 = Vector2(16, 16):
	set(value):
		size = value
		_update_shape()
		queue_redraw()
@export_multiline var message: String = "Merhaba, yaşlı büyücü."

var _hit_flash: float = 0.0


func _ready() -> void:
	_update_shape()


func _process(delta: float) -> void:
	if _hit_flash > 0.0:
		_hit_flash = maxf(_hit_flash - delta, 0.0)
		queue_redraw()


func _update_shape() -> void:
	var cs: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs == null:
		return
	var rect: RectangleShape2D = cs.shape as RectangleShape2D
	if rect == null:
		rect = RectangleShape2D.new()
		cs.shape = rect
	rect.size = size
	# Orijin alt kenarda (Y-sort için ayak hizası)
	cs.position = Vector2(0, -size.y * 0.5)


func hit_by_spell(_spell: Node) -> void:
	if kind == Kind.MAGIC_BARRIER:
		print("Büyülü engel çözüldü!")
		queue_free()
	else:
		_hit_flash = 0.15


func hit_by_melee(_attacker: Node) -> void:
	if kind == Kind.CRATE:
		print("Sandık kırıldı!")
		queue_free()
	else:
		_hit_flash = 0.15


func interact(_player: Node) -> void:
	if kind == Kind.SIGN:
		print("[Tabela] ", message)
		_hit_flash = 0.3


func _draw() -> void:
	var rect: Rect2 = Rect2(Vector2(-size.x * 0.5, -size.y), size)
	var fill: Color = Color.WHITE
	var line: Color = Color(0.3, 0.3, 0.3)
	match kind:
		Kind.MAGIC_BARRIER:
			fill = Color(0.75, 0.8, 1.0)
			line = Color(0.3, 0.4, 0.9)
		Kind.CRATE:
			fill = Color(0.95, 0.9, 0.8)
			line = Color(0.5, 0.35, 0.2)
		Kind.SIGN:
			fill = Color(1.0, 1.0, 0.85)
			line = Color(0.6, 0.55, 0.2)
	if _hit_flash > 0.0:
		fill = Color(1, 0.6, 0.6)
	draw_rect(rect, fill)
	draw_rect(rect, line, false, 1.0)
	match kind:
		Kind.MAGIC_BARRIER:
			draw_line(rect.position, rect.end, line)
			draw_line(Vector2(rect.position.x, rect.end.y), Vector2(rect.end.x, rect.position.y), line)
		Kind.CRATE:
			draw_line(rect.position, rect.end, line)
		Kind.SIGN:
			draw_rect(Rect2(rect.position + Vector2(3, 3), Vector2(size.x - 6, 2)), line)
			draw_rect(Rect2(rect.position + Vector2(3, 7), Vector2(size.x - 8, 2)), line)
