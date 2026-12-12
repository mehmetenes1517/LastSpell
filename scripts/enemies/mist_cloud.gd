class_name MistCloud
extends Node2D
## Kaynayan Keder patlayınca kalan şeffaf beyaz sis bulutu.
## İçinde kalınan her saniye hasar verir; birkaç saniye sonra dağılır.

var radius: float = 28.0
var lifetime: float = 3.0
var damage_per_second: int = 1
var target: Player

var _age: float = 0.0
var _inside_time: float = 0.0
var _puffs: Array[Vector3] = []   ## x, y, yarıçap


func _ready() -> void:
	z_index = 1
	for i: int in 9:
		var a: float = randf() * TAU
		var d: float = sqrt(randf()) * radius * 0.7
		_puffs.append(Vector3(cos(a) * d, sin(a) * d * 0.6 - 6.0, randf_range(8.0, 14.0)))


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= lifetime:
		queue_free()
		return
	if target != null and is_instance_valid(target) and not target.is_dead:
		var off: Vector2 = target.global_position - global_position
		# Elips şeklinde alan (üstten bakış)
		var inside: bool = Vector2(off.x, off.y / 0.6).length() < radius
		if inside:
			_inside_time += delta
			if _inside_time >= 1.0:
				_inside_time -= 1.0
				target.take_damage(damage_per_second, global_position, false)
		else:
			_inside_time = 0.0
	queue_redraw()


func _draw() -> void:
	var fade_in: float = clampf(_age / 0.2, 0.0, 1.0)
	var fade_out: float = clampf((lifetime - _age) / 0.6, 0.0, 1.0)
	var a: float = 0.32 * fade_in * fade_out
	var t: float = _age * 1.5
	for i: int in _puffs.size():
		var p: Vector3 = _puffs[i]
		var drift: Vector2 = Vector2(sin(t + i), cos(t * 0.8 + i * 1.7)) * 2.0
		draw_circle(Vector2(p.x, p.y) + drift, p.z * (0.9 + 0.1 * sin(t * 2.0 + i)), Color(0.92, 0.95, 1.0, a))
	draw_arc(Vector2(0, -2), radius, 0.0, TAU, 32, Color(1, 1, 1, a * 0.6), 1.0)
