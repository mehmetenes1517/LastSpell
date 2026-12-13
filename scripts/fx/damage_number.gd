class_name DamageNumber
extends Node2D
## Vuruş anında yukarı süzülüp kaybolan keskin, 4 yönlü konturlu hasar sayıları.
## İsteğe bağlı olarak başlangıç renginden bitiş rengine yumuşakça geçer (ör. oyuncu hasarı: kırmızı -> beyaz).

var text: String = "1"
var color: Color = Color.WHITE
var end_color: Color = Color.WHITE
var font_size: int = 11
var _vel: Vector2 = Vector2.ZERO
var _age: float = 0.0
var _lifetime: float = 0.72


static func spawn(
	parent: Node,
	world_pos: Vector2,
	p_text: String,
	p_color: Color = Color.WHITE,
	p_size: int = 11,
	p_end_color: Color = Color(-1, -1, -1, -1)
) -> void:
	if parent == null:
		return
	var dn: DamageNumber = DamageNumber.new()
	dn.text = p_text
	dn.color = p_color
	dn.end_color = p_color if p_end_color.r < 0.0 else p_end_color
	dn.font_size = p_size
	var is_word_tag: bool = p_text.length() > 3
	dn._lifetime = 0.95 if is_word_tag else 0.72
	dn._vel = Vector2(randf_range(-10.0, 10.0), -44.0) if is_word_tag else Vector2(randf_range(-18.0, 18.0), -48.0)
	dn.z_index = 60
	dn.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var spawn_pos: Vector2 = world_pos + Vector2(randf_range(-5.0, 5.0), -14.0)
	dn.position = spawn_pos
	parent.add_child(dn)
	dn.global_position = spawn_pos
	dn.reset_physics_interpolation()


func _process(delta: float) -> void:
	_age += delta
	if _age >= _lifetime:
		queue_free()
		return
	position += _vel * delta
	_vel.y += 95.0 * delta
	queue_redraw()


func _draw() -> void:
	var progress: float = clampf(_age / _lifetime, 0.0, 1.0)
	var k: float = 1.0 - progress
	var a: float = clampf(k * 1.8, 0.0, 1.0)
	var pop: float = 1.0 + maxf(0.0, 1.0 - _age / 0.12) * 0.25
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(pop, pop))
	var font: Font = ThemeDB.fallback_font
	var cur: Color = color.lerp(end_color, progress)
	var outline_c: Color = Color(0.04, 0.03, 0.07, a * 0.95)
	var main_c: Color = Color(cur.r, cur.g, cur.b, a)
	var tw: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var base: Vector2 = Vector2(-roundf(tw * 0.5), 0.0)
	for off: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
		draw_string(font, base + off, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline_c)
	draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, main_c)
