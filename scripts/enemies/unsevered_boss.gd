class_name UnseveredBoss
extends Enemy
## Dungeon 1 Boss — The Unsevered (Ayrılmamışlar)
## Çatlak bir kaideye kaynaşmış, sızdıran sis ve parlayan gözlerle ağlayan iki figür.
## Heykel hareket edemez: şok dalgaları yayar, sis bulutları fırlatır ve Hollow ruhları çağırır.
## Çağrılan ruhları SoulTether ile Boss'a bağlamak devasa ortak hasar verir!

signal defeated()

enum State { DORMANT, IDLE, TELEGRAPH, RECOVER }
enum AttackKind { SHOCKWAVE, MIST_TOSS, SUMMON_SOULS }

const PALE_SCENE: PackedScene = preload("res://scenes/enemies/pale.tscn")
const WOE_SCENE: PackedScene = preload("res://scenes/enemies/seething_woe.tscn")

const SFX_HUM: AudioStream = preload("res://Assets/Animations/SUP_Idle_Lament.wav")
const SFX_WAVE: AudioStream = preload("res://Assets/Animations/SUP_LongArm_Slash.wav")
const SFX_HIT: AudioStream = preload("res://Assets/Animations/SUP_Hit_HollowThud.wav")
const SFX_DEATH: AudioStream = preload("res://Assets/Animations/SUP_Dissolve_IntoMist.wav")
const SHOCKWAVE_TEX: Texture2D = preload("res://Assets/Animations/unsevered_shockwave_sheet.png")

@export_group("Boss Dengesi")
@export var wake_radius: float = 175.0
@export var phase2_ratio: float = 0.5
@export var attack_interval_p1: float = 2.4
@export var attack_interval_p2: float = 1.65
@export var max_active_summons: int = 3
@export var gold_reward: int = 15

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


func _enemy_ready() -> void:
	use_default_sfx = false
	max_health = 32
	health = max_health
	melee_damage_taken = 2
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

	var p_ok: bool = _target != null and is_instance_valid(_target) and not _target.is_dead
	var dist: float = global_position.distance_to(_target.global_position) if p_ok else INF

	match state:
		State.DORMANT:
			_telegraph_k = 0.0
			_jitter = 0.0
			if p_ok and is_in_same_room_as(_target.global_position) and dist < wake_radius:
				state = State.IDLE
				_state_timer = 1.0
				_show_hud_bar()
				Sfx.play_at(self, global_position, SFX_HUM, -4.0, 0.04, 0.55)
				var cam: GameCamera = GameCamera.get_current(self)
				if cam != null:
					cam.add_trauma(0.4)
		State.IDLE:
			_telegraph_k = 0.0
			_jitter = 0.25 if phase == 2 else 0.0
			if not p_ok or dist > wake_radius * 2.2:
				return
			if _state_timer <= 0.0:
				_begin_next_attack()
		State.TELEGRAPH:
			_telegraph_k = 1.0 - clampf(_state_timer / maxf(_telegraph_duration, 0.01), 0.0, 1.0)
			_jitter = 0.4 + _telegraph_k * 1.4
			if _state_timer <= 0.0:
				_jitter = 0.0
				_telegraph_k = 0.0
				_fire_attack(_next_attack)
				state = State.RECOVER
				_state_timer = 0.45 if phase == 1 else 0.3
		State.RECOVER:
			_jitter = 0.0
			if _state_timer <= 0.0:
				state = State.IDLE
				_state_timer = attack_interval_p2 if phase == 2 else attack_interval_p1


func _enter_phase2() -> void:
	_phase2_triggered = true
	phase = 2
	Sfx.play_at(self, global_position, SFX_HUM, -1.0, 0.02, 0.42)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.75)
		cam.hitstop(0.12, 0.08)
	# Faz 2 geçişinde anında 1 şok dalgası patlar
	_spawn_shockwave(145.0, 72.0)


func _begin_next_attack() -> void:
	# Öngörülebilir ama dinamik döngü: Şok Dalgası -> Sis Fırlatma -> Ruh Çağırma
	var pick: int = _attack_cycle % 3
	_attack_cycle += 1
	match pick:
		0:
			_next_attack = AttackKind.SHOCKWAVE
			_telegraph_duration = 0.72 if phase == 1 else 0.58
		1:
			_next_attack = AttackKind.MIST_TOSS
			_telegraph_duration = 0.55 if phase == 1 else 0.45
		_:
			if _summons.size() >= max_active_summons:
				_next_attack = AttackKind.SHOCKWAVE
				_telegraph_duration = 0.65
			else:
				_next_attack = AttackKind.SUMMON_SOULS
				_telegraph_duration = 0.8
	state = State.TELEGRAPH
	_state_timer = _telegraph_duration
	Sfx.play_at(self, global_position, SFX_HUM, -6.0, 0.04, 0.7 if _next_attack == AttackKind.MIST_TOSS else 0.5)


