class_name FloorTrap
extends Area2D
## Zindan 1 zemin kazık tuzağı (Assets/Tiles/trap_animation.png: 208x496, 5 kare, 96px dikey adım).
## Üstüne basılınca kısa bir uyarı (telegraph) ardından kazıklar yukarı fırlar;
## hem oyuncuya hem de üstüne çekilen Hollow düşmanlarına hasar verir!

enum State { IDLE, ARMED, ACTIVE, COOLDOWN }

const TRAP_TEX: Texture2D = preload("res://Assets/Tiles/trap_animation.png")
const FRAME_STRIDE_Y: int = 96
const CELL_X: int = 96
const CROP_W: int = 16
const CROP_H: int = 24

@export var arm_time: float = 0.44
@export var active_time: float = 0.7
@export var cooldown_time: float = 1.65
@export var player_damage: int = 1
@export var enemy_damage: int = 2

var state: State = State.IDLE
var _timer: float = 0.0
var _hit_ids: Dictionary = {}


func _ready() -> void:
	add_to_group("floor_trap")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = -3
	collision_layer = 0
	collision_mask = 6   # Layer 2 (Player) + Layer 4 (Enemy)

	var cs: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(14, 14)
	cs.shape = rect
	add_child(cs)


func _physics_process(delta: float) -> void:
	match state:
		State.IDLE:
			if _has_valid_trigger_body():
				state = State.ARMED
				_timer = arm_time
				queue_redraw()
		State.ARMED:
			_timer -= delta
			if _timer <= 0.0:
				state = State.ACTIVE
				_timer = active_time
				_hit_ids.clear()
				_damage_overlapping()
			queue_redraw()
		State.ACTIVE:
			_timer -= delta
			_damage_overlapping()
			if _timer <= 0.0:
				state = State.COOLDOWN
				_timer = cooldown_time
			queue_redraw()
		State.COOLDOWN:
			_timer -= delta
			if _timer <= 0.0:
				state = State.IDLE
				queue_redraw()


func _has_valid_trigger_body() -> bool:
	for b: Node2D in get_overlapping_bodies():
		if b is Player:
			var p: Player = b as Player
			if not p.is_dead and not p.is_soul_orb:
				return true
		if b is Enemy and (b as Enemy).is_alive():
			return true
	return false


func _damage_overlapping() -> void:
	for b: Node2D in get_overlapping_bodies():
		var id: int = b.get_instance_id()
		if _hit_ids.has(id):
			continue
		if b is Player:
			var p: Player = b as Player
			if not p.is_dead and not p.is_soul_orb:
				_hit_ids[id] = true
				p.take_damage(player_damage, global_position, true)
		elif b is Enemy:
			var e: Enemy = b as Enemy
			if e.is_alive():
				_hit_ids[id] = true
				e.take_skill_damage(enemy_damage, Vector2.ZERO, "trap", self)


func _current_frame() -> int:
	match state:
		State.IDLE, State.COOLDOWN:
			return 0
		State.ARMED:
			return 1
		State.ACTIVE:
			var progress: float = 1.0 - clampf(_timer / maxf(active_time, 0.01), 0.0, 1.0)
			if progress < 0.2:
				return 2
			if progress < 0.7:
				return 4
			return 3
	return 0


func _draw() -> void:
	var f: int = _current_frame()
	var y_bottom: float = float((f + 1) * FRAME_STRIDE_Y)
	var src: Rect2 = Rect2(float(CELL_X), y_bottom - float(CROP_H), float(CROP_W), float(CROP_H))
	draw_texture_rect_region(TRAP_TEX, Rect2(-8.0, -16.0, float(CROP_W), float(CROP_H)), src)
	if state == State.ARMED:
		draw_rect(Rect2(-8.0, -8.0, 16.0, 16.0), Color(0.85, 0.95, 1.0, 0.35), false, 1.0)
