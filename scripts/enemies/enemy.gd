class_name Enemy
extends CharacterBody2D
## Tüm "soluk" düşmanların ortak tabanı: can, hasar alma, geri itilme, ölüm animasyonu,
## yön animasyonu, oyuncu bulma, görüş kontrolü, gölge ve can barı.
## Alt sınıflar _enemy_process() içinde kendi davranışlarını yazar.
## Sahne yapısı: CharacterBody2D (layer 4) > CollisionShape2D + AnimatedSprite2D

signal damaged(enemy: Enemy, amount: int, source: String)
signal died(enemy: Enemy)

@export_group("Can")
@export var max_health: int = 4
@export var melee_damage_taken: int = 1      ## Overn'in zincirsiz temel vuruşu (1 -> Overdrive 2 -> Zincir 3..5!)
@export var spell_damage_taken: int = 1      ## büyücünün büyüsü
@export var knockback_from_melee: float = 170.0
@export var knockback_from_spell: float = 100.0

@export_group("Ganimet")
@export var shard_drop_min: int = 1
@export var shard_drop_max: int = 2
@export var soul_drop_chance: float = 0.7

@export_group("Hareket")
@export var move_speed: float = 40.0
@export var aggro_radius: float = 130.0
@export var leash_radius: float = 280.0       ## evinden bu kadar uzaklaşınca vazgeçer
@export var hovers: bool = true               ## süzülen düşmanlar hafifçe aşağı yukarı salınır

@export_group("Görünüm")
@export var health_bar_y: float = -30.0
@export var shadow_width: float = 12.0
@export var sfx_pitch: float = 1.0
@export var use_default_sfx: bool = true

const DEFAULT_SFX_HIT: AudioStream = preload("res://Assets/Animations/SUP_Hit_HollowThud.wav")
const DEFAULT_SFX_DEATH: AudioStream = preload("res://Assets/Animations/SUP_Dissolve_IntoMist.wav")

var health: int = 0
var home: Vector2 = Vector2.ZERO
var dead: bool = false
var facing_name: String = "down"
var facing_vec: Vector2 = Vector2.DOWN

var _target: Player
var _knockback: Vector2 = Vector2.ZERO
var _applied_knockback: Vector2 = Vector2.ZERO
var _flash: float = 0.0
var _bob_t: float = 0.0
var _jitter: float = 0.0          ## >0 iken sprite titrer
var _avoid_dir: Vector2 = Vector2.ZERO
var _avoid_timer: float = 0.0
var _avoid_side: float = 1.0
var _spawn_grace: float = 0.0
var _grabbed_by: Node2D = null
var _thrown_vel: Vector2 = Vector2.ZERO
var _thrown_time: float = 0.0
var _thrown_by: Node = null
var _thrown_total: float = 0.7
var _throw_lift: float = 0.0
var _saved_mask: int = -1

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var base_sprite_offset: Vector2 = sprite.offset


func _ready() -> void:
	add_to_group("enemy")
	health = max_health
	home = global_position
	_bob_t = randf() * TAU
	sprite.animation_finished.connect(_on_sprite_animation_finished)
	_enemy_ready()
	await get_tree().process_frame
	_target = get_tree().get_first_node_in_group("player") as Player
	if _target != null:
		_target.respawned.connect(_reset)


