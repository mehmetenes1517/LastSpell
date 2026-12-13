class_name ArdorBoss
extends Enemy
## Dungeon 1 Boss #2 — The Ardor
## Tall, gaunt pale figure (2x player height) with raw skin-thorns sprouting beside its neck.
## - Stalks quickly across its hunting arena
## - Long-arm Claw Slash when close (farther reach than normal Hollows, strictly blocked by walls/pillars!)
## - Snaps off its own neck-thorns to hurl at you
## - Grabs nearby Hollows and throws them across the arena (dodge behind cover for WALL SLAM!)

signal defeated()

enum State { DORMANT, STALK, CLAW_WINDUP, THORN_WINDUP, GRAB_APPROACH, GRAB_HOLD, RECOVER }

const PALE_SCENE: PackedScene = preload("res://scenes/enemies/pale.tscn")
const WOE_SCENE: PackedScene = preload("res://scenes/enemies/seething_woe.tscn")

const THORN_TEX: Texture2D = preload("res://Assets/VFX/ardor_thorn_projectile_64x16.png")
const CLAW_SLASH_TEX: Texture2D = preload("res://Assets/VFX/ardor_claw_slash_256x64.png")
const SFX_HUM: AudioStream = preload("res://Assets/Animations/SUP_Idle_Lament.wav")
const SFX_SNAP: AudioStream = preload("res://Assets/Animations/SUP_LongArm_Slash.wav")
const SFX_HIT: AudioStream = preload("res://Assets/Animations/SUP_Hit_HollowThud.wav")
const SFX_DEATH: AudioStream = preload("res://Assets/Animations/SUP_Dissolve_IntoMist.wav")

@export_group("Boss Balance")
@export var wake_radius: float = 205.0
@export var phase2_ratio: float = 0.55
@export var phase3_ratio: float = 0.25
@export var attack_interval_p1: float = 1.55
@export var attack_interval_p2: float = 1.15
@export var attack_interval_p3: float = 0.85
@export var max_active_summons: int = 4
@export var claw_trigger_range: float = 54.0
@export var claw_hit_range: float = 60.0
@export var claw_half_angle_deg: float = 58.0

var state: State = State.DORMANT
var phase: int = 1

var _state_timer: float = 0.0
var _claw_cd: float = 0.0
var _attack_cycle: int = 0
var _telegraph_k: float = 0.0
var _telegraph_duration: float = 0.55
var _summons: Array[Enemy] = []
var _spawned_fx: Array[Node] = []
var _phase2_triggered: bool = false
var _phase3_triggered: bool = false

var _grab_target: Enemy = null
var _held_enemy: Enemy = null
var _throw_aim_dir: Vector2 = Vector2.DOWN
var _throw_target_pos: Vector2 = Vector2.ZERO
var _claw_dir: Vector2 = Vector2.DOWN
var _custom_anim: String = "idle"
var _anim_lock: float = 0.0


func _enemy_ready() -> void:
	use_default_sfx = false
	max_health = 40
	health = max_health
	move_speed = 48.0
	melee_damage_taken = 1
	spell_damage_taken = 1
	knockback_from_melee = 24.0
	knockback_from_spell = 10.0
	hovers = false
	health_bar_y = -68.0
	shadow_width = 24.0
	sprite.play("idle")


func get_tether_anchor_pos() -> Vector2:
	return global_position + Vector2(0, -34)


func _custom_animation() -> String:
	return _custom_anim


