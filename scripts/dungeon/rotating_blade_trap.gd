class_name RotatingBladeTrap
extends Area2D
## Zindan 1 dönen bıçak sütunu (Assets/Tiles/Rotating_blades.png: 48x192, 4 kare 48x48).
## Yalnızca geniş açık alanlarda, her yönden etrafından geçilebilecek güvenli boşlukla yerleştirilir.
## Hem oyuncuya hem de yakına çekilen Hollow'lara hasar verir; merkezi sütun kırılmazdır.

const BLADE_TEX: Texture2D = preload("res://Assets/Tiles/Rotating_blades.png")
const FRAME_W: int = 48
const FRAME_H: int = 48
const FRAME_COUNT: int = 4
const FPS: float = 11.0

@export var blade_radius: float = 19.0
@export var player_damage: int = 1
@export var enemy_damage: int = 2
@export var hit_cooldown: float = 0.7

var _t: float = 0.0
var _hit_cd: Dictionary = {}   ## instance_id -> kalan süre


func _ready() -> void:
	add_to_group("floor_trap")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = 0
	collision_mask = 6   # Player (2) + Enemy (4)

	var cs: CollisionShape2D = CollisionShape2D.new()
	var shape: CircleShape2D = CircleShape2D.new()
	shape.radius = blade_radius
	cs.shape = shape
	cs.position = Vector2(0, -4)
	add_child(cs)

	# Küçük merkezi demir direk (etrafından rahatça dönülür)
	var post: StaticBody2D = StaticBody2D.new()
	post.collision_layer = 1
	post.collision_mask = 0
	var pcs: CollisionShape2D = CollisionShape2D.new()
	var pshape: CircleShape2D = CircleShape2D.new()
	pshape.radius = 5.0
	pcs.shape = pshape
	pcs.position = Vector2(0, -4)
	post.add_child(pcs)
	add_child(post)


func _physics_process(delta: float) -> void:
	_t += delta
	var expired: Array[int] = []
	for id: int in _hit_cd:
		_hit_cd[id] = float(_hit_cd[id]) - delta
		if float(_hit_cd[id]) <= 0.0:
			expired.append(id)
	for id: int in expired:
		_hit_cd.erase(id)

	for b: Node2D in get_overlapping_bodies():
		var id: int = b.get_instance_id()
		if _hit_cd.has(id):
			continue
		if b is Player:
			var p: Player = b as Player
			if not p.is_dead:
				_hit_cd[id] = hit_cooldown
				p.take_damage(player_damage, global_position, true)
		elif b is Enemy:
			var e: Enemy = b as Enemy
			if e.is_alive():
				_hit_cd[id] = hit_cooldown
				var push: Vector2 = (e.global_position - global_position).normalized() * 110.0
				e.take_skill_damage(enemy_damage, push, "trap", self)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-7, -3, 14, 5), Color(0, 0, 0, 0.35))
	var f: int = int(floor(_t * FPS)) % FRAME_COUNT
	var src: Rect2 = Rect2(0.0, float(f * FRAME_H), float(FRAME_W), float(FRAME_H))
	draw_texture_rect_region(BLADE_TEX, Rect2(-24.0, -34.0, 48.0, 48.0), src)