func _fire_attack(kind: AttackKind) -> void:
	match kind:
		AttackKind.SHOCKWAVE:
			_spawn_shockwave(155.0, 68.0 if phase == 1 else 82.0)
			if phase == 2:
				_fire_delayed_shockwave()
		AttackKind.MIST_TOSS:
			_throw_mist_clouds()
		AttackKind.SUMMON_SOULS:
			_summon_hollows()


func _fire_delayed_shockwave() -> void:
	await get_tree().create_timer(0.45, false).timeout
	if dead or not is_instance_valid(self):
		return
	_spawn_shockwave(155.0, 86.0)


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


func _throw_mist_clouds() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	var count: int = 2 if phase == 1 else 3
	var aim_base: Vector2 = _target.global_position
	for i: int in count:
		var dest: Vector2 = aim_base
		if i > 0:
			var angle: float = randf() * TAU
			dest = aim_base + Vector2.from_angle(angle) * randf_range(34.0, 64.0)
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


func _summon_hollows() -> void:
	var to_spawn: int = mini(2, max_active_summons - _summons.size())
	if to_spawn <= 0:
		return
	for i: int in to_spawn:
		var angle: float = randf() * TAU
		var offset: Vector2 = Vector2.from_angle(angle) * randf_range(52.0, 74.0)
		var scene: PackedScene = WOE_SCENE if (phase == 2 and i == 1) else PALE_SCENE
		var mob: Enemy = scene.instantiate() as Enemy
		mob.position = position + offset
		get_parent().add_child(mob)
		_summons.append(mob)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.32)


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
			AttackKind.SUMMON_SOULS:
				return Color(1.15 + 0.45 * k, 0.85, 1.35 + 0.55 * k)
	if phase == 2:
		return Color(0.95, 1.12, 1.22)
	return Color.WHITE


func _show_hud_bar() -> void:
	var h: HUD = get_tree().get_first_node_in_group("hud") as HUD
	if h != null:
		h.show_boss_bar("THE UNSEVERED", health, max_health)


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
		state = State.IDLE
		_state_timer = 0.6
		_show_hud_bar()
	else:
		_update_hud_bar()


func _drop_loot() -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	# Boss Çekirdeği (kalıcı) + Hollow Parçaları + Hollow Ruhları + Altın
	HollowDrop.burst(parent, position + Vector2(0, -8), HollowDrop.Kind.BOSS_CORE, 1, 1, "unsevered_core", "Unsevered Core")
	HollowDrop.burst(parent, position + Vector2(0, -8), HollowDrop.Kind.HOLLOW_SHARD, 5, 1)
	HollowDrop.burst(parent, position + Vector2(0, -8), HollowDrop.Kind.HOLLOW_SOUL, 3, 1)
	GoldCoin.burst(parent, position, 10, 10)


func _on_death() -> void:
	_hide_hud_bar()
	Sfx.play_at(self, global_position, SFX_DEATH, 0.0, 0.03, 0.7)
	# Kalan tüm çağrılmış ruhları ve sisleri temizle
	_clear_summons_and_fx()
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(1.0)
		cam.hitstop(0.25, 0.05)
	defeated.emit()


func _on_reset() -> void:
	_hide_hud_bar()
	_clear_summons_and_fx()
	phase = 1
	_phase2_triggered = false
	state = State.DORMANT
	_state_timer = 0.0
	_telegraph_k = 0.0
	_attack_cycle = 0


func _draw() -> void:
	if dead:
		return
	# Geniş taş kaide gölgesi
	draw_rect(Rect2(-24, -4, 48, 8), Color(0, 0, 0, 0.32))
	# Telegraph sırasında büyüyen parlak çatlak halkası
	if _telegraph_k > 0.0:
		var r: float = 18.0 + _telegraph_k * 16.0
		var col: Color = Color(0.45, 0.95, 1.0, 0.25 + 0.5 * _telegraph_k)
		if _next_attack == AttackKind.SUMMON_SOULS:
			col = Color(0.8, 0.45, 1.0, 0.25 + 0.5 * _telegraph_k)
		draw_arc(Vector2(0, -10), r, 0.0, TAU, 32, col, 2.0)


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
		world_parent.add_child(cloud)
		cloud.global_position = end_pos
		if owner_boss != null and is_instance_valid(owner_boss):
			owner_boss._spawned_fx.append(cloud)

	func _draw() -> void:
		# İniş noktası gölgesi (telegraph!)
		var landing_local: Vector2 = to_local(end_pos)
		draw_arc(landing_local, 10.0 + _t * 14.0, 0.0, TAU, 20, Color(0.9, 0.95, 1.0, 0.25 + 0.25 * _t), 1.0)
		# Uçan sis kümesi
		draw_circle(Vector2.ZERO, 6.0, Color(0.82, 0.92, 0.98, 0.6))
		draw_circle(Vector2.ZERO, 3.2, Color(0.98, 1.0, 1.0, 0.9))
