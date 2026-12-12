class_name PaleEnemy
extends CharacterBody2D
## "Pale" — süzülen soluk hayalet.
## Oyuncuyu görünce yaklaşır, kısa bir hazırlıktan (telegraph) sonra üstüne atılır.
## Durumlar: IDLE -> CHASE -> WINDUP -> LUNGE -> RECOVER -> CHASE ...  (+ HURT, DEAD)

signal died(enemy: PaleEnemy)

enum State { IDLE, CHASE, WINDUP, LUNGE, RECOVER, HURT, DEAD }

@export_group("Can")
@export var max_health: int = 4
@export var melee_damage_taken: int = 2      ## savaşçı vuruşu
@export var spell_damage_taken: int = 1      ## büyü
@export var knockback_from_melee: float = 190.0
@export var knockback_from_spell: float = 110.0

@export_group("Hareket")
@export var move_speed: float = 38.0          ## büyücüden (55) yavaş: kaçılabilir
@export var aggro_radius: float = 120.0
@export var leash_radius: float = 260.0       ## evinden bu kadar uzaklaşınca geri döner

@export_group("Saldırı")
@export var attack_range: float = 30.0        ## bu mesafede atılmaya hazırlanır
@export var windup_time: float = 0.45
@export var lunge_speed: float = 175.0
@export var lunge_time: float = 0.2
@export var recover_time: float = 0.7
@export var contact_damage: int = 1
@export var hit_radius: float = 11.0

var state: State = State.IDLE
var health: int = 0
var home: Vector2 = Vector2.ZERO

var _target: Player
var _state_timer: float = 0.0
var _lunge_dir: Vector2 = Vector2.ZERO
var _lunge_hit_done: bool = false
var _knockback: Vector2 = Vector2.ZERO
var _flash: float = 0.0
var _bob_t: float = 0.0
var _facing: String = "down"

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	add_to_group("enemy")
	health = max_health
	home = global_position
	_bob_t = randf() * TAU
	sprite.play("walk_down")
	sprite.animation_finished.connect(_on_animation_finished)
	# Oyuncu yeniden doğunca (ölüm / bonfire) hayatta kalan düşmanlar sıfırlanır
	await get_tree().process_frame
	_target = get_tree().get_first_node_in_group("player") as Player
	if _target != null:
		_target.respawned.connect(_reset)


func _physics_process(delta: float) -> void:
	_state_timer -= delta
	_flash = maxf(_flash - delta, 0.0)
	_bob_t += delta * 3.0

	if state == State.DEAD:
		return

	var to_player: Vector2 = Vector2.ZERO
	var dist: float = INF
	var target_ok: bool = _target != null and is_instance_valid(_target) and not _target.is_dead
	if target_ok:
		to_player = _target.global_position - global_position
		dist = to_player.length()

	match state:
		State.IDLE:
			velocity = (home - global_position).limit_length(move_speed * 0.6) if global_position.distance_to(home) > 4.0 else Vector2.ZERO
			if target_ok and dist < aggro_radius and _can_see(_target.global_position):
				_set_state(State.CHASE)
		State.CHASE:
			if not target_ok or global_position.distance_to(home) > leash_radius or dist > aggro_radius * 1.6:
				_set_state(State.IDLE)
			elif dist < attack_range:
				_set_state(State.WINDUP, windup_time)
			else:
				velocity = to_player.normalized() * move_speed
				_face(to_player)
		State.WINDUP:
			# Geri çekilip titreyerek hazırlan (oyuncuya kaçma şansı)
			velocity = -to_player.normalized() * 8.0 if target_ok else Vector2.ZERO
			if target_ok:
				_face(to_player)
			if _state_timer <= 0.0:
				_lunge_dir = to_player.normalized() if target_ok else Vector2.DOWN
				_lunge_hit_done = false
				_set_state(State.LUNGE, lunge_time)
		State.LUNGE:
			velocity = _lunge_dir * lunge_speed
			if target_ok and not _lunge_hit_done and dist < hit_radius + 6.0:
				_lunge_hit_done = true
				_target.take_damage(contact_damage, global_position)
			if _state_timer <= 0.0:
				_set_state(State.RECOVER, recover_time)
		State.RECOVER:
			velocity = velocity.lerp(Vector2.ZERO, 1.0 - exp(-8.0 * delta))
			if _state_timer <= 0.0:
				_set_state(State.CHASE)
		State.HURT:
			velocity = Vector2.ZERO
			if _state_timer <= 0.0:
				_set_state(State.CHASE)

	velocity += _knockback
	_knockback = _knockback.lerp(Vector2.ZERO, 1.0 - exp(-10.0 * delta))
	move_and_slide()
	_update_visuals()