func _enemy_process(delta: float) -> void:
	_state_timer -= delta
	if state == State.STALK:
		_claw_cd = maxf(_claw_cd - delta, 0.0)
	_anim_lock = maxf(_anim_lock - delta, 0.0)
	_prune_summons()

	if not _phase2_triggered and health <= int(float(max_health) * phase2_ratio):
		_enter_phase2()
	elif not _phase3_triggered and health <= int(float(max_health) * phase3_ratio):
		_enter_phase3()

	var p_ok: bool = target_ok()
	var dist: float = global_position.distance_to(_target.global_position) if p_ok else INF

	match state:
		State.DORMANT:
			velocity = Vector2.ZERO
			_custom_anim = "idle"
			_telegraph_k = 0.0
			_jitter = 0.0
			if p_ok and is_in_same_room_as(_target.global_position) and dist < wake_radius:
				_wake_up()

		State.STALK:
			_telegraph_k = 0.0
			_jitter = 0.55 if phase == 3 else (0.2 if phase == 2 else 0.0)
			if _anim_lock <= 0.0:
				_custom_anim = "idle"
			if not p_ok or dist > wake_radius * 2.6:
				velocity = Vector2.ZERO
				return
			# Check immediate close/mid-range claw swipe (requires clear line-of-sight — never through walls!)
			var claw_target: Vector2 = _find_claw_target_pos()
			if _claw_cd <= 0.0 and claw_target != Vector2.INF:
				_start_claw_windup(claw_target)
				return
			var to_p: Vector2 = to_target()
			if to_p.length() > 36.0:
				velocity = to_p.normalized() * _current_stalk_speed()
				sprite.flip_h = to_p.x < -4.0
			else:
				velocity = Vector2.ZERO
			if _state_timer <= 0.0:
				_choose_next_action()

		State.CLAW_WINDUP:
			_telegraph_k = 1.0 - clampf(_state_timer / maxf(_telegraph_duration, 0.01), 0.0, 1.0)
			_jitter = 0.45 + _telegraph_k * 1.4
			# Brief stalking step forward into the swipe
			velocity = _claw_dir * (_current_stalk_speed() * (0.45 if _telegraph_k < 0.6 else 0.15))
			if _state_timer <= 0.0:
				velocity = Vector2.ZERO
				_jitter = 0.0
				_telegraph_k = 0.0
				_execute_claw_strike(1.0)
				_claw_cd = 2.4 if phase == 1 else (1.9 if phase == 2 else 1.5)
				state = State.RECOVER
				_state_timer = 0.44 if phase == 1 else (0.36 if phase == 2 else 0.30)
				_anim_lock = 0.30

		State.THORN_WINDUP:
			velocity = Vector2.ZERO
			_telegraph_k = 1.0 - clampf(_state_timer / maxf(_telegraph_duration, 0.01), 0.0, 1.0)
			_jitter = 0.4 + _telegraph_k * 1.4
			if p_ok:
				var aim: Vector2 = _get_priority_aim_pos() - (global_position + Vector2(0, -34))
				if aim.length_squared() > 1.0:
					_throw_aim_dir = aim.normalized()
					sprite.flip_h = _throw_aim_dir.x < -0.1
			if _state_timer <= 0.0:
				_jitter = 0.0
				_telegraph_k = 0.0
				_fire_neck_thorns()
				state = State.RECOVER
				_state_timer = 0.38 if phase == 1 else (0.28 if phase == 2 else 0.22)
				_anim_lock = 0.24

		State.GRAB_APPROACH:
			_telegraph_k = 0.0
			_jitter = 0.25
			_custom_anim = "idle"
			if _grab_target == null or not is_instance_valid(_grab_target) or not _grab_target.is_alive() or _grab_target.is_grabbed_or_thrown():
				_grab_target = null
				_start_thorn_windup()
				return
			var to_mob: Vector2 = _grab_target.global_position - global_position
			var d_mob: float = to_mob.length()
			if d_mob <= 28.0:
				_begin_grab_hold(_grab_target)
				return
			if _state_timer <= 0.0:
				_grab_target = null
				_start_thorn_windup()
				return
			var rush_spd: float = _current_stalk_speed() * 2.05
			velocity = to_mob.normalized() * rush_spd
			sprite.flip_h = to_mob.x < -2.0

		State.GRAB_HOLD:
			velocity = Vector2.ZERO
			_telegraph_k = 1.0 - clampf(_state_timer / maxf(_telegraph_duration, 0.01), 0.0, 1.0)
			_jitter = 0.45 + _telegraph_k * 1.3
			if _held_enemy == null or not is_instance_valid(_held_enemy) or not _held_enemy.is_alive():
				_release_held_enemy()
				state = State.RECOVER
				_state_timer = 0.22
				return
			var lift_y: float = lerpf(-22.0, -56.0, clampf(_telegraph_k * 2.2, 0.0, 1.0))
			_held_enemy.global_position = global_position + Vector2(0.0, lift_y)
			_held_enemy.reset_physics_interpolation()
			if p_ok:
				_throw_target_pos = _get_priority_aim_pos()
				var aim: Vector2 = _throw_target_pos - _held_enemy.global_position
				if aim.length_squared() > 1.0:
					_throw_aim_dir = aim.normalized()
					sprite.flip_h = _throw_aim_dir.x < -0.1
			if _state_timer <= 0.0:
				_jitter = 0.0
				_telegraph_k = 0.0
				_hurl_held_enemy()
				state = State.RECOVER
				_state_timer = 0.44 if phase == 1 else (0.34 if phase == 2 else 0.26)
				_anim_lock = 0.28

		State.RECOVER:
			velocity = Vector2.ZERO
			_jitter = 0.35 if phase == 3 else 0.0
			if _state_timer <= 0.0:
				_custom_anim = "idle"
				state = State.STALK
				_state_timer = attack_interval_p3 if phase == 3 else (attack_interval_p2 if phase == 2 else attack_interval_p1)


