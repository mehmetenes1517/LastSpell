class_name Player
extends CharacterBody2D
## İki ruh, tek beden: Büyücü <-> Savaşçı.
## Görseller: MageSprite / WarriorSprite (AnimatedSprite2D), forma göre biri görünür.

enum Form { WIZARD, WARRIOR }

signal form_changed(form: Form)
signal darkness_changed(value: float, max_value: float)
signal possession_changed(is_possessed: bool)
signal interacted(target: Node)
signal respawned()
signal checkpoint_set(position: Vector2)
signal health_changed(health: int, max_health: int)
signal damaged(amount: int)
signal died()

const SPELL_SCENE: PackedScene = preload("res://scenes/spell.tscn")

@export_group("Can")
@export var max_health: int = 6
@export var invulnerable_time: float = 0.8    ## hasar sonrası dokunulmazlık
@export var hurt_knockback: float = 170.0
@export var death_delay: float = 1.4         ## ölüm animasyonu -> yeniden doğma

@export_group("Büyücü")
@export var wizard_speed: float = 55.0
@export var spell_cooldown: float = 0.6

@export_group("Savaşçı")
@export var warrior_speed: float = 115.0
@export var melee_cooldown: float = 0.35
@export var melee_active_time: float = 0.12
@export var melee_reach: float = 14.0

@export_group("Vuruş Hissi (kamera)")
## Not: sarsıntı trauma^2 ile ölçeklenir (0.5 -> %25, 0.7 -> %49 şiddet)
@export var melee_hit_trauma: float = 0.65    ## kırılan obje / boss
@export var melee_hit_kick: float = 260.0
@export var melee_hitstop: float = 0.06
@export var melee_wall_trauma: float = 0.38   ## duvar / kırılmaz blok
@export var melee_wall_kick: float = 130.0
@export var melee_miss_kick: float = 35.0     ## boşa savurma (sarsıntı yok)

@export_group("Karanlık Barı")
@export var darkness_max: float = 100.0
@export var darkness_fill_rate: float = 14.0   ## savaşçıyken saniyede
@export var darkness_drain_rate: float = 9.0   ## büyücüyken saniyede
@export var possession_duration: float = 3.0   ## kontrol kaybı süresi
@export var darkness_after_possession: float = 50.0

var form: Form = Form.WIZARD
var facing: Vector2 = Vector2.DOWN
var darkness: float = 0.0
var is_possessed: bool = false
var health: int = 0
var is_dead: bool = false

var _invuln_timer: float = 0.0
var _knockback: Vector2 = Vector2.ZERO

var _attack_timer: float = 0.0
var _possession_timer: float = 0.0
var _possessed_dir: Vector2 = Vector2.ZERO
var _possessed_dir_timer: float = 0.0
var _attack_flash: float = 0.0

## Ölünce / R'ye basınca dönülecek nokta (başlangıç odası veya son bonfire)
var respawn_point: Vector2 = Vector2.ZERO

@onready var melee_hitbox: Area2D = $MeleeHitbox
@onready var melee_shape: CollisionShape2D = $MeleeHitbox/CollisionShape2D
@onready var interact_area: Area2D = $InteractArea
@onready var mage_sprite: AnimatedSprite2D = $MageSprite
@onready var warrior_sprite: AnimatedSprite2D = $WarriorSprite

## Sprite sheet'lerde karakter her satırda hücrenin tam ortasında değil; yöne göre düzeltme
const MAGE_X_OFFSET: Dictionary = {"down": 3.0, "up": -1.0, "left": 1.0, "right": 0.0}
const WARRIOR_X_OFFSET: Dictionary = {"down": 1.0, "up": 1.0, "left": -1.0, "right": 2.0}
## Saldırı/büyü animasyonu oynarken yürüme/bekleme animasyonu araya girmesin
var _is_casting: bool = false
var _is_attacking: bool = false


