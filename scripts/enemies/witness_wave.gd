class_name WitnessWave
extends Node2D
## Durağan Tanık'ın karanlık yüzünden yayılan yavaş, yay şeklindeki uğultu dalgası.
## Önündeki yayda genişler; dalga cephesi oyuncunun üstünden geçerse hasar verir.
## Kaçmak için ya menzilden çıkmak ya da Tanık'ın yanına/arkasına geçmek gerekir.

var direction: float = 0.0        ## yayın merkez açısı (radyan)
var half_arc: float = deg_to_rad(60.0)
var speed: float = 48.0
var max_radius: float = 125.0
var band: float = 7.0             ## dalga cephesinin kalınlığı
var damage: int = 1
var target: Player

var _radius: float = 6.0
var _hit: bool = false


func _physics_process(delta: float) -> void:
	_radius += speed * delta
	if _radius >= max_radius:
		queue_free()
		return
	if not _hit and target != null and is_instance_valid(target) and not target.is_dead:
		var off: Vector2 = target.global_position + Vector2(0, -6) - global_position
		if absf(off.length() - _radius) < band and absf(angle_difference(direction, off.angle())) < half_arc:
			_hit = true
			target.take_damage(damage, global_position)
	queue_redraw()


func _draw() -> void:
	var life: float = 1.0 - _radius / max_radius
	var a: float = 0.55 * life + 0.1
	draw_arc(Vector2.ZERO, _radius, direction - half_arc, direction + half_arc, 32, Color(0.08, 0.08, 0.1, a), 3.0)
	draw_arc(Vector2.ZERO, _radius - 3.0, direction - half_arc, direction + half_arc, 32, Color(0.9, 0.92, 1.0, a * 0.5), 1.0)