func _current_stalk_speed() -> float:
	if phase == 3:
		return 72.0
	if phase == 2:
		return 60.0
	return move_speed


## Returns a valid claw target (player or frozen body) inside reach WITH unobstructed line-of-sight.
func _find_claw_target_pos() -> Vector2:
	if not target_ok():
		return Vector2.INF
	var p_pos: Vector2 = _target.global_position
	if global_position.distance_to(p_pos) <= claw_trigger_range and _has_clear_wall_los(p_pos):
		return p_pos
	if _target.has_frozen_mage():
		var f_pos: Vector2 = _target.get_frozen_mage_pos()
		if global_position.distance_to(f_pos) <= claw_trigger_range and _has_clear_wall_los(f_pos):
			return f_pos
	return Vector2.INF


## Strict wall/pillar occlusion check (layer 1): claw attacks NEVER pass through walls or pillars.
func _has_clear_wall_los(point: Vector2) -> bool:
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var q_foot: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
		global_position + Vector2(0, -6), point + Vector2(0, -6), 1, [get_rid()])
	if not space.intersect_ray(q_foot).is_empty():
		return false
	var q_body: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
		global_position + Vector2(0, -14), point + Vector2(0, -12), 1, [get_rid()])
	return space.intersect_ray(q_body).is_empty()


func _start_claw_windup(target_pos: Vector2) -> void:
	var dir: Vector2 = (target_pos - global_position).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.DOWN
	_claw_dir = dir
	sprite.flip_h = _claw_dir.x < -0.1
	state = State.CLAW_WINDUP
	_telegraph_duration = 0.46 if phase == 1 else (0.40 if phase == 2 else 0.34)
	_state_timer = _telegraph_duration
	_custom_anim = "claw_attack"
	sprite.play("claw_attack")
	Sfx.play_at(self, global_position, SFX_SNAP, -3.5, 0.06, 0.92)


func _fire_delayed_claw_followup(delay: float) -> void:
	await get_tree().create_timer(delay, false).timeout
	if dead or not is_instance_valid(self) or not target_ok():
		return
	var dir: Vector2 = (_target.global_position - global_position).normalized()
	if dir != Vector2.ZERO:
		_claw_dir = dir
		sprite.flip_h = _claw_dir.x < -0.1
	_execute_claw_strike(-1.0)


func _execute_claw_strike(flip_y: float = 1.0) -> void:
	if get_parent() == null:
		return
	# Spawn directional 3-claw crimson VFX facing the swipe direction
	var slash_pos: Vector2 = global_position + Vector2(0, -14) + _claw_dir * 12.0
	var fx: _ClawSlashFx = _ClawSlashFx.new()
	fx.global_position = slash_pos
	fx.rotation = _claw_dir.angle()
	fx.scale = Vector2(1.12, 1.12 * flip_y)
	get_parent().add_child(fx)
	_spawned_fx.append(fx)

	Sfx.play_at(self, global_position, SFX_SNAP, -1.2, 0.05, 0.78 if flip_y > 0.0 else 0.96)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.28)

	if not target_ok():
		return
	var cos_limit: float = cos(deg_to_rad(claw_half_angle_deg))
	var hit_any: bool = false

	# 1) Check active Player
	var to_p: Vector2 = _target.global_position - global_position
	var d_p: float = to_p.length()
	if d_p <= claw_hit_range and (d_p < 14.0 or to_p.normalized().dot(_claw_dir) >= cos_limit):
		if _has_clear_wall_los(_target.global_position):
			_target.take_damage(1, global_position, true)
			HitSparks.spawn(get_parent(), _target.global_position + Vector2(0, -10), Color(1.0, 0.22, 0.28), 8)
			hit_any = true
		else:
			_spawn_wall_block_spark(_target.global_position)

	# 2) Check Frozen Wizard body when Overn is out (never through walls!)
	if not hit_any and _target.has_frozen_mage():
		var f_pos: Vector2 = _target.get_frozen_mage_pos()
		var to_f: Vector2 = f_pos - global_position
		var d_f: float = to_f.length()
		if d_f <= claw_hit_range and (d_f < 14.0 or to_f.normalized().dot(_claw_dir) >= cos_limit):
			if _has_clear_wall_los(f_pos):
				_target.take_damage(1, global_position, false)
				HitSparks.spawn(get_parent(), f_pos + Vector2(0, -10), Color(1.0, 0.22, 0.28), 8)
			else:
				_spawn_wall_block_spark(f_pos)