func _physics_process(delta: float) -> void:
	_flash = maxf(_flash - delta, 0.0)
	_bob_t += delta * 3.0
	if dead:
		queue_redraw()
		return
	# Önceki karede eklenen savrulmayı çıkar: yoksa yavaşça sönen hızlara (sersemleme,
	# toparlanma) her karede yeniden eklenip düşman olması gerekenden çok uzağa fırlıyordu.
	velocity -= _applied_knockback
	if _grabbed_by != null:
		if not is_instance_valid(_grabbed_by):
			_grabbed_by = null
		else:
			velocity = Vector2.ZERO
			_knockback = Vector2.ZERO
			_applied_knockback = Vector2.ZERO
			_jitter = 1.1
			_update_visuals()
			queue_redraw()
			return
	if _thrown_time > 0.0:
		_process_thrown(delta)
		_update_visuals()
		queue_redraw()
		return
	if _spawn_grace > 0.0:
		_spawn_grace = maxf(_spawn_grace - delta, 0.0)
		velocity = Vector2.ZERO
		move_and_slide()
		_update_visuals()
		queue_redraw()
		return

	_enemy_process(delta)
	_apply_corner_avoidance(delta)
	velocity += _knockback
	_applied_knockback = _knockback
	_knockback = _knockback.lerp(Vector2.ZERO, 1.0 - exp(-10.0 * delta))
	move_and_slide()
	_update_visuals()
	queue_redraw()


# ---------- Alt sınıfların ezeceği fonksiyonlar ----------

func _enemy_ready() -> void:
	pass


func _enemy_process(_delta: float) -> void:
	pass


## Yürüme dışı bir animasyon oynatılacaksa adını döndür ("" = walk_<yön>)
func _custom_animation() -> String:
	return ""


## Hasar geldiğinde son sözü söyler. -1 döndürürse hasar tamamen yok sayılır.
## source: "melee" / "spell", hit_dir: vuruşun düşmana geliş yönü (vurandan düşmana)
func _filter_damage(amount: int, _source: String, _hit_dir: Vector2, _attacker: Node) -> int:
	return amount


func _on_hurt() -> void:
	pass


func _on_death() -> void:
	pass


func _on_reset() -> void:
	pass


func _on_animation_finished(_anim: String) -> void:
	pass


func _sprite_modulate() -> Color:
	return Color.WHITE


# ---------- Yardımcılar ----------

func is_alive() -> bool:
	return not dead and health > 0


func is_grabbed_or_thrown() -> bool:
	return _grabbed_by != null or _thrown_time > 0.0


func set_grabbed(holder: Node2D) -> void:
	_grabbed_by = holder
	if holder != null:
		_thrown_time = 0.0
		_thrown_vel = Vector2.ZERO
		velocity = Vector2.ZERO
		_knockback = Vector2.ZERO
		_applied_knockback = Vector2.ZERO
		z_index = 14
	else:
		z_index = 0
		_jitter = 0.0


func launch_thrown(vel: Vector2, thrower: Node = null, duration: float = 0.72) -> void:
	_grabbed_by = null
	_thrown_vel = vel
	_thrown_by = thrower
	_thrown_time = duration
	_thrown_total = maxf(duration, 0.05)
	# Only collide with walls/pillars (layer 1) while flying, never with the boss or other Hollows
	if _saved_mask < 0:
		_saved_mask = collision_mask
	collision_mask = 1
	_knockback = Vector2.ZERO
	_applied_knockback = Vector2.ZERO
	z_index = 12


func _process_thrown(delta: float) -> void:
	_thrown_time = maxf(_thrown_time - delta, 0.0)
	_jitter = 0.4
	# Visible lob arc: rises then falls over the flight
	var prog: float = 1.0 - _thrown_time / _thrown_total
	_throw_lift = 8.0 + sin(prog * PI) * 16.0
	# Check hit against Player or Frozen Mage during flight
	if target_ok():
		var hit_player: bool = global_position.distance_to(_target.global_position) < 15.0
		var hit_body: bool = _target.has_frozen_mage() and global_position.distance_to(_target.get_frozen_mage_pos()) < 15.0
		if hit_player or hit_body:
			var impact_dmg: int = randi_range(2, 3)
			_target.take_damage(impact_dmg, global_position, not hit_body)
			if get_parent() != null:
				HitSparks.spawn(get_parent(), global_position + Vector2(0, -8), Color(1.0, 0.35, 0.38), 10)
			_end_thrown(Vector2.ZERO, true)
			return
	var col: KinematicCollision2D = move_and_collide(_thrown_vel * delta)
	if col != null:
		# Slammed into a wall or pillar! (Player dodged behind cover!)
		var normal: Vector2 = col.get_normal()
		if get_parent() != null:
			HitSparks.spawn(get_parent(), global_position + Vector2(0, -8), Color(0.95, 0.88, 0.72), 9)
			DamageNumber.spawn(get_parent(), global_position + Vector2(0, -18), "WALL SLAM!", Color(1.0, 0.85, 0.42), 8)
		Sfx.play_at(self, global_position, DEFAULT_SFX_HIT, -1.0, 0.06, 0.72)
		var cam: GameCamera = GameCamera.get_current(self)
		if cam != null:
			cam.add_trauma(0.32)
		_end_thrown(normal * 95.0, true)
		if not dead:
			take_skill_damage(2, normal * 85.0, "wall_slam", _thrown_by)
		return
	if _thrown_time <= 0.0:
		_end_thrown(Vector2.ZERO, false)


