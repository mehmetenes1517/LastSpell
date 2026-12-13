class_name SeethingWoe
extends Enemy
## Kaynayan Keder (The Seething Woe)
## Ağlayan yüzlü beyaz bir kütle. Yaklaşır, şişip titrer ve sisini oyuncunun üstünde patlatır.
## Patlama hasar verir ve 3 saniye süren bir sis bulutu bırakır (içinde her saniye hasar).

const SFX_SWELL: AudioStream = preload("res://Assets/Animations/SUP_Idle_Lament.wav")
const SFX_BURST: AudioStream = preload("res://Assets/Animations/SUP_Dissolve_IntoMist.wav")

enum State { IDLE, CHASE, SWELL }

@export_group("Patlama")
@export var trigger_distance: float = 22.0
@export var swell_time: float = 0.7           ## patlamadan önce şişme (kaçma payı)
@export var burst_radius: float = 28.0
@export var burst_damage: int = 2
@export var cloud_time: float = 3.0
@export var cloud_damage_per_second: int = 1

var state: State = State.IDLE
var _state_timer: float = 0.0
var _exploded: bool = false


func _enemy_ready() -> void:
	sfx_pitch = 1.25


func _set_state(s: State, duration: float = 0.0) -> void:
	state = s
	_state_timer = duration


func _enemy_process(delta: float) -> void:
	_state_timer -= delta
	var to_p: Vector2 = to_target()
	var dist: float = to_p.length() if target_ok() else INF
	match state:
		State.IDLE:
			_jitter = 0.0
			velocity = (home - global_position).limit_length(move_speed * 0.6) if global_position.distance_to(home) > 4.0 else Vector2.ZERO
			if target_ok() and dist < aggro_radius and can_see(_target.global_position):
				_set_state(State.CHASE)
		State.CHASE:
			_jitter = 0.25
			if should_give_up(dist):
				_set_state(State.IDLE)
			elif dist < trigger_distance:
				_set_state(State.SWELL, swell_time)
				Sfx.play_at(self, global_position, SFX_SWELL, -5.0, 0.06, 1.35)
				sprite.play("explode")
				sprite.pause()
			else:
				velocity = to_p.normalized() * move_speed
				face(to_p)
		State.SWELL:
			# Yavaşça kaymaya devam eder; titreme giderek artar
			velocity = to_p.normalized() * move_speed * 0.35 if target_ok() else Vector2.ZERO
			var k: float = 1.0 - clampf(_state_timer / swell_time, 0.0, 1.0)
			_jitter = 0.5 + k * 1.5
			sprite.frame = 0 if k < 0.55 else 1
			if _state_timer <= 0.0:
				_burst()


func _burst() -> void:
	if _exploded:
		return
	_exploded = true
	Sfx.play_at(self, global_position, SFX_BURST, -1.0, 0.05, 0.88)
	if target_ok() and global_position.distance_to(_target.global_position) < burst_radius:
		_target.take_damage(burst_damage, global_position, true, "BURST")
	var cloud: MistCloud = MistCloud.new()
	cloud.radius = burst_radius
	cloud.lifetime = cloud_time
	cloud.damage_per_second = cloud_damage_per_second
	cloud.target = _target
	cloud.global_position = global_position
	get_parent().add_child(cloud)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.35)
	# Kendini patlatarak yok olur (patlama karesi + sis + ganimet)
	dead = true
	if is_in_group("enemy"):
		remove_from_group("enemy")
	collision_layer = 0
	collision_mask = 0
	_jitter = 0.0
	_drop_loot()
	sprite.position = Vector2.ZERO
	sprite.play("explode")
	sprite.frame = 2
	died.emit(self)
	get_tree().create_timer(0.25, false).timeout.connect(queue_free)


func _custom_animation() -> String:
	return "explode" if state == State.SWELL else ""


func _update_visuals() -> void:
	if state == State.SWELL:
		# explode animasyonu elle kare kare sürülüyor; super play() çağırıp sıfırlamasın
		var jitter: Vector2 = Vector2(randf_range(-_jitter, _jitter), randf_range(-_jitter, _jitter) * 0.5)
		sprite.position = Vector2(0, sin(_bob_t) * 1.5) + jitter
		sprite.modulate = Color(3, 3, 3) if _flash > 0.0 else Color(1.15, 1.15, 1.25)
		return
	super._update_visuals()


func _on_hurt() -> void:
	# Doğrudan yakın vuruş yerse hemen hızlı şişmeye başlar — zincirle uzaktan patlatmak daha güvenli!
	force_swell(swell_time * 0.58, 1.55)


func force_swell(duration: float = -1.0, pitch: float = 1.35) -> void:
	if dead or _exploded or state == State.SWELL:
		return
	var d: float = duration if duration > 0.0 else swell_time
	_set_state(State.SWELL, d)
	Sfx.play_at(self, global_position, SFX_SWELL, -5.0, 0.06, pitch)
	sprite.play("explode")
	sprite.pause()


func _on_reset() -> void:
	_set_state(State.IDLE)


func _draw() -> void:
	super._draw()
	if dead or state != State.SWELL:
		return
	# Eerie expanding pale-crimson tension ring showing the exact burst_radius before detonation
	var k: float = 1.0 - clampf(_state_timer / maxf(swell_time, 0.05), 0.0, 1.0)
	var center: Vector2 = Vector2(0.0, -4.0)
	var inner_r: float = maxf(4.0, burst_radius * k)
	draw_circle(center, inner_r, Color(0.95, 0.24, 0.28, 0.08 + 0.16 * k))
	draw_arc(center, burst_radius, 0.0, TAU, 28, Color(0.95, 0.86, 0.88, 0.35 + 0.55 * k), 1.0 + k * 0.8)
	draw_arc(center, inner_r, 0.0, TAU, 24, Color(1.0, 0.32, 0.36, 0.55 + 0.40 * k), 1.2)