func _spawn_wall_block_spark(target_pos: Vector2) -> void:
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
		global_position + Vector2(0, -8), target_pos + Vector2(0, -8), 1, [get_rid()])
	var hit: Dictionary = space.intersect_ray(q)
	if not hit.is_empty() and get_parent() != null:
		var hp: Vector2 = hit.get("position") as Vector2
		HitSparks.spawn(get_parent(), hp, Color(0.88, 0.85, 0.78), 6)
		Sfx.play_at(self, hp, SFX_HIT, -4.0, 0.08, 1.35)


## Targets the player — or the frozen Wizard body in Phase 2/3 when Overn is out!
func _get_priority_aim_pos() -> Vector2:
	if not target_ok():
		return global_position + Vector2.DOWN * 60.0
	if phase >= 2 and _target.has_frozen_mage() and randf() < (0.42 if phase == 2 else 0.58):
		return _target.get_frozen_mage_pos()
	return _target.global_position


func _wake_up() -> void:
	state = State.STALK
	_state_timer = 0.80
	_show_hud_bar("THE ARDOR")
	PvfxBurst.spawn_boss_roar(get_parent(), global_position + Vector2(0, -28), 1.25, Color(1.0, 0.72, 0.72, 0.96))
	Sfx.play_at(self, global_position, SFX_HUM, -1.5, 0.03, 0.54)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.68)
		cam.hitstop(0.12, 0.14)
	_summon_hollows(2)


func _enter_phase2() -> void:
	_phase2_triggered = true
	phase = 2
	_release_held_enemy()
	_show_hud_bar("THE ARDOR  —  SHEDDING THORNS")
	PvfxBurst.spawn_boss_roar(get_parent(), global_position + Vector2(0, -28), 1.4, Color(1.0, 0.52, 0.58, 0.98))
	PvfxBurst.spawn_blood_nova(get_parent(), global_position + Vector2(0, -32), 1.0)
	Sfx.play_at(self, global_position, SFX_HUM, 0.0, 0.02, 0.44)
	Sfx.play_at(self, global_position, SFX_SNAP, -1.0, 0.03, 0.62)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.85)
		cam.hitstop(0.16, 0.08)
	_summon_hollows(2)
	state = State.STALK
	_state_timer = 0.45


func _enter_phase3() -> void:
	_phase3_triggered = true
	phase = 3
	_release_held_enemy()
	_show_hud_bar("THE ARDOR  —  FRENZIED")
	PvfxBurst.spawn_boss_roar(get_parent(), global_position + Vector2(0, -28), 1.55, Color(1.0, 0.34, 0.42, 1.0))
	CascadePopFx.spawn(get_parent(), global_position + Vector2(0, -32), true, 1.35)
	Sfx.play_at(self, global_position, SFX_HUM, 1.5, 0.02, 0.38)
	Sfx.play_at(self, global_position, SFX_DEATH, -1.0, 0.02, 0.65)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(1.0)
		cam.hitstop(0.20, 0.07)
	_summon_hollows(3)
	state = State.STALK
	_state_timer = 0.35


func _choose_next_action() -> void:
	var pick: int = _attack_cycle % 3
	_attack_cycle += 1
	match pick:
		0:
			_start_thorn_windup()
		1:
			var mob: Enemy = _find_grabbable_enemy()
			if mob != null:
				_grab_target = mob
				state = State.GRAB_APPROACH
				_state_timer = 1.2
				Sfx.play_at(self, global_position, SFX_HUM, -4.0, 0.05, 0.82)
			elif _summons.size() < max_active_summons:
				_summon_hollows(2)
				state = State.RECOVER
				_state_timer = 0.38
			else:
				_start_thorn_windup()
		_:
			if _summons.size() < 2:
				_summon_hollows(2 if phase < 3 else 3)
				state = State.RECOVER
				_state_timer = 0.35
			else:
				var mob2: Enemy = _find_grabbable_enemy()
				if mob2 != null and randf() < 0.65:
					_grab_target = mob2
					state = State.GRAB_APPROACH
					_state_timer = 1.2
				else:
					_start_thorn_windup()


