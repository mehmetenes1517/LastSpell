class_name UnseveredBoss
extends Enemy
## Dungeon 1 Boss — The Unsevered (Ayrılmamışlar)
## Çatlak bir kaideye kaynaşmış, sızdıran sis ve parlayan gözlerle ağlayan iki figür.
## 3 Aşamalı Epik Boss Savaşı:
## - Faz 1 (%100-%55): Şok dalgaları, sis fırlatma ve zincir yakıtı olarak Hollow çağırma.
## - Faz 2 (%55-%25): Çift şok dalgası, dönen ruh küresi salvosu (Soul Barrage) + Ayartıcı/Keder çağrısı.
## - Faz 3 (<%25): Çaresizlik fırtınası — üçlü şok dalgası + 5'li sürü çağrısı (devasa x6 CHAIN bitirici!).

signal defeated()

enum State { DORMANT, IDLE, TELEGRAPH, RECOVER }
enum AttackKind { SHOCKWAVE, MIST_TOSS, SUMMON_SOULS, SOUL_BARRAGE }

const PALE_SCENE: PackedScene = preload("res://scenes/enemies/pale.tscn")
const WOE_SCENE: PackedScene = preload("res://scenes/enemies/seething_woe.tscn")
const CAJOLER_SCENE: PackedScene = preload("res://scenes/enemies/smiling_cajoler.tscn")

const SFX_HUM: AudioStream = preload("res://Assets/Animations/SUP_Idle_Lament.wav")
const SFX_WAVE: AudioStream = preload("res://Assets/Animations/SUP_LongArm_Slash.wav")
const SFX_HIT: AudioStream = preload("res://Assets/Animations/SUP_Hit_HollowThud.wav")
const SFX_DEATH: AudioStream = preload("res://Assets/Animations/SUP_Dissolve_IntoMist.wav")
const SHOCKWAVE_TEX: Texture2D = preload("res://Assets/Animations/unsevered_shockwave_sheet.png")

@export_group("Boss Dengesi")
@export var wake_radius: float = 185.0
@export var phase2_ratio: float = 0.55
@export var phase3_ratio: float = 0.25
@export var attack_interval_p1: float = 2.2
@export var attack_interval_p2: float = 1.55
@export var attack_interval_p3: float = 1.15
@export var max_active_summons: int = 5
@export var gold_reward: int = 20

var state: State = State.DORMANT
var phase: int = 1

var _state_timer: float = 0.0
var _next_attack: AttackKind = AttackKind.SHOCKWAVE
var _attack_cycle: int = 0
var _telegraph_k: float = 0.0
var _telegraph_duration: float = 0.7
var _summons: Array[Enemy] = []
var _spawned_fx: Array[Node] = []
var _phase2_triggered: bool = false
var _phase3_triggered: bool = false
var _barrage_rot: float = 0.0


func _enemy_ready() -> void:
	use_default_sfx = false
	max_health = 42
	health = max_health
	melee_damage_taken = 1
	spell_damage_taken = 1
	knockback_from_melee = 0.0
	knockback_from_spell = 0.0
	hovers = false
	health_bar_y = -66.0
	shadow_width = 44.0
	sprite.play("idle")


func get_tether_anchor_pos() -> Vector2:
	return global_position + Vector2(0, -30)


func _custom_animation() -> String:
	return "idle"


func _enemy_process(delta: float) -> void:
	# Heykel sabittir, asla kaymaz
	velocity = Vector2.ZERO
	_knockback = Vector2.ZERO
	_state_timer -= delta
	_prune_summons()

	if not _phase2_triggered and health <= int(float(max_health) * phase2_ratio):
		_enter_phase2()
	elif not _phase3_triggered and health <= int(float(max_health) * phase3_ratio):
		_enter_phase3()

	var p_ok: bool = _target != null and is_instance_valid(_target) and not _target.is_dead
	var dist: float = global_position.distance_to(_target.global_position) if p_ok else INF

	match state:
		State.DORMANT:
			_telegraph_k = 0.0
			_jitter = 0.0
			if p_ok and is_in_same_room_as(_target.global_position) and dist < wake_radius:
				_wake_up()
		State.IDLE:
			_telegraph_k = 0.0
			_jitter = 0.75 if phase == 3 else (0.3 if phase == 2 else 0.0)
			if not p_ok or dist > wake_radius * 2.4:
				return
			if _state_timer <= 0.0:
				_begin_next_attack()
		State.TELEGRAPH:
			_telegraph_k = 1.0 - clampf(_state_timer / maxf(_telegraph_duration, 0.01), 0.0, 1.0)
			_jitter = (0.6 if phase == 3 else 0.4) + _telegraph_k * 1.8
			if _state_timer <= 0.0:
				_jitter = 0.0
				_telegraph_k = 0.0
				_fire_attack(_next_attack)
				state = State.RECOVER
				_state_timer = 0.42 if phase == 1 else (0.28 if phase == 2 else 0.22)
		State.RECOVER:
			_jitter = 0.45 if phase == 3 else 0.0
			if _state_timer <= 0.0:
				state = State.IDLE
				_state_timer = attack_interval_p3 if phase == 3 else (attack_interval_p2 if phase == 2 else attack_interval_p1)


