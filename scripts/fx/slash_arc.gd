class_name SlashArc
extends Node2D
## Overn'in 360° fare yönlü kargı savurma yayı (overn_cleave_slash_256x64.png: 4x 64x64).

const CLEAVE_TEX: Texture2D = preload("res://Assets/VFX/overn_cleave_slash_256x64.png")

var angle: float = 0.0
var radius: float = 20.0
var arc_span: float = deg_to_rad(115.0)
var flip_dir: float = 1.0
var _age: float = 0.0
var _lifetime: float = 0.18


static func spawn(parent: Node, origin: Vector2, aim_dir: Vector2, p_flip: float = 1.0) -> void:
	if parent == null:
		return
	var s: SlashArc = SlashArc.new()
	s.global_position = origin
	s.angle = aim_dir.angle()
	s.flip_dir = p_flip
	s.rotation = s.angle
	s.scale = Vector2(0.88, 0.88 * p_flip)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.z_index = 25
	s.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(s)
	s.global_position = origin
	s.reset_physics_interpolation()


func _process(delta: float) -> void:
	_age += delta
	if _age >= _lifetime:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t: float = clampf(_age / _lifetime, 0.0, 1.0)
	if CLEAVE_TEX != null:
		var frame: int = mini(int(floor(t * 4.0)), 3)
		var src: Rect2 = Rect2(float(frame * 64), 0.0, 64.0, 64.0)
		var alpha: float = 1.0 - maxf(t - 0.72, 0.0) / 0.28
		draw_texture_rect_region(CLEAVE_TEX, Rect2(-26.0, -32.0, 64.0, 64.0), src, Color(1.0, 1.0, 1.0, alpha))
		return
	var a: float = (1.0 - t) * (1.0 - t)
	var start_a: float = -arc_span * 0.5
	var end_a: float = arc_span * 0.5
	var cur_end: float = lerpf(start_a, end_a, minf(t * 2.4, 1.0))
	var lo: float = minf(start_a, cur_end)
	var hi: float = maxf(start_a, cur_end)
	if hi - lo < 0.02:
		return
	draw_arc(Vector2.ZERO, radius, lo, hi, 16, Color(1.0, 0.22, 0.18, 0.72 * a), 4.5 * a + 1.0)
	draw_arc(Vector2.ZERO, radius - 3.0, lo, hi, 14, Color(1.0, 0.88, 0.72, 0.9 * a), 1.6 * a)