func _set_state(s: State, duration: float = 0.0) -> void:
	state = s
	_state_timer = duration


func _face(dir: Vector2) -> void:
	if absf(dir.x) > absf(dir.y):
		_facing = "right" if dir.x > 0.0 else "left"
	else:
		_facing = "down" if dir.y > 0.0 else "up"


## Duvarların arkasındaki oyuncuyu görmesin
func _can_see(point: Vector2) -> bool:
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
		global_position + Vector2(0, -6), point + Vector2(0, -6), 1, [get_rid()])
	var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(q)
	return hit.is_empty()


func _update_visuals() -> void:
	var anim: String = "walk_" + _facing
	if sprite.animation != anim:
		sprite.play(anim)
	# Süzülme
	sprite.position.y = sin(_bob_t) * 1.5 - 2.0
	sprite.position.x = 0.0
	sprite.speed_scale = 1.0
	if state == State.WINDUP:
		# Hazırlık: titreme + kızarma (telegraph)
		sprite.position.x = randf_range(-1.0, 1.0)
		sprite.speed_scale = 2.5
		sprite.modulate = Color(1.5, 0.75, 0.75)
	elif _flash > 0.0:
		sprite.modulate = Color(3.0, 3.0, 3.0)
	elif state == State.LUNGE:
		sprite.modulate = Color(1.3, 1.0, 1.0)
	else:
		sprite.modulate = Color.WHITE
	queue_redraw()


# ---------- Hasar ----------

func hit_by_melee(attacker: Node) -> void:
	var from: Vector2 = (attacker as Node2D).global_position if attacker is Node2D else global_position
	_take_damage(melee_damage_taken, (global_position - from).normalized() * knockback_from_melee)


func hit_by_spell(spell: Node) -> void:
	var dir: Vector2 = (spell as Spell).direction if spell is Spell else Vector2.ZERO
	_take_damage(spell_damage_taken, dir * knockback_from_spell)


func _take_damage(amount: int, knockback: Vector2) -> void:
	if state == State.DEAD:
		return
	health -= amount
	_flash = 0.1
	_knockback = knockback
	if health <= 0:
		_die()
	else:
		# Vurulunca saldırısı bölünür
		_set_state(State.HURT, 0.25)


func _die() -> void:
	_set_state(State.DEAD)
	velocity = Vector2.ZERO
	collision_layer = 0
	collision_mask = 0
	sprite.modulate = Color.WHITE
	sprite.position = Vector2(0, -2)
	sprite.play("death")
	died.emit(self)


func _on_animation_finished() -> void:
	if sprite.animation == "death":
		queue_free()


func _reset() -> void:
	if state == State.DEAD:
		return
	health = max_health
	_knockback = Vector2.ZERO
	velocity = Vector2.ZERO
	global_position = home
	reset_physics_interpolation()
	_set_state(State.IDLE)


func _draw() -> void:
	if state == State.DEAD:
		return
	# Süzüldüğü için gölge sprite'tan bağımsız
	var s: float = 1.0 - sin(_bob_t) * 0.08
	draw_rect(Rect2(-6 * s, -2, 12 * s, 4), Color(0, 0, 0, 0.22))
	# Can barı (hasar aldıysa)
	if health < max_health:
		var ratio: float = float(health) / float(max_health)
		draw_rect(Rect2(-8, -30, 16, 2), Color(0.1, 0.1, 0.1, 0.8))
		draw_rect(Rect2(-8, -30, 16 * ratio, 2), Color(0.85, 0.85, 0.95))