func _wake_up() -> void:
	state = State.IDLE
	_state_timer = 1.15
	_show_hud_bar("THE UNSEVERED")
	PvfxBurst.spawn_boss_roar(get_parent(), global_position + Vector2(0, -20), 1.2)
	Sfx.play_at(self, global_position, SFX_HUM, -1.5, 0.03, 0.48)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.7)
		cam.hitstop(0.12, 0.14)
	# İlk saniyede 2 Hollow çağır -> oyuncu hemen Boss'a zincirleme fırsatını görsün!
	_summon_hollows(2)


func _enter_phase2() -> void:
	_phase2_triggered = true
	phase = 2
	_show_hud_bar("THE UNSEVERED  —  FRACTURED")
	PvfxBurst.spawn_boss_roar(get_parent(), global_position + Vector2(0, -20), 1.35, Color(0.88, 0.82, 1.0, 0.96))
	PvfxBurst.spawn_blood_nova(get_parent(), global_position + Vector2(0, -24), 0.95)
	Sfx.play_at(self, global_position, SFX_HUM, 0.0, 0.02, 0.40)
	Sfx.play_at(self, global_position, SFX_WAVE, -1.0, 0.03, 0.55)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.88)
		cam.hitstop(0.18, 0.08)
	_spawn_shockwave(155.0, 78.0)
	_fire_delayed_shockwave(0.42, 86.0)
	_summon_hollows(2)


func _enter_phase3() -> void:
	_phase3_triggered = true
	phase = 3
	_show_hud_bar("THE UNSEVERED  —  UNRAVELING")
	PvfxBurst.spawn_boss_roar(get_parent(), global_position + Vector2(0, -20), 1.5, Color(1.0, 0.72, 0.78, 0.98))
	CascadePopFx.spawn(get_parent(), global_position + Vector2(0, -24), true, 1.35)
	Sfx.play_at(self, global_position, SFX_HUM, 1.5, 0.02, 0.34)
	Sfx.play_at(self, global_position, SFX_DEATH, -1.0, 0.02, 0.58)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(1.0)
		cam.hitstop(0.22, 0.07)
	# Çaresizlik dalgası: dev ruh sürüsü -> tek x6+ domino zinciriyle epik bitiriş fırsatı!
	_spawn_shockwave(160.0, 88.0)
	_summon_hollows(4)


func _begin_next_attack() -> void:
	var cycle_len: int = 3 if phase == 1 else 4
	var pick: int = _attack_cycle % cycle_len
	_attack_cycle += 1
	match pick:
		0:
			_next_attack = AttackKind.SHOCKWAVE
			_telegraph_duration = 0.68 if phase == 1 else (0.55 if phase == 2 else 0.46)
		1:
			_next_attack = AttackKind.MIST_TOSS
			_telegraph_duration = 0.52 if phase == 1 else 0.42
		2:
			if phase >= 2:
				_next_attack = AttackKind.SOUL_BARRAGE
				_telegraph_duration = 0.58 if phase == 2 else 0.48
			elif _summons.size() < max_active_summons:
				_next_attack = AttackKind.SUMMON_SOULS
				_telegraph_duration = 0.72
			else:
				_next_attack = AttackKind.SHOCKWAVE
				_telegraph_duration = 0.60
		_:
			if _summons.size() < max_active_summons:
				_next_attack = AttackKind.SUMMON_SOULS
				_telegraph_duration = 0.62
			else:
				_next_attack = AttackKind.SHOCKWAVE
				_telegraph_duration = 0.50
	state = State.TELEGRAPH
	_state_timer = _telegraph_duration
	Sfx.play_at(self, global_position, SFX_HUM, -5.5, 0.04, 0.72 if _next_attack == AttackKind.MIST_TOSS else 0.48)


