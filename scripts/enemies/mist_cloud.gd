class_name MistCloud
extends Node2D
## Kaynayan Keder (SeethingWoe) ve Boss'un patlayan sis bulutu (seething_woe_mist_sheet_128x32.png).
## İçinde kalındığında hem aktif oyuncuya hem de Overn dışarıdayken donmuş Büyücü bedenine hasar verir.

const MIST_TEX: Texture2D = preload("res://Assets/Animations/seething_woe_mist_sheet_128x32.png")
const FRAME_W: int = 32
const FRAME_H: int = 32
const FRAME_COUNT: int = 4
const FPS: float = 6.0

var radius: float = 28.0
var lifetime: float = 3.2
var damage_per_second: int = 1
var spawn_arm_delay: float = 0.30     ## landing grace before the cloud can hurt the player
var first_tick_delay: float = 0.25
var tick_interval: float = 0.85
var target: Player

var _age: float = 0.0
var _tick_timer: float = 0.0
var _inside_grace: float = 0.0
var _was_inside: bool = false
var _hit_pulse: float = 0.0
var _clusters: Array[Vector4] = []   ## offset_x, offset_y, scale, phase_offset


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 2
	_tick_timer = first_tick_delay
	# Merkez + çevresinde doğal sis bulutu kümesi (tamamen sprite; görünür sis = gerçek hasar alanı!)
	_clusters.append(Vector4(0.0, -3.0, (radius * 2.15) / 32.0, randf() * 4.0))
	for i: int in 4:
		var ang: float = TAU * float(i) / 4.0 + randf_range(-0.25, 0.25)
		var dist: float = radius * 0.34
		_clusters.append(Vector4(cos(ang) * dist, sin(ang) * dist * 0.85 - 3.0, (radius * 1.38) / 32.0, randf() * 4.0))


func _physics_process(delta: float) -> void:
	_age += delta
	_hit_pulse = maxf(_hit_pulse - delta * 3.5, 0.0)
	if _age >= lifetime:
		queue_free()
		return

	if target == null or not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player") as Player
	# Grace period after landing so the player can react and step out of the cloud
	if _age < spawn_arm_delay:
		queue_redraw()
		return
	if target != null and is_instance_valid(target) and not target.is_dead:
		var hit_pos: Vector2 = _get_exposed_pos()
		var inside: bool = hit_pos != Vector2.INF
		if inside:
			if not _was_inside:
				_was_inside = true
				_tick_timer = minf(_tick_timer, first_tick_delay)
			_inside_grace = 0.18
			_tick_timer -= delta
			if _tick_timer <= 0.0:
				var hp_before: int = target.health
				target.take_damage(damage_per_second, global_position, false, "MIST")
				if target.health < hp_before:
					_tick_timer = tick_interval
					_hit_pulse = 1.0
				else:
					_tick_timer = 0.12
		else:
			if _inside_grace > 0.0:
				_inside_grace = maxf(_inside_grace - delta, 0.0)
			else:
				_was_inside = false
				_tick_timer = first_tick_delay
	queue_redraw()


func _get_exposed_pos() -> Vector2:
	# Match effective hurt zone tightly to the visible mist sprites (slightly elliptical Y like the clusters)
	var center: Vector2 = global_position + Vector2(0.0, -3.0)
	var eff_r: float = radius * 0.84
	if _point_in_mist(target.global_position + Vector2(0.0, -4.0), center, eff_r):
		return target.global_position
	if target.has_frozen_mage():
		var mage_pos: Vector2 = target.get_frozen_mage_pos()
		if _point_in_mist(mage_pos + Vector2(0.0, -4.0), center, eff_r):
			return mage_pos
	return Vector2.INF


func _point_in_mist(pt: Vector2, center: Vector2, eff_r: float) -> bool:
	var d: Vector2 = pt - center
	var scaled: Vector2 = Vector2(d.x, d.y / 0.88)
	return scaled.length() <= eff_r


func _draw() -> void:
	var fade_in: float = clampf(_age / 0.25, 0.0, 1.0)
	var fade_out: float = clampf((lifetime - _age) / 0.55, 0.0, 1.0)
	var armed: bool = _age >= spawn_arm_delay
	# Slightly translucent while arming during the first 0.30s so the safe landing window reads clearly
	var arm_alpha: float = 0.55 if not armed else 1.0
	var base_a: float = 0.78 * fade_in * fade_out * arm_alpha
	var in_danger: bool = armed and (_was_inside or _hit_pulse > 0.1)

	for i: int in _clusters.size():
		var cl: Vector4 = _clusters[i]
		var f: int = int(floor(_age * FPS + cl.w)) % FRAME_COUNT
		var src: Rect2 = Rect2(float(f * FRAME_W), 0.0, float(FRAME_W), float(FRAME_H))
		var drift: Vector2 = Vector2(sin(_age * 1.6 + float(i)), cos(_age * 1.2 + float(i) * 1.5)) * 1.4
		var sz: Vector2 = Vector2(FRAME_W, FRAME_H) * cl.z
		var pos: Vector2 = Vector2(cl.x, cl.y) + drift - sz * 0.5
		var a: float = base_a * (0.95 if i == 0 else 0.68)
		var col: Color = Color(1.0, 0.42, 0.46, minf(a * 1.15, 0.95)) if in_danger else Color(0.96, 0.99, 1.0, a)
		draw_texture_rect_region(MIST_TEX, Rect2(pos, sz), src, col)