func _start_thorn_windup() -> void:
	state = State.THORN_WINDUP
	_telegraph_duration = 0.50 if phase == 1 else (0.40 if phase == 2 else 0.32)
	_state_timer = _telegraph_duration
	_custom_anim = "thorn_throw"
	sprite.play("thorn_throw")
	if get_parent() != null:
		HitSparks.spawn(get_parent(), global_position + Vector2(0, -48), Color(0.95, 0.24, 0.30), 5)
	Sfx.play_at(self, global_position, SFX_SNAP, -3.5, 0.06, 1.35)


func _fire_neck_thorns() -> void:
	var count: int = 3 if phase == 1 else 5
	var spread_deg: float = 28.0 if phase == 1 else (42.0 if phase == 2 else 48.0)
	var spd: float = 142.0 if phase == 1 else (158.0 if phase == 2 else 174.0)
	_spawn_thorn_volley(_throw_aim_dir, count, spread_deg, spd)
	if phase >= 2:
		_fire_delayed_thorn_volley(0.24, count - 2, spread_deg * 0.7, spd + 14.0)


func _fire_delayed_thorn_volley(delay: float, count: int, spread_deg: float, spd: float) -> void:
	await get_tree().create_timer(delay, false).timeout
	if dead or not is_instance_valid(self) or not target_ok():
		return
	var dir: Vector2 = (_get_priority_aim_pos() - (global_position + Vector2(0, -34))).normalized()
	if dir == Vector2.ZERO:
		dir = _throw_aim_dir
	_spawn_thorn_volley(dir, maxi(count, 1), spread_deg, spd)


func _spawn_thorn_volley(base_dir: Vector2, count: int, spread_deg: float, spd: float) -> void:
	if get_parent() == null:
		return
	var origin: Vector2 = global_position + Vector2(0, -42)
	var base_ang: float = base_dir.angle()
	var total_rad: float = deg_to_rad(spread_deg)
	for i: int in count:
		var t: float = 0.0 if count <= 1 else (float(i) / float(count - 1) - 0.5)
		var dir: Vector2 = Vector2.from_angle(base_ang + t * total_rad)
		var thorn: _ThornProjectile = _ThornProjectile.new()
		thorn.global_position = origin
		thorn.direction = dir
		thorn.speed = spd
		thorn.target = _target
		get_parent().add_child(thorn)
		_spawned_fx.append(thorn)
	HitSparks.spawn(get_parent(), origin, Color(0.96, 0.30, 0.36), 6)
	Sfx.play_at(self, global_position, SFX_SNAP, -2.5, 0.06, 1.15)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.22)


func _find_grabbable_enemy() -> Enemy:
	var best: Enemy = null
	var best_d: float = 185.0
	for n: Node in get_tree().get_nodes_in_group("enemy"):
		var e: Enemy = n as Enemy
		if e == null or e == self or not is_instance_valid(e) or not e.is_alive():
			continue
		if e.is_grabbed_or_thrown():
			continue
		if not is_in_same_room_as(e.global_position):
			continue
		if e is ArdorBoss or e is UnseveredBoss:
			continue
		var d: float = global_position.distance_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


func _begin_grab_hold(mob: Enemy) -> void:
	_grab_target = null
	_held_enemy = mob
	_held_enemy.set_grabbed(self)
	state = State.GRAB_HOLD
	_telegraph_duration = 0.50 if phase == 1 else (0.40 if phase == 2 else 0.34)
	_state_timer = _telegraph_duration
	_custom_anim = "grab_throw"
	sprite.play("grab_throw")
	Sfx.play_at(self, global_position, SFX_HIT, -2.5, 0.05, 0.85)
	if get_parent() != null:
		HitSparks.spawn(get_parent(), mob.global_position + Vector2(0, -10), Color(0.62, 0.96, 1.0), 6)


