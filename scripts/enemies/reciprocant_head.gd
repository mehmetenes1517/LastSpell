class_name ReciprocantHead
extends Node2D
## Durağan Karşılıkçı'nın fırlattığı üst kafa. Bedene karanlık bir bağla bağlıdır.
## Oyuncuya çarparsa hasar verir ve oyuncuyu Karşılıkçı'ya doğru çeker.

const HEAD_SHEET: Texture2D = preload("res://Assets/Animations/still_reciprocant_head_projectile_64x16.png")
const FRAME_SIZE: float = 16.0
const FRAME_COUNT: int = 4
const ANIM_FPS: float = 12.0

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
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Bedenden kafaya piksel-art kızıl zincir (reciprocant_chain_16x8.png)
	if owner_enemy != null and is_instance_valid(owner_enemy) and not _done:
		var from: Vector2 = to_local(owner_enemy.global_position + Vector2(0, -24))
		ChainDrawer.draw_chain(self, ChainDrawer.RECIPROCANT_CHAIN, from, Vector2.ZERO, Color(1.0, 1.0, 1.0, 0.85), 11.0, 5.5)
	var f: int = int(floor(_spin * ANIM_FPS / 14.0)) % FRAME_COUNT
	var src: Rect2 = Rect2(float(f) * FRAME_SIZE, 0.0, FRAME_SIZE, FRAME_SIZE)
	draw_texture_rect_region(HEAD_SHEET, Rect2(-FRAME_SIZE * 0.5, -FRAME_SIZE * 0.5, FRAME_SIZE, FRAME_SIZE), src, Color(1, 1, 1, _fade))