func _end_thrown(bounce: Vector2, triggered_impact: bool) -> void:
	_thrown_time = 0.0
	_thrown_vel = Vector2.ZERO
	_jitter = 0.0
	_throw_lift = 0.0
	z_index = 0
	if _saved_mask >= 0:
		collision_mask = _saved_mask
		_saved_mask = -1
	_knockback = bounce
	_spawn_grace = 0.45 if triggered_impact else 0.12
	if triggered_impact and has_method("_burst") and not dead:
		call("_burst")


## Ruh bağı (SoulTether) çizgisinin bağlanacağı gövde merkezi
func get_tether_anchor_pos() -> Vector2:
	return global_position + Vector2(0, -10)


## Yakında aktif bir Hollow Kabuğu (Ruh Kabuğu) varsa onu hedef seçer
func get_bait_target() -> Node2D:
	var best_bait: Node2D = null
	var best_dist: float = INF
	for n: Node in get_tree().get_nodes_in_group("hollow_bait"):
		var bait: Node2D = n as Node2D
		if bait == null or not is_instance_valid(bait):
			continue
		var d: float = global_position.distance_to(bait.global_position)
		var max_r: float = float(bait.get("taunt_radius")) if "taunt_radius" in bait else 145.0
		if d <= max_r and d < best_dist:
			best_dist = d
			best_bait = bait
	return best_bait


func target_ok() -> bool:
	return _target != null and is_instance_valid(_target) and not _target.is_dead


func to_target() -> Vector2:
	if not target_ok():
		return Vector2.ZERO
	var bait: Node2D = get_bait_target()
	if bait != null:
		return bait.global_position - global_position
	return _target.global_position - global_position


func face(dir: Vector2) -> void:
	if dir == Vector2.ZERO:
		return
	if absf(dir.x) > absf(dir.y):
		facing_name = "right" if dir.x > 0.0 else "left"
		facing_vec = Vector2(signf(dir.x), 0.0)
	else:
		facing_name = "down" if dir.y > 0.0 else "up"
		facing_vec = Vector2(0.0, signf(dir.y))


func is_in_same_room_as(point: Vector2) -> bool:
	var tree: SceneTree = get_tree()
	if tree == null:
		return true
	var d: Dungeon = tree.get_first_node_in_group("dungeon") as Dungeon
	if d == null:
		return true
	return d.world_to_cell(global_position) == d.world_to_cell(point)