func _hurl_held_enemy() -> void:
	if _held_enemy == null or not is_instance_valid(_held_enemy):
		_held_enemy = null
		return
	var mob: Enemy = _held_enemy
	_held_enemy = null
	var launch_pos: Vector2 = global_position + _throw_aim_dir * 12.0 + Vector2(0.0, -8.0)
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -8), launch_pos, 1)
	if not space.intersect_ray(q).is_empty():
		launch_pos = global_position + Vector2(0.0, -8.0)
	mob.global_position = launch_pos
	mob.reset_physics_interpolation()
	var throw_spd: float = 240.0 if phase == 1 else (270.0 if phase == 2 else 295.0)
	mob.launch_thrown(_throw_aim_dir * throw_spd, self, 0.78)
	Sfx.play_at(self, global_position, SFX_SNAP, -1.0, 0.05, 0.74)
	if get_parent() != null:
		HitSparks.spawn(get_parent(), launch_pos, Color(1.0, 0.44, 0.46), 8)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.36)
		cam.kick(_throw_aim_dir, 95.0)


func _release_held_enemy() -> void:
	if _held_enemy != null and is_instance_valid(_held_enemy):
		_held_enemy.global_position = global_position + Vector2(0, 4)
		_held_enemy.reset_physics_interpolation()
		_held_enemy.set_grabbed(null)
	_held_enemy = null
	_grab_target = null


func _summon_hollows(requested: int = 2) -> void:
	var to_spawn: int = mini(requested, max_active_summons - _summons.size())
	if to_spawn <= 0 or get_parent() == null:
		return
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	for i: int in to_spawn:
		var angle: float = TAU * float(i) / float(maxi(to_spawn, 1)) + randf_range(-0.4, 0.4)
		var target_p: Vector2 = global_position + Vector2.from_angle(angle) * randf_range(44.0, 68.0)
		var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -6), target_p, 1)
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			var hp: Vector2 = hit.get("position") as Vector2
			target_p = global_position.lerp(hp, 0.65)
		var scene: PackedScene = WOE_SCENE if (phase >= 2 and i == 0) else PALE_SCENE
		var mob: Enemy = scene.instantiate() as Enemy
		mob.global_position = target_p
		get_parent().add_child(mob)
		mob.reset_physics_interpolation()
		_summons.append(mob)
		CascadePopFx.spawn(get_parent(), target_p + Vector2(0, -10), false, 0.85)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.28)


func _prune_summons() -> void:
	var alive: Array[Enemy] = []
	for s: Enemy in _summons:
		if is_instance_valid(s) and not s.dead:
			alive.append(s)
	_summons = alive


func _clear_summons_and_fx() -> void:
	_release_held_enemy()
	for s: Enemy in _summons:
		if is_instance_valid(s):
			s.queue_free()
	_summons.clear()
	for fx: Node in _spawned_fx:
		if is_instance_valid(fx):
			fx.queue_free()
	_spawned_fx.clear()


func _sprite_modulate() -> Color:
	if state == State.CLAW_WINDUP:
		return Color(1.3 + 0.55 * _telegraph_k, 0.72 - 0.12 * _telegraph_k, 0.76 - 0.12 * _telegraph_k)
	if state == State.THORN_WINDUP:
		return Color(1.2 + 0.5 * _telegraph_k, 0.85 - 0.15 * _telegraph_k, 0.88 - 0.12 * _telegraph_k)
	if state == State.GRAB_HOLD:
		return Color(1.15 + 0.4 * _telegraph_k, 0.95 + 0.25 * _telegraph_k, 1.2 + 0.4 * _telegraph_k)
	if phase == 3:
		var p: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.016)
		return Color(1.18 + 0.22 * p, 0.84 + 0.1 * p, 0.86 + 0.1 * p)
	if phase == 2:
		return Color(1.08, 0.94, 0.96)
	return Color.WHITE


func _show_hud_bar(title: String = "THE ARDOR") -> void:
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
	Sfx.play_at(self, global_position, SFX_HIT, -2.8, 0.08, 0.86)
	if state == State.DORMANT:
		_wake_up()
	else:
		_update_hud_bar()


func _drop_loot() -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	HollowDrop.burst(parent, position + Vector2(0, -8), HollowDrop.Kind.BOSS_CORE, 1, 1, "ardor_core", "Ardor Core")
	HollowDrop.burst(parent, position + Vector2(0, -8), HollowDrop.Kind.HOLLOW_SHARD, 6, 1)
	HollowDrop.burst(parent, position + Vector2(0, -8), HollowDrop.Kind.HOLLOW_SOUL, 4, 1)
	GoldCoin.burst(parent, position, 14, 10)


