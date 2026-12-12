class_name StillWitness
extends Enemy
## Durağan Tanık (The Still Witness)
## Yırtık sisten, ürkütücü derecede dimdik ve uzun bir figür. Yüz yerine karanlık bir boşluk.
## Önünde kalkan gibi süzülen şeffaf, kavisli bir sis perdesi vardır ve onu hep oyuncuya
## çevirmek için yavaşça döner. Kargıyla önden vurursan saldırı seker (0 hasar) ve Overn geri itilir;
## yandan ya da arkadan vurmak gerekir. Her 3 saniyede bir durur, karanlık yüzü alçak bir
## uğultuyla genişler ve önüne doğru yavaş bir dalga yayar.

enum State { IDLE, CIRCLE, CHARGE, HURT }

const SFX_HUM: AudioStream = preload("res://Assets/Animations/SUP_Idle_Lament.wav")
const SFX_DEFLECT: AudioStream = preload("res://Assets/Animations/SUP_Hit_HollowThud.wav")

@export_group("Kalkan")
@export var shield_turn_speed: float = 1.3     ## rad/sn: perde yavaşça döner
@export var shield_half_arc_deg: float = 65.0  ## önden sayılan açı
@export var shield_radius: float = 15.0

@export_group("Uğultu dalgası")
@export var pulse_interval: float = 3.0
@export var charge_time: float = 1.0           ## yüzün genişlediği duraklama
@export var orbit_radius: float = 70.0

var state: State = State.IDLE
var shield_angle: float = PI * 0.5            ## aşağı bakar
var _state_timer: float = 0.0
var _pulse_timer: float = 0.0
var _shield_flash: float = 0.0
var _orbit_sign: float = 1.0
var _charge_k: float = 0.0


func _set_state(s: State, duration: float = 0.0) -> void:
	state = s
	_state_timer = duration


func _enemy_ready() -> void:
	sfx_pitch = 0.72
	_orbit_sign = 1.0 if randf() < 0.5 else -1.0
	_pulse_timer = pulse_interval


func _enemy_process(delta: float) -> void:
	_state_timer -= delta
	_shield_flash = maxf(_shield_flash - delta, 0.0)
	var to_p: Vector2 = to_target()
	var dist: float = to_p.length() if target_ok() else INF
	_charge_k = 0.0

	# Perde her zaman oyuncuya doğru (yavaşça) döner
	if target_ok() and state != State.IDLE:
		var want: float = to_p.angle()
		var diff: float = angle_difference(shield_angle, want)
		shield_angle += clampf(diff, -shield_turn_speed * delta, shield_turn_speed * delta)
	face(Vector2.from_angle(shield_angle))

	match state:
		State.IDLE:
			velocity = (home - global_position).limit_length(move_speed * 0.5) if global_position.distance_to(home) > 4.0 else Vector2.ZERO
			if target_ok() and dist < aggro_radius and can_see(_target.global_position):
				_set_state(State.CIRCLE)
				_pulse_timer = pulse_interval * 0.6
		State.CIRCLE:
			if should_give_up(dist):
				_set_state(State.IDLE)
				return
			# Oyuncunun etrafında süzülür: yarıçapı koru + yan yan dolan
			var dir: Vector2 = to_p.normalized()
			var radial: float = clampf((dist - orbit_radius) / 30.0, -1.0, 1.0)
			velocity = (dir * radial + dir.orthogonal() * _orbit_sign * 0.6).normalized() * move_speed
			_pulse_timer -= delta
			if _pulse_timer <= 0.0:
				_set_state(State.CHARGE, charge_time)
				Sfx.play_at(self, global_position, SFX_HUM, -6.0, 0.03, 0.45)
		State.CHARGE:
			velocity = Vector2.ZERO
			_charge_k = 1.0 - clampf(_state_timer / charge_time, 0.0, 1.0)
			_jitter = 0.3 * _charge_k
			if _state_timer <= 0.0:
				_jitter = 0.0
				_emit_wave()
				_pulse_timer = pulse_interval
				_set_state(State.CIRCLE)
		State.HURT:
			velocity = Vector2.ZERO
			if _state_timer <= 0.0:
				_set_state(State.CIRCLE)


func _emit_wave() -> void:
	var wave: WitnessWave = WitnessWave.new()
	wave.global_position = global_position + Vector2(0, -6)
	wave.direction = shield_angle
	wave.target = _target
	get_parent().add_child(wave)


func _is_in_front(attacker_pos: Vector2) -> bool:
	var to_attacker: Vector2 = attacker_pos - global_position
	return absf(angle_difference(shield_angle, to_attacker.angle())) < deg_to_rad(shield_half_arc_deg)


## Önden gelen kargı seker, önden gelen büyü perdede söner
func _filter_damage(amount: int, source: String, hit_dir: Vector2, attacker: Node) -> int:
	var from: Vector2 = global_position - hit_dir * 20.0
	if attacker is Node2D and source == "melee":
		from = (attacker as Node2D).global_position
	if _is_in_front(from):
		_shield_flash = 0.25
		Sfx.play_at(self, global_position, SFX_DEFLECT, -4.0, 0.05, 1.6)
		DamageNumber.spawn(get_parent(), global_position, "0", Color(0.65, 0.72, 0.8))
		HitSparks.spawn(get_parent(), get_tether_anchor_pos(), Color(0.85, 0.92, 1.0), 5)
		if source == "melee" and attacker is Player:
			(attacker as Player).bounce_back((from - global_position))
		return -1
	return amount


func _on_hurt() -> void:
	_set_state(State.HURT, 0.2)


func _on_reset() -> void:
	_set_state(State.IDLE)


func _draw() -> void:
	super._draw()
	if dead:
		return
	# Karanlık yüz genişlerken (uğultu öncesi) yüz bölgesinde büyüyen karanlık
	if _charge_k > 0.0:
		var r: float = 2.0 + _charge_k * 5.0
		draw_circle(Vector2(0, -24) + Vector2.from_angle(shield_angle) * 3.0, r, Color(0.02, 0.02, 0.04, 0.35 + 0.4 * _charge_k))
	# Kalkan gibi süzülen şeffaf, kavisli sis perdesi
	var half: float = deg_to_rad(shield_half_arc_deg)
	var flash: float = _shield_flash / 0.25
	var col: Color = Color(0.9, 0.95, 1.0, 0.35 + 0.5 * flash)
	var c: Vector2 = Vector2(0, -12)
	draw_arc(c, shield_radius, shield_angle - half, shield_angle + half, 20, col, 3.0)
	draw_arc(c, shield_radius + 2.5, shield_angle - half * 0.8, shield_angle + half * 0.8, 16, Color(1, 1, 1, 0.18 + 0.4 * flash), 1.0)