func _fire_attack(kind: AttackKind) -> void:
	match kind:
		AttackKind.SHOCKWAVE:
			_spawn_shockwave(158.0, 70.0 if phase == 1 else (82.0 if phase == 2 else 92.0))
			if phase >= 2:
				_fire_delayed_shockwave(0.40, 88.0)
			if phase == 3:
				_fire_delayed_shockwave(0.80, 96.0)
		AttackKind.MIST_TOSS:
			_throw_mist_clouds()
		AttackKind.SUMMON_SOULS:
			_summon_hollows(2 if phase < 3 else 3)
		AttackKind.SOUL_BARRAGE:
			_fire_soul_barrage()


func _fire_delayed_shockwave(delay: float, spd: float) -> void:
	await get_tree().create_timer(delay, false).timeout
	if dead or not is_instance_valid(self):
		return
	_spawn_shockwave(158.0, spd)


func _spawn_shockwave(max_r: float, spd: float) -> void:
	var wave: Shockwave = Shockwave.new()
	wave.global_position = global_position + Vector2(0, -10)
	wave.is_full_ring = true
	wave.start_radius = 12.0
	wave.max_radius = max_r
	wave.speed = spd
	wave.target = _target
	wave.sprite_sheet = SHOCKWAVE_TEX
	get_parent().add_child(wave)
	_spawned_fx.append(wave)
	Sfx.play_at(self, global_position, SFX_WAVE, -3.0, 0.05, 0.65)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.42)


## Faz 2 & 3: Çevresine dönen soluk ruh küreleri saçar (sütun arkasına saklan veya dash at!)
func _fire_soul_barrage() -> void:
	var waves: int = 2 if phase == 2 else 3
	var bolts: int = 6 if phase == 2 else 8
	for w: int in waves:
		if dead or not is_instance_valid(self):
			return
		var base_ang: float = _barrage_rot + float(w) * (PI / float(bolts))
		for i: int in bolts:
			var ang: float = base_ang + TAU * float(i) / float(bolts)
			var orb: _VoidOrb = _VoidOrb.new()
			orb.global_position = global_position + Vector2(0, -24)
			orb.direction = Vector2.from_angle(ang)
			orb.speed = 92.0 if phase == 2 else 108.0
			orb.target = _target
			get_parent().add_child(orb)
			_spawned_fx.append(orb)
		Sfx.play_at(self, global_position, SFX_WAVE, -4.5, 0.06, 1.35 + float(w) * 0.12)
		var cam: GameCamera = GameCamera.get_current(self)
		if cam != null:
			cam.add_trauma(0.24)
		_barrage_rot += 0.42
		if w < waves - 1:
			await get_tree().create_timer(0.32, false).timeout


func _throw_mist_clouds() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	var count: int = 2 if phase == 1 else (3 if phase == 2 else 4)
	var aim_base: Vector2 = _target.global_position
	for i: int in count:
		var dest: Vector2 = aim_base
		if i > 0:
			var angle: float = randf() * TAU
			dest = aim_base + Vector2.from_angle(angle) * randf_range(34.0, 68.0)
		# Overn dışarıdaysa 2. sis bulutu donmuş bedene baskı kurar (dread!)
		if i == 1 and _target.has_frozen_mage():
			dest = _target.get_frozen_mage_pos() + Vector2(randf_range(-16.0, 16.0), randf_range(-16.0, 16.0))
		var lob: _MistLob = _MistLob.new()
		lob.start_pos = global_position + Vector2(0, -28)
		lob.end_pos = dest
		lob.target = _target
		lob.world_parent = get_parent()
		lob.owner_boss = self
		get_parent().add_child(lob)
		_spawned_fx.append(lob)
	Sfx.play_at(self, global_position, SFX_WAVE, -5.0, 0.08, 1.1)


