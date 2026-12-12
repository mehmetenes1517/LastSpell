class_name DamageNumber
extends Node2D
## Vuruş anında yukarı süzülüp kaybolan keskin hasar / kalkan sayıları.

var text: String = "1"
var color: Color = Color.WHITE
var _vel: Vector2 = Vector2.ZERO
var _age: float = 0.0
var _lifetime: float = 0.65


static func spawn(parent: Node, world_pos: Vector2, p_text: String, p_color: Color = Color.WHITE) -> void:
	if parent == null:
		return
	var dn: DamageNumber = DamageNumber.new()
	dn.text = p_text
	dn.color = p_color
	dn.global_position = world_pos + Vector2(randf_range(-5.0, 5.0), -18.0)
	dn._vel = Vector2(randf_range(-16.0, 16.0), -42.0)
	dn.z_index = 40
	parent.add_child(dn)


func _process(delta: float) -> void:
	_age += delta
	if _age >= _lifetime:
		queue_free()
		return
	position += _vel * delta
	_vel.y += 90.0 * delta
	queue_redraw()


func _draw() -> void:
	var k: float = clampf(1.0 - (_age / _lifetime), 0.0, 1.0)
	var a: float = clampf(k * 1.6, 0.0, 1.0)
	var font: Font = ThemeDB.fallback_font
	var shadow: Color = Color(0.05, 0.04, 0.08, a * 0.9)
	var main_c: Color = Color(color.r, color.g, color.b, a)
	draw_string(font, Vector2(-11, 1), text, HORIZONTAL_ALIGNMENT_CENTER, 24, 9, shadow)
	draw_string(font, Vector2(-12, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 24, 9, main_c)