func _on_death() -> void:
	_hide_hud_bar()
	Sfx.play_at(self, global_position, SFX_DEATH, 1.5, 0.02, 0.66)
	Sfx.play_at(self, global_position, SFX_HUM, 0.0, 0.02, 0.38)
	var parent: Node = get_parent()
	PvfxBurst.spawn_boss_roar(parent, global_position + Vector2(0, -28), 1.6, Color(1.0, 0.55, 0.62, 1.0))
	PvfxBurst.spawn_blood_nova(parent, global_position + Vector2(0, -30), 1.2)
	CascadePopFx.spawn(parent, global_position + Vector2(0, -28), true, 1.5)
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
	_custom_anim = "idle"
	_state_timer = 0.0
	_claw_cd = 0.0
	_telegraph_k = 0.0
	_attack_cycle = 0


func _draw() -> void:
	if dead:
		return
	draw_rect(Rect2(-12, -2, 24, 5), Color(0, 0, 0, 0.34))
	# Claw sweep telegraph arc on ground (shows exact long-arm reach so player can dash or duck behind cover!)
	if state == State.CLAW_WINDUP:
		var ang: float = _claw_dir.angle()
		var span: float = deg_to_rad(claw_half_angle_deg)
		var ca: float = 0.22 + 0.55 * _telegraph_k
		draw_arc(Vector2(0, -8), claw_hit_range * (0.72 + 0.28 * _telegraph_k), ang - span, ang + span, 18, Color(1.0, 0.20, 0.26, ca), 2.0)
	# Aim telegraph line while holding a Hollow overhead so the player can bait it into a wall!
	if state == State.GRAB_HOLD and _held_enemy != null and is_instance_valid(_held_enemy):
		var a: float = 0.25 + 0.55 * _telegraph_k
		var end_p: Vector2 = _throw_aim_dir * 135.0
		draw_dashed_line(Vector2(0, -10), Vector2(0, -10) + end_p, Color(1.0, 0.34, 0.42, a), 1.5, 5.0)
	if phase >= 2:
		var t: float = float(Time.get_ticks_msec()) * 0.009
		var pa: float = (0.32 if phase == 2 else 0.58) * (0.7 + 0.3 * sin(t))
		draw_rect(Rect2(-11, -1, 22, 2), Color(0.95, 0.24, 0.34, pa))


class _ClawSlashFx extends Node2D:
	var _age: float = 0.0
	var _lifetime: float = 0.22

	func _ready() -> void:
		z_index = 24
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _process(delta: float) -> void:
		_age += delta
		if _age >= _lifetime:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t: float = clampf(_age / _lifetime, 0.0, 1.0)
		var frame: int = mini(int(floor(t * 4.0)), 3)
		var src: Rect2 = Rect2(float(frame * 64), 0.0, 64.0, 64.0)
		var alpha: float = 1.0 - maxf(t - 0.7, 0.0) / 0.3
		draw_texture_rect_region(CLAW_SLASH_TEX, Rect2(-22.0, -32.0, 64.0, 64.0), src, Color(1.0, 1.0, 1.0, alpha))


class _ThornProjectile extends Node2D:
	var direction: Vector2 = Vector2.DOWN
	var speed: float = 148.0
	var max_dist: float = 245.0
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
			HitSparks.spawn(get_parent(), global_position, Color(0.96, 0.34, 0.38), 5)
			queue_free()
			return
		global_position += step
		_travelled += step.length()
		if target != null and is_instance_valid(target) and not target.is_dead:
			if global_position.distance_to(target.global_position + Vector2(0, -8)) < 9.5:
				target.take_damage(1, global_position)
				HitSparks.spawn(get_parent(), global_position, Color(1.0, 0.28, 0.34), 6)
				queue_free()
				return
			if target.has_frozen_mage() and global_position.distance_to(target.get_frozen_mage_pos() + Vector2(0, -8)) < 10.0:
				target.take_damage(1, global_position, false)
				HitSparks.spawn(get_parent(), global_position, Color(1.0, 0.28, 0.34), 6)
				queue_free()
				return
		if _travelled >= max_dist:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var f: int = int(floor(_age * 16.0)) % 4
		var src: Rect2 = Rect2(float(f * 16), 0.0, 16.0, 16.0)
		draw_texture_rect_region(THORN_TEX, Rect2(-8.0, -8.0, 16.0, 16.0), src)