## Duvarların arkasındakini ve başka odadaki oyuncuyu görmesin
func can_see(point: Vector2) -> bool:
	if not is_in_same_room_as(point):
		return false
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
		global_position + Vector2(0, -6), point + Vector2(0, -6), 1, [get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(q).is_empty()


## Köşelere / sütunlara takılmamak için 3 ön ışın + açık açı seçimi (tüm düşmanlar için OOP)
func _apply_corner_avoidance(delta: float) -> void:
	var speed: float = velocity.length()
	if speed < 5.0:
		_avoid_timer = 0.0
		return
	var desired: Vector2 = velocity / speed
	var foot: Vector2 = global_position + Vector2(0, -3)
	var ortho: Vector2 = desired.orthogonal()
	var feel_dist: float = 15.0
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state

	var blocked: bool = is_on_wall()
	if not blocked:
		for lat: float in [-5.0, 0.0, 5.0]:
			var from_p: Vector2 = foot + ortho * lat
			var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
				from_p, from_p + desired * feel_dist, 1, [get_rid()])
			if not space.intersect_ray(q).is_empty():
				blocked = true
				break

	if blocked:
		var best_dir: Vector2 = desired
		var best_score: float = -INF
		for deg: float in [40.0, -40.0, 75.0, -75.0, 110.0, -110.0]:
			var cand: Vector2 = desired.rotated(deg_to_rad(deg))
			var clear: float = _ray_clearance(space, foot, cand, 24.0)
			# Açık mesafe + hedefe yakınlık + titremeyi önleyen taraf tutarlılığı
			var side_bonus: float = 3.0 if signf(deg) == _avoid_side else 0.0
			var score: float = clear + cand.dot(desired) * 10.0 + side_bonus
			if score > best_score:
				best_score = score
				best_dir = cand
		if best_dir != desired:
			_avoid_side = 1.0 if desired.cross(best_dir) >= 0.0 else -1.0
			_avoid_dir = best_dir
			_avoid_timer = 0.24

	if _avoid_timer > 0.0:
		_avoid_timer -= delta
		# Hedefe doğru ön tamamen açıldıysa erken bırak
		if not blocked and _ray_clearance(space, foot, desired, 18.0) >= 17.5:
			_avoid_timer = 0.0
		else:
			velocity = _avoid_dir * speed


func _ray_clearance(space: PhysicsDirectSpaceState2D, origin: Vector2, dir: Vector2, max_d: float) -> float:
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(origin, origin + dir * max_d, 1, [get_rid()])
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return max_d
	var hp: Vector2 = hit.get("position") as Vector2
	return origin.distance_to(hp)


func play_sfx(stream: AudioStream, volume_db: float = 0.0) -> void:
	Sfx.play_at(self, global_position, stream, volume_db)


## Oyuncu yeniden doğana kadar evine dönme kararı
func should_give_up(dist: float) -> bool:
	return not target_ok() or global_position.distance_to(home) > leash_radius or dist > aggro_radius * 1.8


func _update_visuals() -> void:
	var anim: String = _custom_animation()
	if anim == "":
		anim = "walk_" + facing_name
	if sprite.animation != anim:
		sprite.play(anim)
	var bob: float = sin(_bob_t) * 1.5 if hovers else 0.0
	var jitter: Vector2 = Vector2(randf_range(-_jitter, _jitter), randf_range(-_jitter, _jitter) * 0.5) if _jitter > 0.0 else Vector2.ZERO
	sprite.position = Vector2(0, bob - _throw_lift) + jitter
	sprite.modulate = Color(3.0, 3.0, 3.0) if _flash > 0.0 else _sprite_modulate()


# ---------- Hasar ----------

func hit_by_melee(attacker: Node) -> void:
	var from: Vector2 = (attacker as Node2D).global_position if attacker is Node2D else global_position
	var dir: Vector2 = (global_position - from).normalized()
	var bonus: int = attacker.get_overdrive_bonus_damage() if (attacker != null and attacker.has_method("get_overdrive_bonus_damage")) else 0
	var dmg: int = _filter_damage(melee_damage_taken + bonus, "melee", dir, attacker)
	if dmg < 0:
		return
	_take_damage(dmg, dir * knockback_from_melee, "melee", false)


func hit_by_spell(spell: Node) -> void:
	var dir: Vector2 = (spell as Spell).direction if spell is Spell else Vector2.ZERO
	var dmg: int = _filter_damage(spell_damage_taken, "spell", dir, spell)
	if dmg < 0:
		return
	_take_damage(dmg, dir * knockback_from_spell, "spell", false)