func _summon_hollows(requested: int = 2) -> void:
	var to_spawn: int = mini(requested, max_active_summons - _summons.size())
	if to_spawn <= 0:
		return
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	for i: int in to_spawn:
		var angle: float = TAU * float(i) / float(maxi(to_spawn, 1)) + randf_range(-0.35, 0.35)
		var target_p: Vector2 = global_position + Vector2.from_angle(angle) * randf_range(50.0, 74.0)
		if space != null:
			var q_ray: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -8), target_p + Vector2(0, -8), 1)
			var hit: Dictionary = space.intersect_ray(q_ray)
			if not hit.is_empty():
				var hp: Vector2 = hit.get("position") as Vector2
				target_p = global_position.lerp(hp + Vector2(0, 8), 0.65)
		var scene: PackedScene = PALE_SCENE
		if phase >= 2 and i == 1:
			scene = WOE_SCENE
		elif phase >= 2 and i == 2:
			scene = CAJOLER_SCENE
		var mob: Enemy = scene.instantiate() as Enemy
		mob.global_position = target_p
		get_parent().add_child(mob)
		mob.reset_physics_interpolation()
		_summons.append(mob)
		CascadePopFx.spawn(get_parent(), mob.global_position + Vector2(0, -10), false, 0.85)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.35)


func _prune_summons() -> void:
	var alive: Array[Enemy] = []
	for s: Enemy in _summons:
		if is_instance_valid(s) and not s.dead:
			alive.append(s)
	_summons = alive


func _clear_summons_and_fx() -> void:
	for s: Enemy in _summons:
		if is_instance_valid(s):
			s.queue_free()
	_summons.clear()
	for fx: Node in _spawned_fx:
		if is_instance_valid(fx):
			fx.queue_free()
	_spawned_fx.clear()


func _sprite_modulate() -> Color:
	if state == State.TELEGRAPH:
		var k: float = _telegraph_k
		match _next_attack:
			AttackKind.SHOCKWAVE:
				return Color(0.85, 1.25 + 0.55 * k, 1.35 + 0.65 * k)
			AttackKind.MIST_TOSS:
				return Color(1.15 + 0.35 * k, 1.15 + 0.35 * k, 1.25 + 0.45 * k)
			AttackKind.SOUL_BARRAGE:
				return Color(1.25 + 0.55 * k, 0.78, 1.2 + 0.45 * k)
			AttackKind.SUMMON_SOULS:
				return Color(1.15 + 0.45 * k, 0.85, 1.35 + 0.55 * k)
	if phase == 3:
		var p: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.015)
		return Color(1.15 + 0.25 * p, 0.88 + 0.12 * p, 0.95 + 0.25 * p)
	if phase == 2:
		return Color(0.95, 1.12, 1.26)
	return Color.WHITE


func _show_hud_bar(title: String = "THE UNSEVERED") -> void:
	var h: HUD = get_tree().get_first_node_in_group("hud") as HUD
	if h != null:
		h.show_boss_bar(title, health, max_health)


func _update_hud_bar() -> void:
	var h: HUD = get_tree().get_first_node_in_group("hud") as HUD
	if h != null:
		h.update_boss_bar(health, max_health)


func _hide_hud_bar() -> void:
	var h: HUD = get_tree().get_first_node_in_group("hud") as HUD
	if h != null:
		h.hide_boss_bar()


func _on_hurt() -> void:
	Sfx.play_at(self, global_position, SFX_HIT, -3.0, 0.08, 0.78)
	if state == State.DORMANT:
		_wake_up()
	else:
		_update_hud_bar()


func _drop_loot() -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	# Boss Çekirdeği (kalıcı) + Hollow Parçaları + Hollow Ruhları + Altın
	HollowDrop.burst(parent, position + Vector2(0, -8), HollowDrop.Kind.BOSS_CORE, 1, 1, "unsevered_core", "Unsevered Core")
	HollowDrop.burst(parent, position + Vector2(0, -8), HollowDrop.Kind.HOLLOW_SHARD, 6, 1)
	HollowDrop.burst(parent, position + Vector2(0, -8), HollowDrop.Kind.HOLLOW_SOUL, 4, 1)
	GoldCoin.burst(parent, position, 14, 10)


func _on_death() -> void:
	_hide_hud_bar()
	Sfx.play_at(self, global_position, SFX_DEATH, 1.5, 0.02, 0.62)
	Sfx.play_at(self, global_position, SFX_HUM, 0.0, 0.02, 0.36)
	# Epik çok katmanlı heykel parçalanması!
	var parent: Node = get_parent()
	PvfxBurst.spawn_boss_roar(parent, global_position + Vector2(0, -20), 1.6, Color(0.85, 0.98, 1.0, 1.0))
	PvfxBurst.spawn_blood_nova(parent, global_position + Vector2(0, -24), 1.15)
	CascadePopFx.spawn(parent, global_position + Vector2(0, -22), true, 1.55)
	# Kalan tüm çağrılmış ruhları ve sisleri temizle
	_clear_summons_and_fx()
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(1.0)
		cam.hitstop(0.32, 0.06)
	defeated.emit()