func _ready() -> void:
	melee_shape.disabled = true
	respawn_point = global_position
	mage_sprite.animation_finished.connect(_on_mage_animation_finished)
	warrior_sprite.animation_finished.connect(_on_warrior_animation_finished)
	_update_facing_nodes()
	health = max_health
	add_to_group("player")
	form_changed.emit(form)
	darkness_changed.emit(darkness, darkness_max)
	health_changed.emit(health, max_health)


func _physics_process(delta: float) -> void:
	_attack_timer = maxf(_attack_timer - delta, 0.0)
	_attack_flash = maxf(_attack_flash - delta, 0.0)
	_invuln_timer = maxf(_invuln_timer - delta, 0.0)

	if is_dead:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	if is_possessed:
		_process_possession(delta)
	else:
		_process_input()

	# Geri savrulma: girdinin üstüne eklenir, hızla söner
	velocity += _knockback
	_knockback = _knockback.lerp(Vector2.ZERO, 1.0 - exp(-12.0 * delta))

	_process_darkness(delta)
	move_and_slide()
	_update_sprites()
	# Dokunulmazlıkta yanıp sönme
	modulate.a = 0.35 if _invuln_timer > 0.0 and int(_invuln_timer * 20.0) % 2 == 0 else 1.0
	queue_redraw()


## Düşmanlar çağırır. from_pos: vuranın konumu (geri savrulma yönü için)
func take_damage(amount: int, from_pos: Vector2) -> void:
	if is_dead or _invuln_timer > 0.0:
		return
	health = maxi(health - amount, 0)
	_invuln_timer = invulnerable_time
	var dir: Vector2 = (global_position - from_pos).normalized()
	if dir == Vector2.ZERO:
		dir = -facing
	_knockback = dir * hurt_knockback
	health_changed.emit(health, max_health)
	damaged.emit(amount)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.55)
		cam.kick(dir, 140.0)
		cam.hitstop(0.05)
	if health <= 0:
		_die()


func heal_full() -> void:
	health = max_health
	health_changed.emit(health, max_health)


func _die() -> void:
	is_dead = true
	_knockback = Vector2.ZERO
	if is_possessed:
		is_possessed = false
		possession_changed.emit(false)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.sustained_trauma = 0.0
		cam.add_trauma(0.8)
	var sprite: AnimatedSprite2D = mage_sprite if form == Form.WIZARD else warrior_sprite
	sprite.modulate = Color.WHITE
	sprite.play("death")
	modulate.a = 1.0
	died.emit()
	await get_tree().create_timer(death_delay, false).timeout
	if is_dead:
		respawn()


func _facing_name() -> String:
	if facing == Vector2.UP:
		return "up"
	if facing == Vector2.LEFT:
		return "left"
	if facing == Vector2.RIGHT:
		return "right"
	return "down"


func _update_sprites() -> void:
	var dir_name: String = _facing_name()
	var moving: bool = velocity.length() > 1.0
	var is_wizard: bool = form == Form.WIZARD
	mage_sprite.visible = is_wizard
	warrior_sprite.visible = not is_wizard

	if is_wizard:
		_is_attacking = false
		mage_sprite.offset.x = MAGE_X_OFFSET[dir_name]
		if not _is_casting:
			_play_if_changed(mage_sprite, ("walk_" if moving else "idle_") + dir_name)
	else:
		_is_casting = false
		warrior_sprite.offset.x = WARRIOR_X_OFFSET[dir_name]
		# Karanlık ruh kontrolündeyken kırmızımsı titreme
		if is_possessed:
			var pulse: bool = int(Time.get_ticks_msec() * 0.01) % 2 == 0
			warrior_sprite.modulate = Color(1.6, 0.6, 0.6) if pulse else Color(0.7, 0.4, 0.45)
		else:
			warrior_sprite.modulate = Color.WHITE
		if not _is_attacking:
			_play_if_changed(warrior_sprite, ("walk_" if moving else "idle_") + dir_name)


func _play_if_changed(sprite: AnimatedSprite2D, anim: String) -> void:
	if sprite.animation != anim or not sprite.is_playing():
		sprite.play(anim)