## BladeBound veya diğer aktif yetenekler için (kalkan/filtre kurallarına uyar)
func take_skill_damage(amount: int, knockback: Vector2, source: String = "skill", attacker: Node = null) -> bool:
	var dir: Vector2 = knockback.normalized()
	var dmg: int = _filter_damage(amount, source, dir, attacker)
	if dmg < 0:
		return false
	_take_damage(dmg, knockback, source, false)
	return true


## SoulTether üzerinden yansıtılan ortak ruh hasarı: kalkanı (StillWitness) DELİP GEÇER!
func take_mirrored_damage(amount: int, from_pos: Vector2) -> void:
	var dir: Vector2 = (global_position - from_pos).normalized()
	_take_damage(amount, dir * 80.0, "tether_mirror", true)


func _take_damage(amount: int, knockback: Vector2, source: String = "unknown", is_mirrored: bool = false) -> void:
	if dead or amount <= 0:
		return
	health -= amount
	_flash = 0.12
	_knockback = knockback
	_spawn_hit_feedback(amount, source, is_mirrored)
	if not is_mirrored:
		damaged.emit(self, amount, source)
	if health <= 0:
		_die()
	else:
		if use_default_sfx:
			Sfx.play_at(self, global_position, DEFAULT_SFX_HIT, -3.5, 0.08, sfx_pitch)
		_on_hurt()


func _spawn_hit_feedback(amount: int, source: String, is_mirrored: bool) -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	# Hasar çeşitliliği okunabilirliği: 1 (küçük çip) -> 2 (normal mavi) -> 3 (parlak camgöbeği) -> 4+ (büyük altın-camgöbeği!)
	var col: Color = Color(0.45, 0.68, 0.92) if amount <= 1 else Color(0.28, 0.78, 1.0)
	var spark_col: Color = Color(0.42, 0.8, 1.0)
	var txt: String = str(amount)
	var fsize: int = 9 if amount <= 1 else 11
	if amount >= 4:
		col = Color(1.0, 0.94, 0.52)
		spark_col = Color(1.0, 0.95, 0.65)
		txt = "%d!!" % amount
		fsize = 14
	elif is_mirrored or source == "tether_mirror" or source == "razor_chain":
		col = Color(0.55, 0.98, 1.0)
		spark_col = Color(0.5, 0.98, 1.0)
		if amount >= 3:
			txt = "%d!" % amount
			fsize = 13
	elif source == "blade_bound" or source == "reaper_whirl":
		col = Color(0.25, 0.92, 1.0)
		spark_col = Color(0.35, 0.9, 1.0)
		txt = "%d!" % amount
		fsize = 13
	elif amount >= 3:
		col = Color(0.45, 0.95, 1.0)
		txt = "%d!" % amount
		fsize = 12
	DamageNumber.spawn(parent, get_tether_anchor_pos(), txt, col, fsize)
	HitSparks.spawn(parent, get_tether_anchor_pos(), spark_col, 9 if amount >= 3 else (6 if amount == 2 else 3))


func _die() -> void:
	dead = true
	velocity = Vector2.ZERO
	collision_layer = 0
	collision_mask = 0
	_jitter = 0.0
	sprite.modulate = Color.WHITE
	sprite.position = Vector2.ZERO
	_drop_loot()
	if use_default_sfx:
		Sfx.play_at(self, global_position, DEFAULT_SFX_DEATH, -2.5, 0.06, sfx_pitch)
	_on_death()
	sprite.play("death")
	died.emit(self)


## OOP ganimet kancası: Normal Hollow'lar Parça + Ruh düşürür; Boss bunu override edip Çekirdek düşürür.
func _drop_loot() -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	var shards: int = randi_range(shard_drop_min, maxi(shard_drop_min, shard_drop_max))
	if shards > 0:
		HollowDrop.burst(parent, global_position + Vector2(0, -6), HollowDrop.Kind.HOLLOW_SHARD, shards, 1)
	if randf() <= soul_drop_chance:
		HollowDrop.burst(parent, global_position + Vector2(0, -6), HollowDrop.Kind.HOLLOW_SOUL, 1, 1)