func _on_reset() -> void:
	_hide_hud_bar()
	_clear_summons_and_fx()
	phase = 1
	_phase2_triggered = false
	_phase3_triggered = false
	state = State.DORMANT
	_state_timer = 0.0
	_telegraph_k = 0.0
	_attack_cycle = 0


func _draw() -> void:
	if dead:
		return
	# Geniş taş kaide gölgesi (Faz 2/3'te çatlaklardan soluk-kızıl aura sızar)
	draw_rect(Rect2(-24, -4, 48, 8), Color(0, 0, 0, 0.34))
	if phase >= 2:
		var t: float = float(Time.get_ticks_msec()) * 0.008
		var a: float = (0.35 if phase == 2 else 0.62) * (0.7 + 0.3 * sin(t))
		var col: Color = Color(0.95, 0.28, 0.38, a) if phase == 3 else Color(0.55, 0.92, 1.0, a)
		draw_rect(Rect2(-20, -2, 40, 3), col)


class _VoidOrb extends Node2D:
	var direction: Vector2 = Vector2.DOWN
	var speed: float = 96.0
	var max_dist: float = 195.0
	var target: Player
	var _travelled: float = 0.0
	var _age: float = 0.0

	func _ready() -> void:
		z_index = 18
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _physics_process(delta: float) -> void:
		_age += delta
		var step: Vector2 = direction * speed * delta
		var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(global_position, global_position + step, 1)
		if not get_world_2d().direct_space_state.intersect_ray(q).is_empty():
			HitSparks.spawn(get_parent(), global_position, Color(0.75, 0.92, 1.0), 4)
			queue_free()
			return
		global_position += step
		_travelled += step.length()
		if target != null and is_instance_valid(target) and not target.is_dead:
			if global_position.distance_to(target.global_position + Vector2(0, -8)) < 9.0:
				target.take_damage(1, global_position)
				queue_free()
				return
		if _travelled >= max_dist:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var f: int = int(floor(_age * 10.0)) % 4
		var src: Rect2 = Rect2(float(f * 32), 0.0, 32.0, 32.0)
		draw_texture_rect_region(MistCloud.MIST_TEX, Rect2(-9.0, -9.0, 18.0, 18.0), src, Color(0.78, 0.88, 1.0, 0.92))
		draw_rect(Rect2(-2.0, -2.0, 4.0, 4.0), Color(0.96, 1.0, 1.0, 0.95))


class _MistLob extends Node2D:
	var start_pos: Vector2 = Vector2.ZERO
	var end_pos: Vector2 = Vector2.ZERO
	var flight_time: float = 0.65
	var target: Player
	var world_parent: Node
	var owner_boss: UnseveredBoss

	var _t: float = 0.0

	func _ready() -> void:
		z_index = 18
		global_position = start_pos

	func _physics_process(delta: float) -> void:
		_t += delta / maxf(flight_time, 0.05)
		if _t >= 1.0:
			_burst()
			queue_free()
			return
		var arc_h: float = sin(_t * PI) * 28.0
		global_position = start_pos.lerp(end_pos, _t) + Vector2(0, -arc_h)
		queue_redraw()

	func _burst() -> void:
		if world_parent == null or not is_instance_valid(world_parent):
			return
		var cloud: MistCloud = MistCloud.new()
		cloud.radius = 30.0
		cloud.lifetime = 3.8
		cloud.target = target
		cloud.position = end_pos
		world_parent.add_child(cloud)
		cloud.global_position = end_pos
		cloud.reset_physics_interpolation()
		if owner_boss != null and is_instance_valid(owner_boss):
			owner_boss._spawned_fx.append(cloud)

	func _draw() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		# İniş noktasında hafif koyu gölge + uçan piksel-art sis bulutu sprite'ı
		var landing_local: Vector2 = to_local(end_pos)
		var sh_w: float = 10.0 + _t * 14.0
		draw_rect(Rect2(landing_local - Vector2(sh_w * 0.5, 2.0), Vector2(sh_w, 4.0)), Color(0.05, 0.06, 0.1, 0.35 + 0.2 * _t))
		var f: int = int(floor(_t * 8.0)) % 4
		var src: Rect2 = Rect2(float(f * 32), 0.0, 32.0, 32.0)
		draw_texture_rect_region(MistCloud.MIST_TEX, Rect2(-12.0, -12.0, 24.0, 24.0), src, Color(0.95, 0.98, 1.0, 0.9))
