class_name MistCloud
extends Node2D
## Kaynayan Keder ve Boss tarafından bırakılan şeffaf beyaz sis bulutu.
## İçinde kalındığında hem aktif oyuncuya hem de Overn dışarıdayken donmuş Büyücü bedenine
## düzenli aralıklarla hasar verir.

var radius: float = 28.0
var lifetime: float = 3.2
var damage_per_second: int = 1
var first_tick_delay: float = 0.22
var tick_interval: float = 0.85
var target: Player

var _age: float = 0.0
var _tick_timer: float = 0.0
var _inside_grace: float = 0.0
var _was_inside: bool = false
var _hit_pulse: float = 0.0
var _puffs: Array[Vector3] = []   ## x, y, yarıçap


func _ready() -> void:
	z_index = 2
	_tick_timer = first_tick_delay
	for i: int in 10:
		var a: float = randf() * TAU
		var d: float = sqrt(randf()) * radius * 0.68
		_puffs.append(Vector3(cos(a) * d, sin(a) * d * 0.65 - 4.0, randf_range(8.0, 14.0)))


func _physics_process(delta: float) -> void:
	_age += delta
	_hit_pulse = maxf(_hit_pulse - delta * 3.5, 0.0)
	if _age >= lifetime:
		queue_free()
		return

	if target == null or not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player") as Player
	if target != null and is_instance_valid(target) and not target.is_dead:
		var hit_pos: Vector2 = _get_exposed_pos()
		var inside: bool = hit_pos != Vector2.INF
		if inside:
			if not _was_inside:
				_was_inside = true
				# İlk girişte uzun süre beklemeden kısa süre içinde yakmaya başlar
				_tick_timer = minf(_tick_timer, first_tick_delay)
			_inside_grace = 0.18
			_tick_timer -= delta
			if _tick_timer <= 0.0:
				var hp_before: int = target.health
				target.take_damage(damage_per_second, global_position, false)
				if target.health < hp_before:
					_tick_timer = tick_interval
					_hit_pulse = 1.0
					if get_parent() != null:
						DamageNumber.spawn(get_parent(), hit_pos + Vector2(0, -14), str(damage_per_second), Color(0.85, 0.96, 1.0))
				else:
					# Dash veya invuln nedeniyle hasar engellendiyse kısa süre sonra tekrar dene
					_tick_timer = 0.12
		else:
			if _inside_grace > 0.0:
				_inside_grace = maxf(_inside_grace - delta, 0.0)
			else:
				_was_inside = false
				_tick_timer = first_tick_delay
	queue_redraw()


## Aktif oyuncu veya Overn dışarıdayken donmuş Büyücü bedeni sisin içindeyse konumunu döndürür.
func _get_exposed_pos() -> Vector2:
	var center: Vector2 = global_position + Vector2(0, -2)
	if target.global_position.distance_to(center) <= radius:
		return target.global_position
	if target.has_frozen_mage():
		var mage_pos: Vector2 = target.get_frozen_mage_pos()
		if mage_pos.distance_to(center) <= radius:
			return mage_pos
	return Vector2.INF


func _draw() -> void:
	var fade_in: float = clampf(_age / 0.18, 0.0, 1.0)
	var fade_out: float = clampf((lifetime - _age) / 0.55, 0.0, 1.0)
	var a: float = 0.34 * fade_in * fade_out
	var t: float = _age * 1.8
	# Zemin tehlike alanı (hit çemberiyle birebir aynı yarıçap)
	var fill_col: Color = Color(0.86, 0.95, 1.0, a * 0.45 + _hit_pulse * 0.18)
	draw_circle(Vector2(0, -2), radius, fill_col)
	for i: int in _puffs.size():
		var p: Vector3 = _puffs[i]
		var drift: Vector2 = Vector2(sin(t + i), cos(t * 0.8 + i * 1.7)) * 2.2
		draw_circle(Vector2(p.x, p.y) + drift, p.z * (0.9 + 0.1 * sin(t * 2.0 + i)), Color(0.94, 0.97, 1.0, a))
	var rim_col: Color = Color(1.0, 0.65, 0.68, a * 1.6) if _hit_pulse > 0.1 else Color(0.85, 0.96, 1.0, a * 1.15)
	draw_arc(Vector2(0, -2), radius, 0.0, TAU, 32, rim_col, 1.2)