func _on_mage_animation_finished() -> void:
	if String(mage_sprite.animation).begins_with("cast_"):
		_is_casting = false


func _on_warrior_animation_finished() -> void:
	if String(warrior_sprite.animation).begins_with("attack_"):
		_is_attacking = false


func _process_input() -> void:
	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = input_dir * _current_speed()
	if input_dir != Vector2.ZERO:
		_set_facing(input_dir)

	if Input.is_action_just_pressed("switch_form"):
		switch_form()
	if Input.is_action_just_pressed("attack"):
		attack()
	if Input.is_action_just_pressed("interact"):
		interact()
	if Input.is_action_just_pressed("respawn"):
		respawn()


func _process_possession(delta: float) -> void:
	# Karanlık ruh kontrolde: rastgele yönlere hızla koşar ve saldırır.
	_possession_timer -= delta
	_possessed_dir_timer -= delta
	if _possessed_dir_timer <= 0.0:
		var dirs: Array[Vector2] = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]
		_possessed_dir = dirs.pick_random()
		_possessed_dir_timer = randf_range(0.3, 0.7)
		_set_facing(_possessed_dir)
		attack()
	velocity = _possessed_dir * warrior_speed
	if _possession_timer <= 0.0:
		_end_possession()


func _process_darkness(delta: float) -> void:
	if is_possessed:
		return
	var prev: float = darkness
	if form == Form.WARRIOR:
		darkness = minf(darkness + darkness_fill_rate * delta, darkness_max)
	else:
		darkness = maxf(darkness - darkness_drain_rate * delta, 0.0)
	if darkness != prev:
		darkness_changed.emit(darkness, darkness_max)
	if darkness >= darkness_max:
		_start_possession()


func _current_speed() -> float:
	return warrior_speed if form == Form.WARRIOR else wizard_speed


## 4 yönlü bakış: baskın eksene göre.
func _set_facing(dir: Vector2) -> void:
	var new_facing: Vector2
	if absf(dir.x) > absf(dir.y):
		new_facing = Vector2(signf(dir.x), 0.0)
	else:
		new_facing = Vector2(0.0, signf(dir.y))
	if new_facing != facing:
		facing = new_facing
		_update_facing_nodes()


func _update_facing_nodes() -> void:
	# Gövde merkezi ayakların ~8px üstünde
	var center: Vector2 = Vector2(0, -8)
	melee_hitbox.position = center + facing * melee_reach
	interact_area.position = center + facing * 12.0


func switch_form() -> void:
	if is_possessed:
		return
	form = Form.WARRIOR if form == Form.WIZARD else Form.WIZARD
	_attack_timer = 0.0
	form_changed.emit(form)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		# Savaşçıya geçiş daha sert, büyücüye dönüş daha hafif
		cam.add_trauma(0.25 if form == Form.WARRIOR else 0.15)
		cam.kick(Vector2.DOWN, 60.0)


func attack() -> void:
	if _attack_timer > 0.0:
		return
	if form == Form.WARRIOR:
		_attack_timer = melee_cooldown
		_do_melee()
	else:
		_attack_timer = spell_cooldown
		_cast_spell()


func _do_melee() -> void:
	_attack_flash = melee_active_time
	_is_attacking = true
	warrior_sprite.play("attack_" + _facing_name())
	warrior_sprite.frame = 0
	# Anlık fizik sorgusu: vuruş aynı karede çözülür
	var query: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	query.shape = melee_shape.shape
	query.transform = melee_shape.global_transform
	query.collision_mask = melee_hitbox.collision_mask
	query.exclude = [get_rid()]
	var results: Array[Dictionary] = get_world_2d().direct_space_state.intersect_shape(query, 16)
	# 0 = boşa, 1 = duvar/kırılmaz, 2 = gerçek hedef (kırılan obje / boss)
	var impact: int = 0
	for hit: Dictionary in results:
		var body: Object = hit.get("collider")
		if body == null:
			continue
		if body.has_method("hit_by_melee"):
			body.hit_by_melee(self)
			var n: Node = body as Node
			var real_target: bool = n.is_queued_for_deletion() or body is BossPlaceholder or n.is_in_group("enemy")
			impact = maxi(impact, 2 if real_target else 1)
		else:
			impact = maxi(impact, 1)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam == null:
		return
	match impact:
		2:
			cam.add_trauma(melee_hit_trauma)
			cam.kick(facing, melee_hit_kick)
			cam.hitstop(melee_hitstop)
		1:
			cam.add_trauma(melee_wall_trauma)
			cam.kick(facing, melee_wall_kick)
		_:
			cam.kick(facing, melee_miss_kick)