func _on_sprite_animation_finished() -> void:
	if sprite.animation == "death":
		queue_free()
	else:
		_on_animation_finished(sprite.animation)


func _reset() -> void:
	if dead:
		return
	health = max_health
	_knockback = Vector2.ZERO
	_applied_knockback = Vector2.ZERO
	_grabbed_by = null
	_thrown_vel = Vector2.ZERO
	_thrown_time = 0.0
	_thrown_by = null
	_throw_lift = 0.0
	if _saved_mask >= 0:
		collision_mask = _saved_mask
		_saved_mask = -1
	z_index = 0
	velocity = Vector2.ZERO
	_jitter = 0.0
	global_position = home
	reset_physics_interpolation()
	_on_reset()


const ENEMY_HEART_PATH: String = "res://Assets/HUD/enemy_heart_16x8.png"
static var _heart_tex_checked: bool = false
static var _heart_tex: Texture2D = null


static func _get_enemy_heart_tex() -> Texture2D:
	if not _heart_tex_checked:
		_heart_tex_checked = true
		if ResourceLoader.exists(ENEMY_HEART_PATH):
			_heart_tex = load(ENEMY_HEART_PATH) as Texture2D
	return _heart_tex


func _draw() -> void:
	if dead:
		return
	var s: float = (1.0 - sin(_bob_t) * 0.08) if hovers else 1.0
	draw_rect(Rect2(-shadow_width * 0.5 * s, -2, shadow_width * s, 4), Color(0, 0, 0, 0.22))
	if max_health > 0 and health > 0 and max_health <= 12:
		_draw_heart_pips()


func _draw_heart_pips() -> void:
	var htex: Texture2D = _get_enemy_heart_tex()
	var step: float = 6.0 if max_health <= 6 else 5.0
	var total_w: float = float(max_health) * step - 1.0
	var x0: float = -total_w * 0.5
	var y0: float = health_bar_y - 4.0
	for i: int in max_health:
		var filled: bool = i < health
		var px: float = x0 + float(i) * step
		if htex != null:
			var col: Color = Color.WHITE if filled else Color(0.25, 0.25, 0.3, 0.55)
			if htex.get_width() >= 16:
				var src: Rect2 = Rect2(0.0 if filled else 8.0, 0.0, 8.0, 8.0)
				draw_texture_rect_region(htex, Rect2(px - 1.0, y0 - 1.0, 6.0, 6.0), src, Color.WHITE)
			else:
				draw_texture_rect(htex, Rect2(px - 1.0, y0 - 1.0, 6.0, 6.0), false, col)
		else:
			# Piksel-art minik kalp şekli (5x5): doluysa parlak kızıl, kayıpsa koyu boşluk
			var bg: Color = Color(0.06, 0.06, 0.09, 0.85)
			var c: Color = Color(0.96, 0.22, 0.28, 0.96) if filled else Color(0.22, 0.2, 0.26, 0.65)
			draw_rect(Rect2(px - 0.5, y0 - 0.5, 6.0, 5.5), bg)
			draw_rect(Rect2(px, y0, 2.0, 2.0), c)
			draw_rect(Rect2(px + 3.0, y0, 2.0, 2.0), c)
			draw_rect(Rect2(px, y0 + 1.0, 5.0, 2.0), c)
			draw_rect(Rect2(px + 1.0, y0 + 3.0, 3.0, 1.0), c)
			draw_rect(Rect2(px + 2.0, y0 + 4.0, 1.0, 1.0), c)
			if filled:
				draw_rect(Rect2(px + 1.0, y0 + 1.0, 1.0, 1.0), Color(1.0, 0.72, 0.76, 0.95))
