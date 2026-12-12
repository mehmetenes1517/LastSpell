class_name ReciprocantHead
extends Node2D
## Durağan Karşılıkçı'nın fırlattığı üst kafa. Bedene karanlık bir bağla bağlıdır.
## Oyuncuya çarparsa hasar verir ve oyuncuyu Karşılıkçı'ya doğru çeker.

const HEAD_TEX: Texture2D = preload("res://Assets/Animations/StillReciprocant_sheet.png")
## Sheet'te öne bakan karedeki üst kafanın bölgesi
const HEAD_REGION: Rect2 = Rect2(11, 32, 11, 8)

var direction: Vector2 = Vector2.DOWN
var speed: float = 150.0
var max_distance: float = 170.0
var damage: int = 1
var owner_enemy: Node2D
var target: Player

var _travelled: float = 0.0
var _done: bool = false
var _fade: float = 1.0
var _spin: float = 0.0


func _physics_process(delta: float) -> void:
	if _done:
		_fade -= delta * 4.0
		queue_redraw()
		if _fade <= 0.0:
			queue_free()
		return
	var step: Vector2 = direction * speed * delta
	# Duvara çarparsa düşer
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(global_position, global_position + step, 1)
	if not get_world_2d().direct_space_state.intersect_ray(q).is_empty():
		_finish()
		return
	global_position += step
	_travelled += step.length()
	_spin += delta * 14.0
	# Oyuncuya çarptı mı? (kafa ~10 px yükseklikte uçar)
	if target != null and is_instance_valid(target) and not target.is_dead:
		if global_position.distance_to(target.global_position + Vector2(0, -10)) < 10.0:
			target.take_damage(damage, global_position, false)
			if owner_enemy != null and is_instance_valid(owner_enemy):
				target.apply_pull(owner_enemy.global_position, 0.45)
			_finish()
			return
	if _travelled >= max_distance:
		_finish()
	queue_redraw()


func _finish() -> void:
	_done = true


func _draw() -> void:
	# Bedenden kafaya karanlık bağ
	if owner_enemy != null and is_instance_valid(owner_enemy) and not _done:
		var from: Vector2 = to_local(owner_enemy.global_position + Vector2(0, -24))
		draw_line(from, Vector2.ZERO, Color(0.1, 0.1, 0.12, 0.55), 1.0)
	var wobble: float = sin(_spin) * 0.25
	draw_set_transform(Vector2.ZERO, wobble, Vector2.ONE)
	draw_texture_rect_region(HEAD_TEX, Rect2(-HEAD_REGION.size * 0.5, HEAD_REGION.size), HEAD_REGION, Color(1, 1, 1, _fade))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