func _cast_spell() -> void:
	_attack_flash = 0.1
	_is_casting = true
	mage_sprite.play("cast_" + _facing_name())
	var spell: Spell = SPELL_SCENE.instantiate() as Spell
	spell.direction = facing
	spell.global_position = global_position + Vector2(0, -14) + facing * 10.0
	get_parent().add_child(spell)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		# Büyü geri tepmesi: kamera ters yöne hafifçe itilir
		cam.add_trauma(0.15)
		cam.kick(-facing, 90.0)


func interact() -> void:
	# Anlık fizik sorgusu (teleport/yeniden doğma sonrası da güvenilir)
	var ishape: CollisionShape2D = interact_area.get_node("CollisionShape2D") as CollisionShape2D
	var query: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	query.shape = ishape.shape
	query.transform = ishape.global_transform
	query.collision_mask = interact_area.collision_mask
	query.collide_with_areas = true
	query.exclude = [get_rid()]
	var targets: Array[Node] = []
	for hit: Dictionary in get_world_2d().direct_space_state.intersect_shape(query, 8):
		var node: Node = hit.get("collider") as Node
		if node != null:
			targets.append(node)
	for t: Node in targets:
		if t != self and t.has_method("interact"):
			t.interact(self)
			interacted.emit(t)
			return


## Bonfire'da dinlenince çağrılır.
func set_checkpoint(pos: Vector2) -> void:
	respawn_point = pos
	darkness = 0.0
	darkness_changed.emit(darkness, darkness_max)
	heal_full()
	checkpoint_set.emit(pos)


## Son checkpoint'te yeniden doğ (ölünce de çağrılır).
func respawn() -> void:
	is_dead = false
	_invuln_timer = 0.0
	_knockback = Vector2.ZERO
	modulate.a = 1.0
	_is_casting = false
	_is_attacking = false
	heal_full()
	if is_possessed:
		is_possessed = false
		possession_changed.emit(false)
	global_position = respawn_point
	velocity = Vector2.ZERO
	darkness = 0.0
	form = Form.WIZARD
	facing = Vector2.DOWN
	_update_facing_nodes()
	form_changed.emit(form)
	darkness_changed.emit(darkness, darkness_max)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.sustained_trauma = 0.0
	# Işınlanma: ara kare yumuşatması eski konumdan kaydırmasın
	reset_physics_interpolation()
	if cam != null:
		cam.snap_to_target()
	respawned.emit()


func _start_possession() -> void:
	is_possessed = true
	_possession_timer = possession_duration
	_possessed_dir_timer = 0.0
	if form != Form.WARRIOR:
		form = Form.WARRIOR
		form_changed.emit(form)
	possession_changed.emit(true)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.9)
		cam.sustained_trauma = 0.35
		cam.hitstop(0.15, 0.1)


func _end_possession() -> void:
	is_possessed = false
	darkness = darkness_after_possession
	form = Form.WIZARD
	velocity = Vector2.ZERO
	form_changed.emit(form)
	darkness_changed.emit(darkness, darkness_max)
	possession_changed.emit(false)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.sustained_trauma = 0.0
		cam.add_trauma(0.4)


# --- Gölge (sprite'lar AnimatedSprite2D ile çiziliyor) ---
func _draw() -> void:
	draw_rect(Rect2(-6, -2, 12, 4), Color(0, 0, 0, 0.25))
